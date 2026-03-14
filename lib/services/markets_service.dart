import '../models/prediction_market_model.dart';
import 'api_service.dart';

/// Markets Service
class MarketsService {
  final ApiService _api = ApiService();

  /// Get Markets (Home Feed)
  Future<PaginatedResponse<PredictionMarket>> getMarkets({
    String? category, // e.g., "Sports", "Politics", "Crypto", "All"
    String? filter, // "New", "Expiring", "Trending"
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final queryParams = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
      };
      if (category != null) queryParams['category'] = category;
      if (filter != null) queryParams['filter'] = filter;

      final response = await _api.get<Map<String, dynamic>>(
        '/markets',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get markets',
          error: response.error,
        );
      }

      final data = response.data!;
      final markets = (data['markets'] as List)
          .map((m) => PredictionMarket.fromJson(m))
          .toList();
      final pagination = PaginationInfo.fromJson(data['pagination']);

      return PaginatedResponse(
        items: markets,
        pagination: pagination,
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get markets error: $e');
    }
  }

  /// Get Market Details
  Future<PredictionMarket> getMarketDetails(String marketId) async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        '/markets/$marketId',
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get market details',
          error: response.error,
        );
      }

      return PredictionMarket.fromJson(response.data!['market']);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get market details error: $e');
    }
  }

  /// Search Markets
  Future<Map<String, dynamic>> searchMarkets({
    required String query,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final queryParams = <String, String>{
        'q': query,
        'page': page.toString(),
        'limit': limit.toString(),
      };

      final response = await _api.get<Map<String, dynamic>>(
        '/markets/search',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to search markets',
          error: response.error,
        );
      }

      final data = response.data!;
      final markets = (data['markets'] as List)
          .map((m) => PredictionMarket.fromJson(m))
          .toList();
      final users = data['users'] != null ? data['users'] as List : [];
      final pagination = PaginationInfo.fromJson(data['pagination']);

      return {
        'markets': markets,
        'users': users,
        'pagination': pagination,
      };
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Search markets error: $e');
    }
  }

  /// Get Market Activity
  Future<PaginatedResponse<MarketActivity>> getMarketActivity(
    String marketId, {
    String? filter, // "All", "bought", "sold"
    double? minAmount,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final queryParams = <String, String>{
        'page': page.toString(),
        'limit': limit.toString(),
      };
      if (filter != null) queryParams['filter'] = filter;
      if (minAmount != null) queryParams['minAmount'] = minAmount.toString();

      final response = await _api.get<Map<String, dynamic>>(
        '/markets/$marketId/activity',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get market activity',
          error: response.error,
        );
      }

      final data = response.data!;
      final activities = (data['activities'] as List)
          .map((a) => MarketActivity.fromJson(a))
          .toList();
      final pagination = PaginationInfo.fromJson(data['pagination']);

      return PaginatedResponse(
        items: activities,
        pagination: pagination,
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get market activity error: $e');
    }
  }

  /// Get Tags/Categories
  Future<Map<String, dynamic>> getTags({
    int limit = 500,
    int offset = 0,
    String? order,
    bool? ascending,
  }) async {
    try {
      final queryParams = <String, String>{
        'limit': limit.toString(),
        'offset': offset.toString(),
      };
      if (order != null) queryParams['order'] = order;
      if (ascending != null) queryParams['ascending'] = ascending.toString();

      final response = await _api.get<Map<String, dynamic>>(
        '/markets/tags',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get tags',
          error: response.error,
        );
      }

      return response.data!;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get tags error: $e');
    }
  }

  /// Get Tag by Slug
  Future<Map<String, dynamic>> getTagBySlug(String slug) async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        '/markets/tags/slug/$slug',
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get tag',
          error: response.error,
        );
      }

      return response.data!;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get tag by slug error: $e');
    }
  }

  /// Get Events
  Future<Map<String, dynamic>> getEvents({
    int limit = 100,
    int offset = 0,
    String? order,
    bool? ascending,
    bool? closed,
    String? tagId,
  }) async {
    try {
      final queryParams = <String, String>{
        'limit': limit.toString(),
        'offset': offset.toString(),
      };
      if (order != null) queryParams['order'] = order;
      if (ascending != null) queryParams['ascending'] = ascending.toString();
      if (closed != null) queryParams['closed'] = closed.toString();
      if (tagId != null) queryParams['tag_id'] = tagId;

      final response = await _api.get<Map<String, dynamic>>(
        '/markets/events',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get events',
          error: response.error,
        );
      }

      return response.data!;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get events error: $e');
    }
  }

  /// Get Teams
  Future<Map<String, dynamic>> getTeams({
    int limit = 100,
    int offset = 0,
    String? order,
    bool? ascending,
    String? league,
    String? name,
    String? abbreviation,
  }) async {
    try {
      final queryParams = <String, String>{
        'limit': limit.toString(),
        'offset': offset.toString(),
      };
      if (order != null) queryParams['order'] = order;
      if (ascending != null) queryParams['ascending'] = ascending.toString();
      if (league != null) queryParams['league'] = league;
      if (name != null) queryParams['name'] = name;
      if (abbreviation != null) queryParams['abbreviation'] = abbreviation;

      final response = await _api.get<Map<String, dynamic>>(
        '/markets/teams',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get teams',
          error: response.error,
        );
      }

      return response.data!;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get teams error: $e');
    }
  }
}

