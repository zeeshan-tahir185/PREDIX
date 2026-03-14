import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../core/constants/app_constants.dart';
import '../viewmodels/signup_viewmodel.dart';
import '../views/signup/signup_screen.dart';

/// API Response wrapper
class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? message;
  final Map<String, dynamic>? error;

  ApiResponse({
    required this.success,
    this.data,
    this.message,
    this.error,
  });
}

/// API Exception
class ApiException implements Exception {
  final String message;
  final Map<String, dynamic>? error;
  final int? statusCode;

  ApiException(
    this.message, {
    this.error,
    this.statusCode,
  });

  @override
  String toString() => message;
}

/// API Service
/// Handles all HTTP requests to the backend API
class ApiService {
  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  static const String _tokenKey = 'auth_token';
  static const String _refreshTokenKey = 'refresh_token';
  
  // Global navigator key for navigation when token expires
  static GlobalKey<NavigatorState>? navigatorKey;
  
  // Prevent concurrent refresh attempts
  Future<bool>? _refreshPromise;

  /// Get authentication token
  Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  /// Get refresh token
  Future<String?> getRefreshToken() async {
    return await _storage.read(key: _refreshTokenKey);
  }

  /// Set authentication token and refresh token
  Future<void> setToken(String token, {String? refreshToken}) async {
    await _storage.write(key: _tokenKey, value: token);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _storage.write(key: _refreshTokenKey, value: refreshToken);
    }
  }

  /// Clear authentication token and refresh token
  Future<void> clearToken() async {
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }

  /// Clear all storage data
  /// This is called when token expires to ensure clean logout
  Future<void> clearAllStorage() async {
    try {
      // Clear all keys from secure storage
      await _storage.deleteAll();
      print('✅ [ApiService] All storage cleared');
    } catch (e) {
      print('⚠️ [ApiService] Error clearing storage: $e');
      // Still try to clear token specifically
      await clearToken();
    }
  }

  /// Refresh access token using refresh token
  Future<bool> refreshToken() async {
    // Prevent concurrent refresh attempts
    if (_refreshPromise != null) {
      try {
        await _refreshPromise;
        return true;
      } catch (e) {
        return false;
      }
    }

    _refreshPromise = _doRefreshToken();
    try {
      final result = await _refreshPromise!;
      return result;
    } finally {
      _refreshPromise = null;
    }
  }

  Future<bool> _doRefreshToken() async {
    try {
      final refreshToken = await getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        print('⚠️ [ApiService] No refresh token available');
        return false;
      }

      print('🔄 [ApiService] Attempting to refresh token...');
      final response = await http.post(
        _buildUrl('/auth/refresh'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': refreshToken}),
      );

      if (response.statusCode == 200) {
        final jsonData = jsonDecode(response.body) as Map<String, dynamic>;
        if (jsonData['success'] == true && jsonData['data'] != null) {
          final data = jsonData['data'] as Map<String, dynamic>;
          final newToken = data['token'] as String?;
          final newRefreshToken = data['refreshToken'] as String?;
          if (newToken != null && newToken.isNotEmpty) {
            await setToken(newToken, refreshToken: newRefreshToken);
            print('✅ [ApiService] Token refreshed successfully');
            return true;
          }
        }
      }
      print('⚠️ [ApiService] Token refresh failed: ${response.statusCode}');
      return false;
    } catch (e) {
      print('❌ [ApiService] Token refresh error: $e');
      return false;
    }
  }

  /// Handle token expiration (401 Unauthorized)
  /// Attempts to refresh token first, then clears storage and navigates to login if refresh fails
  Future<void> _handleTokenExpiration() async {
    print('🔒 [ApiService] Token expired - attempting refresh...');
    
    // Try to refresh token first
    final refreshed = await refreshToken();
    if (refreshed) {
      print('✅ [ApiService] Token refreshed, continuing request');
      return;
    }

    // Refresh failed, logout user
    print('🔒 [ApiService] Token refresh failed - clearing storage and navigating to login');
    
    // Clear all storage
    await clearAllStorage();
    
    // Navigate to auth (email) screen if navigator key is available
    if (navigatorKey?.currentContext != null) {
      final context = navigatorKey!.currentContext!;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (context) => ChangeNotifierProvider(
            create: (_) => SignUpViewModel(),
            child: const SignUpScreen(),
          ),
        ),
        (route) => false,
      );
    }
  }


  /// True if response is 401 or body indicates token expired / invalid JWT
  bool _isTokenExpiredResponse(http.Response response) {
    if (response.statusCode == 401) return true;
    if (response.statusCode != 200 || response.body.isEmpty) return false;
    try {
      final json = jsonDecode(response.body);
      if (json is! Map || json['success'] == true) return false;
      final msg = (json['message'] ?? '').toString().toLowerCase();
      return msg.contains('token is expired') ||
          msg.contains('invalid jwt') ||
          msg.contains('token has invalid claims');
    } catch (_) {
      return false;
    }
  }

  /// Build full URL from endpoint
  Uri _buildUrl(String endpoint, {Map<String, String>? queryParams}) {
    final uri = Uri.parse('${AppConstants.baseUrl}$endpoint');
    if (queryParams != null && queryParams.isNotEmpty) {
      return uri.replace(queryParameters: queryParams);
    }
    return uri;
  }

  /// Build headers for request
  Future<Map<String, String>> _buildHeaders({bool includeAuth = true}) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
    };

    if (includeAuth) {
      final token = await getToken();
      if (token != null && token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    return headers;
  }

  /// Handle HTTP response
  Future<ApiResponse<T>> _handleResponse<T>(
    http.Response response,
    T Function(dynamic) dataParser,
  ) async {
    // Note: 401 handling with refresh is done in individual HTTP methods (get, post, etc.)
    // before calling _handleResponse, so we don't need to handle it here

    try {
      // Check for empty response body
      if (response.body.isEmpty) {
        return ApiResponse<T>(
          success: false,
          message: _getErrorMessageFromResponse(response),
          error: {'statusCode': response.statusCode},
        );
      }

      // Try to parse JSON
      dynamic jsonData;
      try {
        jsonData = jsonDecode(response.body);
      } catch (e) {
        // Non-JSON response (e.g., plain text error like "502 Bad Gateway")
        return ApiResponse<T>(
          success: false,
          message: _getErrorMessageFromResponse(response),
          error: {'statusCode': response.statusCode},
        );
      }

      // Check if response indicates success
      final success = jsonData['success'] == true;

      if (success) {
        // Parse data using provided parser
        T? parsedData;
        if (jsonData['data'] != null) {
          parsedData = dataParser(jsonData['data']);
        }

        return ApiResponse<T>(
          success: true,
          data: parsedData,
          message: jsonData['message'],
        );
      } else {
        // Error response
        return ApiResponse<T>(
          success: false,
          message: jsonData['message'] ?? 'Request failed',
          error: jsonData['error'] is Map
              ? Map<String, dynamic>.from(jsonData['error'])
              : {'statusCode': response.statusCode},
        );
      }
    } catch (e) {
      return ApiResponse<T>(
        success: false,
        message: 'Unexpected error: $e',
        error: {'statusCode': response.statusCode},
      );
    }
  }

  /// Extract error message from response (handles non-JSON responses)
  String _getErrorMessageFromResponse(http.Response response) {
    if (response.body.isEmpty) {
      return 'Empty response from server';
    }

    // Try to parse as JSON first
    try {
      final jsonData = jsonDecode(response.body);
      if (jsonData is Map && jsonData['message'] != null) {
        return jsonData['message'].toString();
      }
    } catch (_) {
      // Not JSON, continue to other formats
    }

    // Check if it's plain text (like "502 Bad Gateway")
    final body = response.body.trim();
    if (body.length < 200) {
      // Likely a plain text error message
      return body;
    }

    // Check if it's HTML
    if (body.startsWith('<!DOCTYPE') || body.startsWith('<html')) {
      return 'Server error (${response.statusCode})';
    }

    // Default error message
    return 'Request failed with status ${response.statusCode}';
  }

  /// GET request (raw response without parsing)
  /// Use this for endpoints that don't follow the standard API response format
  Future<http.Response> getRaw(
    String endpoint, {
    Map<String, String>? queryParams,
    bool includeAuth = true,
  }) async {
    final url = _buildUrl(endpoint, queryParams: queryParams);
    final headers = await _buildHeaders(includeAuth: includeAuth);
    var response = await http.get(url, headers: headers);
    
    if (_isTokenExpiredResponse(response) && includeAuth) {
      print('⚠️ [ApiService] Token expired in getRaw - attempting refresh');
      final refreshed = await refreshToken();
      if (refreshed) {
        final newHeaders = await _buildHeaders(includeAuth: includeAuth);
        response = await http.get(url, headers: newHeaders);
      } else {
        await _handleTokenExpiration();
      }
    }
    
    return response;
  }

  /// GET request
  Future<ApiResponse<T>> get<T>(
    String endpoint, {
    Map<String, String>? queryParams,
    required T Function(dynamic) dataParser,
    bool includeAuth = true,
  }) async {
    try {
      final url = _buildUrl(endpoint, queryParams: queryParams);
      final headers = await _buildHeaders(includeAuth: includeAuth);

      var response = await http.get(url, headers: headers)
          .timeout(const Duration(seconds: 30), onTimeout: () {
        throw Exception('Request timed out. Is the server running at $url?');
      });

      // Handle 401 or token-expired message (some backends return 200 with error body)
      final isAuthError = _isTokenExpiredResponse(response);
      if (isAuthError && includeAuth) {
        print('⚠️ [ApiService] Token expired in get - attempting refresh');
        final refreshed = await refreshToken();
        if (refreshed) {
          final newHeaders = await _buildHeaders(includeAuth: includeAuth);
          response = await http.get(url, headers: newHeaders)
              .timeout(const Duration(seconds: 30), onTimeout: () {
            throw Exception('Request timed out. Is the server running at $url?');
          });
        } else {
          await _handleTokenExpiration();
        }
      }

      return await _handleResponse<T>(response, dataParser);
    } catch (e) {
      return ApiResponse<T>(
        success: false,
        message: 'Network error: $e',
      );
    }
  }

  /// POST request (raw response without parsing)
  /// Use this for endpoints that don't follow the standard API response format
  Future<http.Response> postRaw(
    String endpoint, {
    Map<String, dynamic>? body,
    bool includeAuth = true,
  }) async {
    final url = _buildUrl(endpoint);
    final headers = await _buildHeaders(includeAuth: includeAuth);
    final bodyStr = body != null ? jsonEncode(body) : null;
    var response = await http.post(
      url,
      headers: headers,
      body: bodyStr,
    );
    
    if (_isTokenExpiredResponse(response) && includeAuth) {
      print('⚠️ [ApiService] Token expired in postRaw - attempting refresh');
      final refreshed = await refreshToken();
      if (refreshed) {
        final newHeaders = await _buildHeaders(includeAuth: includeAuth);
        response = await http.post(
          url,
          headers: newHeaders,
          body: bodyStr,
        );
      } else {
        await _handleTokenExpiration();
      }
    }
    
    return response;
  }

  /// POST request
  Future<ApiResponse<T>> post<T>(
    String endpoint, {
    Map<String, dynamic>? body,
    required T Function(dynamic) dataParser,
    bool includeAuth = true,
  }) async {
    try {
      final url = _buildUrl(endpoint);
      final headers = await _buildHeaders(includeAuth: includeAuth);
      final bodyStr = body != null ? jsonEncode(body) : null;

      var response = await http.post(
        url,
        headers: headers,
        body: bodyStr,
      );

      // Handle 401 or token-expired message
      final isAuthError = _isTokenExpiredResponse(response);
      if (isAuthError && includeAuth) {
        print('⚠️ [ApiService] Token expired in post - attempting refresh');
        final refreshed = await refreshToken();
        if (refreshed) {
          final newHeaders = await _buildHeaders(includeAuth: includeAuth);
          response = await http.post(
            url,
            headers: newHeaders,
            body: bodyStr,
          );
        } else {
          await _handleTokenExpiration();
        }
      }

      return await _handleResponse<T>(response, dataParser);
    } catch (e) {
      return ApiResponse<T>(
        success: false,
        message: 'Network error: $e',
      );
    }
  }

  /// PUT request
  Future<ApiResponse<T>> put<T>(
    String endpoint, {
    Map<String, dynamic>? body,
    required T Function(dynamic) dataParser,
    bool includeAuth = true,
  }) async {
    try {
      final url = _buildUrl(endpoint);
      final headers = await _buildHeaders(includeAuth: includeAuth);
      final bodyStr = body != null ? jsonEncode(body) : null;

      var response = await http.put(
        url,
        headers: headers,
        body: bodyStr,
      );

      // Handle 401 with refresh
      if (response.statusCode == 401 && includeAuth) {
        final refreshed = await refreshToken();
        if (refreshed) {
          final newHeaders = await _buildHeaders(includeAuth: includeAuth);
          response = await http.put(
            url,
            headers: newHeaders,
            body: bodyStr,
          );
        }
      }

      return await _handleResponse<T>(response, dataParser);
    } catch (e) {
      return ApiResponse<T>(
        success: false,
        message: 'Network error: $e',
      );
    }
  }

  /// DELETE request
  Future<ApiResponse<T>> delete<T>(
    String endpoint, {
    T Function(dynamic)? dataParser,
    Map<String, String>? queryParams,
    bool includeAuth = true,
  }) async {
    try {
      final url = _buildUrl(endpoint, queryParams: queryParams);
      final headers = await _buildHeaders(includeAuth: includeAuth);

      var response = await http.delete(url, headers: headers);

      // Handle 401 with refresh
      if (response.statusCode == 401 && includeAuth) {
        final refreshed = await refreshToken();
        if (refreshed) {
          final newHeaders = await _buildHeaders(includeAuth: includeAuth);
          response = await http.delete(url, headers: newHeaders);
        }
      }

      // For DELETE, dataParser is optional (some endpoints return no data)
      final parser = dataParser ?? ((dynamic data) => data as T);
      return await _handleResponse<T>(response, parser);
    } catch (e) {
      return ApiResponse<T>(
        success: false,
        message: 'Network error: $e',
      );
    }
  }
}
