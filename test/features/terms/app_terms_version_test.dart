// 약관 버전 자리 시험 — 버전을 올린 앱의 재동의 판정 · 기록 · 낮춤과 소스 가드.
//
// 킷 시험은 사용자 파일의 값을 단언하지 않는다. 저장값은 지금 버전
// N = `TermsNotifier.currentVersion` 이고, 「버전을 올린 앱」 은
// `termsVersionProvider` 를 N + 1 로 override 해 만든다 — 사용자 파일의 약관
// 버전을 올린 트리에서도 그대로 통과한다.

import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_starter_kit/core/crashlytics/crashlytics_service.dart';
import 'package:flutter_starter_kit/core/error/result.dart';
import 'package:flutter_starter_kit/core/providers/firebase_providers.dart';
import 'package:flutter_starter_kit/features/terms/domain/terms_acceptance.dart';
import 'package:flutter_starter_kit/features/terms/presentation/app_terms_version.dart';
import 'package:flutter_starter_kit/features/terms/presentation/terms_notifier.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/source_text.dart';

class _MockCrashlyticsService extends Mock implements CrashlyticsService {}

class _MockFirestore extends Mock implements FirebaseFirestore {}

// cloud_firestore 의 sealed 타입을 mocktail mock 으로 대신하는 시험 전용 우회다.
// ignore: subtype_of_sealed_class
class _MockCollection extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

// cloud_firestore 의 sealed 타입을 mocktail mock 으로 대신하는 시험 전용 우회다.
// ignore: subtype_of_sealed_class
class _MockDoc extends Mock
    implements DocumentReference<Map<String, dynamic>> {}

// cloud_firestore 의 sealed 타입을 mocktail mock 으로 대신하는 시험 전용 우회다.
// ignore: subtype_of_sealed_class
class _MockSnapshot extends Mock
    implements DocumentSnapshot<Map<String, dynamic>> {}

class _FakeSetOptions extends Fake implements SetOptions {}

class _FakeStackTrace extends Fake implements StackTrace {}

/// notifier 소스 경로 — 소스 가드가 읽는다.
const _notifierPath = 'lib/features/terms/presentation/terms_notifier.dart';

/// 게스트 동의 JSON 을 두는 prefs 키.
const _jsonKey = 'terms.accepted_value';

/// 게스트 동의의 옛 int 버전 키.
const _legacyKey = 'terms.accepted_version';

/// 정식 사용자 uid.
const _uid = 'A-UID';

/// 게스트(익명) uid.
const _guestUid = 'G-UID';

/// 저장된 동의의 버전 — 지금 약관 버전이다.
const int _stored = TermsNotifier.currentVersion;

/// 버전을 올린 앱의 약관 버전.
const int _raised = TermsNotifier.currentVersion + 1;

/// [version] 으로 저장된 동의 하나를 만든다.
TermsAcceptance _acceptanceOf(int version) => TermsAcceptance(
  version: version,
  service: true,
  privacy: true,
  marketing: false,
  acceptedAt: DateTime.utc(2024, 3, 1, 9),
);

/// Firestore `users/{uid}` 문서의 `termsAccepted` 맵을 만든다.
Map<String, dynamic> _firestoreDocOf(int version, DateTime acceptedAt) =>
    <String, dynamic>{
      'termsAccepted': <String, dynamic>{
        'version': version,
        'service': true,
        'privacy': true,
        'marketing': false,
        'acceptedAt': Timestamp.fromDate(acceptedAt),
      },
    };

/// [source] 에서 [pattern] 이 맞는 수를 센다.
int _countMatches(String source, String pattern) =>
    RegExp(pattern).allMatches(source).length;

void main() {
  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
    registerFallbackValue(_FakeSetOptions());
    registerFallbackValue(_FakeStackTrace());
  });

  late _MockCrashlyticsService mockCrashlytics;
  late _MockFirestore mockFirestore;
  late _MockCollection mockCollection;
  late _MockDoc mockDoc;
  late _MockSnapshot mockSnapshot;

  setUp(() {
    mockCrashlytics = _MockCrashlyticsService();
    mockFirestore = _MockFirestore();
    mockCollection = _MockCollection();
    mockDoc = _MockDoc();
    mockSnapshot = _MockSnapshot();

    when(
      () => mockCrashlytics.recordError(
        any<Object>(),
        any<StackTrace?>(),
        reason: any(named: 'reason'),
        fatal: any(named: 'fatal'),
      ),
    ).thenAnswer((_) async {});

    when(() => mockFirestore.collection(any())).thenReturn(mockCollection);
    when(() => mockCollection.doc(any())).thenReturn(mockDoc);
    when(
      () => mockDoc.set(any<Map<String, dynamic>>(), any<SetOptions>()),
    ).thenAnswer((_) async {});
    when(() => mockDoc.get()).thenAnswer((_) async => mockSnapshot);
  });

  /// [version] 이 주어지면 그 약관 버전을 쓰는 앱의 container 를 만든다.
  ProviderContainer createContainer({int? version}) {
    final container = ProviderContainer(
      overrides: [
        crashlyticsServiceProvider.overrideWithValue(mockCrashlytics),
        firebaseFirestoreProvider.overrideWithValue(mockFirestore),
        if (version != null) termsVersionProvider.overrideWithValue(version),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// Firestore 문서에 [version] 동의가 [acceptedAt] 시각으로 있게 둔다.
  void stubFirestoreDoc(int version, DateTime acceptedAt) {
    when(() => mockSnapshot.exists).thenReturn(true);
    when(
      () => mockSnapshot.data(),
    ).thenReturn(_firestoreDocOf(version, acceptedAt));
  }

  group('약관 버전 자리', () {
    test('NUU-VER-01: 약관 버전은 1 이상이고 currentVersion · provider 가 같은 '
        '값을 가리킨다', () {
      expect(appTermsVersion, greaterThanOrEqualTo(1));
      expect(TermsNotifier.currentVersion, appTermsVersion);

      final container = createContainer();
      expect(
        container.read(termsVersionProvider),
        TermsNotifier.currentVersion,
      );
    });

    test('NUU-VER-02: terms_notifier.dart 의 버전 비교 · 쓰기는 '
        'termsVersionProvider 로만 읽는다', () {
      final String code = stripBlockComments(
        stripSlashComments(readTrackedFile(_notifierPath)),
      );
      const reason = '버전 비교 · 쓰기는 termsVersionProvider 로만 읽는다';

      expect(_countMatches(code, r'\bcurrentVersion\b'), 2, reason: reason);
      expect(
        _countMatches(
          code,
          r'static\s+const\s+int\s+currentVersion\s*=\s*appTermsVersion\s*;',
        ),
        1,
        reason: reason,
      );
      expect(
        _countMatches(
          code,
          r'int\s+termsVersion\s*\(\s*Ref\s+ref\s*\)\s*=>\s*TermsNotifier\.currentVersion\s*;',
        ),
        1,
        reason: reason,
      );
      expect(
        _countMatches(code, r'ref\.read\(\s*termsVersionProvider\s*\)'),
        4,
        reason: reason,
      );
      expect(_countMatches(code, r'\bappTermsVersion\b'), 1, reason: reason);
      expect(
        _countMatches(code, r'import\s+.app_terms_version\.dart.\s*;'),
        1,
        reason: reason,
      );
    });

    test('NUU-VER-03: 정식 사용자 — 저장된 동의가 올린 버전보다 낮으면 복원하지 '
        '않고, 같은 버전이면 복원한다', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      stubFirestoreDoc(_stored, DateTime.utc(2024, 3, 1, 9));

      final raised = createContainer(version: _raised);
      await raised.read(termsProvider.notifier).reloadForUser(uid: _uid);
      expect(
        raised.read(termsProvider).acceptance,
        isNull,
        reason: '올린 버전 — 저장된 동의는 미달이라 다시 받는다',
      );

      // 대조 — 같은 문서 · 지금 버전이면 복원한다.
      final same = createContainer(version: _stored);
      await same.read(termsProvider.notifier).reloadForUser(uid: _uid);
      final restored = same.read(termsProvider).acceptance;
      expect(restored, isNotNull, reason: '같은 버전 — 복원한다');
      expect(restored!.version, _stored);
    });

    test('NUU-VER-04: 게스트 JSON 키 — 저장된 동의가 올린 버전보다 낮으면 '
        '복원하지 않고, 같은 버전이면 복원한다', () async {
      final storedJson = jsonEncode(_acceptanceOf(_stored).toJson());

      SharedPreferences.setMockInitialValues(<String, Object>{
        _jsonKey: storedJson,
      });
      final raised = createContainer(version: _raised);
      await raised
          .read(termsProvider.notifier)
          .reloadForUser(uid: _guestUid, isAnonymous: true);
      expect(raised.read(termsProvider).acceptance, isNull);

      // 대조 — 같은 JSON · 지금 버전이면 복원한다.
      SharedPreferences.setMockInitialValues(<String, Object>{
        _jsonKey: storedJson,
      });
      final same = createContainer(version: _stored);
      await same
          .read(termsProvider.notifier)
          .reloadForUser(uid: _guestUid, isAnonymous: true);
      final restored = same.read(termsProvider).acceptance;
      expect(restored, isNotNull);
      expect(restored!.version, _stored);
    });

    test('NUU-VER-05: 게스트 옛 int 키 — 저장된 버전이 올린 버전보다 낮으면 '
        '복원하지 않고, 같은 버전이면 복원한다', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        _legacyKey: _stored,
      });
      final raised = createContainer(version: _raised);
      await raised
          .read(termsProvider.notifier)
          .reloadForUser(uid: _guestUid, isAnonymous: true);
      expect(raised.read(termsProvider).acceptance, isNull);

      // 대조 — 같은 int 키 · 지금 버전이면 복원한다.
      SharedPreferences.setMockInitialValues(<String, Object>{
        _legacyKey: _stored,
      });
      final same = createContainer(version: _stored);
      await same
          .read(termsProvider.notifier)
          .reloadForUser(uid: _guestUid, isAnonymous: true);
      final restored = same.read(termsProvider).acceptance;
      expect(restored, isNotNull);
      expect(restored!.version, _stored);
    });

    test('NUU-VER-06: accept() 는 올린 버전을 state · JSON 키 · 옛 int 키에 '
        '쓴다', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final container = createContainer(version: _raised);

      final Result<void> result = await container
          .read(termsProvider.notifier)
          .accept(service: true, privacy: true, marketing: false);

      expect(result, isA<Success<void>>());
      expect(container.read(termsProvider).acceptance?.version, _raised);

      final prefs = await SharedPreferences.getInstance();
      final savedJson =
          jsonDecode(prefs.getString(_jsonKey)!) as Map<String, dynamic>;
      expect(savedJson['version'], _raised);
      expect(prefs.getInt(_legacyKey), _raised);
    });

    test('NUU-VER-07: 재동의 뒤 force mirror 는 올린 버전과 새 동의 시각을 '
        'Firestore 에 한 번 쓴다', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final oldAcceptedAt = DateTime.utc(2020);
      stubFirestoreDoc(_stored, oldAcceptedAt);

      final container = createContainer(version: _raised);
      final notifier = container.read(termsProvider.notifier);
      await notifier.reloadForUser(uid: _uid);
      expect(container.read(termsProvider).acceptance, isNull);

      final Result<void> accepted = await notifier.accept(
        service: true,
        privacy: true,
        marketing: false,
      );
      expect(accepted, isA<Success<void>>());
      final Result<void> mirrored = await notifier.mirrorToFirestore(
        uid: _uid,
        force: true,
      );
      expect(mirrored, isA<Success<void>>());

      final List<dynamic> captured = verify(
        () => mockDoc.set(captureAny(), captureAny()),
      ).captured;
      expect(captured, hasLength(2), reason: 'set 은 한 번이다');
      final payload = captured[0] as Map<String, dynamic>;
      final options = captured[1] as SetOptions;
      final terms = payload['termsAccepted'] as Map<String, dynamic>;
      final DateTime stateAcceptedAt = container
          .read(termsProvider)
          .acceptance!
          .acceptedAt;

      expect(terms['version'], _raised);
      expect(terms['acceptedAt'], Timestamp.fromDate(stateAcceptedAt));
      expect(
        (terms['acceptedAt'] as Timestamp).toDate().isAfter(oldAcceptedAt),
        isTrue,
        reason: '새 동의 시각은 옛 시각보다 뒤다',
      );
      expect(options.merge, isTrue);
      // force 는 pre-read 를 건너뛴다 — get 은 reload 의 한 번뿐이다.
      verify(() => mockDoc.get()).called(1);
    });

    test('NUU-VER-08: 약관 버전을 낮추면 올린 버전으로 받은 동의를 그대로 '
        '복원하고 쓰지 않는다', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      stubFirestoreDoc(_raised, DateTime.utc(2024, 3, 1, 9));

      final container = createContainer(version: _stored);
      await container.read(termsProvider.notifier).reloadForUser(uid: _uid);

      final restored = container.read(termsProvider).acceptance;
      expect(restored, isNotNull);
      expect(restored!.version, _raised);
      verifyNever(
        () => mockDoc.set(any<Map<String, dynamic>>(), any<SetOptions>()),
      );
    });
  });
}
