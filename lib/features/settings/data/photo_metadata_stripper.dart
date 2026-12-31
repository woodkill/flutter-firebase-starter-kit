// 올릴 사진에서 메타데이터를 떼어 낸다 — 순수 Dart · 다시 압축하지 않는다.
//
// 「지울 것」 이 아니라 「남길 것」 을 정한다. 그림을 그리는 조각 · 색 정보 ·
// 방향만 남기고 나머지는 버린다. 그림에 꼭 필요할 수 있는데 뜻을 모르는 조각이
// 있거나 끝까지 읽지 못하면 사진을 돌려주지 않는다(null).
import 'dart:typed_data';

/// 메타데이터를 떼어 낸 사진 — 올릴 바이트와 그 형식.
typedef StrippedPhoto = ({Uint8List bytes, String contentType});

/// [source] 에서 그림 · 색 정보 · 방향만 남기고 메타데이터를 모두 떼어 낸다.
///
/// - JPEG · PNG · GIF 만 다루고, 형식은 파일 앞 바이트로 본다. Android 는 고른
///   사진을 다른 형식으로 다시 저장해도 확장자를 원본 그대로 둘 수 있다.
/// - 그림 데이터는 바이트 그대로 옮긴다. 방향이 기본값(1)이 아니면 방향만 든
///   정보를 새로 만들어 넣는다.
/// - 그 밖의 형식 · 빈 파일 · 구조를 끝까지 읽지 못한 파일은 `null` 이다.
StrippedPhoto? stripPhotoMetadata(Uint8List source) {
  final reader = _ByteReader(source);
  try {
    if (reader.matches(0, const [0xFF, 0xD8, 0xFF])) {
      return (bytes: _stripJpeg(reader), contentType: 'image/jpeg');
    }
    if (reader.matches(0, _pngSignature)) {
      return (bytes: _stripPng(reader), contentType: 'image/png');
    }
    if (reader.matches(0, 'GIF87a'.codeUnits) ||
        reader.matches(0, 'GIF89a'.codeUnits)) {
      return (bytes: _stripGif(reader), contentType: 'image/gif');
    }
    return null;
  } on _UnreadablePhoto {
    // 이 신호만 잡는다 — 그 밖의 오류는 부르는 쪽이 기록하도록 그대로 던진다.
    return null;
  }
}

/// PNG 파일의 첫 8바이트.
const List<int> _pngSignature = [137, 80, 78, 71, 13, 10, 26, 10];

/// 구조를 끝까지 읽지 못했음을 알리는 내부 신호.
class _UnreadablePhoto implements Exception {
  const _UnreadablePhoto();
}

/// 범위를 늘 검사하는 바이트 읽기 도구 — 파일 밖을 읽으면 [_UnreadablePhoto] 다.
class _ByteReader {
  _ByteReader(this.bytes);

  /// 읽는 파일 전체.
  final Uint8List bytes;

  /// [offset] 의 1바이트를 읽는다.
  int readUint8(int offset) {
    if (offset >= bytes.length) throw const _UnreadablePhoto();
    return bytes[offset];
  }

  /// [offset] 의 2바이트를 읽는다(기본은 큰 자리가 앞).
  int readUint16(int offset, {bool isLittle = false}) => isLittle
      ? readUint8(offset) | readUint8(offset + 1) << 8
      : readUint8(offset) << 8 | readUint8(offset + 1);

  /// [offset] 의 4바이트를 읽는다(기본은 큰 자리가 앞).
  int readUint32(int offset, {bool isLittle = false}) => isLittle
      ? readUint16(offset, isLittle: true) |
            readUint16(offset + 2, isLittle: true) << 16
      : readUint16(offset) << 16 | readUint16(offset + 2);

  /// [start] 부터 [end] 앞까지를 복사 없이 잘라 준다.
  Uint8List slice(int start, int end) {
    if (end < start || end > bytes.length) throw const _UnreadablePhoto();
    return Uint8List.sublistView(bytes, start, end);
  }

  /// [offset] 부터의 바이트가 [pattern] 과 같으면 true. 파일 밖이면 false 다.
  bool matches(int offset, List<int> pattern) {
    if (offset + pattern.length > bytes.length) return false;
    for (var i = 0; i < pattern.length; i++) {
      if (bytes[offset + i] != pattern[i]) return false;
    }
    return true;
  }
}

// ── JPEG ────────────────────────────────────────────────────────────────────

/// 그림을 푸는 데 필요한 표식이면 true — 조각을 그대로 옮긴다.
///
/// 프레임 머리 · 허프만 표 · 산술 부호 조건(0xC0 ~ 0xCF, 0xC8 제외) · 양자화 표 ·
/// 줄 수 · 되맞춤 간격이다.
bool _isJpegImageMarker(int marker) =>
    (marker >= 0xC0 && marker <= 0xCF && marker != 0xC8) ||
    marker == 0xDB ||
    marker == 0xDC ||
    marker == 0xDD;

/// 프레임 머리(SOF)면 true — 허프만 표(0xC4) · 산술 부호 조건(0xCC)은 아니다.
bool _isJpegFrameMarker(int marker) =>
    marker >= 0xC0 && marker <= 0xCF && marker != 0xC4 && marker != 0xCC;

Uint8List _stripJpeg(_ByteReader reader) {
  final head = BytesBuilder(copy: false)..add(reader.slice(0, 2));
  final body = BytesBuilder(copy: false);
  int? orientation;
  var hasFrame = false;
  var hasScan = false;
  var offset = 2;
  while (true) {
    if (reader.readUint8(offset) != 0xFF) throw const _UnreadablePhoto();
    // 표식 앞의 채움 바이트(0xFF)는 버린다.
    while (reader.readUint8(offset + 1) == 0xFF) {
      offset++;
    }
    final marker = reader.readUint8(offset + 1);
    if (marker == 0xD9) {
      // 첫 끝 표식에서 멈춘다 — 뒤에 붙은 그림에도 촬영 위치가 들 수 있다.
      if (!hasFrame || !hasScan) throw const _UnreadablePhoto();
      if (orientation != null && orientation != 1) {
        head.add(_buildJpegOrientation(orientation));
      }
      head
        ..add(body.takeBytes())
        ..add(const [0xFF, 0xD9]);
      return head.takeBytes();
    }
    final length = reader.readUint16(offset + 2);
    if (length < 2) throw const _UnreadablePhoto();
    final data = offset + 4;
    final end = offset + 2 + length;
    final segment = reader.slice(offset, end);
    if (marker == 0xDA) {
      hasScan = true;
      final scanEnd = _findJpegScanEnd(reader, end);
      body.add(reader.slice(offset, scanEnd));
      offset = scanEnd;
      continue;
    }
    if (_isJpegImageMarker(marker)) {
      hasFrame = hasFrame || _isJpegFrameMarker(marker);
      body.add(segment);
    } else if (marker == 0xE0 && reader.matches(data, 'JFIF\u0000'.codeUnits)) {
      // 디코더가 색 변환을 정하는 표시다 — 안에 든 작은 그림은 버린다.
      if (length < 16) throw const _UnreadablePhoto();
      body
        ..add(const [0xFF, 0xE0, 0x00, 0x10])
        ..add(reader.slice(data, data + 12))
        ..add(const [0x00, 0x00]);
    } else if (marker == 0xEE && reader.matches(data, 'Adobe'.codeUnits)) {
      // RGB · CMYK 를 가르는 표시다 — 정해진 12바이트 뒤에 붙은 것은 버린다.
      if (length < 14) throw const _UnreadablePhoto();
      body
        ..add(const [0xFF, 0xEE, 0x00, 0x0E])
        ..add(reader.slice(data, data + 12));
    } else if (marker == 0xE2 &&
        reader.matches(data, 'ICC_PROFILE\u0000'.codeUnits)) {
      body.add(segment);
    } else if (marker == 0xE1 &&
        reader.matches(data, 'Exif\u0000\u0000'.codeUnits)) {
      // 여럿이면 화면에 그리는 디코더처럼 첫 조각의 방향을 쓴다.
      orientation ??= _readTiffOrientation(reader.slice(data + 6, end));
    } else if (!(marker >= 0xE0 && marker <= 0xEF) && marker != 0xFE) {
      // 응용 조각(0xE0 ~ 0xEF) · 주석(0xFE)은 버려도 되지만, 그 밖의 모르는
      // 표식은 버리면 그림이 깨질 수 있다.
      throw const _UnreadablePhoto();
    }
    offset = end;
  }
}

/// [start] 부터의 압축 데이터가 끝나고 다음 표식이 시작하는 자리를 찾는다.
int _findJpegScanEnd(_ByteReader reader, int start) {
  var offset = start;
  while (true) {
    offset = reader.bytes.indexOf(0xFF, offset);
    if (offset < 0) throw const _UnreadablePhoto();
    final next = reader.readUint8(offset + 1);
    // 0xFF00 은 데이터 · 0xFFFF 는 채움 바이트 · 0xFFD0 ~ 0xFFD7 은 스캔 안의
    // 되맞춤 표식이다.
    if (next != 0x00 && next != 0xFF && (next < 0xD0 || next > 0xD7)) {
      return offset;
    }
    offset++;
  }
}

/// 방향만 든 JPEG Exif 조각(36바이트)을 만든다.
List<int> _buildJpegOrientation(int orientation) => [
  0xFF, 0xE1, 0x00, 0x22, // 응용 조각 1 · 길이 34
  ...'Exif\u0000\u0000'.codeUnits,
  ..._buildOrientationTiff(orientation),
];

// ── 방향 (JPEG · PNG 공용) ────────────────────────────────────────────────────

/// 방향 칸 하나만 든 TIFF 블록(26바이트)을 만든다.
List<int> _buildOrientationTiff(int orientation) => [
  0x4D, 0x4D, 0x00, 0x2A, 0x00, 0x00, 0x00, 0x08, // 큰 자리가 앞 · 첫 목록 = 8
  0x00, 0x01, // 칸 1개
  0x01, 0x12, 0x00, 0x03, 0x00, 0x00, 0x00, 0x01, // 방향 · 2바이트 정수 · 1개
  0x00, orientation, 0x00, 0x00,
  0x00, 0x00, 0x00, 0x00, // 다음 목록 없음
];

/// TIFF 블록의 첫 목록에서 방향(1 ~ 8)을 읽는다. 읽지 못하면 기본값 1 이다.
///
/// 규격대로 쓴 방향만 읽는다. 읽지 못한 방향은 사진을 거부할 까닭이 아니다.
int _readTiffOrientation(Uint8List tiff) {
  final reader = _ByteReader(tiff);
  final isLittle = reader.matches(0, const [0x49, 0x49, 0x2A, 0x00]);
  if (!isLittle && !reader.matches(0, const [0x4D, 0x4D, 0x00, 0x2A])) return 1;
  try {
    final list = reader.readUint32(4, isLittle: isLittle);
    final count = reader.readUint16(list, isLittle: isLittle);
    for (var i = 0; i < count; i++) {
      final entry = list + 2 + 12 * i;
      if (reader.readUint16(entry, isLittle: isLittle) != 0x0112) continue;
      final type = reader.readUint16(entry + 2, isLittle: isLittle);
      final size = reader.readUint32(entry + 4, isLittle: isLittle);
      final value = reader.readUint16(entry + 8, isLittle: isLittle);
      final isValid = type == 3 && size == 1 && value >= 1 && value <= 8;
      return isValid ? value : 1;
    }
  } on _UnreadablePhoto {
    return 1;
  }
  return 1;
}

// ── PNG ─────────────────────────────────────────────────────────────────────

/// 머리(IHDR) · 끝(IEND) 말고 남기는 PNG 조각 — 그림 · 투명 · 움직임 · 색 정보.
const Set<String> _pngKeptChunks = {
  'PLTE', 'IDAT', 'tRNS', //
  'acTL', 'fcTL', 'fdAT', //
  'gAMA', 'cHRM', 'sRGB', 'iCCP', 'cICP', 'mDCV', 'cLLI', 'sBIT',
};

/// 비어 있는 PNG 끝 조각(IEND · 검사값까지 12바이트).
const List<int> _pngEnd = [0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130];

Uint8List _stripPng(_ByteReader reader) {
  final head = BytesBuilder(copy: false)..add(reader.slice(0, 8));
  final body = BytesBuilder(copy: false);
  int? orientation;
  var hasImage = false;
  var offset = 8;
  while (true) {
    // 조각 = 길이 4 + 이름 4 + 데이터 + 검사값 4.
    final data = offset + 8;
    final end = data + reader.readUint32(offset) + 4;
    final chunk = reader.slice(offset, end);
    final type = String.fromCharCodes(reader.slice(offset + 4, data));
    if (offset == 8) {
      if (type != 'IHDR') throw const _UnreadablePhoto();
      head.add(chunk);
    } else if (type == 'IEND') {
      // 여기서 멈춘다 — 끝 조각 안에 든 것과 뒤에 붙은 데이터는 옮기지 않는다.
      if (!hasImage) throw const _UnreadablePhoto();
      if (orientation != null && orientation != 1) {
        head.add(_buildPngOrientation(orientation));
      }
      head
        ..add(body.takeBytes())
        ..add(_pngEnd);
      return head.takeBytes();
    } else if (_pngKeptChunks.contains(type)) {
      hasImage = hasImage || type == 'IDAT';
      body.add(chunk);
    } else if (type == 'eXIf') {
      orientation ??= _readTiffOrientation(reader.slice(data, end - 4));
    } else if (type.codeUnitAt(0) & 0x20 == 0) {
      // 이름이 대문자로 시작하는 모르는 조각은 그림에 꼭 필요하다는 뜻이다.
      throw const _UnreadablePhoto();
    }
    offset = end;
  }
}

/// 방향만 든 PNG `eXIf` 조각(38바이트)을 만든다.
List<int> _buildPngOrientation(int orientation) {
  final typed = [...'eXIf'.codeUnits, ..._buildOrientationTiff(orientation)];
  final crc = _computeCrc32(typed);
  return [
    0, 0, 0, 26, ...typed, //
    crc >> 24 & 0xFF, crc >> 16 & 0xFF, crc >> 8 & 0xFF, crc & 0xFF,
  ];
}

/// PNG 조각 검사값(CRC-32)을 구한다.
int _computeCrc32(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final byte in data) {
    crc ^= byte;
    for (var i = 0; i < 8; i++) {
      crc = crc & 1 == 1 ? crc >> 1 ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

// ── GIF ─────────────────────────────────────────────────────────────────────

Uint8List _stripGif(_ByteReader reader) {
  final out = BytesBuilder(copy: false);
  var offset = 13 + _computeGifColorTableSize(reader.readUint8(10));
  out.add(reader.slice(0, offset));
  var hasImage = false;
  while (true) {
    final kind = reader.readUint8(offset);
    if (kind == 0x3B) {
      // 끝 표시에서 멈춘다 — 뒤에 붙은 데이터는 옮기지 않는다.
      if (!hasImage) throw const _UnreadablePhoto();
      out.add(const [0x3B]);
      return out.takeBytes();
    }
    if (kind == 0x2C) {
      hasImage = true;
      final data =
          offset + 10 + _computeGifColorTableSize(reader.readUint8(offset + 9));
      final end = _skipGifSubBlocks(reader, data + 1);
      out.add(reader.slice(offset, end));
      offset = end;
      continue;
    }
    if (kind != 0x21) throw const _UnreadablePhoto();
    final label = reader.readUint8(offset + 1);
    final end = _skipGifSubBlocks(reader, offset + 2);
    if (label == 0xF9) {
      // 지연 · 투명 정보는 4바이트 묶음 하나다 — 다른 꼴이면 읽지 못한 것이다.
      if (reader.readUint8(offset + 2) != 4 || end != offset + 8) {
        throw const _UnreadablePhoto();
      }
      out.add(reader.slice(offset, end));
    } else if (label == 0xFF && reader.readUint8(offset + 2) == 11) {
      _addKeptGifApplication(reader, offset, end, out);
    }
    // 주석 · 글자 · 그 밖의 확장 블록은 버린다.
    offset = end;
  }
}

/// [offset] ~ [end] 의 응용 블록이 색 정보나 반복 횟수면 [out] 에 더한다.
void _addKeptGifApplication(
  _ByteReader reader,
  int offset,
  int end,
  BytesBuilder out,
) {
  final name = offset + 3;
  if (reader.matches(name, 'ICCRGBG1012'.codeUnits)) {
    out.add(reader.slice(offset, end));
    return;
  }
  final isLoop =
      reader.matches(name, 'NETSCAPE2.0'.codeUnits) ||
      reader.matches(name, 'ANIMEXTS1.0'.codeUnits);
  if (isLoop && reader.matches(name + 11, const [3, 1])) {
    // 반복 횟수 칸까지만 남기고 묶음을 닫는다.
    out
      ..add(reader.slice(offset, offset + 18))
      ..add(const [0]);
  }
}

/// [flags] 가 말하는 색표 크기(바이트)를 구한다. 색표가 없으면 0 이다.
int _computeGifColorTableSize(int flags) =>
    flags & 0x80 == 0 ? 0 : 3 << (flags & 7) + 1;

/// [offset] 에서 시작하는 묶음들을 지나 다음 블록 자리를 돌려준다.
int _skipGifSubBlocks(_ByteReader reader, int offset) {
  var next = offset;
  while (true) {
    final size = reader.readUint8(next);
    next += 1 + size;
    if (size == 0) return next;
  }
}
