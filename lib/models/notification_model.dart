/// Notification Settings model
class NotificationSettings {
  final bool enabledNotifications;
  final bool priceAlerts;
  final bool newFollowers;
  final bool followingActivity;
  final bool announcements;

  NotificationSettings({
    required this.enabledNotifications,
    required this.priceAlerts,
    required this.newFollowers,
    required this.followingActivity,
    required this.announcements,
  });

  factory NotificationSettings.fromJson(Map<String, dynamic> json) {
    return NotificationSettings(
      enabledNotifications: json['enabledNotifications'] ?? true,
      priceAlerts: json['priceAlerts'] ?? true,
      newFollowers: json['newFollowers'] ?? true,
      followingActivity: json['followingActivity'] ?? false,
      announcements: json['announcements'] ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'enabledNotifications': enabledNotifications,
      'priceAlerts': priceAlerts,
      'newFollowers': newFollowers,
      'followingActivity': followingActivity,
      'announcements': announcements,
    };
  }
}

