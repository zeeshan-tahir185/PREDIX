import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../models/trade_model.dart';
import '../services/user_service.dart';
import '../services/social_service.dart';
import '../services/polymarket_service.dart';
import '../core/constants/app_constants.dart';
import '../services/api_service.dart' show ApiException;

/// User Profile data structure for UI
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

class PublicProfileViewModel extends ChangeNotifier {
  final UserService _userService = UserService();
  final SocialService _socialService = SocialService();
  final PolymarketService _polymarketService = PolymarketService();
  final String? polymarketAddress;
  final String? username; // Optional, for backward compatibility

  PublicProfileViewModel({
    this.polymarketAddress,
    this.username,
  }) : assert(polymarketAddress != null || username != null, 'Either polymarketAddress or username must be provided');

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  UserModel? _userProfile;
  
  bool _isFollowing = false;
  bool get isFollowing => _isFollowing;
  
  bool _isFollowingLoading = false;
  bool get isFollowingLoading => _isFollowingLoading;
  
  List<String> get timeFilters => ['24h', '7d', '30d', 'All'];
  String _selectedTimeFilter = '24h';
  String get selectedTimeFilter => _selectedTimeFilter;

  bool _chartLoading = false;
  bool get chartLoading => _chartLoading;

  /// For chart hover tooltip: raw PnL values and Unix timestamps (from Polymarket PnL API).
  List<double>? _chartRawValues;
  List<int>? _chartTimestamps;
  List<double>? get chartRawValues => _chartRawValues;
  List<int>? get chartTimestamps => _chartTimestamps;

  void setTimeFilter(String filter) {
    if (_selectedTimeFilter == filter) return;
    _selectedTimeFilter = filter;
    notifyListeners();
    _refetchChartAndProfit();
  }

  /// Refetch only chart + profit for current time filter (no full profile reload).
  Future<void> _refetchChartAndProfit() async {
    _chartLoading = true;
    notifyListeners();
    try {
      if (polymarketAddress != null && _userProfile != null) {
        await _loadChartAndProfitForAddress();
      } else if (username != null) {
        final backendUser = await _userService.getPublicProfile(
          username!,
          timeFilter: _selectedTimeFilter != 'All' ? _selectedTimeFilter : null,
        );
        _userProfile = backendUser;
      }
      notifyListeners();
    } catch (e) {
      print('Refetch chart/profit: $e');
      notifyListeners();
    } finally {
      _chartLoading = false;
      notifyListeners();
    }
  }

  // Position tab: 0 = Open, 1 = Closed
  int _positionTabIndex = 0;
  int get positionTabIndex => _positionTabIndex;
  void setPositionTab(int index) {
    if (_positionTabIndex != index) {
      _positionTabIndex = index;
      notifyListeners();
    }
  }

  // Open/Closed positions (last 20 each)
  List<Position> _openPositions = [];
  List<Position> get openPositions => _openPositions;
  List<Position> _closedPositions = [];
  List<Position> get closedPositions => _closedPositions;

  bool _openLoading = false;
  bool get openLoading => _openLoading;
  bool _closedLoading = false;
  bool get closedLoading => _closedLoading;

  String? _openError;
  String? get openError => _openError;
  String? _closedError;
  String? get closedError => _closedError;

  UserProfile? get userProfile {
    if (_userProfile == null) return null;
    
    // Ensure username always has @ prefix
    String displayUsername = _userProfile!.username ?? username ?? 'User';
    if (!displayUsername.startsWith('@')) {
      displayUsername = '@$displayUsername';
    }
    
    return UserProfile(
      username: displayUsername,
      handle: _userProfile!.handle ?? _userProfile!.name ?? 'User',
      avatarPath: _userProfile!.avatarUrl ?? _userProfile!.avatarPath ?? '',
      trades: _userProfile!.trades ?? '0',
      followers: AppConstants.formatCount(_userProfile!.followers),
      following: AppConstants.formatCount(_userProfile!.following),
      bio: _userProfile!.bio ?? '',
      balance: _userProfile!.balance != null 
          ? '\$${_userProfile!.balance!.toStringAsFixed(2)}'
          : '\$0.00',
      profit: _userProfile!.profit ?? '\$0.00',
      chartData: _userProfile!.chartData ?? [],
    );
  }

  String? _resolveProfileWalletAddress() {
    if (polymarketAddress != null &&
        RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(polymarketAddress!)) {
      return polymarketAddress;
    }
    final id = _userProfile?.id;
    if (id != null && RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(id)) {
      return id;
    }
    return null;
  }

  Future<void> _refreshFollowerStats() async {
    final wallet = _resolveProfileWalletAddress();
    if (wallet == null || _userProfile == null) return;
    try {
      final stats = await _userService.getUserStats(polymarketAddress: wallet);
      _userProfile = _userProfile!.copyWith(
        followers: stats['followers']?.toString() ?? _userProfile!.followers,
        following: stats['following']?.toString() ?? _userProfile!.following,
      );
    } catch (_) {
      // Keep existing values if stats call fails.
    }
  }

  Future<void> loadProfile() async {
    if (_isLoading) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      if (polymarketAddress != null) {
        // Load public profile from Polymarket gamma-api (public-profile?address=proxyWallet)
        final gammaProfile = await _polymarketService.getUserProfile(polymarketAddress!);
        if (gammaProfile != null && gammaProfile.isNotEmpty) {
          _userProfile = UserModel.fromGammaPublicProfileJson(gammaProfile);
          // Load chart + profit in background so screen does not wait
          _chartLoading = true;
          notifyListeners();
          _loadChartAndProfitForAddress();
        } else {
          // Fallback to backend if gamma returns 404
          _userProfile = await _userService.getPublicProfileByAddress(
            polymarketAddress!,
            timeFilter: _selectedTimeFilter != 'All' ? _selectedTimeFilter : null,
          );
        }
      } else if (username != null) {
        _userProfile = await _userService.getPublicProfile(
          username!,
          timeFilter: _selectedTimeFilter != 'All' ? _selectedTimeFilter : null,
        );
      } else {
        throw ApiException('Either polymarketAddress or username must be provided');
      }
      
      // Run following check and positions in parallel so screen appears as soon as slowest finishes
      await Future.wait([
        _checkFollowingStatus(),
        _refreshFollowerStats(),
        loadOpenPositions(),
        loadClosedPositions(),
      ]);

      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load profile';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Map app time filter to Polymarket user-pnl API interval.
  /// API intervals: 'max', 'all', '1m', '1w', '1d', '12h', '6h'
  static String _appTimeFilterToPnlInterval(String appFilter) {
    switch (appFilter) {
      case '24h':
        return '1d';
      case '7d':
        return '1w';
      case '30d':
        return '1m';
      case 'All':
        return 'all';
      default:
        return 'all';
    }
  }

  /// Load chart data and profit: prefer Polymarket user-pnl API by address, fallback to backend.
  /// Called after gamma profile load and on time filter change.
  Future<void> _loadChartAndProfitForAddress() async {
    if (polymarketAddress == null || _userProfile == null) return;
    try {
      final interval = _appTimeFilterToPnlInterval(_selectedTimeFilter);
      final result = await _polymarketService.getUserPnlChart(polymarketAddress!, interval);
      final chartData = result['chartData'] as List<double>? ?? [];
      final rawValues = result['rawValues'] as List<double>? ?? [];
      final rawTimestamps = result['rawTimestamps'] as List<int>? ?? [];
      final lastPnl = result['lastPnl'] as double?;
      if (chartData.isNotEmpty) {
        final profitStr = lastPnl != null
            ? (lastPnl >= 0
                ? '+${AppConstants.formatCompactCurrency(lastPnl)}'
                : '-${AppConstants.formatCompactCurrency(-lastPnl)}')
            : (_userProfile!.profit ?? '\$0.00');
        _chartRawValues = rawValues.isNotEmpty ? rawValues : null;
        _chartTimestamps = rawTimestamps.isNotEmpty ? rawTimestamps : null;
        _userProfile = _userProfile!.copyWith(
          chartData: chartData,
          profit: profitStr,
        );
      } else {
        _chartRawValues = null;
        _chartTimestamps = null;
        // Fallback to backend when API returns no data
        final backendUser = await _userService.getPublicProfileByAddress(
          polymarketAddress!,
          timeFilter: _selectedTimeFilter != 'All' ? _selectedTimeFilter : null,
        );
        _chartRawValues = null;
        _chartTimestamps = null;
        _userProfile = _userProfile!.copyWith(
          chartData: backendUser.chartData,
          profit: backendUser.profit,
        );
      }
    } catch (e) {
      _chartRawValues = null;
      _chartTimestamps = null;
      try {
        final backendUser = await _userService.getPublicProfileByAddress(
          polymarketAddress!,
          timeFilter: _selectedTimeFilter != 'All' ? _selectedTimeFilter : null,
        );
        _chartRawValues = null;
        _chartTimestamps = null;
        _userProfile = _userProfile!.copyWith(
          chartData: backendUser.chartData,
          profit: backendUser.profit,
        );
      } catch (e2) {
        print('Chart/profit load for address: $e');
      }
    } finally {
      _chartLoading = false;
      notifyListeners();
    }
  }

  /// Load open positions (last 20). Uses gamma-api when polymarketAddress set, else backend.
  Future<void> loadOpenPositions() async {
    _openLoading = true;
    _openError = null;
    notifyListeners();

    try {
      final positions = await _userService.getPublicPositions(
        polymarketAddress: polymarketAddress,
        username: username,
        type: 'open',
        timeFilter: _selectedTimeFilter,
      );
      _openPositions = positions.take(20).toList();
      _openError = null;
    } catch (e) {
      _openError = e is ApiException ? e.message : 'Failed to load open positions';
      _openPositions = [];
      print('Error loading open positions: $e');
    } finally {
      _openLoading = false;
      notifyListeners();
    }
  }

  /// Load closed positions (last 20). Uses gamma-api when polymarketAddress set, else backend.
  Future<void> loadClosedPositions() async {
    _closedLoading = true;
    _closedError = null;
    notifyListeners();

    try {
      final positions = await _userService.getPublicPositions(
        polymarketAddress: polymarketAddress,
        username: username,
        type: 'closed',
        timeFilter: _selectedTimeFilter,
      );
      _closedPositions = positions.take(20).toList();
      _closedError = null;
    } catch (e) {
      _closedError = e is ApiException ? e.message : 'Failed to load closed positions';
      _closedPositions = [];
      print('Error loading closed positions: $e');
    } finally {
      _closedLoading = false;
      notifyListeners();
    }
  }

  /// Check if current user is following this profile
  Future<void> _checkFollowingStatus() async {
    if (_userProfile == null) return;
    
    try {
      // Always prefer polymarketAddress if available, otherwise use userId
      final addressToUse = polymarketAddress ?? 
          (_userProfile!.id.startsWith('0x') && 
           RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(_userProfile!.id) 
           ? _userProfile!.id 
           : null);
      
      // Only pass the parameter we need - never both
      if (addressToUse != null) {
        _isFollowing = await _socialService.isFollowing(
          polymarketAddress: addressToUse,
        );
      } else {
        _isFollowing = await _socialService.isFollowing(
          userId: _userProfile!.id,
        );
      }
    } catch (e) {
      print('Error checking following status: $e');
      _isFollowing = false;
    }
  }

  /// Follow this user
  Future<void> followUser() async {
    if (_isFollowingLoading || _userProfile == null) return;
    
    _isFollowingLoading = true;
    notifyListeners();
    
    try {
      // Always prefer polymarketAddress if available, otherwise use userId
      final addressToUse = polymarketAddress ?? 
          (_userProfile!.id.startsWith('0x') && 
           RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(_userProfile!.id) 
           ? _userProfile!.id 
           : null);
      
      final displayName = _userProfile!.name ?? _userProfile!.username ?? _userProfile!.handle;
      final displayUsername = _userProfile!.username?.startsWith('@') == true
          ? _userProfile!.username!
          : (_userProfile!.username != null && _userProfile!.username!.isNotEmpty
              ? (_userProfile!.username!.startsWith('@') ? _userProfile!.username! : '@${_userProfile!.username}')
              : null);
      final nameStr = displayName != null && displayName.isNotEmpty ? displayName : null;
      final usernameStr = displayUsername != null && displayUsername.isNotEmpty ? displayUsername : null;

      if (addressToUse != null) {
        await _socialService.followUser(
          polymarketAddress: addressToUse,
          username: usernameStr,
          name: nameStr,
        );
      } else {
        await _socialService.followUser(
          userId: _userProfile!.id,
          username: usernameStr,
          name: nameStr,
        );
      }
      
      _isFollowing = true;
      // Reload stats from backend to get accurate follower count
      if (_userProfile != null && addressToUse != null) {
        try {
          final stats = await _userService.getUserStats(polymarketAddress: addressToUse);
          _userProfile = _userProfile!.copyWith(
            followers: stats['followers']?.toString() ?? '0',
          );
        } catch (e) {
          // Fallback to optimistic update if stats fail
          final currentFollowers = int.tryParse(_userProfile!.followers ?? '0') ?? 0;
          _userProfile = _userProfile!.copyWith(
            followers: (currentFollowers + 1).toString(),
          );
        }
      } else if (_userProfile != null) {
        // Optimistic update for local users
        final currentFollowers = int.tryParse(_userProfile!.followers ?? '0') ?? 0;
        _userProfile = _userProfile!.copyWith(
          followers: (currentFollowers + 1).toString(),
        );
      }
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to follow user';
      rethrow;
    } finally {
      _isFollowingLoading = false;
      notifyListeners();
    }
  }

  /// Unfollow this user
  Future<void> unfollowUser() async {
    if (_isFollowingLoading || _userProfile == null) return;
    
    _isFollowingLoading = true;
    notifyListeners();
    
    try {
      // Always prefer polymarketAddress if available, otherwise use userId
      final addressToUse = polymarketAddress ?? 
          (_userProfile!.id.startsWith('0x') && 
           RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(_userProfile!.id) 
           ? _userProfile!.id 
           : null);
      
      // Only pass the parameter we need - never both
      if (addressToUse != null) {
        await _socialService.unfollowUser(
          polymarketAddress: addressToUse,
        );
      } else {
        await _socialService.unfollowUser(
          userId: _userProfile!.id,
        );
      }
      
      _isFollowing = false;
      // Update followers count optimistically
      if (_userProfile != null) {
        final currentFollowers = int.tryParse(_userProfile!.followers ?? '0') ?? 0;
        _userProfile = _userProfile!.copyWith(
          followers: (currentFollowers > 0 ? currentFollowers - 1 : 0).toString(),
        );
      }
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to unfollow user';
      rethrow;
    } finally {
      _isFollowingLoading = false;
      notifyListeners();
    }
  }
}
