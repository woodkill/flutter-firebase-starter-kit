// 사진 견본을 바이트로 만들고, 만든 파일을 조각으로 나눠 보는 시험 도구.
//
// 지우는 코드(`photo_metadata_stripper.dart`)를 import 하지 않는다 — 같은 코드로
// 만들고 같은 코드로 검사하면 틀려도 통과한다. 촬영 위치는 지어낸 값이다.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// 견본의 글 자리마다 심는 표지.
const String kPlantedNote = 'PLANTED-NOTE';

/// 48x32 JPEG — 되맞춤 간격(DRI)이 있고 스캔 안에 되맞춤 표식 여덟 가지
/// (0xD0 ~ 0xD7)가 모두 나온다.
final Uint8List _plainJpeg = base64Decode(
  '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDABQODxIPDRQSEBIXFRQYHjIhHhwcHj0sLiQySUBMS0'
  'dARkVQWnNiUFVtVkVGZIhlbXd7gYKBTmCNl4x9lnN+gXz/2wBDARUXFx4aHjshITt8U0ZTfHx8'
  'fHx8fHx8fHx8fHx8fHx8fHx8fHx8fHx8fHx8fHx8fHx8fHx8fHx8fHx8fHx8fHz/wAARCAAgAD'
  'ADASEAAhEBAxEB/8QAFwABAQEBAAAAAAAAAAAAAAAAAwQFAv/EABYQAQEBAAAAAAAAAAAAAAAA'
  'AAACA//EABkBAAMBAQEAAAAAAAAAAAAAAAMEBQEAAv/EABwRAAMAAgMBAAAAAAAAAAAAAAABAg'
  'MRBIHBEv/dAAQAAf/aAAwDAQACEQMRAD8AgSTk7ivX0Vec9Oe/D//QypyLORh0P46P/9GOcmaq'
  '8F7+uvRrmvanvw//0s2cizkM6FsdH//TnnIs5NdBsdH/1OpyJOQborY6P//VKcizkx0TcdH/1l'
  'nIs5Aujxjo/9e+ciTkUdDuOj//0GPOSfhetkTG9M//0dKcizkSdCmOj//S3JyLOSa6CY6P/9k=',
);

/// 48x32 progressive JPEG — 스캔이 10개다.
final Uint8List _progressiveJpeg = base64Decode(
  '/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAA0JCgsKCA0LCgsODg0PEyAVExISEyccHhcgLikxMC'
  '4pLSwzOko+MzZGNywtQFdBRkxOUlNSMj5aYVpQYEpRUk//2wBDAQ4ODhMREyYVFSZPNS01T09P'
  'T09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT0//wgARCAAgAD'
  'ADASIAAhEBAxEB/8QAFwABAQEBAAAAAAAAAAAAAAAAAwQCBf/EABkBAAIDAQAAAAAAAAAAAAAA'
  'AAMEAAECBf/aAAwDAQACEAMQAAABjnZNEBH3ZBh7CbJMiMlwh2+44KMg2//EABcQAQEBAQAAAA'
  'AAAAAAAAAAAAAREhD/2gAIAQEAAQUCZRlOZREREREZTmUZZZf/xAAaEQADAAMBAAAAAAAAAAAA'
  'AAAAAgMREyEE/9oACAEDAQE/AaerbjglCibcdEcSglD/xAAcEQACAgIDAAAAAAAAAAAAAAAAAg'
  'EDBBIREyH/2gAIAQIBAT8BRdCXKsnr58Fu2Jclz//EABQQAQAAAAAAAAAAAAAAAAAAAED/2gAI'
  'AQEABj8CR//EABYQAQEBAAAAAAAAAAAAAAAAAAEAEP/aAAgBAQABPyGIUhkhSlKUpSlIZIUhCf'
  '/aAAwDAQACAAMAAAAQr2CvUo//xAAaEQEBAAIDAAAAAAAAAAAAAAABEQAQIUHB/9oACAEDAQE/'
  'EBcRL3fDUJqJijzuv//EABoRAAICAwAAAAAAAAAAAAAAAAERECEAQWH/2gAIAQIBAT8QE9twA3'
  'H1YRqUh//EABYQAQEBAAAAAAAAAAAAAAAAAGEAEP/aAAgBAQABPxCKOKPCjjjjjjjjjijwo4oo'
  'r//Z',
);

/// 48x32 RGB JPEG — 성분 번호가 R · G · B 이고 Adobe 조각(APP14)이 있다.
final Uint8List _rgbJpeg = base64Decode(
  '/9j/7gAOQWRvYmUAZAAAAAAA/9sAQwANCQoLCggNCwoLDg4NDxMgFRMSEhMnHB4XIC4pMTAuKS'
  '0sMzpKPjM2RjcsLUBXQUZMTlJTUjI+WmFaUGBKUVJP/8AAEQgAIAAwA1IRAEcRAEIRAP/EABkA'
  'AQEBAQEBAAAAAAAAAAAAAAAFBgcDBP/EABgQAQADAQAAAAAAAAAAAAAAAAAEFEFh/9oADANSAE'
  'cAQgAAPwDfsGwbkMXH00uNusxcKXBYi4UuCzFwpcHGHzOiPSLjV0uOdrMXClwWYuFLgsRcKXBZ'
  'i4UuCxFwpcHBIuNHS4LMXClwWYuFLgsRcKXBZi4UuCxFwpcHAGnYhdi48qXG3WYuFLgsRcKXBZ'
  'i4UuCxFwpcH//Z',
);

/// 8x6 GIF — 3장면 · 지연 100 · 200 · 300 ms · 반복 3.
final Uint8List _plainGif = base64Decode(
  'R0lGODlhCAAGAJEAAOYeHh7cHh4e5vDwKCH/C05FVFNDQVBFMi4wAwEDAAAh+QQECgAAACwAAA'
  'AACAAGAAACDEQ0hpcMqFqDJ0bnCgAh+QQEFAAAACwAAAAACAAGAAACDIwGhpccqFqDJ0bnCgAh'
  '+QQEHgAAACwAAAAACAAGAAACDNQQhpcsqFqDJ0bnCgA7',
);

/// 촬영 위치가 글로 든 XMP.
final List<int> _xmp = utf8.encode(
  '<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF><rdf:Description '
  'exif:GPSLatitude="11,22.5N" exif:GPSLongitude="44,55.1E" '
  'photoshop:City="$kPlantedNote"/></rdf:RDF></x:xmpmeta>',
);

// ── 견본 만들기 ──────────────────────────────────────────────────────────────

/// 촬영 위치 · 기종 · 설명 · 방향이 든 TIFF 블록(Exif 의 속)을 만든다.
///
/// - [isLittle] 이 true 면 작은 자리가 앞이다(`II`).
/// - [listOffset] 은 첫 목록의 자리다. [orientationType] · [orientationSize] 는 방향
///   칸의 형과 개수다(규격은 3 = 2바이트 정수 · 1개).
/// - [hasOrientation] 이 false 면 방향 칸이 없다.
Uint8List buildExif({
  int orientation = 1,
  bool isLittle = false,
  int listOffset = 8,
  int orientationType = 3,
  int orientationSize = 1,
  bool hasOrientation = true,
}) {
  final endian = isLittle ? Endian.little : Endian.big;
  final count = hasOrientation ? 4 : 3;
  final note = utf8.encode('$kPlantedNote\u0000');
  final noteOffset = listOffset + 2 + 12 * count + 4;
  final gpsOffset = noteOffset + note.length + 1;
  final degreeOffset = gpsOffset + 2 + 12 * 2 + 4;
  final data = ByteData(degreeOffset + 48)
    ..setUint16(0, isLittle ? 0x4949 : 0x4D4D)
    ..setUint16(2, 42, endian)
    ..setUint32(4, listOffset, endian);
  var entry = listOffset;
  void addList(int size) {
    data.setUint16(entry, size, endian);
    entry += 2;
  }

  void addEntry(int tag, int type, int size, int value) {
    data
      ..setUint16(entry, tag, endian)
      ..setUint16(entry + 2, type, endian)
      ..setUint32(entry + 4, size, endian);
    if (type == 3) {
      data.setUint16(entry + 8, value, endian);
    } else {
      data.setUint32(entry + 8, value, endian);
    }
    entry += 12;
  }

  addList(count);
  addEntry(0x010E, 2, note.length, noteOffset); // 설명
  addEntry(0x0110, 2, note.length, noteOffset); // 기종
  if (hasOrientation) {
    addEntry(0x0112, orientationType, orientationSize, orientation);
  }
  addEntry(0x8825, 4, 1, gpsOffset); // 촬영 위치 목록
  entry = gpsOffset;
  addList(2);
  addEntry(2, 5, 3, degreeOffset); // 위도
  addEntry(4, 5, 3, degreeOffset + 24); // 경도
  for (var i = 0; i < 6; i++) {
    data
      ..setUint32(degreeOffset + 8 * i, 11 * (i + 1), endian)
      ..setUint32(degreeOffset + 8 * i + 4, 1, endian);
  }
  return data.buffer.asUint8List()..setAll(noteOffset, note);
}

/// JPEG 조각 하나를 만든다.
Uint8List buildJpegSegment(int marker, List<int> data) => Uint8List.fromList([
  0xFF,
  marker,
  (data.length + 2) >> 8,
  (data.length + 2) & 0xFF,
  ...data,
]);

/// JPEG Exif 조각을 만든다.
Uint8List buildExifSegment(List<int> exif) =>
    buildJpegSegment(0xE1, [...utf8.encode('Exif\u0000\u0000'), ...exif]);

/// 메타데이터가 없는 48x32 JPEG 를 돌려준다.
Uint8List buildPlainJpeg({bool isProgressive = false}) =>
    Uint8List.fromList(isProgressive ? _progressiveJpeg : _plainJpeg);

/// Adobe 조각이 색을 정하는 RGB JPEG 를 만든다 — 성분 번호가 1 · 2 · 3 이라 그
/// 조각이 없으면 디코더가 YCbCr 로 읽는다.
Uint8List buildAdobeRgbJpeg() => _renumberComponents(_rgbJpeg, [1, 2, 3]);

/// JFIF 조각이 색을 정하는 YCbCr JPEG 를 만든다 — 성분 번호가 R · G · B 라 그
/// 조각이 없으면 디코더가 RGB 로 읽는다.
Uint8List buildJfifYccJpeg() =>
    _renumberComponents(_plainJpeg, 'RGB'.codeUnits);

/// [jpeg] 의 첫머리(JFIF 가 있으면 그 뒤)에 [segments] 를 끼운다.
Uint8List insertJpegSegments(Uint8List jpeg, List<List<int>> segments) {
  final hasJfif = jpeg[3] == 0xE0;
  final at = hasJfif ? 4 + (jpeg[4] << 8 | jpeg[5]) : 2;
  return _insertAt(jpeg, at, segments);
}

/// 메타데이터가 고루 든 JPEG 를 만든다 — XMP · Exif(방향 [orientation]) · IPTC ·
/// 여러 장 묶음 안내표(MPF) · 주석 · ICC. Exif 와 번호가 같은 XMP 가 앞에 있다.
Uint8List buildJpegSample({int orientation = 6, bool isProgressive = false}) =>
    insertJpegSegments(buildPlainJpeg(isProgressive: isProgressive), [
      buildJpegSegment(0xE1, [
        ...utf8.encode('http://ns.adobe.com/xap/1.0/\u0000'),
        ..._xmp,
      ]),
      buildExifSegment(buildExif(orientation: orientation)),
      buildJpegSegment(0xED, utf8.encode('Photoshop 3.0\u0000$kPlantedNote')),
      buildJpegSegment(0xE2, utf8.encode('MPF\u0000$kPlantedNote')),
      buildJpegSegment(0xE2, utf8.encode('ICC_PROFILE\u0000\u0001\u0001icc')),
      buildJpegSegment(0xFE, utf8.encode(kPlantedNote)),
    ]);

/// PNG 조각 하나를 검사값(CRC)까지 채워 만든다.
Uint8List buildPngChunk(String type, List<int> data) {
  final typed = [...type.codeUnits, ...data];
  final chunk = ByteData(typed.length + 8)
    ..setUint32(0, data.length)
    ..setUint32(typed.length + 4, computeCrc32(typed));
  return chunk.buffer.asUint8List()..setAll(4, typed);
}

/// 8x6 PNG 를 만든다 — 기본은 투명이 든 RGBA, [hasPalette] 면 색표(3색 · 투명 1색).
Uint8List buildPlainPng({bool hasPalette = false}) => Uint8List.fromList([
  ..._pngSignature,
  ...buildPngChunk('IHDR', [
    0, 0, 0, 8, 0, 0, 0, 6, 8, if (hasPalette) 3 else 6, 0, 0, 0, //
  ]),
  if (hasPalette) ...[
    ...buildPngChunk('PLTE', [230, 30, 30, 30, 220, 30, 30, 30, 230]),
    ...buildPngChunk('tRNS', [255, 0]),
  ],
  ...buildPngChunk('IDAT', _encodePngRows(0, hasPalette: hasPalette)),
  ...buildPngChunk('IEND', const []),
]);

/// 움직이는 8x6 PNG 를 만든다 — 2장면 · 100 · 200 ms · 반복 2.
Uint8List buildAnimatedPng() {
  List<int> control(int order, int delay) => buildPngChunk('fcTL', [
    0, 0, 0, order, 0, 0, 0, 8, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, //
    0, delay, 0, 100, 0, 0,
  ]);
  final plain = buildPlainPng();
  final parts = readPhotoLayout(plain).parts;
  return Uint8List.fromList([
    ..._pngSignature,
    ...parts[0].bytes,
    ...buildPngChunk('acTL', const [0, 0, 0, 2, 0, 0, 0, 2]),
    ...control(0, 10),
    ...parts[1].bytes,
    ...control(1, 20),
    ...buildPngChunk('fdAT', [0, 0, 0, 2, ..._encodePngRows(3)]),
    ...parts[2].bytes,
  ]);
}

/// [png] 의 머리(IHDR) 뒤에 [chunks] 를 끼운다.
Uint8List insertPngChunks(Uint8List png, List<List<int>> chunks) =>
    _insertAt(png, 33, chunks);

/// 메타데이터가 고루 든 PNG 를 만든다 — `eXIf`(방향 [orientation]) · 글 셋 · 시각 ·
/// 뜻을 모르는 소문자 조각.
Uint8List buildPngSample({int orientation = 6}) =>
    insertPngChunks(buildPlainPng(), [
      buildPngChunk('eXIf', buildExif(orientation: orientation)),
      buildPngChunk('tEXt', utf8.encode('Comment\u0000$kPlantedNote')),
      buildPngChunk('zTXt', [
        ...utf8.encode('Comment\u0000\u0000'),
        ...zlib.encode(utf8.encode(kPlantedNote)),
      ]),
      buildPngChunk('iTXt', [
        ...utf8.encode('XML:com.adobe.xmp\u0000\u0000\u0000\u0000\u0000'),
        ..._xmp,
      ]),
      buildPngChunk('tIME', const [7, 232, 1, 2, 3, 4, 5]),
      buildPngChunk('prVt', utf8.encode(kPlantedNote)),
    ]);

/// 메타데이터가 없는 움직이는 8x6 GIF 를 돌려준다.
Uint8List buildPlainGif() => Uint8List.fromList(_plainGif);

/// 장면마다 자기 색표가 있고 전역 색표가 없는 GIF 를 만든다.
Uint8List buildLocalTableGif() {
  final table = _plainGif.sublist(13, 25);
  return Uint8List.fromList([
    for (final (:name, :bytes) in readPhotoLayout(_plainGif).parts)
      if (name == 'HEAD') ...[
        ...bytes.sublist(0, 10),
        0x10,
        ...bytes.sublist(11, 13),
      ] else if (name == 'IMAGE') ...[
        ...bytes.sublist(0, 9),
        0x81,
        ...table,
        ...bytes.sublist(10),
      ] else
        ...bytes,
  ]);
}

/// 색표가 `2 << bits` 색인 한 장면 GIF 를 만든다 — [isLocal] 이면 장면이 그 색표를
/// 갖고, 아니면 파일 전체가 갖는다. 색표가 없는 쪽에도 크기 비트는 적는다.
Uint8List buildColorTableGif(int bits, {bool isLocal = false}) {
  final table = Uint8List(3 * (2 << bits))..setRange(0, 6, _plainGif, 13);
  final image = readPhotoLayout(
    _plainGif,
  ).parts.firstWhere((part) => part.name == 'IMAGE').bytes;
  return Uint8List.fromList([
    ..._plainGif.sublist(0, 10),
    if (isLocal) bits else 0x80 | bits,
    0,
    0,
    if (!isLocal) ...table,
    ...image.sublist(0, 9),
    if (isLocal) 0x80 | bits else bits,
    if (isLocal) ...table,
    ...image.sublist(10),
    0x3B,
  ]);
}

/// GIF 확장 블록 하나를 만든다 — [groups] 하나가 묶음 하나다.
Uint8List buildGifExtension(int label, List<List<int>> groups) =>
    Uint8List.fromList([
      0x21, label, //
      for (final group in groups) ...[group.length, ...group],
      0,
    ]);

/// [gif] 의 머리(전역 색표까지) 뒤에 [blocks] 를 끼운다.
Uint8List insertGifBlocks(Uint8List gif, List<List<int>> blocks) =>
    _insertAt(gif, 25, blocks);

/// 메타데이터가 고루 든 GIF 를 만든다 — 주석 · XMP · 뜻을 모르는 응용 블록 · 글자.
Uint8List buildGifSample() => insertGifBlocks(buildPlainGif(), [
  buildGifExtension(0xFE, [utf8.encode(kPlantedNote)]),
  buildGifExtension(0xFF, [utf8.encode('XMP DataXMP'), _xmp]),
  buildGifExtension(0xFF, [
    utf8.encode('ACMEAPP1234'),
    utf8.encode(kPlantedNote),
  ]),
  buildGifExtension(0x01, [
    const [0, 0, 0, 0, 8, 0, 6, 0, 8, 8, 1, 2],
    utf8.encode(kPlantedNote),
  ]),
]);

/// [bytes] 에서 [isDropped] 인 조각을 뺀 파일을 만든다 — 빼면 그림이 달라지는지
/// 보는 대조용이다.
Uint8List dropPhotoParts(
  Uint8List bytes,
  bool Function(PhotoPart part) isDropped,
) => Uint8List.fromList([
  if (bytes[0] == 0x89) ..._pngSignature,
  for (final part in readPhotoLayout(bytes).parts)
    if (!isDropped(part)) ...part.bytes,
]);

Uint8List _insertAt(Uint8List bytes, int at, List<List<int>> parts) =>
    Uint8List.fromList([
      ...bytes.sublist(0, at),
      for (final part in parts) ...part,
      ...bytes.sublist(at),
    ]);

const List<int> _pngSignature = [137, 80, 78, 71, 13, 10, 26, 10];

/// 8x6 그림의 줄들을 압축한다 — [shift] 로 장면마다 다른 그림이 된다.
List<int> _encodePngRows(int shift, {bool hasPalette = false}) => zlib.encode([
  for (var y = 0; y < 6; y++) ...[
    0,
    for (var x = 0; x < 8; x++)
      if (hasPalette)
        (x + y) % 3
      else ...[
        x * 30,
        y * 40,
        (x + shift) * 20,
        if (x < 2) 0 else 255,
      ],
  ],
]);

/// JPEG 프레임 · 스캔 머리의 성분 번호를 [ids] 로 바꾼다.
Uint8List _renumberComponents(Uint8List jpeg, List<int> ids) {
  final out = BytesBuilder();
  for (final (:name, :bytes) in readPhotoLayout(jpeg).parts) {
    final copy = Uint8List.fromList(bytes);
    for (var i = 0; i < 3; i++) {
      if (name == 'SOF0') copy[10 + 3 * i] = ids[i];
      if (name == 'SOS') copy[5 + 2 * i] = ids[i];
    }
    out.add(copy);
  }
  return out.takeBytes();
}

// ── 조각으로 나눠 보기 ────────────────────────────────────────────────────────

/// 파일의 조각 하나 — [bytes] 는 조각 머리까지 든 전체다.
typedef PhotoPart = ({String name, Uint8List bytes});

/// 파일을 조각으로 나눈 결과 — [trailing] 은 끝 표시 뒤에 남은 바이트 수다.
typedef PhotoLayout = ({List<PhotoPart> parts, int trailing});

/// JPEG · PNG · GIF 파일을 조각으로 나눈다. 구조가 깨져 있으면 예외가 난다.
PhotoLayout readPhotoLayout(Uint8List bytes) {
  final parts = <PhotoPart>[];
  var start = bytes[0] == 0x89 ? 8 : 0;
  while (true) {
    final (String name, int end) = switch (bytes[0]) {
      0xFF => _readJpegPart(bytes, start),
      0x89 => _readPngPart(bytes, start),
      _ => _readGifPart(bytes, start),
    };
    parts.add((name: name, bytes: bytes.sublist(start, end)));
    if (name == 'EOI' || name == 'IEND' || name == 'END') {
      return (parts: parts, trailing: bytes.length - end);
    }
    start = end;
  }
}

/// [bytes] 의 조각 이름을 차례대로 돌려준다.
List<String> listPartNames(Uint8List bytes) => [
  for (final part in readPhotoLayout(bytes).parts) part.name,
];

(String, int) _readJpegPart(Uint8List bytes, int start) {
  if (bytes[start] != 0xFF) throw StateError('표식이 아니다: $start');
  final marker = bytes[start + 1];
  if (marker == 0xD8) return ('SOI', start + 2);
  if (marker == 0xD9) return ('EOI', start + 2);
  var end = start + 2 + (bytes[start + 2] << 8 | bytes[start + 3]);
  if (marker == 0xDA) {
    bool isMarker(int at) =>
        bytes[at] == 0xFF &&
        bytes[at + 1] != 0 &&
        (bytes[at + 1] < 0xD0 || bytes[at + 1] > 0xD7);
    while (!isMarker(end)) {
      end++;
    }
  }
  final name = switch (marker) {
    0xC4 => 'DHT',
    0xDA => 'SOS',
    0xDB => 'DQT',
    0xDD => 'DRI',
    0xFE => 'COM',
    >= 0xC0 && < 0xD0 => 'SOF${marker - 0xC0}',
    >= 0xE0 && < 0xF0 => 'APP${marker - 0xE0}',
    _ => '0x${marker.toRadixString(16)}',
  };
  return (name, end);
}

(String, int) _readPngPart(Uint8List bytes, int start) => (
  String.fromCharCodes(bytes, start + 4, start + 8),
  start + 12 + ByteData.sublistView(bytes).getUint32(start),
);

(String, int) _readGifPart(Uint8List bytes, int start) {
  int tableSize(int flags) => flags < 0x80 ? 0 : 3 * (2 << (flags & 7));
  int skipGroups(int at) {
    var next = at;
    while (bytes[next] != 0) {
      next += bytes[next] + 1;
    }
    return next + 1;
  }

  if (start == 0) return ('HEAD', 13 + tableSize(bytes[10]));
  if (bytes[start] == 0x3B) return ('END', start + 1);
  if (bytes[start] == 0x2C) {
    return ('IMAGE', skipGroups(start + 11 + tableSize(bytes[start + 9])));
  }
  if (bytes[start] != 0x21) throw StateError('블록이 아니다: $start');
  final name = switch (bytes[start + 1]) {
    0xF9 => 'CONTROL',
    0xFE => 'COMMENT',
    0x01 => 'TEXT',
    _ => String.fromCharCodes(bytes, start + 3, start + 14),
  };
  return (name, skipGroups(start + 2));
}

/// 심어 둔 표지 가운데 [bytes] 에 있는 것을 돌려준다 — 촬영 위치 칸(`gps`) · 기종
/// 칸(`model`) · 위치 글(`gpsText`) · 표지 글(`note`).
///
/// 조각을 가리지 않고 파일 전체를 훑고, PNG 의 압축된 글은 풀어서 본다.
Set<String> findPlantedMarks(Uint8List bytes) {
  final text = StringBuffer(latin1.decode(bytes));
  if (bytes[0] == 0x89) {
    for (final part in readPhotoLayout(bytes).parts) {
      if (part.name != 'zTXt') continue;
      final data = part.bytes.sublist(8, part.bytes.length - 4);
      text.write(latin1.decode(zlib.decode(data.sublist(9))));
    }
  }
  final tags = {for (final exif in listExifTags(bytes)) ...exif.keys};
  return {
    if (tags.contains(0x8825)) 'gps',
    if (tags.contains(0x0110)) 'model',
    if (text.toString().contains('GPSLatitude')) 'gpsText',
    if (text.toString().contains(kPlantedNote)) 'note',
  };
}

/// [bytes] 안의 Exif 마다 첫 목록에 든 칸 번호와 앞 2바이트 값을 돌려준다.
List<Map<int, int>> listExifTags(Uint8List bytes) {
  final exifs = <Map<int, int>>[];
  final data = ByteData.sublistView(bytes);
  for (var at = 0; at + 8 <= bytes.length; at++) {
    final mark = data.getUint32(at);
    if (mark != 0x49492A00 && mark != 0x4D4D002A) continue;
    final endian = mark == 0x49492A00 ? Endian.little : Endian.big;
    final list = at + data.getUint32(at + 4, endian);
    final count = data.getUint16(list, endian);
    exifs.add({
      for (var i = 0; i < count; i++)
        data.getUint16(list + 2 + 12 * i, endian): data.getUint16(
          list + 10 + 12 * i,
          endian,
        ),
    });
  }
  return exifs;
}

/// PNG 검사값(CRC-32)을 구한다.
int computeCrc32(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final byte in data) {
    for (var bit = 0; bit < 8; bit++) {
      final isOdd = (crc ^ (byte >> bit)) & 1 == 1;
      crc = isOdd ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

// ── 화면에 그리는 디코더로 보기 ────────────────────────────────────────────────

/// 디코더가 그린 결과 — [shape] 는 장면 수 · 반복 · 장면마다의 크기와 지연이고
/// [frames] 는 장면마다의 픽셀이다.
typedef DrawnPhoto = ({String shape, List<Uint8List> frames});

/// [bytes] 를 화면에 그리는 디코더로 모두 그린다. `testWidgets` 안에서는
/// `tester.runAsync` 로 부른다.
Future<DrawnPhoto> drawPhoto(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  final shape = StringBuffer(
    'frames=${codec.frameCount} repeat=${codec.repetitionCount}',
  );
  final frames = <Uint8List>[];
  for (var i = 0; i < codec.frameCount; i++) {
    final frame = await codec.getNextFrame();
    final image = frame.image;
    shape.write(
      ' ${image.width}x${image.height}@${frame.duration.inMilliseconds}',
    );
    final pixels = await image.toByteData(
      format: ui.ImageByteFormat.rawStraightRgba,
    );
    frames.add(pixels!.buffer.asUint8List());
    image.dispose();
  }
  codec.dispose();
  return (shape: shape.toString(), frames: frames);
}
