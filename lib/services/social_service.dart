import '../models/social_model.dart';
import 'api_service.dart';

/// Social Service
class SocialService {
  final ApiService _api = ApiService();

  /// Get Following List / Leaderboard
  /// type: "All" for all users leaderboard, "following" for users I follow (includes Polymarket users)
  /// timeFilter: "All" | "24h" | "7d" | "30d" (optional, default: "All")
  /// limit: Number of results (optional, default: 50, max: 100)
  Future<LeaderboardResponse> getLeaderboard({
    required String type, // "All" or "following"
    String? timeFilter, // "24h", "7d", "30d", "All"
    int? limit, // Optional limit (default: 50, max: 100)
  }) async {
    try {
      final queryParams = <String, String>{
        'type': type,
      };
      // Always include timeFilter parameter (including 'All')
      if (timeFilter != null) {
        queryParams['timeFilter'] = timeFilter;
      }
      // Include limit parameter if provided (clamp to max 100)
      if (limit != null) {
        queryParams['limit'] = limit.clamp(1, 100).toString();
      }

      final response = await _api.get<Map<String, dynamic>>(
        '/users/following',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get leaderboard',
          error: response.error,
        );
      }

      return LeaderboardResponse.fromJson(response.data!);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get leaderboard error: $e');
    }
  }

  /// Follow User
  /// Supports both local users (userId) and Polymarket-only users (polymarketAddress)
  /// [userId] - User ID for local users (only used if polymarketAddress is not provided)
  /// [polymarketAddress] - Polymarket wallet address (preferred, used if provided)
  /// [username] - Display username (optional, stored so following list shows correct name)
  /// [name] - Display name (optional, stored so following list shows correct name)
  Future<void> followUser({
    String? userId,
    String? polymarketAddress,
    String? username,
    String? name,
  }) async {
    try {
      final address = polymarketAddress ?? userId;
      final isWallet = address != null &&
          RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(address);
      if (!isWallet) {
        throw ApiException('polymarketAddress (wallet) is required');
      }
      final response = await _api.post<Map<String, dynamic>>(
        '/users/$address/follow',
        body: {'polymarketAddress': address},
        dataParser: (data) => data as Map<String, dynamic>,
      );
      if (!response.success) {
        throw ApiException(
          response.message ?? 'Failed to follow user',
          error: response.error,
        );
      }
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Follow user error: $e');
    }
  }

  /// Unfollow User
  /// Supports both local users (userId) and Polymarket-only users (polymarketAddress)
  /// [userId] - User ID for local users (only used if polymarketAddress is not provided)
  /// [polymarketAddress] - Polymarket wallet address (preferred, used if provided)
  Future<void> unfollowUser({
    String? userId,
    String? polymarketAddress,
  }) async {
    try {
      final address = polymarketAddress ?? userId;
      final isWallet = address != null &&
          RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(address);
      if (!isWallet) {
        throw ApiException('polymarketAddress (wallet) is required');
      }
      final response = await _api.delete<Map<String, dynamic>>(
        '/users/$address/follow',
        queryParams: {'polymarketAddress': address},
        dataParser: (data) => data as Map<String, dynamic>,
      );
      if (!response.success) {
        throw ApiException(
          response.message ?? 'Failed to unfollow user',
          error: response.error,
        );
      }
    } on ApiException {
      rethrow;
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Unfollow user error: $e');
    }
  }

  /// Check if current user is following a specific user
  /// [userId] - User ID to check
  /// [polymarketAddress] - Polymarket wallet address to check
  Future<bool> isFollowing({
    String? userId,
    String? polymarketAddress,
  }) async {
    try {
      // Use "following" type to get list of users I follow
      final response = await getLeaderboard(type: 'following');
      
      if (response.users.isEmpty) {
        return false;
      }
      
      // Check if user is in following list
      return response.users.any((user) {
        // Check by userId (for local users)
        if (userId != null && user.id != null && user.id == userId) {
          return true;
        }
        // Check by polymarketAddress
        if (polymarketAddress != null) {
          // Check if polymarketAddress matches
          final userPolymarketAddress = user.polymarketAddress;
          if (userPolymarketAddress != null && 
              userPolymarketAddress.toLowerCase() == polymarketAddress.toLowerCase()) {
            return true;
          }
          // Also check if userId is a wallet address matching polymarketAddress
          if (user.id != null && 
              RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(user.id!) &&
              user.id!.toLowerCase() == polymarketAddress.toLowerCase()) {
            return true;
          }
        }
        return false;
      });
    } catch (e) {
      print('Error checking following status: $e');
      return false;
    }
  }
}

