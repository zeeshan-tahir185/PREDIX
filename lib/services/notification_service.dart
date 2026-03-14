import '../models/notification_model.dart';
import 'api_service.dart';

/// Notification Service
class NotificationService {
  final ApiService _api = ApiService();

  /// Get Notification Settings
  Future<NotificationSettings> getSettings() async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        '/notifications/settings',
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get notification settings',
          error: response.error,
        );
      }

      return NotificationSettings.fromJson(response.data!);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get notification settings error: $e');
    }
  }

  /// Update Notification Settings
  Future<void> updateSettings(NotificationSettings settings) async {
    try {
      final response = await _api.put<Map<String, dynamic>>(
        '/notifications/settings',
        body: settings.toJson(),
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success) {
        throw ApiException(
          response.message ?? 'Failed to update notification settings',
          error: response.error,
        );
      }
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Update notification settings error: $e');
    }
  }
}

