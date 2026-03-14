import 'package:flutter/material.dart';
import '../models/prediction_market_model.dart';
import '../models/user_model.dart';
import '../services/polymarket_service.dart';
import '../services/api_service.dart' show ApiException;

class SearchViewModel extends ChangeNotifier {
  final PolymarketService _polymarketService = PolymarketService();

  String _query = '';
  String get query => _query;

  List<PredictionMarket> _markets = [];
  List<PredictionMarket> get markets => _markets;

  List<UserModel> _users = [];
  List<UserModel> get users => _users;

  List<PredictionMarket> _recentSearches = [];
  List<PredictionMarket> get recentSearches => _recentSearches;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  PaginationInfo? _pagination;
  PaginationInfo? get pagination => _pagination;

  SearchViewModel() {
    // Load recent searches from local storage if needed
    // For now, keeping empty
  }

  void setQuery(String value) {
    _query = value;
    notifyListeners();

    // Debounce search - search after user stops typing
    if (value.isNotEmpty) {
      _debounceSearch();
    } else {
      _markets = [];
      _users = [];
      notifyListeners();
    }
  }

  void clearQuery() {
    _query = '';
    _markets = [];
    _users = [];
    notifyListeners();
  }

  Future<void> searchMarkets({bool refresh = false}) async {
    if (_query.isEmpty) return;
    if (_isLoading && !refresh) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final combined = await _polymarketService.searchEventsAndProfilesPublic(_query);
      final markets = combined['markets'] as List<PredictionMarket>? ?? [];
      final rawProfiles = combined['profiles'] as List<Map<String, dynamic>>? ?? [];
      final users = rawProfiles.map((p) {
        final wallet = (p['polymarketAddress'] ?? '').toString();
        final username = (p['username'] ?? '').toString();
        final name = (p['name'] ?? '').toString();
        final avatarUrl = (p['avatarUrl'] ?? '').toString();
        final bio = (p['bio'] ?? '').toString();
        return UserModel(
          id: wallet.isNotEmpty ? wallet : username,
          email: '',
          name: name.isNotEmpty ? name : username,
          username: username.isNotEmpty ? username : null,
          handle: username.isNotEmpty ? '@$username' : null,
          avatarUrl: avatarUrl.isNotEmpty ? avatarUrl : null,
          avatarPath: avatarUrl.isNotEmpty ? avatarUrl : null,
          bio: bio.isNotEmpty ? bio : null,
        );
      }).toList();
      
      if (refresh) {
        _markets = markets;
        _users = users;
      } else {
        _markets.addAll(markets);
        _users.addAll(users);
      }
      
      // Create simple pagination (Polymarket doesn't support server-side pagination)
      _pagination = PaginationInfo(
        page: 1,
        limit: markets.length,
        total: markets.length,
        totalPages: 1,
      );
      
      _error = null;

      // Add to recent searches if not already there
      if (refresh && _markets.isNotEmpty) {
        _addToRecentSearches(_markets.first);
      }
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to search';
      if (refresh || _markets.isEmpty) {
        _markets = [];
        _users = [];
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_pagination?.hasMore == true && !_isLoading) {
      await searchMarkets();
    }
  }

  void _addToRecentSearches(PredictionMarket market) {
    // Remove if already exists
    _recentSearches.removeWhere((m) => m.id == market.id);
    // Add to beginning
    _recentSearches.insert(0, market);
    // Keep only last 10
    if (_recentSearches.length > 10) {
      _recentSearches = _recentSearches.take(10).toList();
    }
    notifyListeners();
  }

  // Debounce timer for search
  static const _debounceDuration = Duration(milliseconds: 500);
  DateTime? _lastSearchTime;

  void _debounceSearch() {
    _lastSearchTime = DateTime.now();
    Future.delayed(_debounceDuration, () {
      // Only search if query hasn't changed
      if (_lastSearchTime != null &&
          DateTime.now().difference(_lastSearchTime!) >= _debounceDuration) {
        searchMarkets(refresh: true);
      }
    });
  }
}
