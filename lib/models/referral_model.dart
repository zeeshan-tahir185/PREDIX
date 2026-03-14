/// Referral User model
class ReferralUser {
  final String id;
  final String? name;
  final String? username;
  final String? imagePath;
  final String reward; // Formatted string like "+$10.00"

  ReferralUser({
    required this.id,
    this.name,
    this.username,
    this.imagePath,
    required this.reward,
  });

  factory ReferralUser.fromJson(Map<String, dynamic> json) {
    return ReferralUser(
      id: json['id'] ?? json['_id'] ?? '',
      name: json['name'],
      username: json['username'],
      imagePath: json['imagePath'],
      reward: json['reward'] ?? '',
    );
  }
}

/// Referrals model
class Referrals {
  final String totalEarned; // Formatted string
  final String earnedLast7d; // Formatted string
  final int friendsReferred;
  final String referralLink;
  final String? referralCode; // User's own referral code
  final List<ReferralUser> referrals;

  Referrals({
    required this.totalEarned,
    required this.earnedLast7d,
    required this.friendsReferred,
    required this.referralLink,
    this.referralCode,
    required this.referrals,
  });

  factory Referrals.fromJson(Map<String, dynamic> json) {
    // Try to get referralLink from API, or construct it from referralCode
    String referralLink = json['referralLink'] ?? '';
    final String? referralCode = json['referralCode'];
    
    // If no referralLink but we have a code, construct the link
    if (referralLink.isEmpty && referralCode != null && referralCode.isNotEmpty) {
      referralLink = 'https://predix.family/r/$referralCode';
    }
    
    // Ensure referralLink has https:// protocol
    if (referralLink.isNotEmpty && !referralLink.startsWith('http://') && !referralLink.startsWith('https://')) {
      referralLink = 'https://$referralLink';
    }
    
    // Extract referral code from link if not provided separately
    String? extractedCode = referralCode;
    if (extractedCode == null && referralLink.isNotEmpty) {
      final uri = Uri.tryParse(referralLink);
      if (uri != null && uri.pathSegments.length >= 2 && uri.pathSegments[uri.pathSegments.length - 2] == 'r') {
        extractedCode = uri.pathSegments.last;
      }
    }
    
    return Referrals(
      totalEarned: json['totalEarned'] ?? '0.00',
      earnedLast7d: json['earnedLast7d'] ?? '0.00',
      friendsReferred: json['friendsReferred'] ?? 0,
      referralLink: referralLink,
      referralCode: extractedCode,
      referrals: (json['referrals'] as List? ?? [])
          .map((r) => ReferralUser.fromJson(r))
          .toList(),
    );
  }
}

/// Referral Code Info model (for validation)
class ReferralCodeInfo {
  final bool valid;
  final String? referrerName;
  final String? referrerUsername;
  final String? referrerImage;
  final String? estimatedReward;

  ReferralCodeInfo({
    required this.valid,
    this.referrerName,
    this.referrerUsername,
    this.referrerImage,
    this.estimatedReward,
  });

  factory ReferralCodeInfo.fromJson(Map<String, dynamic> json) {
    final referrer = json['referrer'] as Map<String, dynamic>?;
    return ReferralCodeInfo(
      valid: json['valid'] ?? false,
      referrerName: referrer?['name'],
      referrerUsername: referrer?['username'],
      referrerImage: referrer?['profileImage'],
      estimatedReward: json['estimatedReward'],
    );
  }
}

/// Referral Code Result model (for application)
class ReferralCodeResult {
  final bool success;
  final String message;
  final String? reward;
  final String? referrerName;

  ReferralCodeResult({
    required this.success,
    required this.message,
    this.reward,
    this.referrerName,
  });

  factory ReferralCodeResult.fromJson(Map<String, dynamic> json) {
    return ReferralCodeResult(
      success: json['success'] ?? false,
      message: json['message'] ?? '',
      reward: json['reward'],
      referrerName: json['referrerName'],
    );
  }
}
