import 'prediction_market_model.dart';

/// Feed Item model
class FeedItem {
  final String id;
  final String type; // Always 'trade'
  final String userName;
  final String userImage;
  final String? polymarketAddress; // Polymarket wallet address
  final String action; // "bought" or "sold"
  final String amount; // Formatted string like "$50.00"
  final String timeAgo; // Human-readable like "2h ago"
  final String marketQuestion;
  final String price; // Formatted string like "$0.65"
  final String value; // Formatted string like "$50.00"
  final String shares; // String number
  final bool isProfit;
  final String? postText; // Optional main post/caption text
  final String? profitDisplay; // e.g. "+$200" for display above value

  FeedItem({
    required this.id,
    required this.type,
    required this.userName,
    required this.userImage,
    this.polymarketAddress,
    required this.action,
    required this.amount,
    required this.timeAgo,
    required this.marketQuestion,
    required this.price,
    required this.value,
    required this.shares,
    required this.isProfit,
    this.postText,
    this.profitDisplay,
  });

  factory FeedItem.fromJson(Map<String, dynamic> json) {
    return FeedItem(
      id: json['id'] ?? json['_id'] ?? '',
      type: json['type'] ?? 'trade',
      userName: json['userName'] ?? '',
      userImage: json['userImage'] ?? '',
      polymarketAddress: json['polymarketAddress'],
      action: json['action'] ?? '',
      amount: json['amount'] ?? '',
      timeAgo: json['timeAgo'] ?? '',
      marketQuestion: json['marketQuestion'] ?? '',
      price: json['price'] ?? '',
      value: json['value'] ?? '',
      shares: json['shares']?.toString() ?? '0',
      isProfit: json['isProfit'] ?? false,
      postText: (json['postText'] ?? json['comment'] ?? json['body'] ?? json['description'] ?? json['message'] ?? json['text']) as String?,
      profitDisplay: json['profitDisplay'] as String?,
    );
  }

  /// Parse feed item from GET /feed/trending response (data.feed[] shape).
  factory FeedItem.fromTrendingJson(Map<String, dynamic> json) {
    final timestamp = (json['timestamp'] as num?)?.toInt() ?? 0;
    final usdcSize = (json['usdcSize'] as num?)?.toDouble() ?? (json['size'] as num?)?.toDouble() ?? 0.0;
    final size = (json['size'] as num?)?.toDouble() ?? 0.0;
    final price = (json['price'] as num?)?.toDouble() ?? 0.0;
    final user = json['user'] as Map<String, dynamic>?;
    final pnl = (user != null ? (user['pnl'] as num?)?.toDouble() : null) ?? 0.0;

    final userName = (json['name'] ?? json['pseudonym'] ?? user?['userName'] ?? '').toString();
    final userImage = (json['profileImageOptimized'] ?? json['profileImage'] ?? user?['profileImage'] ?? json['icon'] ?? '').toString();
    final typeStr = (json['type'] ?? 'REDEEM') as String;
    final actionStr = typeStr == 'REDEEM' ? 'redeemed' : typeStr.toLowerCase();

    return FeedItem(
      id: (json['transactionHash'] ?? '${json['conditionId']}_$timestamp') as String,
      type: typeStr,
      userName: userName.isNotEmpty ? userName : 'Unknown',
      userImage: userImage,
      polymarketAddress: json['proxyWallet'] as String?,
      action: actionStr,
      amount: _formatDollar(usdcSize),
      timeAgo: _timeAgoFromTimestamp(timestamp),
      marketQuestion: (json['title'] ?? '').toString(),
      price: price > 0 ? _formatDollar(price) : '\$0.00',
      value: _formatDollar(usdcSize),
      shares: size >= 1 ? size.toStringAsFixed(0) : size.toStringAsFixed(2),
      isProfit: pnl >= 0,
      postText: (json['postText'] ?? json['comment'] ?? json['body'] ?? json['description'] ?? json['message'] ?? json['text'] ?? json['outcome']) as String?,
      profitDisplay: pnl != 0 ? (pnl >= 0 ? '+${_formatDollar(pnl)}' : _formatDollar(pnl)) : null,
    );
  }

  static String _formatDollar(double v) {
    if (v >= 1000) {
      final s = v.toStringAsFixed(0);
      final withCommas = s.replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (Match m) => '${m[1]},',
      );
      return '\$$withCommas';
    }
    return '\$${v.toStringAsFixed(2)}';
  }

  static String _timeAgoFromTimestamp(int unixSeconds) {
    if (unixSeconds <= 0) return '';
    final then = DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000);
    final now = DateTime.now();
    final diff = now.difference(then);
    if (diff.inDays > 365) return '${(diff.inDays / 365).floor()}y ago';
    if (diff.inDays >= 30) return '${(diff.inDays / 30).floor()}mo ago';
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }

  // Helper getters
  bool get isTrade => type == 'trade';
  bool get isBought => action == 'bought';
  bool get isSold => action == 'sold';
}

/// Feed Response model
class FeedResponse {
  final List<FeedItem> feedItems;
  final PaginationInfo pagination;
  final String source; // 'polymarket' or 'local'
  final bool? cached;

  FeedResponse({
    required this.feedItems,
    required this.pagination,
    required this.source,
    this.cached,
  });

  factory FeedResponse.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>;
    return FeedResponse(
      feedItems: (data['feedItems'] as List<dynamic>)
          .map((item) => FeedItem.fromJson(item as Map<String, dynamic>))
          .toList(),
      pagination: PaginationInfo.fromJson(data['pagination'] as Map<String, dynamic>),
      source: data['source'] as String,
      cached: json['cached'] as bool?, // Optional field, may not be present
    );
  }

  /// Parse response from GET /feed/trending (success, data.feed).
  factory FeedResponse.fromTrendingJson(Map<String, dynamic> json, {int page = 1, int limit = 40}) {
    final data = json['data'] as Map<String, dynamic>? ?? {};
    final feedList = data['feed'] as List<dynamic>? ?? [];
    final feedItems = feedList
        .map((item) => FeedItem.fromTrendingJson(item as Map<String, dynamic>))
        .toList();

    final paginationData = data['pagination'] as Map<String, dynamic>?;
    final pagination = paginationData != null
        ? PaginationInfo.fromJson(paginationData)
        : PaginationInfo(
            page: page,
            limit: limit,
            total: feedItems.length,
            totalPages: feedList.length >= limit ? page + 1 : page,
            pages: null,
          );

    return FeedResponse(
      feedItems: feedItems,
      pagination: pagination,
      source: 'trending',
      cached: json['cached'] as bool?,
    );
  }
}

