import 'package:cake/domain/enum/social_provider.dart';
import 'package:cake/domain/model/auth_session.dart';
import 'package:cake/domain/model/terms_item.dart';
import 'package:cake/domain/repository/auth_repository.dart';

class FakeAuthRepository implements AuthRepository {
  bool hasSessionValue = false;
  AuthSession? sessionToReturn;
  Object? signInError;
  int registerFcmCallCount = 0;
  int logoutCallCount = 0;
  int clearSessionCallCount = 0;
  SocialProvider? lastProvider;
  List<int>? lastAgreedTermsIds;
  int signInCallCount = 0;

  List<TermsItem> termsToReturn = const [
    TermsItem(id: 1, title: '서비스 이용약관', required: true, contentPath: '/terms'),
    TermsItem(id: 4, title: '기록 알림 받기', required: false),
  ];
  Object? fetchTermsError;
  int fetchTermsCallCount = 0;

  @override
  Future<List<TermsItem>> fetchTerms() async {
    fetchTermsCallCount++;
    final error = fetchTermsError;
    if (error != null) throw error;
    return termsToReturn;
  }

  @override
  Future<AuthSession> signIn(
    SocialProvider provider, {
    required List<int> agreedTermsIds,
  }) async {
    signInCallCount++;
    lastProvider = provider;
    lastAgreedTermsIds = agreedTermsIds;
    final error = signInError;
    if (error != null) throw error;
    hasSessionValue = true;
    return sessionToReturn ??
        const AuthSession(accessToken: 'a', refreshToken: 'r');
  }

  @override
  Future<void> logout() async {
    logoutCallCount++;
    hasSessionValue = false;
  }

  @override
  Future<void> clearSession() async {
    clearSessionCallCount++;
    hasSessionValue = false;
  }

  @override
  Future<bool> hasSession() async => hasSessionValue;

  @override
  Future<void> registerFcmToken() async => registerFcmCallCount++;
}
