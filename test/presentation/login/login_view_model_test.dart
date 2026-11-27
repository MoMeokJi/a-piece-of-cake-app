import 'package:cake/domain/enum/social_provider.dart';
import 'package:cake/domain/exception/app_exception.dart';
import 'package:cake/domain/model/auth_session.dart';
import 'package:cake/domain/model/terms_item.dart';
import 'package:cake/domain/service/analytics_service.dart';
import 'package:cake/presentation/common/app_error_messages.dart';
import 'package:cake/presentation/login/login_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../fakes/fake_auth_repository.dart';

void main() {
  late FakeAuthRepository authRepo;

  setUp(() {
    authRepo = FakeAuthRepository();
  });

  LoginViewModel build({bool isAndroid = false}) => LoginViewModel(
    authRepo: authRepo,
    analytics: const NoopAnalyticsService(),
    isAndroid: isAndroid,
  );

  test('Android는 Google 버튼만, iOS는 Apple·Google 순서', () {
    expect(build(isAndroid: true).providers, [SocialProvider.google]);
    expect(build().providers, [SocialProvider.apple, SocialProvider.google]);
  });

  test('약관 목록을 받아 돌려주고, 받는 동안 누른 버튼이 로딩이다', () async {
    final vm = build();

    final future = vm.loadTerms(SocialProvider.google);
    expect(vm.loadingProvider, SocialProvider.google);
    final terms = await future;

    expect(terms!.map((t) => t.id), [1, 4]);
    expect(vm.isLoading, isFalse);
    expect(vm.toastMessage, isNull);
  });

  test('약관 목록을 못 받으면 null과 재시도 안내 토스트', () async {
    authRepo.fetchTermsError = Exception('boom');
    final vm = build();

    expect(await vm.loadTerms(SocialProvider.google), isNull);
    expect(vm.toastMessage, AppErrorMessages.termsLoadFailed);
    expect(vm.toastIsError, isTrue);
    expect(vm.toastRetryable, isFalse);
    expect(vm.isLoading, isFalse);
  });

  test('약관 목록이 비어 있으면 못 받은 것으로 본다', () async {
    authRepo.termsToReturn = const <TermsItem>[];
    final vm = build();

    expect(await vm.loadTerms(SocialProvider.google), isNull);
    expect(vm.toastMessage, AppErrorMessages.termsLoadFailed);
  });

  test('네트워크가 끊겨 약관을 못 받으면 네트워크 안내를 한다', () async {
    authRepo.fetchTermsError = const NetworkUnavailableException();
    final vm = build();

    expect(await vm.loadTerms(SocialProvider.google), isNull);
    expect(vm.toastMessage, AppErrorMessages.network);
  });

  test('동의한 약관 id를 로그인 요청에 실어 보낸다', () async {
    final vm = build();
    vm.agreeTerms([1, 2, 4]);
    expect(vm.termsAgreed, isTrue);

    await vm.signIn(SocialProvider.google);

    expect(authRepo.lastAgreedTermsIds, [1, 2, 4]);
  });

  test('TERMS_AGREEMENT_REQUIRED면 동의를 비우고 재동의 안내를 한다', () async {
    authRepo.signInError = const TermsAgreementRequiredException();
    final vm = build();
    vm.agreeTerms([1]);

    await vm.signIn(SocialProvider.google);

    expect(vm.termsAgreed, isFalse);
    expect(vm.toastMessage, AppErrorMessages.termsChanged);
    expect(vm.toastIsError, isFalse);
    expect(vm.toastRetryable, isFalse);
    expect(vm.outcome, isNull);
  });

  test('기존 회원이면 FCM 토큰을 등록하고 홈으로 보낸다', () async {
    authRepo.sessionToReturn = const AuthSession(
      accessToken: 'a',
      refreshToken: 'r',
      isNewMember: false,
    );
    final vm = build();

    await vm.signIn(SocialProvider.google);

    expect(vm.outcome, isA<LoginToHome>());
    expect(authRepo.registerFcmCallCount, 1);
    expect(vm.isLoading, isFalse);
  });

  test('신규 회원이면 SDK 이름을 들고 닉네임 설정으로 보낸다', () async {
    authRepo.sessionToReturn = const AuthSession(
      accessToken: 'a',
      refreshToken: 'r',
      isNewMember: true,
      nickname: '서윤',
    );
    final vm = build();

    await vm.signIn(SocialProvider.apple);

    final outcome = vm.outcome;
    expect(outcome, isA<LoginToNicknameSetup>());
    expect((outcome as LoginToNicknameSetup).initialNickname, '서윤');
    expect(authRepo.registerFcmCallCount, 0, reason: '닉네임 설정 뒤에 등록한다');
  });

  test('취소하면 안내 토스트, 재시도 없음', () async {
    authRepo.signInError = const SocialSignInCancelledException();
    final vm = build();

    await vm.signIn(SocialProvider.google);

    expect(vm.toastMessage, AppErrorMessages.loginCancelled);
    expect(vm.toastIsError, isFalse);
    expect(vm.toastRetryable, isFalse);
    expect(vm.outcome, isNull);
  });

  test('실패하면 오류 토스트와 다시 시도, retry는 같은 provider로 다시 시도한다', () async {
    authRepo.signInError = const SocialSignInFailedException();
    final vm = build()..agreeTerms([1]);

    await vm.signIn(SocialProvider.google);
    expect(vm.toastMessage, AppErrorMessages.loginFailed);
    expect(vm.toastRetryable, isTrue);
    expect(vm.termsAgreed, isTrue, reason: '약관과 무관한 실패는 동의를 유지한다');

    authRepo.signInError = null;
    await vm.retry();
    expect(authRepo.lastProvider, SocialProvider.google);
    expect(vm.outcome, isA<LoginToHome>());
  });

  test('로딩 중에는 두 번째 요청을 무시한다', () async {
    final vm = build();
    final first = vm.signIn(SocialProvider.google);
    expect(vm.isLoading, isTrue);
    await vm.signIn(SocialProvider.apple);
    await first;

    expect(authRepo.lastProvider, SocialProvider.google);
  });
}
