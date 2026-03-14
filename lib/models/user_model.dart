/// User model matching API response structure
class UserModel {
  final String id;
  final String email;
  final String? name;
  final String? username;
  final String? handle;
  final String? avatarUrl;
  final String? avatarPath;
  final String? bio;
  final double? balance;
  final String? profit;
  final String? trades;
  final String? followers;
  final String? following;
  final List<double>? chartData;
  final DateTime? createdAt;

  // Getter for backward compatibility
  String? get imagePath => avatarPath;

  UserModel({
    required this.id,
    required this.email,
    this.name,
    this.username,
    this.handle,
    this.avatarUrl,
    this.avatarPath,
    this.bio,
    this.balance,
    this.profit,
    this.trades,
    this.followers,
    this.following,
    this.chartData,
    this.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] ?? json['_id'] ?? '',
      email: json['email'] ?? '',
      name: json['name'],
      username: json['username'],
      handle: json['handle'],
      avatarUrl: json['avatarUrl'],
      avatarPath: json['avatarPath'] ?? json['imagePath'],
      bio: json['bio'],
      balance: json['balance'] != null
          ? (json['balance'] is String
              ? double.tryParse(json['balance'].replaceAll('\$', '').replaceAll(',', ''))
              : json['balance']?.toDouble())
          : null,
      profit: json['profit'],
      trades: json['trades']?.toString(),
      followers: json['followers']?.toString(),
      following: json['following']?.toString(),
      chartData: json['chartData'] != null
          ? List<double>.from(json['chartData'].map((x) => x.toDouble()))
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : null,
    );
  }

  /// Parse public profile from Polymarket gamma-api (GET public-profile?address=...).
  /// Response: proxyWallet, name, pseudonym, displayUsernamePublic, verifiedBadge, users, createdAt.
  /// Note: Gamma public-profile does not include followers/following/trades - these need separate API calls.
  factory UserModel.fromGammaPublicProfileJson(Map<String, dynamic> json) {
    final proxyWallet = json['proxyWallet'] as String? ?? '';
    final name = json['name'] as String?;
    final pseudonym = json['pseudonym'] as String?;
    final bio = json['bio'] as String?;
    final profileImage = json['profileImage'] as String?;
    
    // Check if there are any stats in nested structures (users array, etc.)
    // Gamma doesn't provide followers/following/trades in public-profile, but log what we get
    print('🔍 [UserModel] Parsing Gamma profile - checking for stats fields...');
    print('   Available keys: ${json.keys.toList()}');
    if (json['users'] != null && json['users'] is List) {
      final users = json['users'] as List;
      print('   users array length: ${users.length}');
      if (users.isNotEmpty && users[0] is Map) {
        print('   First user keys: ${(users[0] as Map<String, dynamic>).keys.toList()}');
      }
    }
    
    return UserModel(
      id: proxyWallet,
      email: '',
      name: name ?? pseudonym,
      username: name ?? pseudonym,
      handle: pseudonym ?? name,
      avatarUrl: profileImage,
      avatarPath: profileImage,
      bio: bio,
      balance: null,
      profit: null,
      trades: null, // Gamma public-profile doesn't provide this - need separate /trades endpoint
      followers: null, // Gamma public-profile doesn't provide this - Polymarket may not expose via API
      following: null, // Gamma public-profile doesn't provide this - Polymarket may not expose via API
      chartData: null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'name': name,
      'username': username,
      'handle': handle,
      'avatarUrl': avatarUrl,
      'avatarPath': avatarPath,
      'bio': bio,
      'balance': balance,
      'profit': profit,
      'trades': trades,
      'followers': followers,
      'following': following,
      'chartData': chartData,
      'createdAt': createdAt?.toIso8601String(),
    };
  }

  UserModel copyWith({
    String? id,
    String? email,
    String? name,
    String? username,
    String? handle,
    String? avatarUrl,
    String? avatarPath,
    String? bio,
    double? balance,
    String? profit,
    String? trades,
    String? followers,
    String? following,
    List<double>? chartData,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      name: name ?? this.name,
      username: username ?? this.username,
      handle: handle ?? this.handle,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      avatarPath: avatarPath ?? this.avatarPath,
      bio: bio ?? this.bio,
      balance: balance ?? this.balance,
      profit: profit ?? this.profit,
      trades: trades ?? this.trades,
      followers: followers ?? this.followers,
      following: following ?? this.following,
      chartData: chartData ?? this.chartData,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

/// Authentication response model
class AuthResponse {
  final UserModel user;
  final String token;
  final String? refreshToken;

  AuthResponse({
    required this.user,
    required this.token,
    this.refreshToken,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    return AuthResponse(
      user: UserModel.fromJson(json['user']),
      token: json['token'] ?? '',
      refreshToken: json['refreshToken'],
    );
  }
}
