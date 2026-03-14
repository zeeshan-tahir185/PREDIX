import '../models/user_model.dart';
import 'api_service.dart';

/// Authentication Service
class AuthService {
  final ApiService _api = ApiService();

  /// Send 6-digit OTP to email. No token returned.
  Future<void> sendCode(String email) async {
    try {
      final response = await _api.post<Map<String, dynamic>>(
        '/auth/send-code',
        body: {'email': email},
        includeAuth: false,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success) {
        throw ApiException(
          response.message ?? 'Failed to send code',
          error: response.error,
        );
      }
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Send code error: $e');
    }
  }

  /// Verify 6-digit code. Stores token and returns user + token.
  Future<AuthResponse> verifyCode(String email, String code) async {
    try {
      final response = await _api.post<Map<String, dynamic>>(
        '/auth/verify',
        body: {'email': email, 'token': code},
        includeAuth: false,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Verification failed',
          error: response.error,
        );
      }

      final authData = AuthResponse.fromJson(response.data!);
      await _api.setToken(authData.token, refreshToken: authData.refreshToken);
      return authData;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Verify error: $e');
    }
  }

  /// Logout
  /// Calls the logout API endpoint and clears the authentication token
  Future<void> logout() async {
    try {
      // Call logout API endpoint
      final response = await _api.post<Map<String, dynamic>>(
        '/auth/logout',
        body: {},
        includeAuth: true,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success) {
        throw ApiException(
          response.message ?? 'Logout failed',
          error: response.error,
        );
      }

      // Clear token from storage
      await _api.clearToken();
    } on ApiException {
      // Even if API call fails, clear token locally
      await _api.clearToken();
      rethrow;
    } catch (e) {
      // Even if API call fails, clear token locally
      await _api.clearToken();
      throw ApiException('Logout error: $e');
    }
  }

  /// Delete Account
  /// Permanently deletes the user's account and all associated data
  /// ⚠️ WARNING: This action is irreversible
  Future<void> deleteAccount() async {
    try {
      final response = await _api.delete<Map<String, dynamic>>(
        '/auth/account',
        includeAuth: true,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success) {
        throw ApiException(
          response.message ?? 'Failed to delete account',
          error: response.error,
        );
      }

      // Clear token from storage after successful deletion
      await _api.clearToken();
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Delete account error: $e');
    }
  }

  /// Check if user is authenticated
  Future<bool> isAuthenticated() async {
    final token = await _api.getToken();
    return token != null && token.isNotEmpty;
  }
}

