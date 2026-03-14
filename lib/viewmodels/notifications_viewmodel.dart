import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../models/notification_model.dart';
import '../services/api_service.dart' show ApiException;

class NotificationsViewModel extends ChangeNotifier {
  final NotificationService _notificationService = NotificationService();

  bool _enabledNotifications = true;
  bool _priceAlerts = false;
  bool _newFollowers = false;
  bool _followingActivity = false;
  bool _announcements = false;

  bool get enabledNotifications => _enabledNotifications;
  bool get priceAlerts => _priceAlerts;
  bool get newFollowers => _newFollowers;
  bool get followingActivity => _followingActivity;
  bool get announcements => _announcements;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  String? _error;
  String? get error => _error;

  NotificationsViewModel() {
    loadSettings();
  }

  Future<void> loadSettings() async {
    if (_isLoading) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final settings = await _notificationService.getSettings();
      _enabledNotifications = settings.enabledNotifications;
      _priceAlerts = settings.priceAlerts;
      _newFollowers = settings.newFollowers;
      _followingActivity = settings.followingActivity;
      _announcements = settings.announcements;
      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load settings';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> saveSettings() async {
    if (_isSaving) return;

    _isSaving = true;
    _error = null;
    notifyListeners();

    try {
      final settings = NotificationSettings(
        enabledNotifications: _enabledNotifications,
        priceAlerts: _priceAlerts,
        newFollowers: _newFollowers,
        followingActivity: _followingActivity,
        announcements: _announcements,
      );

      await _notificationService.updateSettings(settings);
      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to save settings';
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  void setEnabledNotifications(bool value) {
    _enabledNotifications = value;
    notifyListeners();
    saveSettings();
  }

  void setPriceAlerts(bool value) {
    _priceAlerts = value;
    notifyListeners();
    saveSettings();
  }

  void setNewFollowers(bool value) {
    _newFollowers = value;
    notifyListeners();
    saveSettings();
  }

  void setFollowingActivity(bool value) {
    _followingActivity = value;
    notifyListeners();
    saveSettings();
  }

  void setAnnouncements(bool value) {
    _announcements = value;
    notifyListeners();
    saveSettings();
  }
}
