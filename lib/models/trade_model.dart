import '../core/constants/app_constants.dart';

/// Order model
class Order {
  final String id;
  final String marketId;
  final String? outcomeId;
  final String orderType; // "market" or "limit"
  final String orderSide; // "buy" or "sell"
  final bool isYes;
  final double? amount;
  final int? limitPrice;
  final double? shares; // Changed from int to double for small positions
  final DateTime? expirationDate;
  final String status; // "pending", "completed", "cancelled", "failed"
  final DateTime createdAt;

  Order({
    required this.id,
    required this.marketId,
    this.outcomeId,
    required this.orderType,
    required this.orderSide,
    required this.isYes,
    this.amount,
    this.limitPrice,
    this.shares,
    this.expirationDate,
    required this.status,
    required this.createdAt,
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: json['id'] ?? json['_id'] ?? '',
      marketId: json['marketId'] ?? '',
      outcomeId: json['outcomeId'],
      orderType: json['orderType'] ?? '',
      orderSide: json['orderSide'] ?? '',
      isYes: json['isYes'] ?? false,
      amount: json['amount']?.toDouble(),
      limitPrice: json['limitPrice']?.toInt(),
      shares: json['shares']?.toDouble(), // Changed from toInt() to toDouble()
      expirationDate: json['expirationDate'] != null
          ? DateTime.parse(json['expirationDate'])
          : null,
      status: json['status'] ?? 'pending',
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
    );
  }
}

/// Balance model
class Balance {
  final double balance;
  final String currency;

  Balance({
    required this.balance,
    this.currency = 'USDC',
  });

  factory Balance.fromJson(Map<String, dynamic> json) {
    return Balance(
      balance: (json['balance'] ?? 0).toDouble(),
      currency: json['currency'] ?? 'USDC',
    );
  }
}

/// Position model
class Position {
  final String id;
  final String title;
  final String price; // Formatted string like "$0.65"
  final String value; // Formatted string like "$100.00"
  final String shares; // Shares as string (e.g., "0.0010")
  final String change; // Formatted string like "5.2 %"
  final bool isProfit;
  final String? iconPath;
  final String marketId;
  final String? polymarketId; // Polymarket ID (preferred for trading)

  Position({
    required this.id,
    required this.title,
    required this.price,
    required this.value,
    required this.shares,
    required this.change,
    required this.isProfit,
    this.iconPath,
    required this.marketId,
    this.polymarketId,
  });

  factory Position.fromJson(Map<String, dynamic> json) {
    return Position(
      id: json['id'] ?? json['_id'] ?? '',
      title: json['title'] ?? '',
      price: json['price'] ?? '',
      value: json['value'] ?? '',
      shares: json['shares']?.toString() ?? '0',
      change: json['change'] ?? '',
      isProfit: json['isProfit'] ?? false,
      iconPath: json['iconPath'],
      marketId: json['marketId'] ?? '',
      polymarketId: json['polymarketId']?.toString(),
    );
  }

  /// Parse position from Polymarket gamma-api GET /positions response.
  /// Uses AppConstants.formatCompactCurrency for consistent display ($1.2K, $3.5M, no space).
  static String _formatDollar(num? n) {
    if (n == null) return '\$0.00';
    return AppConstants.formatCompactCurrency(n.toDouble());
  }

  /// Format share count for display: compact (1.25K) when large, else sensible decimals.
  static String _formatShares(num? n) {
    if (n == null || n == 0) return '0';
    final v = n.toDouble();
    final abs = v.abs();
    if (abs >= 1e3) return AppConstants.formatCompact(abs, maxDecimals: 2);
    if (abs >= 1) return v == v.truncateToDouble() ? v.toInt().toString() : v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
    if (abs < 0.0001 && abs > 0) return v.toStringAsFixed(6);
    return v.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  factory Position.fromGammaPositionJson(Map<String, dynamic> json) {
    final conditionId = json['conditionId'] as String? ?? '';
    final asset = json['asset'] as String? ?? '';
    final id = conditionId.isNotEmpty ? '$conditionId${asset.isNotEmpty ? '_$asset' : ''}' : asset;
    final curPrice = (json['curPrice'] as num?)?.toDouble();
    final avgPrice = (json['avgPrice'] as num?)?.toDouble();
    final priceVal = curPrice ?? avgPrice ?? 0.0;
    final currentValue = (json['currentValue'] as num?)?.toDouble();
    final cashPnl = (json['cashPnl'] as num?)?.toDouble() ?? 0.0;
    final percentPnl = (json['percentPnl'] as num?)?.toDouble();
    final size = (json['size'] as num?)?.toDouble();
    String changeStr = '';
    if (percentPnl != null) {
      final sign = percentPnl >= 0 ? '+' : '';
      changeStr = '$sign${percentPnl.toStringAsFixed(1)} %';
    }
    return Position(
      id: id.isNotEmpty ? id : DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? '',
      price: _formatDollar(priceVal),
      value: _formatDollar(currentValue),
      shares: _formatShares(size),
      change: changeStr,
      isProfit: cashPnl >= 0,
      iconPath: json['icon'] as String?,
      marketId: conditionId,
      polymarketId: conditionId.isNotEmpty ? conditionId : null,
    );
  }

  /// Parse closed position from Polymarket data-api GET /closed-positions response.
  /// Response has: avgPrice, totalBought, realizedPnl, curPrice, title, icon (no size/currentValue/cashPnl/percentPnl).
  factory Position.fromClosedPositionJson(Map<String, dynamic> json) {
    final conditionId = json['conditionId'] as String? ?? '';
    final asset = json['asset'] as String? ?? '';
    final id = conditionId.isNotEmpty ? '$conditionId${asset.isNotEmpty ? '_$asset' : ''}' : asset;
    final avgPrice = (json['avgPrice'] as num?)?.toDouble();
    final totalBought = (json['totalBought'] as num?)?.toDouble() ?? 0.0;
    final realizedPnl = (json['realizedPnl'] as num?)?.toDouble() ?? 0.0;
    final curPrice = (json['curPrice'] as num?)?.toDouble();
    final priceVal = curPrice ?? avgPrice ?? 0.0;
    // Value = total invested (totalBought); for closed we show that or realized result
    final valueDisplay = totalBought;
    // Percent change from cost: (realizedPnl / totalBought) * 100 when totalBought != 0
    String changeStr = '';
    if (totalBought != 0) {
      final percent = (realizedPnl / totalBought) * 100;
      final sign = percent >= 0 ? '+' : '';
      changeStr = '$sign${percent.toStringAsFixed(1)} %';
    } else if (realizedPnl != 0) {
      final sign = realizedPnl >= 0 ? '+' : '';
      changeStr = '$sign${realizedPnl.toStringAsFixed(1)} %';
    }
    return Position(
      id: id.isNotEmpty ? id : DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title'] as String? ?? '',
      price: _formatDollar(priceVal),
      value: _formatDollar(valueDisplay),
      shares: totalBought > 0 ? _formatShares(totalBought) : '—',
      change: changeStr,
      isProfit: realizedPnl >= 0,
      iconPath: json['icon'] as String?,
      marketId: conditionId,
      polymarketId: conditionId.isNotEmpty ? conditionId : null,
    );
  }
}

