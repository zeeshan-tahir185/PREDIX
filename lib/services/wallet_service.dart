import 'package:flutter/foundation.dart';
import '../models/wallet_model.dart';
import '../models/prediction_market_model.dart';
import 'api_service.dart';

/// Wallet Service
class WalletService {
  final ApiService _api = ApiService();

  /// Get Wallet Status
  Future<WalletStatus> getWalletStatus() async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        '/wallet/status',
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get wallet status',
          error: response.error,
        );
      }

      return WalletStatus.fromJson(response.data!);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get wallet status error: $e');
    }
  }

  /// Get Wallet Address & QR Code
  Future<WalletAddress> getWalletAddress() async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        '/wallet/address',
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get wallet address',
          error: response.error,
        );
      }

      return WalletAddress.fromJson(response.data!);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get wallet address error: $e');
    }
  }

  /// Reveal Private Key
  /// Rate Limit: 3 requests per hour per user
  Future<PrivateKeyReveal> revealPrivateKey() async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        '/wallet/reveal-key',
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to reveal private key',
          error: response.error,
        );
      }

      return PrivateKeyReveal.fromJson(response.data!);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Reveal private key error: $e');
    }
  }

  /// Check Polymarket Authorization
  Future<AuthorizationCheck> checkAuthorization() async {
    try {
      debugPrint('🔍 [WalletService] Calling POST /wallet/check-authorization');
      final response = await _api.post<Map<String, dynamic>>(
        '/wallet/check-authorization',
        body: {},
        dataParser: (data) => data as Map<String, dynamic>,
      );

      debugPrint('🔍 [WalletService] API Response:');
      debugPrint('   - success: ${response.success}');
      debugPrint('   - message: ${response.message}');
      debugPrint('   - data is null: ${response.data == null}');
      if (response.data != null) {
        debugPrint('   - data: ${response.data}');
        debugPrint('   - data type: ${response.data.runtimeType}');
        if (response.data is Map) {
          final dataMap = response.data as Map<String, dynamic>;
          debugPrint('   - data keys: ${dataMap.keys.toList()}');
          debugPrint('   - isAuthorized value: ${dataMap['isAuthorized']}');
          debugPrint('   - isAuthorized type: ${dataMap['isAuthorized']?.runtimeType}');
          debugPrint('   - walletAddress: ${dataMap['walletAddress']}');
        }
      }

      if (!response.success || response.data == null) {
        debugPrint('❌ [WalletService] API call failed or data is null');
        throw ApiException(
          response.message ?? 'Failed to check authorization',
          error: response.error,
        );
      }

      debugPrint('🔍 [WalletService] Parsing AuthorizationCheck from JSON...');
      final authCheck = AuthorizationCheck.fromJson(response.data!);
      debugPrint('🔍 [WalletService] Parsed AuthorizationCheck:');
      debugPrint('   - walletAddress: ${authCheck.walletAddress}');
      debugPrint('   - isAuthorized: ${authCheck.isAuthorized}');
      debugPrint('   - isAuthorized type: ${authCheck.isAuthorized.runtimeType}');
      debugPrint('   - checkedAt: ${authCheck.checkedAt}');
      
      return authCheck;
    } on ApiException {
      rethrow;
    } catch (e) {
      debugPrint('❌ [WalletService] Exception in checkAuthorization(): $e');
      throw ApiException('Check authorization error: $e');
    }
  }

  /// Sync Balance from Polymarket
  /// Rate Limit: 10 requests per minute
  Future<BalanceSync> syncBalance() async {
    try {
      final response = await _api.post<Map<String, dynamic>>(
        '/wallet/sync-balance',
        body: {},
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to sync balance',
          error: response.error,
        );
      }

      return BalanceSync.fromJson(response.data!);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Sync balance error: $e');
    }
  }

  /// Request Withdrawal
  /// Rate Limit: 5 requests per 15 minutes
  Future<WithdrawalRequest> requestWithdrawal({
    required double amount,
    required String toAddress,
  }) async {
    try {
      final response = await _api.post<Map<String, dynamic>>(
        '/wallet/withdraw',
        body: {
          'amount': amount,
          'toAddress': toAddress,
        },
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to request withdrawal',
          error: response.error,
        );
      }

      return WithdrawalRequest.fromJson(response.data!);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Request withdrawal error: $e');
    }
  }

  /// Get Transaction History
  Future<PaginatedResponse<Transaction>> getTransactions({
    String? type, // "deposit" or "withdrawal"
    String? status, // "pending", "completed", "failed", "cancelled"
    int page = 1,
    int limit = 50,
  }) async {
    try {
      final queryParams = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
      };
      if (type != null) queryParams['type'] = type;
      if (status != null) queryParams['status'] = status;

      final response = await _api.get<Map<String, dynamic>>(
        '/wallet/transactions',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get transactions',
          error: response.error,
        );
      }

      final data = response.data!;
      final transactions = (data['transactions'] as List)
          .map((t) => Transaction.fromJson(t))
          .toList();
      final pagination = PaginationInfo.fromJson(data['pagination']);

      return PaginatedResponse(
        items: transactions,
        pagination: pagination,
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get transactions error: $e');
    }
  }

  /// Generate Wallet (Manual)
  /// Usually not needed - wallet is auto-generated on signup
  Future<Map<String, dynamic>> generateWallet() async {
    try {
      final response = await _api.post<Map<String, dynamic>>(
        '/wallet/generate',
        body: {},
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to generate wallet',
          error: response.error,
        );
      }

      return response.data!;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Generate wallet error: $e');
    }
  }
}

