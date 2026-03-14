import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/user_model.dart';
import '../models/trade_model.dart';
import '../services/user_service.dart';
import '../services/wallet_service.dart';
import '../services/polymarket_service.dart';
import '../services/api_service.dart' show ApiException;
import '../services/position_updater.dart';
import '../services/balance_notifier.dart';
import '../core/constants/app_constants.dart';

class ProfileViewModel extends ChangeNotifier {
  final UserService _userService = UserService();
  final WalletService _walletService = WalletService();
  final PolymarketService _polymarketService = PolymarketService();
  final PositionUpdater _positionUpdater = PositionUpdater();
  
  Timer? _autoUpdateTimer;
  Timer? _balanceRefreshTimer;

  UserModel? _userProfile;
  BalanceNotifier? _balanceNotifier;

  /// Polymarket address for the current user (from wallet). When set, chart/profit use PnL API like public profile.
  String? _profileAddress;
  bool _chartLoading = false;
  bool get chartLoading => _chartLoading;
  List<double>? _profileChartData;
  String? _profileProfitFromPnl;
  
  /// Map time filter to Polymarket user-pnl API interval (same as public profile).
  static String _pnlIntervalForTimeFilter(String filter) {
    switch (filter) {
      case '24h': return '1d';
      case '7d': return '1w';
      case '30d': return '1m';
      case 'All': return 'all';
      default: return 'all';
    }
  }
  
  /// Load chart + profit from Polymarket PnL API for profile address (same as leaderboard/public profile).
  Future<void> _loadChartAndProfitForProfileAddress() async {
    if (_profileAddress == null || _profileAddress!.isEmpty) return;
    try {
      final interval = _pnlIntervalForTimeFilter(_selectedTimeFilter);
      final result = await _polymarketService.getUserPnlChart(_profileAddress!, interval);
      final chartData = result['chartData'] as List<double>? ?? [];
      final lastPnl = result['lastPnl'] as double?;
      if (chartData.isNotEmpty) {
        _profileChartData = chartData;
        _profileProfitFromPnl = lastPnl != null
            ? (lastPnl >= 0
                ? '+${AppConstants.formatCompactCurrency(lastPnl)}'
                : '-${AppConstants.formatCompactCurrency(-lastPnl)}')
            : r'+$0.00';
      } else {
        _profileChartData = null;
        _profileProfitFromPnl = null;
      }
    } catch (e) {
      print('⚠️ [ProfileViewModel] PnL chart load failed: $e');
      _profileChartData = null;
      _profileProfitFromPnl = null;
    } finally {
      _chartLoading = false;
      notifyListeners();
    }
  }
  
  /// Calculate total profit/loss from open positions
  double _calculateTotalProfitLoss() {
    double totalPL = 0;
    for (var position in _openPositions) {
      // Parse change percentage (e.g., "5.2 %" -> 5.2 or "-3.1 %" -> -3.1)
      final changeString = position.change.replaceAll(RegExp(r'[^\d.-]'), '');
      final changePercent = double.tryParse(changeString) ?? 0.0;
      
      // Parse value to calculate actual profit/loss
      final valueString = position.value.replaceAll(RegExp(r'[^\d.]'), '');
      final value = double.tryParse(valueString) ?? 0.0;
      
      // Calculate profit/loss: value * (changePercent / 100)
      // If isProfit is false, changePercent is negative
      final pl = value * (changePercent / 100);
      totalPL += pl;
    }
    return totalPL;
  }
  
  /// Get formatted profit string from open positions
  String _getFormattedProfit() {
    final totalPL = _calculateTotalProfitLoss();
    final sign = totalPL >= 0 ? '+' : '';
    return '$sign\$${totalPL.toStringAsFixed(2)}';
  }
  
  UserProfile? get userProfile {
    if (_userProfile == null) return null;
    
    // Ensure username always has @ prefix
    String username = _userProfile!.username ?? 'username';
    if (!username.startsWith('@')) {
      username = '@$username';
    }
    
    // Use BalanceNotifier balance if available, otherwise use profile balance
    double balanceValue;
    if (_balanceNotifier != null) {
      balanceValue = _balanceNotifier!.balance;
    } else {
      balanceValue = _userProfile!.balance ?? 0.0;
    }
    
    // Calculate profit from open positions (unrealized P/L)
    final profitFromPositions = _getFormattedProfit();
    // When we have PnL API data (profile address), use it like public profile
    final profit = _profileProfitFromPnl ?? profitFromPositions;
    final chartData = _profileChartData ?? _userProfile!.chartData ?? [];
    
    return UserProfile(
      username: username,
      handle: _userProfile!.handle ?? _userProfile!.name ?? 'User',
      // Prefer avatarUrl (full URL) over avatarPath (storage path) so network images render correctly.
      avatarPath: _userProfile!.avatarUrl ?? _userProfile!.avatarPath ?? '',
      trades: _userProfile!.trades ?? '0',
      followers: AppConstants.formatCount(_userProfile!.followers),
      following: AppConstants.formatCount(_userProfile!.following),
      bio: _userProfile!.bio ?? '',
      balance: '\$${balanceValue.toStringAsFixed(2)}',
      profit: profit,
      chartData: chartData,
    );
  }

  List<Position> _openPositions = [];
  List<ClosedPositionModel> get openPositions {
    return _openPositions.map((p) => ClosedPositionModel(
      id: p.id,
      title: p.title,
      price: p.price,
      value: p.value,
      shares: p.shares,
      change: p.change,
      isProfit: p.isProfit,
      iconPath: p.iconPath ?? '',
      marketId: p.marketId,
      polymarketId: p.polymarketId,
    )).toList();
  }
  
  // Get original Position by index (for selling)
  Position? getOpenPosition(int index) {
    if (index >= 0 && index < _openPositions.length) {
      return _openPositions[index];
    }
    return null;
  }

  List<Position> _closedPositions = [];
  List<ClosedPositionModel> get closedPositions {
    return _closedPositions.map((p) => ClosedPositionModel(
      id: p.id,
      title: p.title,
      price: p.price,
      value: p.value,
      shares: p.shares,
      change: p.change,
      isProfit: p.isProfit,
      iconPath: p.iconPath ?? '',
      marketId: p.marketId,
      polymarketId: p.polymarketId,
    )).toList();
  }

  String _selectedTimeFilter = '24h';
  final List<String> _timeFilters = ['24h', '7d', '30d', 'All'];
  String get selectedTimeFilter => _selectedTimeFilter;
  List<String> get timeFilters => _timeFilters;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isLoadingPositions = false;
  bool get isLoadingPositions => _isLoadingPositions;

  bool _isLoadingOpenPositions = false;
  bool get isLoadingOpenPositions => _isLoadingOpenPositions;

  bool _isLoadingClosedPositions = false;
  bool get isLoadingClosedPositions => _isLoadingClosedPositions;

  String? _error;
  String? get error => _error;

  ProfileViewModel() {
    loadProfile();
    loadPositions();
    _setupRealTimeUpdates();
  }
  
  /// Setup real-time position updates
  void _setupRealTimeUpdates() {
    // Listen to position updater changes
    _positionUpdater.addListener(_onPositionsUpdated);
    
    // Don't start auto-update yet - wait for BalanceNotifier to be initialized
    // This will be started in initializeBalanceNotifier
  }
  
  /// Initialize with BalanceNotifier (called from widget)
  void initializeBalanceNotifier(BuildContext context) {
    try {
      final balanceNotifier = Provider.of<BalanceNotifier>(context, listen: false);
      _balanceNotifier = balanceNotifier;
      _positionUpdater.setBalanceNotifier(balanceNotifier);
      
      // Listen to balance changes to update profile display
      balanceNotifier.addListener(_onBalanceUpdated);
      
      // Initialize position updater with current positions if available
      if (_openPositions.isNotEmpty) {
        _positionUpdater.setPositions(_openPositions);
      }
      
      // Now start auto-updating positions every 5 seconds
      _positionUpdater.startAutoUpdate(interval: const Duration(seconds: 5));
      
      // Also refresh balance from API periodically (every 30 seconds) to ensure accuracy
      // This ensures balance stays in sync even if local calculations drift
      _balanceRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        balanceNotifier.loadBalance();
      });
    } catch (e) {
      // BalanceNotifier might not be in context, that's okay
      print('BalanceNotifier not available: $e');
      // Still start updates even without BalanceNotifier
      _positionUpdater.startAutoUpdate(interval: const Duration(seconds: 5));
    }
  }
  
  /// Called when balance is updated
  void _onBalanceUpdated() {
    // Notify listeners to update profile display with new balance
    notifyListeners();
  }
  
  /// Called when positions are updated from real-time service
  void _onPositionsUpdated() {
    if (_positionUpdater.positions.isNotEmpty) {
      _openPositions = _positionUpdater.positions;
      
      // Calculate profit/loss from updated positions
      final totalPL = _calculateTotalProfitLoss();
      
      // Update balance with unrealized P/L if BalanceNotifier is available
      // The base balance should be the cash balance, and we add unrealized P/L
      // However, PositionUpdater already handles balance updates based on position value changes
      // So we just need to notify listeners to update the profit display
      
      print('📊 Positions Updated: ${_openPositions.length} positions, Total P/L: \$${totalPL.toStringAsFixed(2)}');
      
      notifyListeners();
    }
  }
  
  /// Initialize position updater with initial positions
  void _initializePositionUpdater() {
    // Initialize total value after first load for balance tracking
    if (_openPositions.isNotEmpty) {
      // Set positions in updater to initialize total value tracking
      _positionUpdater.setPositions(_openPositions);
    }
  }
  
  /// Start real-time updates (can be called manually)
  void startRealTimeUpdates({Duration? interval}) {
    _positionUpdater.startAutoUpdate(interval: interval);
  }
  
  /// Stop real-time updates (e.g., when user navigates away)
  void stopRealTimeUpdates() {
    _positionUpdater.stopAutoUpdate();
  }
  
  /// Get real-time update status
  bool get isRealTimeActive => _positionUpdater.isActive;

  Future<void> loadProfile() async {
    if (_isLoading) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      // Pass the selected time filter to get filtered chart data
      _userProfile = await _userService.getProfile(
        timeFilter: _selectedTimeFilter != 'All' ? _selectedTimeFilter : null,
      );
      
      // Sync balance from BalanceNotifier if available
      // This ensures the displayed balance reflects real-time updates
      if (_balanceNotifier != null && _userProfile != null) {
        // If BalanceNotifier has a balance, use it; otherwise use profile balance
        if (_balanceNotifier!.balance > 0) {
          // BalanceNotifier balance is already set, keep it
        } else if (_userProfile!.balance != null) {
          // Initialize BalanceNotifier with profile balance
          _balanceNotifier!.updateBalance(_userProfile!.balance!);
        }
      }
      
      _error = null;
      // If we have a wallet address, load PnL chart from Polymarket (same as leaderboard/public profile)
      try {
        final wallet = await _walletService.getWalletAddress();
        if (wallet.address.isNotEmpty) {
          _profileAddress = wallet.address;
          // Match public profile behavior: load chart/profit in background
          _chartLoading = true;
          notifyListeners();
          _loadChartAndProfitForProfileAddress();
        } else {
          _profileAddress = null;
          _chartLoading = false;
          _profileChartData = null;
          _profileProfitFromPnl = null;
        }
      } catch (_) {
        _profileAddress = null;
        _chartLoading = false;
        _profileChartData = null;
        _profileProfitFromPnl = null;
      }
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load profile';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadPositions({String? type}) async {
    if (_isLoadingPositions) return;

    _isLoadingPositions = true;
    notifyListeners();

    try {
      // Load both open and closed positions
      final openPositions = await _userService.getPositions(type: 'open');
      final closedPositions = await _userService.getPositions(type: 'closed');
      
      _openPositions = openPositions;
      _closedPositions = closedPositions;
      
      // Initialize position updater with loaded positions
      // This sets the baseline for tracking value changes
      if (_openPositions.isNotEmpty) {
        _positionUpdater.setPositions(_openPositions);
      }
    } catch (e) {
      // Handle error silently or show message
      print('Error loading positions: $e');
    } finally {
      _isLoadingPositions = false;
      notifyListeners();
    }
  }

  /// Load open positions only
  Future<void> loadOpenPositions() async {
    if (_isLoadingOpenPositions) return;

    _isLoadingOpenPositions = true;
    notifyListeners();

    try {
      final openPositions = await _userService.getPositions(type: 'open');
      _openPositions = openPositions;
      
      // Initialize position updater with loaded positions
      // This sets the baseline for tracking value changes
      if (_openPositions.isNotEmpty) {
        _positionUpdater.setPositions(_openPositions);
      }
      
      // If auto-update is already running, it will handle future updates
      // Otherwise, we'll start it when BalanceNotifier is initialized
    } catch (e) {
      print('Error loading open positions: $e');
    } finally {
      _isLoadingOpenPositions = false;
      notifyListeners();
    }
  }

  /// Load closed positions only
  Future<void> loadClosedPositions() async {
    if (_isLoadingClosedPositions) return;

    _isLoadingClosedPositions = true;
    notifyListeners();

    try {
      final closedPositions = await _userService.getPositions(type: 'closed');
      _closedPositions = closedPositions;
    } catch (e) {
      print('Error loading closed positions: $e');
    } finally {
      _isLoadingClosedPositions = false;
      notifyListeners();
    }
  }

  /// Refresh positions (called after successful trades)
  Future<void> refreshPositions() async {
    await loadPositions();
  }

  void setTimeFilter(String filter) {
    if (_selectedTimeFilter == filter) return;
    _selectedTimeFilter = filter;
    notifyListeners();
    _refetchChartAndProfit();
  }

  /// Refetch only chart + profit for selected time filter (same as public profile).
  Future<void> _refetchChartAndProfit() async {
    _chartLoading = true;
    notifyListeners();
    try {
      if (_profileAddress != null && _profileAddress!.isNotEmpty) {
        await _loadChartAndProfitForProfileAddress();
      } else {
        await loadProfile();
      }
    } catch (e) {
      print('Refetch chart/profit: $e');
      _chartLoading = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    await Future.wait([
      loadProfile(),
      loadPositions(),
    ]);
    // Also trigger position updater refresh
    _positionUpdater.updatePositions();
  }
  
  @override
  void dispose() {
    _positionUpdater.removeListener(_onPositionsUpdated);
    _positionUpdater.stopAutoUpdate();
    _positionUpdater.dispose();
    _balanceNotifier?.removeListener(_onBalanceUpdated);
    _autoUpdateTimer?.cancel();
    _balanceRefreshTimer?.cancel();
    super.dispose();
  }
}

class UserProfile {
  final String username;
  final String handle;
  final String avatarPath;
  final String trades;
  final String followers;
  final String following;
  final String bio;
  final String balance;
  final String profit;
  final List<double> chartData;

  UserProfile({
    required this.username,
    required this.handle,
    required this.avatarPath,
    required this.trades,
    required this.followers,
    required this.following,
    required this.bio,
    required this.balance,
    required this.profit,
    required this.chartData,
  });
}

class ClosedPositionModel {
  final String id;
  final String title;
  final String price;
  final String value;
  final String shares; // Shares as string (e.g., "0.0010")
  final String change;
  final bool isProfit;
  final String iconPath;
  final String marketId;
  final String? polymarketId; // Polymarket ID (preferred for trading)

  ClosedPositionModel({
    required this.id,
    required this.title,
    required this.price,
    required this.value,
    required this.shares,
    required this.change,
    required this.isProfit,
    required this.iconPath,
    required this.marketId,
    this.polymarketId,
  });
}
