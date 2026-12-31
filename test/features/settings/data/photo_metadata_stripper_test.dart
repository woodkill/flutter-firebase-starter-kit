// 올릴 사진에서 메타데이터를 떼어 내는 코드의 시험.
//
// - T-41-STRIP-01~08: 형식마다 심은 촬영 위치 · 기종 · 글이 사라지고 남는 조각이
//   정해져 있다. 그림 데이터 뒤에 있는 것도 사라진다.
// - T-41-BYTES-01~03 · T-41-PIXEL-01: 그림 조각의 바이트와 화면에 그린 결과가 같다.
// - T-41-COLOR-01~03: 색 정보가 남는다. 시험용 디코더는 ICC 를 빼도 같은 픽셀을
//   내므로 색 조각은 바이트로 본다.
// - T-41-ORIENT-01~04: 방향이 기본값이 아닐 때만 그 값 하나를 다시 넣는다.
// - T-41-TRAIL-01: 끝 표시 뒤에 붙은 것이 사라진다.
// - T-41-REJECT-01~08: 셋 밖의 형식 · 잘린 파일 · 모르는 필수 조각은 null 이고
//   예외가 새지 않는다.
//
// 견본과 검사 코드(`photo_samples.dart`)는 지우는 코드를 import 하지 않는다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_starter_kit/features/settings/data/photo_metadata_stripper.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/photo_samples.dart';

/// 여러 시험이 함께 도는 견본 — 이름 → 파일.
final Map<String, Uint8List> _samples = <String, Uint8List>{
  'JPEG': buildJpegSample(),
  'progressive JPEG': buildJpegSample(orientation: 3, isProgressive: true),
  'Adobe 조각이 색을 정하는 JPEG': buildAdobeRgbJpeg(),
  'JFIF 조각이 색을 정하는 JPEG': buildJfifYccJpeg(),
  'PNG': buildPngSample(),
  '색표 PNG': buildPlainPng(hasPalette: true),
  '움직이는 PNG': buildAnimatedPng(),
  'GIF': buildGifSample(),
  '장면마다 색표가 있는 GIF': buildLocalTableGif(),
};

/// 그림을 이루는 조각 이름 — 바이트까지 그대로여야 한다.
const Set<String> _pictureParts = <String>{
  'SOF0', 'SOF2', 'DHT', 'DQT', 'DRI', 'SOS', //
  'IHDR', 'PLTE', 'tRNS', 'acTL', 'fcTL', 'IDAT', 'fdAT', 'IEND', //
  'HEAD', 'CONTROL', 'IMAGE', 'NETSCAPE2.0', //
};

/// 읽을 수 있는 사진 [bytes] 에서 메타데이터를 떼어 낸 파일을 돌려준다.
Uint8List _strip(Uint8List bytes) {
  final stripped = stripPhotoMetadata(bytes);
  expect(stripped, isNotNull, reason: '읽을 수 있는 사진을 거부했다');
  return stripped!.bytes;
}

/// [bytes] 의 그림 조각을 차례대로 돌려준다.
List<Uint8List> _listPictureParts(Uint8List bytes) => <Uint8List>[
  for (final part in readPhotoLayout(bytes).parts)
    if (_pictureParts.contains(part.name)) part.bytes,
];

/// [bytes] 의 끝 표시 바로 앞(그림 데이터 뒤)에 [parts] 를 끼운다.
Uint8List _insertBeforeEnd(Uint8List bytes, List<List<int>> parts) {
  // 끝 표시 길이 — JPEG 2 · PNG 12 · GIF 1바이트.
  final endLength = switch (bytes[0]) {
    0xFF => 2,
    0x89 => 12,
    _ => 1,
  };
  final at = bytes.length - endLength;
  return Uint8List.fromList([
    ...bytes.sublist(0, at),
    for (final part in parts) ...part,
    ...bytes.sublist(at),
  ]);
}

void main() {
  group('메타데이터가 사라진다 (T-41-STRIP)', () {
    test('T-41-STRIP-01: JPEG — 심은 표지 0 · Exif · XMP · IPTC · 묶음 안내표 · '
        '주석이 없고 JFIF · ICC · 그림만 남는다', () {
      final sample = buildJpegSample(orientation: 1);
      expect(findPlantedMarks(sample), {'gps', 'model', 'gpsText', 'note'});

      final stripped = _strip(sample);

      expect(findPlantedMarks(stripped), isEmpty);
      expect(listPartNames(stripped), [
        'SOI', 'APP0', 'APP2', 'DQT', 'DQT', 'SOF0', //
        'DHT', 'DHT', 'DHT', 'DHT', 'DRI', 'SOS', 'EOI',
      ]);
    });

    test('T-41-STRIP-02: PNG — 심은 표지 0 · eXIf · 글 셋 · 시각 · 모르는 소문자 '
        '조각이 없다', () {
      final sample = buildPngSample(orientation: 1);
      expect(findPlantedMarks(sample), {'gps', 'model', 'gpsText', 'note'});

      final stripped = _strip(sample);

      expect(findPlantedMarks(stripped), isEmpty);
      expect(listPartNames(stripped), ['IHDR', 'IDAT', 'IEND']);
    });

    test('T-41-STRIP-03: GIF — 심은 표지 0 · 주석 · XMP · 모르는 응용 블록 · 글자가 '
        '없고 반복 · 지연 · 장면만 남는다', () {
      final sample = buildGifSample();
      expect(findPlantedMarks(sample), {'gpsText', 'note'});

      final stripped = _strip(sample);

      expect(findPlantedMarks(stripped), isEmpty);
      expect(listPartNames(stripped), [
        'HEAD', 'NETSCAPE2.0', 'CONTROL', 'IMAGE', 'CONTROL', 'IMAGE', //
        'CONTROL', 'IMAGE', 'END',
      ]);
    });

    test('T-41-STRIP-04: JPEG — 다른 응용 조각 16종 · 작은 그림 · Adobe 조각 뒤에 '
        '붙은 글이 사라진다', () {
      final note = utf8.encode(kPlantedNote);
      final plain = buildPlainJpeg();
      final vendor = insertJpegSegments(plain, [
        for (var marker = 0xE0; marker <= 0xEF; marker++)
          buildJpegSegment(marker, [...utf8.encode('ACME\u0000'), ...note]),
        buildJpegSegment(0xE0, [...utf8.encode('JFXX\u0000'), ...note]),
        buildJpegSegment(0xFE, const []),
      ]);
      expect(_strip(vendor), plain);

      // JFIF 조각 안의 작은 그림(2x2 = 12바이트)에 글이 들어 있다.
      final jfif = readPhotoLayout(plain).parts[1].bytes.sublist(4, 16);
      final thumbnail = insertJpegSegments(
        dropPhotoParts(plain, (part) => part.name == 'APP0'),
        [
          buildJpegSegment(0xE0, [...jfif, 2, 2, ...note]),
        ],
      );
      expect(_strip(thumbnail), plain);

      final adobe = buildAdobeRgbJpeg();
      final adobeData = readPhotoLayout(adobe).parts[1].bytes.sublist(4);
      final adobeNote = insertJpegSegments(
        dropPhotoParts(adobe, (part) => part.name == 'APP14'),
        [
          buildJpegSegment(0xEE, [...adobeData, ...note]),
        ],
      );
      expect(_strip(adobeNote), adobe);
    });

    test('T-41-STRIP-05: GIF — 반복 칸은 횟수까지만 남고 뒤에 붙은 글은 사라진다', () {
      final note = utf8.encode(kPlantedNote);
      for (final name in ['NETSCAPE2.0', 'ANIMEXTS1.0']) {
        final sample = insertGifBlocks(buildPlainGif(), [
          buildGifExtension(0xFF, [
            name.codeUnits,
            const [1, 5, 0],
            note,
          ]),
        ]);
        final expected = insertGifBlocks(buildPlainGif(), [
          buildGifExtension(0xFF, [
            name.codeUnits,
            const [1, 5, 0],
          ]),
        ]);
        expect(_strip(sample), expected, reason: name);
      }
      // 횟수 칸의 꼴이 아니거나, 이름 칸이 11바이트가 아니거나, 주석이면 통째로
      // 버린다.
      final loop = 'NETSCAPE2.0'.codeUnits;
      final odd = insertGifBlocks(buildPlainGif(), [
        buildGifExtension(0xFF, [loop, note]),
        buildGifExtension(0xFF, [
          [...loop, 3, 1, 5, 0],
        ]),
        buildGifExtension(0xFE, [
          loop,
          const [1, 5, 0],
        ]),
      ]);
      expect(_strip(odd), buildPlainGif());
    });

    test('T-41-STRIP-06: 형식은 앞 바이트가 정하고, 떼어 낸 파일을 다시 넣어도 '
        '같다', () {
      final types = <String, String>{};
      for (final MapEntry(key: name, value: sample) in _samples.entries) {
        final first = stripPhotoMetadata(sample);
        types[name] = first?.contentType ?? '거부';
        expect(_strip(first!.bytes), first.bytes, reason: name);
      }
      expect(types, {
        'JPEG': 'image/jpeg',
        'progressive JPEG': 'image/jpeg',
        'Adobe 조각이 색을 정하는 JPEG': 'image/jpeg',
        'JFIF 조각이 색을 정하는 JPEG': 'image/jpeg',
        'PNG': 'image/png',
        '색표 PNG': 'image/png',
        '움직이는 PNG': 'image/png',
        'GIF': 'image/gif',
        '장면마다 색표가 있는 GIF': 'image/gif',
      });
    });

    test('T-41-STRIP-07: PNG — 끝 조각 안에 든 글이 사라진다', () {
      final plain = buildPlainPng();
      final sample = Uint8List.fromList([
        ...dropPhotoParts(plain, (part) => part.name == 'IEND'),
        ...buildPngChunk('IEND', utf8.encode(kPlantedNote)),
      ]);
      expect(findPlantedMarks(sample), {'note'});
      expect(_strip(sample), plain);
    });

    test('T-41-STRIP-08: 그림 데이터 뒤에 있는 메타데이터도 사라지고, 거기 있는 '
        '방향은 남는다 — JPEG · PNG · GIF', () {
      final note = utf8.encode(kPlantedNote);
      final xmp = utf8.encode('exif:GPSLatitude="11,22.5N" $kPlantedNote');
      List<List<int>> jpegParts(int orientation) => [
        buildExifSegment(buildExif(orientation: orientation)),
        buildJpegSegment(0xE1, [
          ...utf8.encode('http://ns.adobe.com/xap/1.0/\u0000'),
          ...xmp,
        ]),
        buildJpegSegment(0xED, utf8.encode('Photoshop 3.0\u0000$kPlantedNote')),
        buildJpegSegment(0xFE, note),
      ];
      List<List<int>> pngParts(int orientation) => [
        buildPngChunk('eXIf', buildExif(orientation: orientation)),
        buildPngChunk('tEXt', utf8.encode('Comment\u0000$kPlantedNote')),
        buildPngChunk('zTXt', [
          ...utf8.encode('Comment\u0000\u0000'),
          ...zlib.encode(note),
        ]),
        buildPngChunk('iTXt', [
          ...utf8.encode('XML:com.adobe.xmp\u0000\u0000\u0000\u0000\u0000'),
          ...xmp,
        ]),
        buildPngChunk('tIME', const [7, 232, 1, 2, 3, 4, 5]),
      ];
      final gifParts = [
        buildGifExtension(0xFE, [note]),
        buildGifExtension(0xFF, [utf8.encode('XMP DataXMP'), xmp]),
        buildGifExtension(0x01, [
          const [0, 0, 0, 0, 8, 0, 6, 0, 8, 8, 1, 2],
          note,
        ]),
      ];
      const allMarks = {'gps', 'model', 'gpsText', 'note'};
      final cases = <String, (Uint8List, List<List<int>>, Set<String>)>{
        'JPEG': (buildPlainJpeg(), jpegParts(1), allMarks),
        'PNG': (buildPlainPng(), pngParts(1), allMarks),
        'GIF': (buildPlainGif(), gifParts, const {'gpsText', 'note'}),
      };
      for (final MapEntry(key: name, value: (plain, parts, marks))
          in cases.entries) {
        final sample = _insertBeforeEnd(plain, parts);
        expect(findPlantedMarks(sample), marks, reason: '$name 견본');
        expect(_strip(sample), plain, reason: name);
      }

      for (final sample in [
        _insertBeforeEnd(buildPlainJpeg(), jpegParts(6)),
        _insertBeforeEnd(buildPlainPng(), pngParts(6)),
      ]) {
        expect(listExifTags(_strip(sample)), [
          {0x0112: 6},
        ]);
      }
    });
  });

  group('그림이 그대로다 (T-41-BYTES · T-41-PIXEL)', () {
    test('T-41-BYTES-01: 그림 조각은 차례와 바이트가 원본과 같다', () {
      for (final MapEntry(key: name, value: sample) in _samples.entries) {
        final parts = _listPictureParts(sample);
        expect(parts.length, greaterThan(2), reason: '$name 견본');
        expect(_listPictureParts(_strip(sample)), parts, reason: name);
      }
    });

    test('T-41-BYTES-02: 그림을 푸는 데 필요한 JPEG 표식과 GIF 지연 · 투명 칸은 '
        '견본에 없는 값도 그대로 남는다', () {
      final sample = insertJpegSegments(buildPlainJpeg(), [
        for (final marker in [
          0xC0, 0xC1, 0xC2, 0xC3, 0xC4, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, //
          0xCB, 0xCC, 0xCD, 0xCE, 0xCF, 0xDB, 0xDC, 0xDD,
        ])
          buildJpegSegment(marker, const [1, 2, 3]),
      ]);
      expect(_strip(sample), sample);

      final frameless = dropPhotoParts(
        buildPlainJpeg(),
        (part) => part.name == 'SOF0',
      );
      expect(
        [
          for (final marker in [
            0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, //
            0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF,
          ])
            if (_isRefusedOrChanged(
              insertJpegSegments(frameless, [
                buildJpegSegment(marker, const [1, 2, 3]),
              ]),
            ))
              marker,
        ],
        isEmpty,
        reason: '하나만 있어도 프레임 머리다',
      );

      final gif = insertGifBlocks(buildPlainGif(), [
        buildGifExtension(0xF9, const [
          [9, 10, 0, 1],
        ]),
      ]);
      expect(_strip(gif), gif);
    });

    test('T-41-BYTES-03: 스캔 안의 0xFF00 · 되맞춤 표식 여덟 가지 · 스캔 뒤의 조각과 '
        'GIF 색표 크기 여덟 가지를 끝까지 읽는다', () {
      final jpeg = buildPlainJpeg();
      final restarts = {
        for (var i = 1; i < jpeg.length; i++)
          if (jpeg[i - 1] == 0xFF && jpeg[i] >= 0xD0 && jpeg[i] <= 0xD7)
            jpeg[i],
      };
      expect(restarts, hasLength(8), reason: '견본에 여덟 가지가 모두 있다');
      final stuffed = Uint8List.fromList([
        ...jpeg.sublist(0, jpeg.length - 2),
        0xFF, 0x00, //
        ...buildJpegSegment(0xCF, const [0xFF, 0xD9]),
        0xFF, 0xD9,
      ]);
      expect(_strip(stuffed), stuffed);

      expect([
        for (var bits = 0; bits < 8; bits++)
          for (final isLocal in [false, true])
            if (_isRefusedOrChanged(buildColorTableGif(bits, isLocal: isLocal)))
              '$bits${isLocal ? ' 장면' : ' 전역'}',
      ], isEmpty);
    });

    test('T-41-PIXEL-01: 화면에 그리면 크기 · 장면 수 · 지연 · 반복 · 픽셀이 '
        '같다', () async {
      final shapes = <String, String>{};
      for (final MapEntry(key: name, value: sample) in _samples.entries) {
        final before = await drawPhoto(sample);
        final after = await drawPhoto(_strip(sample));
        shapes[name] = after.shape;
        expect(after.shape, before.shape, reason: name);
        expect(after.frames, before.frames, reason: name);
      }
      // 견본이 세워 그리기 · 움직임을 실제로 갖고 있다.
      expect(shapes['JPEG'], 'frames=1 repeat=0 32x48@0');
      expect(shapes['GIF'], 'frames=3 repeat=3 8x6@100 8x6@200 8x6@300');
      expect(shapes['움직이는 PNG'], 'frames=2 repeat=1 8x6@100 8x6@200');
    });
  });

  group('색 정보가 남는다 (T-41-COLOR)', () {
    test('T-41-COLOR-01: JPEG · PNG · GIF 의 색 조각은 바이트까지 남고, 색과 무관한 '
        '조각은 사라진다', () {
      final jpegIcc = [
        for (var i = 1; i <= 2; i++)
          buildJpegSegment(0xE2, [
            ...utf8.encode('ICC_PROFILE\u0000'),
            i, 2, 7, 7, 7, //
          ]),
      ];
      final jpeg = insertJpegSegments(buildPlainJpeg(), jpegIcc);
      expect(_strip(jpeg), jpeg);

      final colors = [
        for (final type in [
          'gAMA', 'cHRM', 'sRGB', 'iCCP', 'cICP', 'mDCV', 'cLLI', 'sBIT', //
        ])
          buildPngChunk(type, const [1, 2, 3]),
      ];
      final others = [
        for (final type in ['pHYs', 'bKGD', 'hIST', 'sPLT'])
          buildPngChunk(type, const [1, 2, 3]),
      ];
      final plainPng = buildPlainPng();
      expect(
        _strip(insertPngChunks(plainPng, [...colors, ...others])),
        insertPngChunks(plainPng, colors),
      );

      final gif = insertGifBlocks(buildPlainGif(), [
        buildGifExtension(0xFF, [
          'ICCRGBG1012'.codeUnits,
          const [7, 7],
          const [8],
        ]),
      ]);
      expect(_strip(gif), gif);
    });

    test('T-41-COLOR-02: Adobe 조각이 색을 정하는 JPEG — 없으면 색이 달라지고, 떼어 '
        '낸 파일은 같은 색이다', () async {
      final sample = buildAdobeRgbJpeg();
      final before = await drawPhoto(sample);
      final dropped = await drawPhoto(
        dropPhotoParts(sample, (part) => part.name == 'APP14'),
      );
      expect(dropped.frames, isNot(before.frames), reason: '견본 대조');
      expect((await drawPhoto(_strip(sample))).frames, before.frames);
    });

    test('T-41-COLOR-03: JFIF 조각이 색을 정하는 JPEG — 없으면 색이 달라지고, 떼어 '
        '낸 파일은 같은 색이다', () async {
      final sample = buildJfifYccJpeg();
      final before = await drawPhoto(sample);
      final dropped = await drawPhoto(
        dropPhotoParts(sample, (part) => part.name == 'APP0'),
      );
      expect(dropped.frames, isNot(before.frames), reason: '견본 대조');
      expect((await drawPhoto(_strip(sample))).frames, before.frames);
    });
  });

  group('방향이 남는다 (T-41-ORIENT)', () {
    test('T-41-ORIENT-01: 방향 1 이면 넣지 않고 2 ~ 8 이면 그 값 하나만 든 정보를 '
        '넣는다 — JPEG · PNG', () {
      final expected = {
        1: <Map<int, int>>[],
        for (var value = 2; value <= 8; value++)
          value: [
            {0x0112: value},
          ],
      };
      expect({
        for (var value = 1; value <= 8; value++)
          value: listExifTags(_strip(buildJpegSample(orientation: value))),
      }, expected);
      expect({
        for (var value = 1; value <= 8; value++)
          value: listExifTags(_strip(buildPngSample(orientation: value))),
      }, expected);
    });

    test('T-41-ORIENT-02: 바이트 순서 · 목록 자리 · 조각 둘 · 이상한 값 — 아래 '
        '꼴에서는 화면에 그리는 디코더와 같은 방향이다', () async {
      final exif6 = buildExif(orientation: 6);
      final cases = <String, (List<Uint8List>, int?)>{
        '작은 자리가 앞': ([buildExif(orientation: 6, isLittle: true)], 6),
        '첫 목록이 32': ([buildExif(orientation: 6, listOffset: 32)], 6),
        '6 다음 8': ([exif6, buildExif(orientation: 8)], 6),
        '방향 없음 다음 6': ([buildExif(hasOrientation: false), exif6], null),
        '값 0': ([buildExif(orientation: 0)], null),
        '값 9': ([buildExif(orientation: 9)], null),
        '4바이트 정수': (
          [buildExif(orientation: 6, orientationType: 4, isLittle: true)],
          null,
        ),
        '값이 둘': ([buildExif(orientation: 6, orientationSize: 2)], null),
        '칸 수 0 뒤의 방향': (
          [
            Uint8List.fromList([
              0x4D, 0x4D, 0, 42, 0, 0, 0, 8, 0, 0, //
              1, 0x12, 0, 3, 0, 0, 0, 1, 0, 6, 0, 0, 0, 0, 0, 0,
            ]),
          ],
          null,
        ),
        '속이 빔': ([Uint8List(0)], null),
        '목록 앞에서 잘림': ([exif6.sublist(0, 9)], null),
        '머리가 다름': (
          [
            Uint8List.fromList([0x58, 0x58, ...exif6.sublist(2)]),
          ],
          null,
        ),
      };
      for (final MapEntry(key: name, value: (exifs, orientation))
          in cases.entries) {
        final sample = insertJpegSegments(buildPlainJpeg(), [
          for (final exif in exifs) buildExifSegment(exif),
        ]);
        final stripped = _strip(sample);
        expect(listExifTags(stripped), [
          if (orientation != null) {0x0112: orientation},
        ], reason: name);
        expect(
          (await drawPhoto(stripped)).shape,
          (await drawPhoto(sample)).shape,
          reason: name,
        );
      }
    });

    test('T-41-ORIENT-03: 다시 넣은 조각은 머리 바로 뒤에 있고 바이트까지 정해져 '
        '있다', () {
      for (var value = 2; value <= 8; value++) {
        final tiff = [
          0x4D, 0x4D, 0, 42, 0, 0, 0, 8, // 큰 자리가 앞 · 첫 목록은 8
          0, 1, // 칸 하나
          0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, value, 0, 0, // 방향
          0, 0, 0, 0, // 다음 목록 없음
        ];
        final jpeg = _strip(buildJpegSample(orientation: value));
        expect(readPhotoLayout(jpeg).parts[1].bytes, buildExifSegment(tiff));
        final png = _strip(buildPngSample(orientation: value));
        expect(
          readPhotoLayout(png).parts[1].bytes,
          buildPngChunk('eXIf', tiff),
        );
      }
    });

    test('T-41-ORIENT-04: PNG — 64KB 뒤에 있는 목록도 읽고, 끝이 잘린 방향을 '
        '검사값으로 채워 읽지 않는다', () {
      Uint8List embed(List<int> exif) =>
          insertPngChunks(buildPlainPng(), [buildPngChunk('eXIf', exif)]);
      const upright = [
        {0x0112: 6},
      ];
      for (final isLittle in [false, true]) {
        final exif = buildExif(
          orientation: 6,
          isLittle: isLittle,
          listOffset: 0x10008,
        );
        expect(listExifTags(_strip(embed(exif))), upright);
      }

      // 방향 값의 앞 바이트에서 끝난다. [filler] 를 바꾸면 뒤따르는 검사값이 바뀐다.
      List<int> cut(int filler) => [
        0x4D, 0x4D, 0, 42, 0, 0, 0, 9, filler, 0, 1, //
        0x01, 0x12, 0, 3, 0, 0, 0, 1, 0,
      ];
      expect(listExifTags(_strip(embed([...cut(0), 6]))), upright);
      expect([
        for (var filler = 0; filler < 256; filler++)
          if (_strip(embed(cut(filler))).length != buildPlainPng().length)
            filler,
      ], isEmpty);
    });
  });

  test('T-41-TRAIL-01: 끝 표시 뒤에 붙은 그림과 글이 사라진다', () {
    final trailer = [...buildJpegSample(), ...utf8.encode(kPlantedNote)];
    for (final sample in [buildPlainJpeg(), buildPlainPng(), buildPlainGif()]) {
      final joined = Uint8List.fromList([...sample, ...trailer]);
      expect(readPhotoLayout(joined).trailing, trailer.length);
      expect(_strip(joined), sample);
    }
  });

  group('읽지 못한 사진은 돌려주지 않는다 (T-41-REJECT)', () {
    test('T-41-REJECT-01: 셋 밖의 형식 · 빈 파일 · 머리만 닮은 파일은 null 이다', () {
      final cases = <String, List<int>>{
        '빈 파일': const [],
        'WebP': 'RIFF0000WEBPVP8 '.codeUnits,
        'HEIC': '\u0000\u0000\u0000\u0018ftypheic'.codeUnits,
        'BMP': 'BM000000'.codeUnits,
        'TIFF': buildExif(),
        '두 바이트만 든 JPEG': const [0xFF, 0xD8],
        '첫 바이트가 다른 JPEG': [0x00, ...buildPlainJpeg().sublist(1)],
        'GIF88a': 'GIF88a'.codeUnits + buildPlainGif().sublist(6),
        '뒤 네 바이트가 다른 PNG 머리': [
          137, 80, 78, 71, 0, 0, 0, 0, //
          ...buildPlainPng().sublist(8),
        ],
      };
      expect([
        for (final MapEntry(key: name, value: bytes) in cases.entries)
          if (stripPhotoMetadata(Uint8List.fromList(bytes)) != null) name,
      ], isEmpty);
      // 옛 판 GIF 머리는 읽는다.
      final gif87 = 'GIF87a'.codeUnits + buildPlainGif().sublist(6);
      expect(stripPhotoMetadata(Uint8List.fromList(gif87)), isNotNull);
    });

    test('T-41-REJECT-02: 어느 자리에서 잘려도 null 이고 예외가 새지 않는다', () {
      for (final MapEntry(key: name, value: sample) in _samples.entries) {
        final leaked = <int>[];
        for (var length = 0; length < sample.length; length++) {
          final cut = Uint8List.sublistView(sample, 0, length);
          if (_describeResult(cut) != 'null') leaked.add(length);
        }
        expect(leaked, isEmpty, reason: '$name — 통과했거나 예외가 난 길이');
      }
    });

    test('T-41-REJECT-03: 뜻을 모르는 필수 조각이 있으면 null 이고, 무시해도 되는 '
        '조각이면 버린다', () {
      final plainJpeg = buildPlainJpeg();
      final plainPng = buildPlainPng();
      expect(
        {
          for (final marker in [
            0x01, 0x02, 0xBF, 0xC8, 0xD0, 0xD7, 0xD8, //
            0xDE, 0xDF, 0xF0, 0xFD,
          ])
            marker: stripPhotoMetadata(
              insertJpegSegments(plainJpeg, [
                buildJpegSegment(marker, const [0, 0]),
              ]),
            ),
        }.values,
        everyElement(isNull),
      );
      expect(
        stripPhotoMetadata(
          insertPngChunks(plainPng, [
            buildPngChunk('ABCD', const [0]),
          ]),
        ),
        isNull,
      );
      expect(
        _strip(
          insertPngChunks(plainPng, [
            buildPngChunk('aBCD', const [0]),
          ]),
        ),
        plainPng,
      );
      expect(
        stripPhotoMetadata(
          insertGifBlocks(buildPlainGif(), [
            const [0x99, 0x00, 0x00],
          ]),
        ),
        isNull,
      );
    });

    test('T-41-REJECT-04: 그림이 없거나 구조가 규격과 다르면 null 이다', () {
      final jpeg = buildPlainJpeg();
      final png = buildPlainPng();
      final gif = buildPlainGif();
      Uint8List drop(Uint8List bytes, String name) =>
          dropPhotoParts(bytes, (part) => part.name == name);
      final jfif = 'JFIF\u0000'.codeUnits;
      final cases = <String, Uint8List>{
        '프레임 머리가 없는 JPEG': drop(jpeg, 'SOF0'),
        '산술 부호 조건만 있는 JPEG': insertJpegSegments(drop(jpeg, 'SOF0'), [
          buildJpegSegment(0xCC, const [0, 0]),
        ]),
        '스캔이 없는 JPEG': drop(jpeg, 'SOS'),
        '짧은 JFIF 조각': insertJpegSegments(jpeg, [
          buildJpegSegment(0xE0, [...jfif, 1, 1, 0, 0, 1, 0, 1, 0]),
        ]),
        '짧은 Adobe 조각': insertJpegSegments(jpeg, [
          buildJpegSegment(0xEE, [...'Adobe'.codeUnits, 0, 100, 0, 0, 0, 0]),
        ]),
        '길이가 1인 스캔 머리': insertJpegSegments(jpeg, [
          const [0xFF, 0xDA, 0x00, 0x01],
        ]),
        '끝 표식 없이 다른 그림이 이어진 JPEG': Uint8List.fromList([
          ...jpeg.sublist(0, jpeg.length - 2),
          ...jpeg,
        ]),
        '표식 자리에 다른 바이트': insertJpegSegments(jpeg, [
          const [0x00],
        ]),
        '그림 데이터가 없는 PNG': drop(png, 'IDAT'),
        '머리 조각이 없는 PNG': drop(buildAnimatedPng(), 'IHDR'),
        '머리 조각이 둘인 PNG': insertPngChunks(png, [
          readPhotoLayout(png).parts.first.bytes,
        ]),
        '장면이 없는 GIF': drop(gif, 'IMAGE'),
        '지연 칸이 5바이트인 GIF': insertGifBlocks(gif, [
          buildGifExtension(0xF9, const [
            [0, 0, 0, 0, 0],
          ]),
        ]),
        '지연 칸에 묶음이 더 붙은 GIF': insertGifBlocks(gif, [
          buildGifExtension(0xF9, const [
            [0, 0, 0, 0],
            [65],
          ]),
        ]),
        '지연 칸이 둘로 나뉜 GIF': insertGifBlocks(gif, [
          buildGifExtension(0xF9, const [
            [0, 0],
            [0],
          ]),
        ]),
      };
      expect([
        for (final MapEntry(key: name, value: bytes) in cases.entries)
          if (stripPhotoMetadata(bytes) != null) name,
      ], isEmpty);
    });

    test('T-41-REJECT-05: 한 바이트를 바꾼 파일에서 예외가 새지 않는다', () {
      for (final MapEntry(key: name, value: sample) in _samples.entries) {
        final leaked = <String>[];
        for (var at = 0; at < sample.length; at++) {
          for (final value in const [0x00, 0x04, 0x7F, 0xFF]) {
            final changed = Uint8List.fromList(sample)..[at] = value;
            final result = _describeResult(changed);
            if (result.startsWith('예외')) leaked.add('$at=$value $result');
          }
        }
        expect(leaked, isEmpty, reason: name);
      }
    });

    test('T-41-REJECT-06: 조각 앞의 채움 바이트는 읽고 버린다', () {
      final plain = buildPlainJpeg();
      final filled = insertJpegSegments(plain, [
        const [0xFF, 0xFF, 0xFF],
      ]);
      expect(_strip(filled), plain);
    });

    test('T-41-REJECT-07: 스캔 안의 되맞춤 표식 앞 채움 바이트는 읽고 그대로 '
        '둔다', () {
      final plain = buildPlainJpeg();
      final restart = [
        for (var i = 1; i < plain.length; i++)
          if (plain[i - 1] == 0xFF && plain[i] == 0xD0) i,
      ].first;
      final filled = Uint8List.fromList([
        ...plain.sublist(0, restart),
        0xFF,
        ...plain.sublist(restart),
      ]);
      expect(_strip(filled), filled);
    });

    test('T-41-REJECT-08: 그림 데이터 뒤에 뜻을 모르는 필수 조각이 있어도 null '
        '이다 — PNG · JPEG', () {
      final png = _insertBeforeEnd(buildPlainPng(), [
        buildPngChunk('ABCD', const [0]),
      ]);
      expect(stripPhotoMetadata(png), isNull, reason: 'PNG');
      final jpeg = _insertBeforeEnd(buildPlainJpeg(), [
        buildJpegSegment(0xF0, const [0, 0]),
      ]);
      expect(stripPhotoMetadata(jpeg), isNull, reason: 'JPEG');
    });
  });
}

/// 메타데이터가 없는 [bytes] 를 거부했거나 바꿨으면 true.
bool _isRefusedOrChanged(Uint8List bytes) =>
    !listEquals(stripPhotoMetadata(bytes)?.bytes, bytes);

/// [bytes] 를 넣은 결과를 한 낱말로 적는다 — `null` · `사진` · `예외 <타입>`.
String _describeResult(Uint8List bytes) {
  try {
    return stripPhotoMetadata(bytes) == null ? 'null' : '사진';
  } on Object catch (error) {
    return '예외 ${error.runtimeType}';
  }
}
