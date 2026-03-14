import 'package:flutter/material.dart';
import '../models/feed_model.dart';
import '../models/prediction_market_model.dart';
import '../services/feed_service.dart';
import '../services/api_service.dart' show ApiException;

class FeedViewModel extends ChangeNotifier {
  final FeedService _feedService = FeedService();

  List<FeedItem> _feedItems = [];
  List<FeedItem> get feedItems => _feedItems;

  String _filter = 'All'; // Default to 'All'
  String get filter => _filter;

  String? _source; // 'polymarket' or 'local'
  String? get source => _source;

  bool? _cached;
  bool? get cached => _cached;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  PaginationInfo? _pagination;
  PaginationInfo? get pagination => _pagination;

  FeedViewModel() {
    loadFeed();
  }

  Future<void> loadFeed({bool refresh = false}) async {
    print('🔍 [FeedViewModel] loadFeed called (refresh: $refresh, filter: $_filter)');

    if (_isLoading && !refresh) {
      print('⚠️ [FeedViewModel] Already loading, skipping...');
      return;
    }

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final page = refresh ? 1 : (_pagination?.nextPage ?? 1);
      print('🔍 [FeedViewModel] Calling FeedService.getFeed (page: $page)...');
      final response = await _feedService.getFeed(
        filter: _filter,
        page: page,
        limit: _filter == 'All' ? 40 : 20,
      );

      print('🔍 [FeedViewModel] FeedService response: ${response.feedItems.length} items, source: ${response.source}');
      print('🔍 [FeedViewModel] Pagination: page ${response.pagination.page}, total: ${response.pagination.total}, hasMore: ${response.pagination.hasMore}');

      if (refresh || page == 1) {
        _feedItems = response.feedItems;
        print('🔍 [FeedViewModel] Replaced feed items: ${_feedItems.length} items');
      } else {
        _feedItems.addAll(response.feedItems);
        print('🔍 [FeedViewModel] Added feed items: ${_feedItems.length} total items');
      }
      _pagination = response.pagination;
      _source = response.source;
      _cached = response.cached;
      _error = null;

      print('✅ [FeedViewModel] Feed loaded successfully: ${_feedItems.length} items');
    } catch (e, stackTrace) {
      print('❌ [FeedViewModel] Error loading feed: $e');
      print('❌ [FeedViewModel] Stack trace: $stackTrace');
      _error = e is ApiException ? e.message : 'Failed to load feed';
      if (refresh || _feedItems.isEmpty) {
        _feedItems = [];
      }
      print('⚠️ [FeedViewModel] Feed items after error: ${_feedItems.length}');
    } finally {
      _isLoading = false;
      notifyListeners();
      print('🔍 [FeedViewModel] loadFeed completed, isLoading: $_isLoading');
    }
  }

  Future<void> loadMore() async {
    if (_pagination?.hasMore == true && !_isLoading) {
      await loadFeed();
    }
  }

  void setFilter(String filter) {
    if (_filter != filter) {
      _filter = filter;
      _feedItems = [];
      _pagination = null;
      loadFeed(refresh: true);
    }
  }

  void refresh() {
    loadFeed(refresh: true);
  }

  /// Clear cache if using Polymarket feed
  void clearCache() {
    // Cache clearing is handled by PolymarketFeedService
    // This method is here for future use if needed
  }
}
