import '../models/feed_model.dart';
import 'api_service.dart';

/// Feed Service
class FeedService {
  final ApiService _api = ApiService();
  
  bool? _usePolymarketFeed;
  bool _configLoaded = false;

  /// Get Feed. For "All" filter uses GET /feed/trending; for "Following" uses GET /feed/following (backend).
  Future<FeedResponse> getFeed({
    String filter = 'All', // "All" or "Following"
    int page = 1,
    int limit = 20,
  }) async {
    print('🔍 [FeedService] getFeed called (filter: $filter, page: $page, limit: $limit)');

    if (filter == 'All') {
      try {
        print('🔍 [FeedService] Using trending feed endpoint...');
        return await getTrendingFeed(page: page, limit: limit);
      } catch (e, stackTrace) {
        print('❌ [FeedService] Error fetching trending feed: $e');
        print('❌ [FeedService] Stack trace: $stackTrace');
        return _getBackendFeed(filter: filter, page: page, limit: limit);
      }
    }

    // Following filter: backend GET /feed/following
    if (filter == 'Following') {
      try {
        print('🔍 [FeedService] Using backend /feed/following...');
        return await _getFollowingFeed(limit: limit);
      } catch (e) {
        print('❌ [FeedService] Error fetching Following feed: $e');
        return _getBackendFeed(filter: filter, page: page, limit: limit);
      }
    }

    // Legacy: Load feed config if not loaded yet
    if (!_configLoaded) {
      await _loadFeedConfig();
    }

    if (_usePolymarketFeed == true) {
      try {
        print('🔍 [FeedService] Using backend Polymarket feed endpoint...');
        final response = await _getPolymarketFeed(
          filter: filter,
          page: page,
          limit: limit,
        );
        return response;
      } catch (e, stackTrace) {
        print('❌ [FeedService] Error fetching Polymarket feed: $e');
        return _getBackendFeed(filter: filter, page: page, limit: limit);
      }
    }

    print('🔍 [FeedService] Using local backend feed...');
    return _getBackendFeed(filter: filter, page: page, limit: limit);
  }

  /// GET /feed/following?limit= – following feed (backend fetches from Polymarket Data API).
  Future<FeedResponse> _getFollowingFeed({int limit = 100}) async {
    final response = await _api.get<Map<String, dynamic>>(
      '/feed/following',
      queryParams: {'limit': limit.clamp(1, 100).toString()},
      dataParser: (data) => data as Map<String, dynamic>,
    );
    if (!response.success || response.data == null) {
      throw ApiException(
        response.message ?? 'Failed to get following feed',
        error: response.error,
      );
    }
    return FeedResponse.fromJson({'data': response.data});
  }

  /// GET /feed/trending?page=&limit= – trending feed (used for All feed).
  Future<FeedResponse> getTrendingFeed({
    int page = 1,
    int limit = 40,
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'limit': limit.clamp(1, 100).toString(),
    };

    final response = await _api.get<Map<String, dynamic>>(
      '/feed/trending',
      queryParams: queryParams,
      dataParser: (data) => data as Map<String, dynamic>,
    );

    if (!response.success || response.data == null) {
      throw ApiException(
        response.message ?? 'Failed to get trending feed',
        error: response.error,
      );
    }

    return FeedResponse.fromTrendingJson(
      {'data': response.data, 'success': true},
      page: page,
      limit: limit,
    );
  }

  /// Load feed configuration from backend
  Future<void> _loadFeedConfig() async {
    try {
      print('🔍 [FeedService] Loading feed configuration...');
      final response = await _api.get<Map<String, dynamic>>(
        '/config/feed',
        includeAuth: false, // Config endpoint doesn't require auth
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (response.success && response.data != null) {
        _usePolymarketFeed = response.data!['usePolymarketFeed'] as bool? ?? true;
        print('🔍 [FeedService] Feed config loaded: usePolymarketFeed=$_usePolymarketFeed');
      } else {
        // Default to true if config endpoint fails
        _usePolymarketFeed = true;
        print('⚠️ [FeedService] Failed to load feed config, defaulting to Polymarket feed');
      }
    } catch (e) {
      // Default to true if config endpoint fails
      _usePolymarketFeed = true;
      print('⚠️ [FeedService] Error loading feed config: $e, defaulting to Polymarket feed');
    } finally {
      _configLoaded = true;
    }
  }

  /// Get feed from backend Polymarket endpoint
  Future<FeedResponse> _getPolymarketFeed({
    String filter = 'All',
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final queryParams = <String, String>{
        'filter': filter,
        'page': page.toString(),
        'limit': limit.clamp(1, 50).toString(),
      };

      final response = await _api.get<Map<String, dynamic>>(
        '/feed/polymarket',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      // Check for rate limit (429)
      if (response.error != null) {
        final errorCode = response.error is Map 
            ? (response.error as Map)['code']?.toString()
            : response.error.toString();
        if (errorCode == 'RATE_LIMIT_EXCEEDED') {
          print('⚠️ [FeedService] Rate limit exceeded, falling back to local feed');
          return _getBackendFeed(filter: filter, page: page, limit: limit);
        }
      }

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get Polymarket feed',
          error: response.error,
        );
      }

      final data = response.data!;
      
      // Log Polymarket availability status
      final source = data['source']?.toString() ?? '';
      final polymarketUnavailable = data['polymarketUnavailable'] as bool? ?? false;
      
      if (source != 'polymarket' || polymarketUnavailable) {
        print('⚠️ [FeedService] Polymarket unavailable (source: $source, unavailable: $polymarketUnavailable)');
        if (data['polymarketUnavailableReason'] != null) {
          print('🔍 [FeedService] Reason: ${data['polymarketUnavailableReason']}');
        }
        print('🔍 [FeedService] Backend provided fallback response - using it (may contain local feed items)');
        // Backend already provides fallback response, use it instead of calling /feed again
        // This preserves the source information and allows UI to show appropriate message
      } else {
        print('✅ [FeedService] Polymarket feed is available');
      }

      // Return the response from backend - it already handles fallback internally
      // If backend returns local source, it means Polymarket is unavailable but backend
      // has already provided a fallback response
      return FeedResponse.fromJson({
        'data': data,
        'cached': null, // Optional field - backend may include it at root level
      });
    } on ApiException catch (e) {
      // If it's a 429 rate limit, fallback to local feed
      if (e.message.contains('Too many feed requests') || 
          e.message.contains('RATE_LIMIT_EXCEEDED')) {
        print('⚠️ [FeedService] Rate limit error, falling back to local feed');
        return _getBackendFeed(filter: filter, page: page, limit: limit);
      }
      rethrow;
    } catch (e) {
      throw ApiException('Get Polymarket feed error: $e');
    }
  }

  /// Get feed from backend
  Future<FeedResponse> _getBackendFeed({
    String filter = 'All',
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final queryParams = <String, String>{
        'filter': filter,
        'page': page.toString(),
        'limit': limit.toString(),
      };

      final response = await _api.get<Map<String, dynamic>>(
        '/feed',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get feed',
          error: response.error,
        );
      }

      return FeedResponse.fromJson({
        'data': response.data!,
        'cached': null, // Will be set if available in response
      });
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get feed error: $e');
    }
  }

  // Convenience methods
  Future<FeedResponse> getAllFeed({int page = 1, int limit = 20}) {
    return getFeed(filter: 'All', page: page, limit: limit);
  }

  Future<FeedResponse> getFollowingFeed({int page = 1, int limit = 20}) {
    return getFeed(filter: 'Following', page: page, limit: limit);
  }
}

