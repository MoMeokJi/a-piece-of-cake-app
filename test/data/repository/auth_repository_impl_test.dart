import 'dart:async';

import 'package:cake/data/data_source/api/auth/auth_api.dart';
import 'package:cake/data/dto/auth_token_response_dto.dart';
import 'package:cake/data/dto/terms_list_response_dto.dart';
import 'package:cake/data/repository/auth_repository_impl.dart';
import 'package:cake/domain/enum/social_provider.dart';
import 'package:cake/domain/exception/app_exception.dart';
import 'package:cake/domain/model/social_credential.dart';
import 'package:cake/domain/service/fcm_service.dart';
import 'package:cake/domain/service/social_sign_in_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/fake_token_repository.dart';

class _FakeAuthApi implements AuthApi {
  TermsListResponseDto terms = TermsListResponseDto(terms: []);
  Object? loginError;
  List<int>? lastAgreedTermsIds;

  @override
  Future<TermsListResponseDto> getTerms() async => terms;

  Future<AuthTokenResponseDto> _login(List<int> agreedTermsIds) async {
    lastAgreedTermsIds = agreedTermsIds;
    final error = loginError;
    if (error != null) throw error;
    return AuthTokenResponseDto(accessToken: 'a', refreshToken: 'r');
  }

  @override
  Future<AuthTokenResponseDto> loginWithGoogle({
    required String idToken,
    required String deviceId,
    required String os,
    required List<int> agreedTermsIds,
    String? fcmToken,
  }) => _login(agreedTermsIds);

  @override
  Future<AuthTokenResponseDto> loginWithApple({
    required String identityToken,
    required String authorizationCode,
    required String nonce,
    required String deviceId,
    required String os,
    required List<int> agreedTermsIds,
    String? fcmToken,
  }) => _login(agreedTermsIds);

  @override
  Future<void> logout({required String deviceId}) async {}

  @override
  Future<void> updateFcmToken({
    required String deviceId,
    required String fcmToken,
  }) async {}
}

class _FakeSocialSignIn implements SocialSignInService {
  @override
  Future<SocialCredential> signIn(SocialProvider provider) async =>
      SocialCredential(provider: provider, idToken: 'id');

  @override
  Future<void> signOut(SocialProvider provider) async {}
}

class _FakeFcmService implements FCMService {
  @override
  Future<void> initialize() async {}

  @override
  Future<void> getFCMTokenAndSave() async {}

  @override
  Future<void> deleteFCMToken() async {}

  @override
  Stream<String> get onTokenRefresh => const Stream.empty();
}

DioException _serverError(int status, String code) {
  final options = RequestOptions(path: '/auth/social/google');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: options,
      statusCode: status,
      data: {'code': code},
    ),
  );
}

void main() {
  late _FakeAuthApi api;
  late FakeTokenRepository tokens;
  late AuthRepositoryImpl repo;

  setUp(() {
    api = _FakeAuthApi();
    tokens = FakeTokenRepository();
    repo = AuthRepositoryImpl(
      authApi: api,
      tokenRepository: tokens,
      socialSignIn: _FakeSocialSignIn(),
      fcmService: _FakeFcmService(),
    );
  });

  test('fetchTerms는 서버 순서를 지키고 id·제목이 없는 항목을 버린다', () async {
    api.terms = TermsListResponseDto(
      terms: [
        TermsItemDto(id: 2, title: '개인정보', required: true, contentPath: '/p'),
        TermsItemDto(id: null, title: '깨진 항목', required: true),
        TermsItemDto(id: 9, title: '기록 알림 받기', required: false),
      ],
    );

    final terms = await repo.fetchTerms();

    expect(terms.map((t) => t.id), [2, 9]);
    expect(terms.first.required, isTrue);
    expect(terms.first.contentPath, '/p');
    expect(terms.last.required, isFalse);
    expect(terms.last.contentPath, isNull);
  });

  test('signIn은 동의한 약관 id를 서버에 넘기고 토큰을 저장한다', () async {
    await repo.signIn(SocialProvider.google, agreedTermsIds: [1, 2, 4]);

    expect(api.lastAgreedTermsIds, [1, 2, 4]);
    expect(tokens.accessToken, 'a');
  });

  test('TERMS_AGREEMENT_REQUIRED는 구분해서 올린다', () async {
    api.loginError = _serverError(400, 'TERMS_AGREEMENT_REQUIRED');

    await expectLater(
      repo.signIn(SocialProvider.google, agreedTermsIds: const []),
      throwsA(isA<TermsAgreementRequiredException>()),
    );
    expect(tokens.accessToken, isNull);
  });

  test(
    '그 밖의 서버 오류(VALIDATION_FAILED, TERMS_NOT_CONFIGURED)는 로그인 실패로 뭉친다',
    () async {
      for (final error in [
        _serverError(400, 'VALIDATION_FAILED'),
        _serverError(503, 'TERMS_NOT_CONFIGURED'),
      ]) {
        api.loginError = error;
        await expectLater(
          repo.signIn(SocialProvider.google, agreedTermsIds: const [1]),
          throwsA(isA<SocialSignInFailedException>()),
        );
      }
    },
  );
}
