import 'package:cake/data/dto/auth_token_response_dto.dart';
import 'package:cake/data/dto/terms_list_response_dto.dart';

abstract interface class AuthApi {
  /// 약관 시트에 그릴 목록. 토큰 없이 부른다.
  Future<TermsListResponseDto> getTerms();

  Future<AuthTokenResponseDto> loginWithGoogle({
    required String idToken,
    required String deviceId,
    required String os,
    required List<int> agreedTermsIds,
    String? fcmToken,
  });

  Future<AuthTokenResponseDto> loginWithApple({
    required String identityToken,
    required String authorizationCode,
    required String nonce,
    required String deviceId,
    required String os,
    required List<int> agreedTermsIds,
    String? fcmToken,
  });

  Future<void> logout({required String deviceId});

  Future<void> updateFcmToken({
    required String deviceId,
    required String fcmToken,
  });
}
