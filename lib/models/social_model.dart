import '../core/constants/app_constants.dart';

/// User for following/leaderboard
class SocialUser {
  final String? id;
  final String? name;
  final String? username;
  final String? handle;
  final String? imagePath;
  final String? avatarPath;
  final int? rank;
  final String? rankString;
  final String? profit;
  final String? pnlFormatted;
  final double? pnl;
  final double? pnlValue;
  final double? volume;
  final int? trades;
  final double? winRate;
  final String? polymarketAddress;
  final String? polymarketUserName;
  final String? xUsername;
  final bool? verifiedBadge;
  final bool? isInOurDatabase;
  final double? realizedPnL;
  final double? unrealizedPnL;

  SocialUser({
    this.id,
    this.name,
    this.username,
    this.handle,
    this.imagePath,
    this.avatarPath,
    this.rank,
    this.rankString,
    this.profit,
    this.pnlFormatted,
    this.pnl,
    this.pnlValue,
    this.volume,
    this.trades,
    this.winRate,
    this.polymarketAddress,
    this.polymarketUserName,
    this.xUsername,
    this.verifiedBadge,
    this.isInOurDatabase,
    this.realizedPnL,
    this.unrealizedPnL,
  });

  factory SocialUser.fromJson(Map<String, dynamic> json) {
    // Handle rank as both string and int
    int? rankInt;
    String? rankStr;
    if (json['rank'] != null) {
      if (json['rank'] is String) {
        rankStr = json['rank'];
        rankInt = int.tryParse(json['rank']);
      } else {
        rankInt = json['rank'] is int ? json['rank'] : json['rank']?.toInt();
        rankStr = rankInt?.toString();
      }
    }

    // Debug logging for profit fields (only log once per user to avoid spam)
    final hasProfitData = json['profit'] != null || 
                          json['pnlFormatted'] != null || 
                          json['pnl'] != null || 
                          json['pnlValue'] != null ||
                          json['realizedPnL'] != null ||
                          json['unrealizedPnL'] != null;
    
    if (!hasProfitData) {
      print('⚠️ [SocialUser] No profit data found for user: ${json['username'] ?? json['name'] ?? json['id']}');
      print('   Available fields: ${json.keys.toList()}');
    }

    return SocialUser(
      id: json['id'] ?? json['_id'],
      name: json['name'],
      username: json['username'],
      handle: json['handle'],
      imagePath: json['imagePath'],
      avatarPath: json['avatarPath'],
      rank: rankInt,
      rankString: rankStr,
      profit: json['profit'],
      pnlFormatted: json['pnlFormatted'],
      pnl: json['pnl']?.toDouble(),
      pnlValue: json['pnlValue']?.toDouble(),
      volume: json['volume']?.toDouble(),
      trades: json['trades'] is int ? json['trades'] : json['trades']?.toInt(),
      winRate: json['winRate']?.toDouble(),
      polymarketAddress: json['polymarketAddress'],
      polymarketUserName: json['polymarketUserName'],
      xUsername: json['xUsername'],
      verifiedBadge: json['verifiedBadge'],
      isInOurDatabase: json['isInOurDatabase'],
      realizedPnL: json['realizedPnL']?.toDouble(),
      unrealizedPnL: json['unrealizedPnL']?.toDouble(),
    );
  }

  /// Parse a leaderboard item from Polymarket data-api (rank, proxyWallet, userName, vol, pnl, etc.)
  factory SocialUser.fromPolymarketLeaderboardJson(Map<String, dynamic> json) {
    int? rankInt;
    String? rankStr;
    if (json['rank'] != null) {
      if (json['rank'] is String) {
        rankStr = json['rank'];
        rankInt = int.tryParse(json['rank']);
      } else {
        rankInt = json['rank'] is int ? json['rank'] : json['rank']?.toInt();
        rankStr = rankInt?.toString();
      }
    }
    final proxyWallet = json['proxyWallet'] as String?;
    final userName = json['userName'] as String?;
    final pnl = (json['pnl'] as num?)?.toDouble();
    final vol = (json['vol'] as num?)?.toDouble();
    return SocialUser(
      id: proxyWallet,
      polymarketAddress: proxyWallet,
      polymarketUserName: userName,
      username: userName,
      name: userName,
      rank: rankInt,
      rankString: rankStr,
      pnl: pnl,
      pnlValue: pnl,
      volume: vol,
      xUsername: json['xUsername'] as String?,
      verifiedBadge: json['verifiedBadge'] as bool?,
      imagePath: json['profileImage'] as String?,
      avatarPath: json['profileImage'] as String?,
    );
  }

  // Get display name (prefer name, then handle, username, or polymarketUserName)
  String get displayName {
    // Prefer name if it exists and is not a wallet address (ID)
    if (name != null && name!.isNotEmpty) {
      // Check if name is a wallet address (starts with 0x and is 42 chars)
      final isWalletAddress = name!.startsWith('0x') && name!.length == 42;
      if (!isWalletAddress) {
        return name!;
      }
    }
    // For Polymarket users, use polymarketUserName if available
    if (polymarketUserName != null && polymarketUserName!.isNotEmpty) {
      return polymarketUserName!;
    }
    // Fall back to handle, username, or unknown
    return handle ?? username ?? 'Unknown';
  }

  // Get display username (with @ prefix if needed)
  String get displayUsername {
    if (username != null) {
      return username!.startsWith('@') ? username! : '@$username';
    }
    if (handle != null) {
      return handle!.startsWith('@') ? handle! : '@$handle';
    }
    return '@unknown';
  }

  // Get avatar URL/path for display. Prefer URL-like avatarPath/imagePath; caller will run buildImageUrl.
  String? get avatarUrl => avatarPath ?? imagePath;

  // Get PnL formatted string
  String get pnlDisplay {
    // First try formatted fields
    if (pnlFormatted != null && pnlFormatted!.isNotEmpty && pnlFormatted != r'+$0.00') {
      return pnlFormatted!;
    }
    if (profit != null && profit!.isNotEmpty && profit != r'+$0.00') {
      return profit!;
    }
    
    // Try numeric fields (pnl, pnlValue) - use K/M for large values
    if (pnl != null && pnl != 0.0) {
      return pnl! >= 0 ? '+' + AppConstants.formatCompactCurrency(pnl!) : AppConstants.formatCompactCurrency(pnl!);
    }
    if (pnlValue != null && pnlValue != 0.0) {
      return pnlValue! >= 0 ? '+' + AppConstants.formatCompactCurrency(pnlValue!) : AppConstants.formatCompactCurrency(pnlValue!);
    }
    
    // Calculate from realizedPnL and unrealizedPnL if available
    final totalPnL = (realizedPnL ?? 0.0) + (unrealizedPnL ?? 0.0);
    if (totalPnL != 0.0) {
      return totalPnL >= 0 ? '+' + AppConstants.formatCompactCurrency(totalPnL) : AppConstants.formatCompactCurrency(totalPnL);
    }
    
    // Fallback to default
    return r'+$0.00';
  }

  /// Create a copy of this SocialUser with updated fields
  SocialUser copyWith({
    String? id,
    String? name,
    String? username,
    String? handle,
    String? imagePath,
    String? avatarPath,
    int? rank,
    String? rankString,
    String? profit,
    String? pnlFormatted,
    double? pnl,
    double? pnlValue,
    double? volume,
    int? trades,
    double? winRate,
    String? polymarketAddress,
    String? polymarketUserName,
    String? xUsername,
    bool? verifiedBadge,
    bool? isInOurDatabase,
    double? realizedPnL,
    double? unrealizedPnL,
  }) {
    return SocialUser(
      id: id ?? this.id,
      name: name ?? this.name,
      username: username ?? this.username,
      handle: handle ?? this.handle,
      imagePath: imagePath ?? this.imagePath,
      avatarPath: avatarPath ?? this.avatarPath,
      rank: rank ?? this.rank,
      rankString: rankString ?? this.rankString,
      profit: profit ?? this.profit,
      pnlFormatted: pnlFormatted ?? this.pnlFormatted,
      pnl: pnl ?? this.pnl,
      pnlValue: pnlValue ?? this.pnlValue,
      volume: volume ?? this.volume,
      trades: trades ?? this.trades,
      winRate: winRate ?? this.winRate,
      polymarketAddress: polymarketAddress ?? this.polymarketAddress,
      polymarketUserName: polymarketUserName ?? this.polymarketUserName,
      xUsername: xUsername ?? this.xUsername,
      verifiedBadge: verifiedBadge ?? this.verifiedBadge,
      isInOurDatabase: isInOurDatabase ?? this.isInOurDatabase,
      realizedPnL: realizedPnL ?? this.realizedPnL,
      unrealizedPnL: unrealizedPnL ?? this.unrealizedPnL,
    );
  }
}

/// Leaderboard response
class LeaderboardResponse {
  final String type;
  final String? timeFilter;
  final List<SocialUser> users;
  final UserRank? userRank; // Only for Friends type

  LeaderboardResponse({
    required this.type,
    this.timeFilter,
    required this.users,
    this.userRank,
  });

  factory LeaderboardResponse.fromJson(Map<String, dynamic> json) {
    return LeaderboardResponse(
      type: json['type'] ?? 'All',
      timeFilter: json['timeFilter'],
      users: (json['users'] as List? ?? [])
          .map((u) => SocialUser.fromJson(u as Map<String, dynamic>))
          .toList(),
      userRank: json['userRank'] != null 
          ? UserRank.fromJson(json['userRank'] as Map<String, dynamic>)
          : null,
    );
  }

  /// Build from Polymarket data-api leaderboard array (list of rank/proxyWallet/userName/vol/pnl/etc.)
  factory LeaderboardResponse.fromPolymarketLeaderboardArray(
    List<dynamic> list, {
    String timeFilter = 'DAY',
  }) {
    final users = list
        .map((e) => SocialUser.fromPolymarketLeaderboardJson(e as Map<String, dynamic>))
        .toList();
    return LeaderboardResponse(
      type: 'All',
      timeFilter: timeFilter,
      users: users,
      userRank: null,
    );
  }

  // Get top 3 users for podium (if available)
  List<SocialUser> get podium {
    if (users.length >= 3) {
      return users.take(3).toList();
    }
    return users;
  }

  // Get remaining users (rank 4+)
  List<SocialUser> get remainingUsers {
    if (users.length > 3) {
      return users.skip(3).toList();
    }
    return [];
  }
}

/// User rank information (for Friends leaderboard)
class UserRank {
  final int rank;
  final String pnl;

  UserRank({
    required this.rank,
    required this.pnl,
  });

  factory UserRank.fromJson(Map<String, dynamic> json) {
    return UserRank(
      rank: json['rank'] is int ? json['rank'] : int.tryParse(json['rank'].toString()) ?? 0,
      pnl: json['pnl'] ?? r'+$0.00',
    );
  }
}

