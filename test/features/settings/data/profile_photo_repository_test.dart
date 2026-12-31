// Phase 17 Plan 17-17 — ProfilePhotoRepository 단위 테스트 (T-17-PHOTO).
//
// - T-17-PHOTO-01: 갤러리 선택 → putData(image/jpeg) → downloadURL(+v) →
//   customPhotoUrl set-merge · 취소 = 호출 0 · 리사이즈 인자.
// - T-17-PHOTO-02: Firebase 실패 = ProfilePhotoUploadException(기록 0) ·
//   예상치 못한 오류 = UnknownException(기록 1 · reason 상수).
// - T-17-PHOTO-04: 삭제 = Storage delete → customPhotoUrl null merge ·
//   object-not-found 무시 · 그 밖 실패 = ProfilePhotoRemoveException · 필드 write 0.
// - T-17-PHOTO-05~07: contentType = 앞 바이트 판정 · 업로드 전 크기 검사 · 상한
//   상수 = storage.rules 값.
// - T-41-REPO-01~04: 쓸 수 없는 사진은 올리지 않음 · 올린 바이트에 촬영 위치
//   없음 · 예상 못 한 오류도 올리지 않고 기록 1회 · 크기는 읽기 전에 본다.
// - T-41-REPO-05: guide 가 바꾸라고 한 줄이 코드에 있고, 그 결과가 크기 검사와
//   지우기를 거친다(유지보수자 트리 전용).
import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_starter_kit/core/crashlytics/crashlytics_service.dart';
import 'package:flutter_starter_kit/core/error/app_exception.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/features/settings/data/profile_photo_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/photo_samples.dart';
import '../../../helpers/planning_docs.dart';
import '../../../helpers/source_text.dart';

class _MockCrashlyticsService extends Mock implements CrashlyticsService {}

class _MockStorage extends Mock implements FirebaseStorage {}

class _MockReference extends Mock implements Reference {}

class _MockPicker extends Mock implements ImagePicker {}

class _MockFirestore extends Mock implements FirebaseFirestore {}

// cloud_firestore 의 CollectionReference / DocumentReference 는 sealed 클래스다.
// fake_cloud_firestore 의존성을 추가하지 않기 위해 mocktail Mock 으로 우회하며,
// sealed 경고는 테스트 한정 의도된 우회다 (fcm_token_repository_test 와 동일).
// ignore: subtype_of_sealed_class
class _MockCollection extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

// cloud_firestore 의 sealed 타입을 mocktail mock 으로 대신하는 시험 전용 우회다.
// ignore: subtype_of_sealed_class
class _MockDoc extends Mock
    implements DocumentReference<Map<String, dynamic>> {}

class _FakeSetOptions extends Fake implements SetOptions {}

class _FakeStackTrace extends Fake implements StackTrace {}

class _FakeTaskSnapshot extends Fake implements TaskSnapshot {}

/// [UploadTask] 대체 — `await` 가 부르는 [then] 만 실제 Future 로 위임한다.
class _FakeUploadTask extends Fake implements UploadTask {
  _FakeUploadTask(this._future);

  final Future<TaskSnapshot> _future;

  @override
  Future<R> then<R>(
    FutureOr<R> Function(TaskSnapshot value) onValue, {
    Function? onError,
  }) => _future.then(onValue, onError: onError);
}

/// downloadURL fixture — 실제 형식(`?alt=media&token=`)을 흉내 낸 합성 값.
const String _kDownloadUrl =
    'https://firebasestorage.googleapis.com/v0/b/demo/o/avatar?alt=media&token=t';

/// 업로드 시각 fixture — 버전 쿼리 값.
final DateTime _kNow = DateTime.utc(2026, 10, 1, 9);

/// 메타데이터가 든 JPEG fixture — 세로로 보이는(방향 6) 실제 구조의 사진이다.
final Uint8List _jpeg = buildJpegSample();

/// [bytes] 를 가진 선택 결과 — 경로는 실제 picker 와 같은 모양이다.
///
/// [length] 를 주면 실제 바이트 대신 그 크기로 보고한다(5MB 를 만들지 않고
/// 상한을 검사하기 위해).
XFile _pickedFile(
  List<int> bytes, {
  int? length,
  String? mimeType,
  String path = '/tmp/picked.jpg',
}) => XFile.fromData(
  Uint8List.fromList(bytes),
  path: path,
  length: length,
  mimeType: mimeType,
);

/// 읽은 횟수를 세는 선택 결과 — [reportedLength] 를 크기로 알리고, [readError] 가
/// 있으면 읽을 때 던진다.
class _ReadCountingFile extends Fake implements XFile {
  _ReadCountingFile(this.reportedLength, {this.readError});

  /// [length] 가 돌려주는 크기.
  final int reportedLength;

  /// [readAsBytes] 가 던지는 오류.
  final StateError? readError;

  /// [readAsBytes] 를 부른 횟수.
  int readCount = 0;

  @override
  Future<int> length() async => reportedLength;

  @override
  Future<Uint8List> readAsBytes() async {
    readCount++;
    if (readError case final StateError error) throw error;
    return _jpeg;
  }
}

/// 한 번 올린 바이트와 contentType 을 돌려준다.
(Uint8List, String?) _captureUpload(_MockReference reference) {
  final captured = verify(
    () => reference.putData(captureAny(), captureAny()),
  ).captured;
  expect(captured, hasLength(2), reason: '올리기는 한 번이다');
  final metadata = captured[1] as SettableMetadata;
  expect(
    [
      for (final MapEntry(:key, :value) in metadata.asMap().entries)
        if (value != null) key,
    ],
    ['contentType'],
    reason: '사진 바이트가 아닌 칸으로 정보가 가지 않는다',
  );
  return (captured[0] as Uint8List, metadata.contentType);
}

void main() {
  setUpAll(() {
    registerFallbackValue(_FakeSetOptions());
    registerFallbackValue(_FakeStackTrace());
    registerFallbackValue(Uint8List(0));
    registerFallbackValue(SettableMetadata());
    registerFallbackValue(ImageSource.gallery);
  });

  late _MockCrashlyticsService crashlytics;
  late _MockStorage storage;
  late _MockReference reference;
  late _MockPicker picker;
  late _MockFirestore firestore;
  late _MockCollection users;
  late _MockDoc userDoc;
  late ProfilePhotoRepository repository;

  /// pickImage stub — [file] 을 돌려준다 (null = 선택 취소).
  void stubPick(XFile? file) {
    when(
      () => picker.pickImage(
        source: any(named: 'source'),
        maxWidth: any(named: 'maxWidth'),
        imageQuality: any(named: 'imageQuality'),
      ),
    ).thenAnswer((_) async => file);
  }

  setUp(() {
    crashlytics = _MockCrashlyticsService();
    storage = _MockStorage();
    reference = _MockReference();
    picker = _MockPicker();
    firestore = _MockFirestore();
    users = _MockCollection();
    userDoc = _MockDoc();

    when(
      () => crashlytics.recordError(
        any<Object>(),
        any<StackTrace?>(),
        reason: any(named: 'reason'),
        fatal: any(named: 'fatal'),
      ),
    ).thenAnswer((_) async {});
    when(() => storage.ref(any())).thenReturn(reference);
    when(
      () => reference.putData(any(), any()),
    ).thenAnswer((_) => _FakeUploadTask(Future.value(_FakeTaskSnapshot())));
    when(
      () => reference.getDownloadURL(),
    ).thenAnswer((_) async => _kDownloadUrl);
    when(() => firestore.collection('users')).thenReturn(users);
    when(() => users.doc(any())).thenReturn(userDoc);
    when(() => userDoc.set(any(), any())).thenAnswer((_) async {});

    repository = ProfilePhotoRepository(
      storage: storage,
      firestore: firestore,
      picker: picker,
      crashlytics: crashlytics,
      now: () => _kNow,
    );
  });

  /// Storage · Firestore 를 부르지 않았고 오류 보고도 없음을 확인한다.
  void verifyNothingSent() {
    verifyNever(() => storage.ref(any()));
    verifyNever(() => reference.putData(any(), any()));
    verifyNever(() => userDoc.set(any(), any()));
    verifyNever(
      () => crashlytics.recordError(
        any<Object>(),
        any<StackTrace?>(),
        reason: any(named: 'reason'),
        fatal: any(named: 'fatal'),
      ),
    );
  }

  group('Phase 17 프로필 사진 (T-17-PHOTO)', () {
    test('T-17-PHOTO-01: 선택 → putData(image/jpeg) → downloadURL(+v) → '
        'customPhotoUrl set-merge · Success(url)', () async {
      stubPick(_pickedFile(_jpeg));

      final result = await repository.pickAndUpload('u1');

      final expectedUrl = '$_kDownloadUrl&v=${_kNow.millisecondsSinceEpoch}';
      expect(result, isA<Success<String?>>());
      expect((result as Success<String?>).data, expectedUrl);

      // 리사이즈 인자 = 갤러리 · 가로 1024 · 품질 85 (D-41).
      verify(
        () => picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1024,
          imageQuality: 85,
        ),
      ).called(1);
      // 경로 = 사용자당 단일 객체.
      verify(() => storage.ref('users/u1/profile/avatar.jpg')).called(1);
      expect(_captureUpload(reference).$2, 'image/jpeg');
      verify(() => reference.getDownloadURL()).called(1);
      // users/u1 에 customPhotoUrl 만 merge set 1회.
      verify(() => users.doc('u1')).called(1);
      final setArgs = verify(
        () => userDoc.set(captureAny(), captureAny()),
      ).captured;
      expect(setArgs[0], <String, Object?>{'customPhotoUrl': expectedUrl});
      expect((setArgs[1] as SetOptions).merge, isTrue);
      verifyNever(
        () => crashlytics.recordError(
          any<Object>(),
          any<StackTrace?>(),
          reason: any(named: 'reason'),
          fatal: any(named: 'fatal'),
        ),
      );
    });

    test('T-17-PHOTO-01: 선택 취소 — putData · set 0 · Success(null)', () async {
      stubPick(null);

      final result = await repository.pickAndUpload('u1');

      expect(result, isA<Success<String?>>());
      expect((result as Success<String?>).data, isNull);
      verifyNever(() => storage.ref(any()));
      verifyNever(() => reference.putData(any(), any()));
      verifyNever(() => userDoc.set(any(), any()));
    });

    test('T-17-PHOTO-02: putData FirebaseException → '
        'Failure(ProfilePhotoUploadException) · 기록 0 · set 0', () async {
      stubPick(_pickedFile(_jpeg));
      when(() => reference.putData(any(), any())).thenAnswer(
        (_) => _FakeUploadTask(
          Future<TaskSnapshot>.error(
            FirebaseException(plugin: 'firebase_storage', code: 'unauthorized'),
          ),
        ),
      );

      final result = await repository.pickAndUpload('u1');

      expect(result, isA<Failure<String?>>());
      final exception = (result as Failure<String?>).exception;
      expect(exception, isA<ProfilePhotoUploadException>());
      // 다시 시도하면 될 수 있는 실패다 — 사진을 쓸 수 없다는 뜻이 아니다.
      expect(exception, isNot(isA<ProfilePhotoRejectedException>()));
      expect(exception.cause, isA<FirebaseException>());
      verifyNever(() => userDoc.set(any(), any()));
      verifyNever(
        () => crashlytics.recordError(
          any<Object>(),
          any<StackTrace?>(),
          reason: any(named: 'reason'),
          fatal: any(named: 'fatal'),
        ),
      );
    });

    test('T-17-PHOTO-02: 올린 뒤 필드 write FirebaseException → '
        'Failure(ProfilePhotoUploadException) · 기록 0', () async {
      stubPick(_pickedFile(_jpeg));
      when(() => userDoc.set(any(), any())).thenThrow(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );

      final result = await repository.pickAndUpload('u1');

      final exception = (result as Failure<String?>).exception;
      expect(exception, isA<ProfilePhotoUploadException>());
      expect(exception, isNot(isA<ProfilePhotoRejectedException>()));
      verify(() => reference.putData(any(), any())).called(1);
      verifyNever(
        () => crashlytics.recordError(
          any<Object>(),
          any<StackTrace?>(),
          reason: any(named: 'reason'),
          fatal: any(named: 'fatal'),
        ),
      );
    });

    test('T-17-PHOTO-02: 올린 뒤 주소 받기 FirebaseException → '
        'Failure(ProfilePhotoUploadException) · 기록 0 · set 0', () async {
      stubPick(_pickedFile(_jpeg));
      when(() => reference.getDownloadURL()).thenThrow(
        FirebaseException(plugin: 'firebase_storage', code: 'unknown'),
      );

      final result = await repository.pickAndUpload('u1');

      final exception = (result as Failure<String?>).exception;
      expect(exception, isA<ProfilePhotoUploadException>());
      expect(exception, isNot(isA<ProfilePhotoRejectedException>()));
      verify(() => reference.putData(any(), any())).called(1);
      verifyNever(() => userDoc.set(any(), any()));
      verifyNever(
        () => crashlytics.recordError(
          any<Object>(),
          any<StackTrace?>(),
          reason: any(named: 'reason'),
          fatal: any(named: 'fatal'),
        ),
      );
    });

    test('T-17-PHOTO-02: 예상치 못한 StateError → Failure(UnknownException) · '
        '기록 1회(reason profile_photo_repository_upload)', () async {
      stubPick(_pickedFile(_jpeg));
      when(() => reference.getDownloadURL()).thenThrow(StateError('boom'));

      final result = await repository.pickAndUpload('u1');

      expect(result, isA<Failure<String?>>());
      expect((result as Failure<String?>).exception, isA<UnknownException>());
      verify(
        () => crashlytics.recordError(
          any<Object>(that: isA<StateError>()),
          any<StackTrace?>(),
          reason: 'profile_photo_repository_upload',
        ),
      ).called(1);
      verifyNever(() => userDoc.set(any(), any()));
    });

    test('T-17-PHOTO-04: remove → Storage delete 1회 → customPhotoUrl null '
        'merge 1회 · Success', () async {
      when(() => reference.delete()).thenAnswer((_) async {});

      final result = await repository.remove('u1');

      expect(result, isA<Success<void>>());
      verify(() => storage.ref('users/u1/profile/avatar.jpg')).called(1);
      verify(() => reference.delete()).called(1);
      final setArgs = verify(
        () => userDoc.set(captureAny(), captureAny()),
      ).captured;
      expect(setArgs[0], <String, Object?>{'customPhotoUrl': null});
      expect((setArgs[1] as SetOptions).merge, isTrue);
    });

    test('T-17-PHOTO-04: Storage object-not-found → 무시하고 필드 null · '
        'Success', () async {
      when(() => reference.delete()).thenThrow(
        FirebaseException(plugin: 'firebase_storage', code: 'object-not-found'),
      );

      final result = await repository.remove('u1');

      expect(result, isA<Success<void>>());
      verify(() => userDoc.set(any(), any())).called(1);
    });

    test('T-17-PHOTO-04: Storage 그 밖 FirebaseException → '
        'Failure(ProfilePhotoRemoveException) · 필드 write 0 · 기록 0', () async {
      when(() => reference.delete()).thenThrow(
        FirebaseException(plugin: 'firebase_storage', code: 'unauthorized'),
      );

      final result = await repository.remove('u1');

      expect(result, isA<Failure<void>>());
      expect(
        (result as Failure<void>).exception,
        isA<ProfilePhotoRemoveException>(),
      );
      verifyNever(() => userDoc.set(any(), any()));
      verifyNever(
        () => crashlytics.recordError(
          any<Object>(),
          any<StackTrace?>(),
          reason: any(named: 'reason'),
          fatal: any(named: 'fatal'),
        ),
      );
    });

    test('T-17-PHOTO-04: 필드 write FirebaseException → '
        'Failure(ProfilePhotoRemoveException)', () async {
      when(() => reference.delete()).thenAnswer((_) async {});
      when(() => userDoc.set(any(), any())).thenThrow(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );

      final result = await repository.remove('u1');

      expect(result, isA<Failure<void>>());
      expect(
        (result as Failure<void>).exception,
        isA<ProfilePhotoRemoveException>(),
      );
    });

    test('T-17-PHOTO-04: 예상치 못한 StateError → UnknownException · '
        '기록 1회(reason profile_photo_repository_remove)', () async {
      when(() => reference.delete()).thenThrow(StateError('boom'));

      final result = await repository.remove('u1');

      expect(result, isA<Failure<void>>());
      expect((result as Failure<void>).exception, isA<UnknownException>());
      verify(
        () => crashlytics.recordError(
          any<Object>(that: isA<StateError>()),
          any<StackTrace?>(),
          reason: 'profile_photo_repository_remove',
        ),
      ).called(1);
      verifyNever(() => userDoc.set(any(), any()));
    });

    test('T-17-PHOTO-05: contentType 은 파일 앞 바이트로 판정 — PNG · GIF · '
        'JPEG (확장자 · XFile.mimeType 무관)', () async {
      // Android 리사이즈는 알파가 있으면 PNG 로 쓰면서 확장자는 .jpg 그대로다.
      final cases = <Uint8List, String>{
        buildPngSample(): 'image/png',
        buildGifSample(): 'image/gif',
        _jpeg: 'image/jpeg',
      };
      for (final entry in cases.entries) {
        clearInteractions(reference);
        stubPick(_pickedFile(entry.key, mimeType: 'image/heic'));

        expect(await repository.pickAndUpload('u1'), isA<Success<String?>>());
        expect(_captureUpload(reference).$2, entry.value);
      }
    });

    test('T-17-PHOTO-06: 상한 초과 → 전송 없이 ProfilePhotoRejectedException · '
        '기록 0 · 상한 그대로는 업로드', () async {
      stubPick(_pickedFile(_jpeg, length: kProfilePhotoMaxBytes + 1));

      final result = await repository.pickAndUpload('u1');

      expect(result, isA<Failure<String?>>());
      expect(
        (result as Failure<String?>).exception,
        isA<ProfilePhotoRejectedException>(),
      );
      verifyNothingSent();

      stubPick(_pickedFile(_jpeg, length: kProfilePhotoMaxBytes));
      expect(await repository.pickAndUpload('u1'), isA<Success<String?>>());
      verify(() => reference.putData(any(), any())).called(1);
    });

    test('T-17-PHOTO-07: kProfilePhotoMaxBytes = storage.rules 의 크기 상한', () {
      final rules = stripSlashComments(readTrackedFile('storage.rules'));
      final caps = RegExp(
        r'request\.resource\.size\s*<=\s*(\d+)\s*\*\s*(\d+)\s*\*\s*(\d+)',
      ).allMatches(rules).toList();

      expect(caps, hasLength(1));
      final cap = caps.single;
      final bytes =
          int.parse(cap.group(1)!) *
          int.parse(cap.group(2)!) *
          int.parse(cap.group(3)!);
      expect(kProfilePhotoMaxBytes, bytes);
    });
  });

  group('올리기 전 메타데이터 지우기 (T-41-REPO)', () {
    test('T-41-REPO-01: 쓸 수 없는 사진 → 호출 0 · 기록 0 · '
        'ProfilePhotoRejectedException', () async {
      final cases = <String, Uint8List>{
        '빈 파일': Uint8List(0),
        'WebP 머리': Uint8List.fromList('RIFF0000WEBPVP8 '.codeUnits),
        '머리 8바이트만 든 JPEG': _jpeg.sublist(0, 8),
        '중간에서 잘린 JPEG': _jpeg.sublist(0, _jpeg.length ~/ 2),
        '중간에서 잘린 PNG': buildPngSample().sublist(0, 200),
        '끝 표시가 없는 GIF': buildPlainGif().sublist(0, 143),
      };
      for (final MapEntry(key: name, value: bytes) in cases.entries) {
        stubPick(_pickedFile(bytes, mimeType: 'image/jpeg'));

        final result = await repository.pickAndUpload('u1');

        expect(
          (result as Failure<String?>).exception,
          isA<ProfilePhotoRejectedException>(),
          reason: name,
        );
      }
      verifyNothingSent();

      // 같은 가짜가 쓸 수 있는 사진에서는 한 번 올린다.
      stubPick(_pickedFile(_jpeg));
      expect(await repository.pickAndUpload('u1'), isA<Success<String?>>());
      verify(() => reference.putData(any(), any())).called(1);
    });

    test('T-41-REPO-02: 올린 파일에 심은 촬영 위치 · 기종 · 글이 없고 방향은 '
        '그대로다', () async {
      expect(findPlantedMarks(_jpeg), {'gps', 'model', 'gpsText', 'note'});
      stubPick(_pickedFile(_jpeg));

      expect(await repository.pickAndUpload('u1'), isA<Success<String?>>());

      final (Uint8List bytes, String? contentType) = _captureUpload(reference);
      expect(contentType, 'image/jpeg');
      expect(findPlantedMarks(bytes), isEmpty);
      final DrawnPhoto before = await drawPhoto(_jpeg);
      final DrawnPhoto after = await drawPhoto(bytes);
      expect(before.shape, contains('32x48'), reason: '48x32 를 세워 그린다');
      expect(after.shape, before.shape);
      expect(after.frames, before.frames);
    });

    test('T-41-REPO-03: 파일을 읽다 난 예상 못 한 오류 → UnknownException · 기록 '
        '1회 · 올리기 0', () async {
      stubPick(_ReadCountingFile(1024, readError: StateError('읽기 실패')));

      final result = await repository.pickAndUpload('u1');

      expect((result as Failure<String?>).exception, isA<UnknownException>());
      verify(
        () => crashlytics.recordError(
          any<Object>(),
          any<StackTrace?>(),
          reason: 'profile_photo_repository_upload',
        ),
      ).called(1);
      verifyNothingSent();
    });

    test('T-41-REPO-04: 크기는 파일을 읽기 전에 본다 — 상한 초과면 읽기 0', () async {
      final tooBig = _ReadCountingFile(kProfilePhotoMaxBytes + 1);
      stubPick(tooBig);
      expect(await repository.pickAndUpload('u1'), isA<Failure<String?>>());
      expect(tooBig.readCount, 0);

      final atLimit = _ReadCountingFile(kProfilePhotoMaxBytes);
      stubPick(atLimit);
      expect(await repository.pickAndUpload('u1'), isA<Success<String?>>());
      expect(atLimit.readCount, 1);
    });
  });

  // guide 대로 이 줄을 바꾼 앱이나 자기 문서를 고친 앱에서는 돌지 않는다.
  group('guide 가 바꾸라고 한 줄 (T-41-REPO)', () {
    test('T-41-REPO-05: guide 가 인용한 줄이 코드에 하나 있고, 그 뒤는 바꾼 결과만 '
        '크기 검사 → 지우기로 쓴다', () {
      final quoted = RegExp(
        r'`final\s+edited\s*=\s*picked;`\s*를\s*'
        r'`final\s+edited\s*=\s*await\s+cropPhoto\(picked\);`',
      );
      expect(quoted.allMatches(readTrackedFile('docs/guide.md')), hasLength(1));

      final source = stripSlashComments(
        readTrackedFile(
          'lib/features/settings/data/profile_photo_repository.dart',
        ),
      );
      final lines = RegExp(
        r'final\s+edited\s*=\s*picked\s*;',
      ).allMatches(source).toList();
      expect(lines, hasLength(1));

      // 바꾸는 줄부터 올리기까지 — 올리기가 없으면 자르다가 실패한다.
      final checks = source.substring(
        lines.single.end,
        source.indexOf('.putData('),
      );
      expect(checks, isNot(matches(RegExp(r'\bpicked\b'))));
      final sizeAt = checks.indexOf(
        RegExp(r'await\s+edited\s*\.\s*length\(\s*\)'),
      );
      final stripAt = checks.indexOf(
        RegExp(
          r'stripPhotoMetadata\(\s*await\s+edited\s*\.\s*'
          r'readAsBytes\(\s*\)\s*,?\s*\)',
        ),
      );
      expect(sizeAt, isNonNegative, reason: '크기 검사');
      expect(stripAt, greaterThan(sizeAt), reason: '크기 검사 다음 지우기');
    });
  }, skip: skipUnlessMaintainerTree());
}
