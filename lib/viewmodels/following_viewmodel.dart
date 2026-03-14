import 'package:flutter/material.dart';
import '../models/social_model.dart';
import '../services/social_service.dart';
import '../services/polymarket_service.dart';
import '../services/api_service.dart' show ApiException;
import '../core/constants/app_constants.dart';

class FollowingViewModel extends ChangeNotifier {
  final SocialService _socialService = SocialService();
  final PolymarketService _polymarketService = PolymarketService();

  int _selectedTab = 0; // 0 = Following, 1 = Leaderboard
  int get selectedTab => _selectedTab;

  /// Frontend time filter: 24h (default), 7d, 30d, All. Backend uses DAY, WEEK, MONTH, ALL.
  String _selectedTimeFilter = '24h';
  String get selectedTimeFilter => _selectedTimeFilter;
  final List<String> timeFilters = ['24h', '7d', '30d', 'All'];

  // Leaderboard data
  LeaderboardResponse? _allLeaderboard;
  LeaderboardResponse? _friendsLeaderboard;
  
  LeaderboardResponse? get currentLeaderboard {
    return _selectedTab == 0 ? _friendsLeaderboard : _allLeaderboard;
  }

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isLoadingProfit = false;
  bool get isLoadingProfit => _isLoadingProfit;

  String? _error;
  String? get error => _error;

  FollowingViewModel() {
    // Load initial data
    loadLeaderboard();
  }

  void setSelectedTab(int index) {
    if (_selectedTab != index) {
      _selectedTab = index;
      notifyListeners();
      // Load data for the selected tab
      loadLeaderboard();
    }
  }

  void setTimeFilter(String filter) {
    if (_selectedTimeFilter != filter) {
      _selectedTimeFilter = filter;
      notifyListeners();
      // Reload leaderboard with new filter
      loadLeaderboard();
    }
  }

  /// Map frontend time filter (24h, 7d, 30d, All) to backend (DAY, WEEK, MONTH, ALL).
  static String _timePeriodForBackend(String frontendFilter) {
    switch (frontendFilter) {
      case '24h':
        return 'DAY';
      case '7d':
        return 'WEEK';
      case '30d':
        return 'MONTH';
      case 'All':
        return 'ALL';
      default:
        return 'DAY';
    }
  }

  /// Map time filter to Polymarket user-pnl API interval: max, all, 1m, 1w, 1d, 12h, 6h
  static String _pnlIntervalForTimeFilter(String frontendFilter) {
    switch (frontendFilter) {
      case '24h':
        return '1d';
      case '7d':
        return '1w';
      case '30d':
        return '1m';
      case 'All':
        return 'all';
      default:
        return '1d';
    }
  }

  Future<void> loadLeaderboard() async {
    if (_isLoading) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      if (_selectedTab == 0) {
        // Following tab: backend /users/following
        final response = await _socialService.getLeaderboard(
          type: 'following',
          timeFilter: _selectedTimeFilter,
        );
        _friendsLeaderboard = response;
        await _enrichDisplayNamesForUsers();
        _loadProfitDataForUsers();
      } else {
        // Leaderboard tab: Polymarket data-api leaderboard
        final timePeriod = _timePeriodForBackend(_selectedTimeFilter);
        final response = await _polymarketService.getLeaderboard(
          timePeriod: timePeriod,
          limit: 50,
          offset: 0,
        );
        _allLeaderboard = response;
      }

      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load leaderboard';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Enrich following users with display name/username from Gamma (backend now stores only addresses).
  Future<void> _enrichDisplayNamesForUsers() async {
    final leaderboard = _friendsLeaderboard;
    if (leaderboard == null || leaderboard.users.isEmpty) return;

    final needsName = leaderboard.users.where((u) {
      if (u.polymarketAddress == null || !RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(u.polymarketAddress!)) return false;
      final hasName = u.name != null && u.name!.isNotEmpty;
      final hasUsername = u.username != null && u.username!.isNotEmpty;
      return !hasName && !hasUsername;
    }).toList();

    if (needsName.isEmpty) return;

    final updatedMap = <String, SocialUser>{};
    for (final user in needsName) {
      try {
        final profile = await _polymarketService.getUserProfile(user.polymarketAddress!);
        if (profile != null && profile.isNotEmpty) {
          final name = profile['name'] as String? ?? profile['pseudonym'] as String?;
          final username = name != null && name.isNotEmpty ? (name.startsWith('@') ? name : '@$name') : null;
          updatedMap[user.polymarketAddress!] = user.copyWith(
            name: name,
            username: username,
            polymarketUserName: name,
          );
        }
        await Future.delayed(const Duration(milliseconds: 50));
      } catch (e) {
        print('⚠️ [FollowingViewModel] Enrich name for ${user.polymarketAddress}: $e');
      }
    }

    if (updatedMap.isEmpty) return;
    final updatedList = leaderboard.users.map((user) {
      final key = user.polymarketAddress;
      if (key != null && updatedMap.containsKey(key)) return updatedMap[key]!;
      return user;
    }).toList();
    _friendsLeaderboard = LeaderboardResponse(
      type: leaderboard.type,
      timeFilter: leaderboard.timeFilter,
      users: updatedList,
      userRank: leaderboard.userRank,
    );
    notifyListeners();
  }

  /// Load profit data for users that are missing it
  /// Uses Polymarket user-pnl API (Gamma public-profile does not include PnL).
  Future<void> _loadProfitDataForUsers() async {
    final leaderboard = _friendsLeaderboard;
    if (leaderboard == null || leaderboard.users.isEmpty) return;

    // Users who have a Polymarket address and need PnL (showing $0.00 or missing)
    final usersNeedingProfit = leaderboard.users.where((user) {
      if (user.polymarketAddress == null ||
          !RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(user.polymarketAddress!)) {
        return false;
      }
      final pnlDisplay = user.pnlDisplay;
      return pnlDisplay == r'+$0.00' || pnlDisplay == r'$0.00';
    }).toList();

    if (usersNeedingProfit.isEmpty) return;

    _isLoadingProfit = true;
    notifyListeners();

    try {
      final interval = _pnlIntervalForTimeFilter(_selectedTimeFilter);
      final updatedUsers = <SocialUser>[];

      for (final user in usersNeedingProfit) {
        try {
          final result = await _polymarketService.getUserPnlChart(
            user.polymarketAddress!,
            interval,
          );
          final lastPnl = result['lastPnl'] as double?;
          if (lastPnl != null) {
            final formatted = lastPnl >= 0
                ? '+${AppConstants.formatCompactCurrency(lastPnl)}'
                : '-${AppConstants.formatCompactCurrency(-lastPnl)}';
            updatedUsers.add(user.copyWith(
              pnl: lastPnl,
              pnlValue: lastPnl,
              pnlFormatted: formatted,
              profit: formatted,
            ));
          }
          await Future.delayed(const Duration(milliseconds: 80));
        } catch (e) {
          print('⚠️ [FollowingViewModel] Error loading PnL for ${user.polymarketAddress}: $e');
        }
      }

      if (updatedUsers.isNotEmpty) {
        final updatedUsersMap = <String, SocialUser>{};
        for (final updated in updatedUsers) {
          final key = updated.polymarketAddress ?? updated.id ?? '';
          if (key.isNotEmpty) updatedUsersMap[key] = updated;
        }
        final updatedList = leaderboard.users.map((user) {
          final key = user.polymarketAddress ?? user.id ?? '';
          return key.isNotEmpty && updatedUsersMap.containsKey(key)
              ? updatedUsersMap[key]!
              : user;
        }).toList();
        _friendsLeaderboard = LeaderboardResponse(
          type: leaderboard.type,
          timeFilter: leaderboard.timeFilter,
          users: updatedList,
          userRank: leaderboard.userRank,
        );
        notifyListeners();
      }
    } catch (e) {
      print('⚠️ [FollowingViewModel] Error loading profit data: $e');
    } finally {
      _isLoadingProfit = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    await loadLeaderboard();
  }
}

