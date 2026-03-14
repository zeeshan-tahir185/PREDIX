import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../models/referral_model.dart';
import 'api_service.dart';

/// Referral Service
class ReferralService {
  final ApiService _api = ApiService();

  /// Get Referrals
  Future<Referrals> getReferrals() async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        '/referrals',
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get referrals',
          error: response.error,
        );
      }

      return Referrals.fromJson(response.data!);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get referrals error: $e');
    }
  }

  /// Validate Referral Code
  /// Note: This endpoint doesn't follow the standard API response format
  /// It returns the data directly without wrapping in { success, data }
  Future<ReferralCodeInfo> validateReferralCode(String code) async {
    try {
      debugPrint('🔍 [ReferralService] Validating code: $code');
      
      // Use raw HTTP call since this endpoint doesn't follow standard format
      final response = await _api.getRaw(
        '/referrals/validate',
        queryParams: {'code': code},
      );

      debugPrint('🔍 [ReferralService] Raw validation response:');
      debugPrint('   - statusCode: ${response.statusCode}');
      debugPrint('   - body: ${response.body}');

      if (response.statusCode != 200) {
        throw ApiException(
          'Failed to validate referral code',
          statusCode: response.statusCode,
        );
      }

      final jsonData = jsonDecode(response.body) as Map<String, dynamic>;
      final info = ReferralCodeInfo.fromJson(jsonData);
      
      debugPrint('🔍 [ReferralService] Parsed ReferralCodeInfo:');
      debugPrint('   - valid: ${info.valid}');
      debugPrint('   - referrerName: ${info.referrerName}');
      debugPrint('   - referrerUsername: ${info.referrerUsername}');
      debugPrint('   - estimatedReward: ${info.estimatedReward}');

      return info;
    } on ApiException {
      rethrow;
    } catch (e) {
      debugPrint('❌ [ReferralService] Validation error: $e');
      throw ApiException('Validate referral code error: $e');
    }
  }

  /// Apply Referral Code
  /// Note: This endpoint might not follow the standard API response format
  Future<ReferralCodeResult> applyReferralCode(String code) async {
    try {
      debugPrint('🔍 [ReferralService] Applying code: $code');
      
      // Use raw HTTP call since this endpoint might not follow standard format
      final response = await _api.postRaw(
        '/referrals/apply',
        body: {'code': code},
      );

      debugPrint('🔍 [ReferralService] Apply response:');
      debugPrint('   - statusCode: ${response.statusCode}');
      debugPrint('   - body: ${response.body}');

      if (response.statusCode != 200) {
        final jsonData = jsonDecode(response.body) as Map<String, dynamic>;
        throw ApiException(
          jsonData['message'] ?? 'Failed to apply referral code',
          statusCode: response.statusCode,
        );
      }

      final jsonData = jsonDecode(response.body) as Map<String, dynamic>;
      final result = ReferralCodeResult.fromJson(jsonData);
      
      debugPrint('🔍 [ReferralService] Parsed ReferralCodeResult:');
      debugPrint('   - success: ${result.success}');
      debugPrint('   - message: ${result.message}');
      debugPrint('   - reward: ${result.reward}');
      debugPrint('   - referrerName: ${result.referrerName}');

      return result;
    } on ApiException {
      rethrow;
    } catch (e) {
      debugPrint('❌ [ReferralService] Apply error: $e');
      throw ApiException('Apply referral code error: $e');
    }
  }

  /// Check Referral Status
  Future<bool> hasAppliedReferralCode() async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        '/referrals/status',
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        return false;
      }

      return response.data!['hasAppliedCode'] ?? false;
    } catch (e) {
      return false;
    }
  }
}

