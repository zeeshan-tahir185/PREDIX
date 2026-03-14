import '../models/trade_model.dart';
import 'api_service.dart';

/// Trading Service
class TradeService {
  final ApiService _api = ApiService();

  /// Create Order (Buy/Sell)
  /// marketId can be Polymarket ID (number/string) or MongoDB ObjectId (string)
  Future<Order> createOrder({
    required String marketId,
    String? outcomeId,
    String? tokenId,
    List<String>? clobTokenIds,
    double? yesPrice,
    double? bidPrice,
    double? askPrice,
    String? tickSize,
    bool? negRisk,
    required String orderType, // "market" or "limit"
    required String orderSide, // "buy" or "sell"
    required bool isYes,
    double? amount,
    int? limitPrice, // 1-99 for limit orders
    double? shares, // Changed from int to double for small positions
    bool? expirationEnabled,
    String? expirationType, // "untilCancelled", "endOfDay", or "custom"
    DateTime? expirationDate,
  }) async {
    try {
      // Try to parse as number if it's a numeric string (Polymarket ID)
      // Otherwise send as string (could be MongoDB ObjectId or string Polymarket ID)
      dynamic marketIdValue = marketId;
      final numericId = int.tryParse(marketId);
      if (numericId != null) {
        // It's a numeric Polymarket ID, send as number
        marketIdValue = numericId;
      }
      // Otherwise keep as string (MongoDB ObjectId or string Polymarket ID)
      
      final body = <String, dynamic>{
        'marketId': marketIdValue,
        if (tokenId != null && tokenId.isNotEmpty) 'tokenId': tokenId,
        if (clobTokenIds != null && clobTokenIds.isNotEmpty) 'clobTokenIds': clobTokenIds,
        if (yesPrice != null) 'yesPrice': yesPrice,
        if (bidPrice != null) 'bidPrice': bidPrice,
        if (askPrice != null) 'askPrice': askPrice,
        if (tickSize != null && tickSize.isNotEmpty) 'tickSize': tickSize,
        if (negRisk != null) 'negRisk': negRisk,
        'orderType': orderType,
        'orderSide': orderSide,
        'isYes': isYes,
      };

      if (outcomeId != null) body['outcomeId'] = outcomeId;
      // Only include amount if it's > 0 (don't send 0 values)
      if (amount != null && amount > 0) body['amount'] = amount;
      if (limitPrice != null) body['limitPrice'] = limitPrice;
      // Only include shares if it's > 0 (don't send 0 values)
      if (shares != null && shares > 0) body['shares'] = shares;
      
      // Expiration handling
      if (expirationEnabled == true) {
        body['expirationEnabled'] = true;
        if (expirationType != null) {
          body['expirationType'] = expirationType;
        }
        if (expirationDate != null) {
          body['expirationDate'] = expirationDate.toIso8601String();
        }
      }

      final response = await _api.post<Map<String, dynamic>>(
        '/trades/orders',
        body: body,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        // Extract status code from error map if available
        final statusCode = response.error?['statusCode'] as int?;
        throw ApiException(
          response.message ?? 'Failed to create order',
          error: response.error,
          statusCode: statusCode,
        );
      }

      return Order.fromJson(response.data!['order']);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Create order error: $e');
    }
  }

  /// Get User Balance
  Future<Balance> getBalance() async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        '/trades/balance',
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get balance',
          error: response.error,
        );
      }

      return Balance.fromJson(response.data!);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get balance error: $e');
    }
  }
}

