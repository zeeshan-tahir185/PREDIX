import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/prediction_market_model.dart';
import '../services/markets_service.dart';
import '../services/polymarket_service.dart';
import '../services/user_service.dart';
import '../services/api_service.dart' show ApiException;
import '../services/balance_notifier.dart';

class HomeViewModel extends ChangeNotifier {
  final MarketsService _marketsService = MarketsService();
  final PolymarketService _polymarketService = PolymarketService();
  final UserService _userService = UserService();
  BalanceNotifier? _balanceNotifier;
  
  double get balance => _balanceNotifier?.balance ?? 0;
  
  bool get isLoadingBalance => _balanceNotifier?.isLoading ?? false;

  int _selectedIndex = 0;
  int get selectedIndex => _selectedIndex;

  String _selectedFilter = 'Trending';
  String get selectedFilter => _selectedFilter;

  String _selectedCategory = 'All';
  String get selectedCategory => _selectedCategory;

  final List<String> _filters = ['Trending', 'Expiring', 'New'];
  List<String> get filters => _filters;

  final List<String> _categories = [
    'All',
    'Politics',
    'Sports',
    'Finance',
    'Crypto',
    'Geopolitics',
    'Earnings',
    'Tech',
    'Culture',
    'World',
    'Economy',
    'Elections',
    'Mentions',
  ];
  List<String> get categories => _categories;

  // Markets data
  List<PredictionMarket> _markets = [];
  List<PredictionMarket> get markets => _markets;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  PaginationInfo? _pagination;
  PaginationInfo? get pagination => _pagination;

  HomeViewModel({BalanceNotifier? balanceNotifier}) : _balanceNotifier = balanceNotifier {
    loadMarkets();
    if (_balanceNotifier != null) {
      // Load balance if not already loaded
      if (_balanceNotifier!.balance == 0) {
        _balanceNotifier!.loadBalance();
      }
    } else {
      // Fallback: load balance directly (for backward compatibility)
      loadBalance();
    }
  }
  
  /// Initialize BalanceNotifier from context (called from widget)
  void initializeBalanceNotifier(BuildContext context) {
    if (_balanceNotifier == null) {
      _balanceNotifier = Provider.of<BalanceNotifier>(context, listen: false);
      // Only load balance if it's 0, but don't trigger notifyListeners during build
      if (_balanceNotifier!.balance == 0 && !_balanceNotifier!.isLoading) {
        _balanceNotifier!.loadBalance();
      }
      // Don't call notifyListeners here - it will be called when balance updates
    }
  }
  
  Future<void> loadBalance() async {
    if (_balanceNotifier != null) {
      await _balanceNotifier!.loadBalance();
      notifyListeners();
      return;
    }
    
    // Fallback: direct API call
    try {
      final balanceData = await _userService.getBalance();
      // Update BalanceNotifier if available
      if (_balanceNotifier != null) {
        _balanceNotifier!.updateBalance(balanceData.balance);
      }
    } catch (e) {
      // Handle error silently or log it
      print('Error loading balance: $e');
    } finally {
      notifyListeners();
    }
  }

  Future<void> loadMarkets({
    bool refresh = false,
  }) async {
    if (_isLoading && !refresh) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      List<PredictionMarket> markets;
      PaginationInfo? pagination;
      
      if (_selectedCategory == 'All') {
        // Use Polymarket API directly for "All" category
        markets = await _polymarketService.getAllMarkets(
          filter: _selectedFilter,
          limit: 200, // Fetch more to get past recurring markets
        );
        
        // Create simple pagination (Polymarket doesn't support pagination)
        pagination = PaginationInfo(
          page: 1,
          limit: markets.length,
          total: markets.length,
          totalPages: 1,
        );
      } else {
        // Use searchMarkets for specific categories (client-side filtered)
        markets = await _polymarketService.searchMarkets(
          _selectedCategory,
          filter: _selectedFilter,
        );
        
        pagination = PaginationInfo(
          page: 1,
          limit: markets.length,
          total: markets.length,
          totalPages: 1,
        );
      }
      
      // Filter markets based on selected filter
      if (_selectedFilter == 'Expiring') {
        // For "Expiring", show all markets with end dates
        // The API already orders by endDate ascending
        markets = _filterExpiringMarkets(markets);
      } else {
        // For other filters, just filter out expired markets
        markets = _filterExpiredMarkets(markets);
      }
      
      _markets = markets;
      _pagination = pagination;
      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load markets: $e';
      if (refresh || _markets.isEmpty) {
        _markets = [];
      }
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
  
  
  /// Filter out expired markets (where endDate is in the past)
  List<PredictionMarket> _filterExpiredMarkets(List<PredictionMarket> markets) {
    final now = DateTime.now();
    return markets.where((market) {
      if (market.endDate == null) return true; // Keep markets without end date
      return market.endDate!.isAfter(now); // Only keep markets that haven't ended
    }).toList();
  }

  /// Filter markets for "Expiring" - show all markets with end dates
  /// The API already orders by endDate ascending, so we show the soonest ending markets
  /// We don't filter by date since the API returns markets by their end date regardless of resolution status
  List<PredictionMarket> _filterExpiringMarkets(List<PredictionMarket> markets) {
    // For "Expiring" view, just show all markets that have an end date
    // They're already sorted by end date (soonest first) by the API
    return markets.where((market) => market.endDate != null).toList();
  }

  Future<void> loadMore() async {
    if (_pagination?.hasMore == true && !_isLoading) {
      await loadMarkets();
    }
  }

  void setIndex(int index) {
    _selectedIndex = index;
    notifyListeners();
  }

  void setFilter(String filter) {
    if (_selectedFilter != filter) {
      _selectedFilter = filter;
      loadMarkets(refresh: true);
    }
  }

  void setCategory(String category) {
    if (_selectedCategory != category) {
      _selectedCategory = category;
      loadMarkets(refresh: true);
    }
  }

  void refresh() {
    loadMarkets(refresh: true);
    if (_balanceNotifier != null) {
      _balanceNotifier!.refresh();
    } else {
      loadBalance();
    }
  }
}
