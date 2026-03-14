import 'package:flutter/material.dart';
import '../models/prediction_market_model.dart';
import '../services/markets_service.dart';
import '../services/polymarket_service.dart';
import '../services/api_service.dart' show ApiException;

class MarketDetailViewModel extends ChangeNotifier {
  final MarketsService _marketsService = MarketsService();
  final PolymarketService _polymarketService = PolymarketService();
  final String marketId;
  
  PredictionMarket? _market;
  PredictionMarket? get market => _market;

  String _selectedTab = 'Holders';
  String get selectedTab => _selectedTab;

  String _selectedHolderType = 'Yes Holders';
  String get selectedHolderType => _selectedHolderType;

  DateTime _selectedDate = DateTime.now();
  DateTime get selectedDate => _selectedDate;

  List<PredictionMarket> _relatedMarkets = [];
  List<PredictionMarket> get relatedMarkets => _relatedMarkets;

  List<PredictionMarket> _allRelatedMarkets = []; // Store unfiltered list

  List<MarketActivity> _activities = [];
  List<MarketActivity> get activities => _activities;

  List<Map<String, dynamic>> _holders = [];
  List<Map<String, dynamic>> get holders => _holders;

  List<Map<String, dynamic>> _comments = [];
  List<Map<String, dynamic>> get comments => _comments;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isLoadingActivity = false;
  bool get isLoadingActivity => _isLoadingActivity;

  bool _isLoadingHolders = false;
  bool get isLoadingHolders => _isLoadingHolders;

  bool _isLoadingComments = false;
  bool get isLoadingComments => _isLoadingComments;

  String? _error;
  String? get error => _error;

  // Related Markets Filter Logic
  String _selectedRelatedFilter = 'All';
  String get selectedRelatedFilter => _selectedRelatedFilter;

  List<String> _dynamicRelatedFilters = ['All']; // Dynamic filters
  List<String> get relatedFilters => _dynamicRelatedFilters;

  // Activity Tab Logic
  String _activityFilter = 'All';
  String get activityFilter => _activityFilter;

  String _minAmountFilter = 'Min amount';
  String get minAmountFilter => _minAmountFilter;

  PaginationInfo? _activityPagination;
  PaginationInfo? get activityPagination => _activityPagination;

  MarketDetailViewModel({required this.marketId}) {
    loadMarketDetails();
    loadMarketActivity();
  }

  MarketDetailViewModel.fromMarket({required PredictionMarket market}) 
      : marketId = market.id,
        _market = market {
    _relatedMarkets = market.relatedMarkets ?? [];
    loadMarketActivity();
    loadMultiOutcomeMarkets();
    loadRelatedMarkets();
    
    // Load holders data since "Holders" tab is selected by default
    if (_selectedTab == 'Holders') {
      loadHolders();
    }
  }

  Future<void> loadMarketDetails() async {
    if (_isLoading) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _market = await _marketsService.getMarketDetails(marketId);
      _relatedMarkets = _market?.relatedMarkets ?? [];
      _error = null;
      
      // Load multi-outcome markets if available
      await loadMultiOutcomeMarkets();
      
      // Load related markets
      await loadRelatedMarkets();
      
      // Load holders data since "Holders" tab is selected by default
      if (_selectedTab == 'Holders') {
        loadHolders();
      }
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load market details';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMarketActivity({bool refresh = false}) async {
    if (_isLoadingActivity && !refresh) return;

    _isLoadingActivity = true;
    notifyListeners();

    try {
      final page = refresh ? 1 : (_activityPagination?.page ?? 1);
      final response = await _marketsService.getMarketActivity(
        marketId,
        filter: _activityFilter == 'All' ? null : _activityFilter.toLowerCase(),
        page: page,
        limit: 20,
      );

      if (refresh || page == 1) {
        _activities = response.items;
      } else {
        _activities.addAll(response.items);
      }
      _activityPagination = response.pagination;
    } catch (e) {
      if (refresh || _activities.isEmpty) {
        _activities = [];
      }
    } finally {
      _isLoadingActivity = false;
      notifyListeners();
    }
  }

  Future<void> loadMoreActivity() async {
    if (_activityPagination?.hasMore == true && !_isLoadingActivity) {
      await loadMarketActivity();
    }
  }

  void setSelectedTab(String tab) {
    _selectedTab = tab;
    notifyListeners();
    
    // Load data when tab is selected
    if (tab == 'Holders' && !_isLoadingHolders && _market?.holders.isEmpty == true) {
      loadHolders();
    } else if (tab == 'Activity' && !_isLoadingActivity && _activities.isEmpty) {
      loadPolymarketActivity();
    } else if (tab == 'Comments' && !_isLoadingComments && _comments.isEmpty) {
      loadComments();
    }
  }

  void setSelectedHolderType(String type) {
    _selectedHolderType = type;
    notifyListeners();
  }

  void setSelectedDate(DateTime date) {
    _selectedDate = date;
    notifyListeners();
    // Note: Polymarket API doesn't support date filtering for holders
    // This is a UI placeholder that doesn't affect the data
  }

  void setSelectedRelatedFilter(String filter) {
    _selectedRelatedFilter = filter;
    _filterRelatedMarkets();
    notifyListeners();
  }

  void setActivityFilter(String filter) {
    if (_activityFilter != filter) {
      _activityFilter = filter;
      loadMarketActivity(refresh: true);
    }
  }

  List<MarketHolder> get displayedHolders {
    if (_market == null) return [];
    final isYes = _selectedHolderType.startsWith('Yes Holders');
    return _market!.holders.where((h) => h.isYesHolder == isYes).toList();
  }

  int get yesHoldersCount {
    if (_market == null) return 0;
    return _market!.holders.where((h) => h.isYesHolder).length;
  }

  int get noHoldersCount {
    if (_market == null) return 0;
    return _market!.holders.where((h) => !h.isYesHolder).length;
  }

  void refresh() {
    loadMarketDetails();
    loadMarketActivity(refresh: true);
  }

  /// Load holders for the market using Polymarket API
  Future<void> loadHolders() async {
    if (_market?.conditionId == null) return;
    
    _isLoadingHolders = true;
    notifyListeners();

    try {
      final holdersData = await _polymarketService.getMarketHolders(_market!.conditionId!);
      print('🔍 Sample holder data: ${holdersData.isNotEmpty ? holdersData[0] : "none"}');
      
      // Transform Polymarket holders data to MarketHolder objects
      final List<MarketHolder> transformedHolders = [];
      for (var holderData in holdersData) {
        // Add detailed logging for first holder only
        if (holdersData.indexOf(holderData) == 0) {
          print('🔍 Holder keys available: ${holderData.keys.toList()}');
          print('🔍 Full holder data structure: $holderData');
          print('🔍 Token field: ${holderData['token']}');
          print('🔍 Holders field: ${holderData['holders']}');
        }

        
        // The API returns structure like: {token: "token_id", holders: [{proxyWallet: "...", amount: "...", name: "...", outcomeIndex: 0}]}
        // We need to extract the token info and iterate through the holders array
        final holdersList = holderData['holders'] as List<dynamic>?;
        
        if (holdersList == null || holdersList.isEmpty) {
          continue;
        }
        
        // Process each holder in the holders array
        for (var holder in holdersList) {
          final holderMap = holder as Map<String, dynamic>;
          
          // Extract display name - prefer 'name' over 'pseudonym'
          String displayName = 'Unknown';
          if (holderMap['displayUsernamePublic'] == true) {
            displayName = holderMap['name']?.toString() ?? 
                         holderMap['pseudonym']?.toString() ?? 
                         'Unknown';
          } else {
            // If username not public, show shortened wallet address
            final wallet = holderMap['proxyWallet']?.toString() ?? '';
            if (wallet.isNotEmpty && wallet.length > 10) {
              displayName = '${wallet.substring(0, 6)}...${wallet.substring(wallet.length - 4)}';
            }
          }
          
          // Parse shares from 'amount' field
          double shares = 0.0;
          final amountValue = holderMap['amount'];
          if (amountValue is String) {
            shares = double.tryParse(amountValue) ?? 0.0;
          } else if (amountValue is num) {
            shares = amountValue.toDouble();
          }
          
          // Determine if Yes holder based on outcomeIndex (0 = Yes, 1 = No)
          final outcomeIndex = holderMap['outcomeIndex'];
          bool isYesHolder = true; // Default to Yes
          if (outcomeIndex is int) {
            isYesHolder = outcomeIndex == 0;
          } else if (outcomeIndex is String) {
            isYesHolder = outcomeIndex == '0';
          }
              
          transformedHolders.add(MarketHolder(
            name: displayName,
            imageUrl: holderMap['profileImage']?.toString() ?? '',
            shares: shares,
            isYesHolder: isYesHolder,
            address: holderMap['proxyWallet']?.toString(),
          ));
        }
      }
      
      // Update market holders
      if (_market != null) {
        _market = PredictionMarket(
          id: _market!.id,
          title: _market!.title,
          imageUrl: _market!.imageUrl,
          yesPrice: _market!.yesPrice,
          bidPrice: _market!.bidPrice,
          askPrice: _market!.askPrice,
          isTrending: _market!.isTrending,
          isNew: _market!.isNew,
          isExpiring: _market!.isExpiring,
          category: _market!.category,
          volume: _market!.volume,
          endDate: _market!.endDate,
          description: _market!.description,
          outcomes: _market!.outcomes,
          holders: transformedHolders,
          relatedMarkets: _market!.relatedMarkets,
          clobTokenIds: _market!.clobTokenIds,
          conditionId: _market!.conditionId,
          eventId: _market!.eventId,
          tags: _market!.tags,
        );
      }
      
      print('✅ Loaded ${transformedHolders.length} holders');
    } catch (e) {
      print('Error loading holders: $e');
    } finally {
      _isLoadingHolders = false;
      notifyListeners();
    }
  }

  /// Load activity/trades for the market using Polymarket API
  Future<void> loadPolymarketActivity() async {
    if (_market?.conditionId == null) return;
    
    _isLoadingActivity = true;
    notifyListeners();

    try {
      final trades = await _polymarketService.getMarketActivity(_market!.conditionId!);
      print('🔍 Sample trade data: ${trades.isNotEmpty ? trades[0] : "none"}');
      
      // Transform trades to MarketActivity objects
      _activities = trades.map<MarketActivity>((trade) {
        // Add detailed logging for first trade only
        if (trades.indexOf(trade) == 0) {
          print('🔍 Trade keys available: ${trade.keys.toList()}');
          print('🔍 User field: ${trade['user']}');
          print('🔍 Maker field: ${trade['maker']}');
          print('🔍 Taker field: ${trade['taker']}');
          print('🔍 Price field: ${trade['price']}');
          print('🔍 Size field: ${trade['size']}');
          print('🔍 UsdcSize field: ${trade['usdcSize']}');
          print('🔍 Side field: ${trade['side']}');
        }
        
        // Determine which user to show based on side
        // For BUY orders, show the taker (buyer)
        // For SELL orders, show the maker (seller)
        String userAddress = 'Unknown';
        final side = trade['side']?.toString().toLowerCase();
        
        if (side == 'buy') {
          userAddress = trade['taker']?.toString() ?? trade['user']?.toString() ?? 'Unknown';
        } else {
          userAddress = trade['maker']?.toString() ?? trade['user']?.toString() ?? 'Unknown';
        }
        
        final shortAddress = userAddress.length > 10 
            ? '${userAddress.substring(0, 6)}...${userAddress.substring(userAddress.length - 4)}'
            : userAddress;
        
        // Parse amount from 'size' field (not 'shares') - might be string or number
        double amount = 0.0;
        final sizeValue = trade['size'] ?? trade['amount'];
        if (sizeValue is String) {
          amount = double.tryParse(sizeValue) ?? 0.0;
        } else if (sizeValue is num) {
          amount = sizeValue.toDouble();
        }
        
        // Parse price - might be string or number
        // Try multiple field names
        double price = 0.0;
        final priceValue = trade['price'] ?? trade['pricePerShare'];
        if (priceValue is String) {
          price = double.tryParse(priceValue) ?? 0.0;
        } else if (priceValue is num) {
          price = priceValue.toDouble();
        }
        
        // If price is still 0, try calculating from usdcSize / size
        if (price == 0.0 && amount > 0) {
          final usdcSize = trade['usdcSize'];
          if (usdcSize != null) {
            if (usdcSize is String) {
              final usdcValue = double.tryParse(usdcSize) ?? 0.0;
              price = usdcValue / amount;
            } else if (usdcSize is num) {
              price = usdcSize.toDouble() / amount;
            }
          }
        }
            
        return MarketActivity(
          userName: shortAddress,
          userImage: null,
          action: trade['side']?.toString().toLowerCase() == 'buy' ? 'bought' : 'sold',
          amount: amount,
          isYes: trade['outcome']?.toString().toLowerCase() == 'yes',
          price: price,
          timeAgo: _formatTimeAgo(trade['timestamp']),
          date: _formatDate(trade['timestamp']),
        );
      }).toList();
      
      print('✅ Loaded ${_activities.length} trades from Polymarket');
    } catch (e) {
      print('Error loading Polymarket activity: $e');
      _activities = [];
    } finally {
      _isLoadingActivity = false;
      notifyListeners();
    }
  }

  String _formatTimeAgo(dynamic timestamp) {
    if (timestamp == null) return '';
    try {
      final dateTime = DateTime.fromMillisecondsSinceEpoch((timestamp as num).toInt() * 1000);
      final difference = DateTime.now().difference(dateTime);
      
      if (difference.inDays > 365) {
        return '${(difference.inDays / 365).floor()}y ago';
      } else if (difference.inDays > 30) {
        return '${(difference.inDays / 30).floor()}mo ago';
      } else if (difference.inDays > 0) {
        return '${difference.inDays}d ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours}h ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes}m ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      return '';
    }
  }

  String _formatDate(dynamic timestamp) {
    if (timestamp == null) return '';
    try {
      final dateTime = DateTime.fromMillisecondsSinceEpoch((timestamp as num).toInt() * 1000);
      return '${dateTime.month}/${dateTime.day}/${dateTime.year}';
    } catch (e) {
      return '';
    }
  }

  /// Load comments for the market event
  Future<void> loadComments() async {
    if (_market?.eventId == null) {
      print('⚠️ No eventId available for comments');
      _comments = [];
      return;
    }
    
    _isLoadingComments = true;
    notifyListeners();

    try {
      _comments = await _polymarketService.getMarketComments(_market!.eventId!);
      print('✅ Loaded ${_comments.length} comments for event');
    } catch (e) {
      print('Error loading comments: $e');
      _comments = [];
    } finally {
      _isLoadingComments = false;
      notifyListeners();
    }
  }

  /// Load all markets for a multi-outcome event (like elections with multiple candidates)
  Future<void> loadMultiOutcomeMarkets() async {
    if (_market == null || _market!.eventId == null) {
      print('No event ID available for multi-outcome markets');
      return;
    }

    try {
      print('🔍 Loading multi-outcome markets for event: ${_market!.eventId}');
      
      final eventOutcomes = await _polymarketService.getEventMarkets(_market!.eventId!);
      
      if (eventOutcomes.isNotEmpty) {
        // If we got multiple outcomes, replace the current market's outcomes
        // Note: getEventMarkets already filters out expired markets
        _market = PredictionMarket(
          id: _market!.id,
          title: _market!.title,
          imageUrl: _market!.imageUrl,
          yesPrice: _market!.yesPrice,
          bidPrice: _market!.bidPrice,
          askPrice: _market!.askPrice,
          isTrending: _market!.isTrending,
          isNew: _market!.isNew,
          isExpiring: _market!.isExpiring,
          category: _market!.category,
          volume: _market!.volume,
          endDate: _market!.endDate,
          description: _market!.description,
          outcomes: eventOutcomes, // Replace with all event outcomes (already filtered for expired)
          holders: _market!.holders,
          relatedMarkets: _market!.relatedMarkets,
          clobTokenIds: _market!.clobTokenIds,
          conditionId: _market!.conditionId,
          eventId: _market!.eventId,
          tags: _market!.tags,
        );
        
        print('🔍 Updated market with ${eventOutcomes.length} active outcomes');
        notifyListeners();
      }
    } catch (e) {
      print('Error loading multi-outcome markets: $e');
    }
  }

  /// Load related markets based on tag IDs
  Future<void> loadRelatedMarkets() async {
    if (_market == null) {
      print('No market available for loading related markets');
      return;
    }

    // Skip if no tags or eventId
    if (_market!.tags == null || _market!.tags!.isEmpty || _market!.eventId == null) {
      print('No tags or event ID available for related markets');
      return;
    }

    try {
      // Extract tag IDs from MarketTag objects
      final tagIds = _market!.tags!.map((tag) => tag.id).toList();
      print('🔍 Loading related markets with tag IDs: $tagIds');
      
      final related = await _polymarketService.getRelatedMarkets(
        eventId: _market!.eventId!,
        tagIds: tagIds,
        limit: 20, // Fetch more for better filtering
      );
      
      if (related.isNotEmpty) {
        _allRelatedMarkets = related;
        _extractCategoryFilters();
        _filterRelatedMarkets(); // Apply current filter
        print('🔍 Loaded ${related.length} related markets');
        notifyListeners();
      }
    } catch (e) {
      print('Error loading related markets: $e');
    }
  }

  /// Extract unique category filters from all related markets
  void _extractCategoryFilters() {
    final Set<String> uniqueCategories = {};
    
    for (var market in _allRelatedMarkets) {
      if (market.tags != null) {
        for (var tag in market.tags!) {
          // Don't add 'All' to the categories
          if (tag.label.toLowerCase() != 'all') {
            uniqueCategories.add(tag.label);
          }
        }
      }
    }
    
    // Build filter list with 'All' first, then sorted unique categories
    final sortedCategories = uniqueCategories.toList()..sort();
    _dynamicRelatedFilters = ['All', ...sortedCategories];
    
    // Reset to 'All' if current filter is not in new filters
    if (!_dynamicRelatedFilters.contains(_selectedRelatedFilter)) {
      _selectedRelatedFilter = 'All';
    }
  }

  /// Filter related markets based on selected category
  /// Limits to maximum 5 markets per category/tag
  void _filterRelatedMarkets() {
    const maxMarketsPerCategory = 5;
    
    if (_selectedRelatedFilter == 'All') {
      // For "All", show max 5 markets total
      _relatedMarkets = _allRelatedMarkets.take(maxMarketsPerCategory).toList();
    } else {
      // For specific category, filter and limit to 5
      final filtered = _allRelatedMarkets.where((market) {
        if (market.tags == null) return false;
        return market.tags!.any((tag) => tag.label == _selectedRelatedFilter);
      }).toList();
      
      // Limit to max 5 markets for this category
      _relatedMarkets = filtered.take(maxMarketsPerCategory).toList();
    }
  }
}
