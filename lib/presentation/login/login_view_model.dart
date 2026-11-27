import 'dart:io';

import 'package:cake/domain/enum/social_provider.dart';
import 'package:cake/domain/exception/app_exception.dart';
import 'package:cake/domain/model/terms_item.dart';
import 'package:cake/domain/repository/auth_repository.dart';
import 'package:cake/domain/service/analytics_service.dart';
import 'package:cake/presentation/common/app_error_messages.dart';
import 'package:cake/utils/app_logger.dart';
import 'package:flutter/foundation.dart';

/// 로그인 뒤 어디로 갈지.
sealed class LoginOutcome {
  const LoginOutcome();
}

class LoginToHome extends LoginOutcome {
  const LoginToHome();
}

class LoginToNicknameSetup extends LoginOutcome {
  final String? initialNickname;
  const LoginToNicknameSetup(this.initialNickname);
}

class LoginViewModel extends ChangeNotifier {
  final AuthRepository _authRepo;
  final AnalyticsService _analytics;
  final bool _isAndroid;

  LoginViewModel({
    required AuthRepository authRepo,
    required AnalyticsService analytics,
    bool? isAndroid,
  }) : _authRepo = authRepo,
       _analytics = analytics,
       _isAndroid = isAndroid ?? Platform.isAndroid;

  /// Android는 Google 버튼만 (확정).
  List<SocialProvider> get providers => _isAndroid
      ? const [SocialProvider.google]
      : const [SocialProvider.apple, SocialProvider.google];

  SocialProvider? _loadingProvider;
  SocialProvider? get loadingProvider => _loadingProvider;
  bool get isLoading => _loadingProvider != null;

  /// 약관 시트에서 체크한 항목 id. 아직 동의 전이면 null.
  List<int>? _agreedTermsIds;
  bool get termsAgreed => _agreedTermsIds != null;

  LoginOutcome? _outcome;
  LoginOutcome? get outcome => _outcome;

  String? _toastMessage;
  bool _toastIsError = false;
  bool _toastRetryable = false;
  String? get toastMessage => _toastMessage;
  bool get toastIsError => _toastIsError;
  bool get toastRetryable => _toastRetryable;

  SocialProvider? _lastProvider;

  /// 약관 시트에 그릴 목록을 받는다. 받는 동안 누른 버튼이 로딩으로 보인다.
  /// 못 받았거나 비어 있으면 토스트를 세우고 null (시트를 띄우지 않는다).
  Future<List<TermsItem>?> loadTerms(SocialProvider provider) async {
    if (isLoading) return null;
    _loadingProvider = provider;
    notifyListeners();

    try {
      final terms = await _authRepo.fetchTerms();
      if (terms.isNotEmpty) return terms;
      AppLogger.error('약관 목록이 비어 있음');
      _showToast(AppErrorMessages.termsLoadFailed, isError: true);
    } catch (e) {
      AppLogger.error('약관 목록 조회 실패: $e');
      _showToast(
        AppErrorMessages.of(e, fallback: AppErrorMessages.termsLoadFailed),
        isError: true,
      );
    } finally {
      _loadingProvider = null;
      notifyListeners();
    }
    return null;
  }

  /// 약관 시트에서 동의했을 때. 체크한 id(선택 항목 포함)는 로그인 요청에 실어 보낸다.
  void agreeTerms(List<int> agreedTermsIds) {
    _agreedTermsIds = List.unmodifiable(agreedTermsIds);
    notifyListeners();
  }

  Future<void> signIn(SocialProvider provider) async {
    if (isLoading) return;
    _lastProvider = provider;
    _loadingProvider = provider;
    _outcome = null;
    notifyListeners();

    try {
      final session = await _authRepo.signIn(
        provider,
        agreedTermsIds: _agreedTermsIds ?? const [],
      );
      _analytics.logLogin(provider.name);
      if (session.isNewMember) {
        _analytics.logSignUp(provider.name);
        _outcome = LoginToNicknameSetup(session.nickname);
      } else {
        await _authRepo.registerFcmToken();
        _outcome = const LoginToHome();
      }
    } on SocialSignInCancelledException {
      _showToast(AppErrorMessages.loginCancelled, isError: false);
    } on TermsAgreementRequiredException {
      // 시트를 띄운 뒤 약관이 개정됐다. 동의를 비우면 화면이 목록을 다시 받아 시트를 다시 띄운다.
      _agreedTermsIds = null;
      _showToast(AppErrorMessages.termsChanged, isError: false);
    } on AppException catch (e) {
      AppLogger.error('로그인 실패: $e');
      _showToast(
        AppErrorMessages.of(e, fallback: AppErrorMessages.loginFailed),
        isError: true,
        retryable: true,
      );
    } catch (e) {
      AppLogger.error('로그인 실패: $e');
      _showToast(AppErrorMessages.loginFailed, isError: true, retryable: true);
    } finally {
      _loadingProvider = null;
      notifyListeners();
    }
  }

  Future<void> retry() async {
    final provider = _lastProvider;
    if (provider != null) await signIn(provider);
  }

  void _showToast(
    String message, {
    required bool isError,
    bool retryable = false,
  }) {
    _toastMessage = message;
    _toastIsError = isError;
    _toastRetryable = retryable;
  }

  void clearToast() => _toastMessage = null;

  void clearOutcome() => _outcome = null;
}
