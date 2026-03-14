import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../viewmodels/search_viewmodel.dart';
import '../../viewmodels/market_detail_viewmodel.dart';
import '../../viewmodels/trade_viewmodel.dart';
import '../../services/balance_notifier.dart';
import '../../services/social_service.dart';
import '../market_detail/market_detail_screen.dart';
import '../home/widgets/prediction_card.dart';
import '../market_detail/widgets/trade_bottom_sheet.dart';
import '../profile/public_profile_screen.dart';
import '../widgets/gradient_avatar.dart';
import '../../models/prediction_market_model.dart';
import '../../models/user_model.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final SocialService _socialService = SocialService();
  final Map<String, bool> _followLoadingByUser = {};
  final Set<String> _followedUsers = {};

  String _displayHandle(String? name, String? username) {
    final raw = (name?.trim().isNotEmpty == true ? name!.trim() : username?.trim() ?? 'user');
    return raw.startsWith('@') ? raw : '@$raw';
  }

  bool _isValidWallet(String? value) {
    if (value == null || value.isEmpty) return false;
    return RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(value);
  }

  Future<void> _openPublicProfile(UserModel user) async {
    final polymarketAddress = _isValidWallet(user.id) ? user.id : null;
    if (polymarketAddress == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Public profile not available')),
      );
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => PublicProfileScreen(polymarketAddress: polymarketAddress),
      ),
    );
  }

  Future<void> _followUser(UserModel user) async {
    final polymarketAddress = _isValidWallet(user.id) ? user.id : null;
    if (polymarketAddress == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cannot follow: wallet not available')),
      );
      return;
    }

    setState(() {
      _followLoadingByUser[user.id] = true;
    });

    try {
      await _socialService.followUser(polymarketAddress: polymarketAddress);
      if (!mounted) return;
      setState(() {
        _followedUsers.add(user.id);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Following ${_displayHandle(user.name, user.username)}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Follow failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (!mounted) return;
      setState(() {
        _followLoadingByUser[user.id] = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundColor,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundColor,
        elevation: 0,
        toolbarHeight: kToolbarHeight + 5,
        leading: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        title: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Consumer<SearchViewModel>(
          builder: (context, viewModel, child) {
            return Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[600]!.withValues(alpha: 0.3)),
                ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Icon(Icons.search, color: Colors.grey[600], size: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      autofocus: true,
                      onChanged: viewModel.setQuery,
                      maxLines: 1,
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                      decoration: InputDecoration(
                        hintText: 'Search for predictions and users...',
                        hintStyle: TextStyle(color: Colors.grey[600], fontSize: 16),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                        isDense: true,
                      ),
                    ),
                  ),
                  if (viewModel.query.isNotEmpty)
                    GestureDetector(
                      onTap: viewModel.clearQuery,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Colors.grey[800],
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                ],
              ),
              ),
            );
          },
          ),
        ),
        titleSpacing: 0,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

              // Search Results (when searching)
              Consumer<SearchViewModel>(
                builder: (context, viewModel, child) {
                  if (viewModel.query.isNotEmpty) {
                    if (viewModel.isLoading) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(40.0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CircularProgressIndicator(),
                              const SizedBox(height: 12),
                              Text(
                                'Loading events and users...',
                                style: TextStyle(color: Colors.grey[400]),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    
                    if (viewModel.error != null) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(40.0),
                          child: Text(
                            viewModel.error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      );
                    }
                    
                    if (viewModel.markets.isEmpty && viewModel.users.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(40.0),
                          child: Text(
                            'No results found for "${viewModel.query}"',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ),
                      );
                    }
                    
                    // Show search results
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Events (${viewModel.markets.length})',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ...viewModel.markets.map((market) {
                          return PredictionCard(
                            market: market,
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => ChangeNotifierProvider(
                                    create: (_) => MarketDetailViewModel.fromMarket(market: market),
                                    child: const MarketDetailScreen(),
                                  ),
                                ),
                              );
                            },
                            onYesTap: () {
                              _showTradeSheet(context, market, true);
                            },
                            onNoTap: () {
                              _showTradeSheet(context, market, false);
                            },
                          );
                        }).toList(),
                      ],
                    );
                  }
                  
                  // Show recent searches when not searching
                  return const SizedBox.shrink();
                },
              ),

              // Recent Searches (when NOT searching)
              Consumer<SearchViewModel>(
                builder: (context, viewModel, child) {
                  // Only show recent searches when not actively searching
                  if (viewModel.query.isNotEmpty) {
                    return const SizedBox.shrink();
                  }
                  
                  if (viewModel.recentSearches.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(40.0),
                        child: Text(
                          'Start typing to search for markets',
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ),
                    );
                  }
                  
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Recent searches',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ...viewModel.recentSearches.map((market) {
                        return PredictionCard(
                          market: market,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => ChangeNotifierProvider(
                                  create: (_) => MarketDetailViewModel.fromMarket(market: market),
                                  child: const MarketDetailScreen(),
                                ),
                              ),
                            );
                          },
                          onYesTap: () {
                            _showTradeSheet(context, market, true);
                          },
                          onNoTap: () {
                            _showTradeSheet(context, market, false);
                          },
                        );
                      }).toList(),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),

              // Profiles Section (from Gamma search-v2 response)
              Consumer<SearchViewModel>(
                builder: (context, viewModel, child) {
                  // Only show if there are users AND actively searching
                  if (viewModel.query.isEmpty || viewModel.users.isEmpty) {
                    return const SizedBox.shrink();
                  }
                  
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Users',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ...viewModel.users.map((user) {
                        final isFollowing = _followedUsers.contains(user.id);
                        final isFollowingLoading = _followLoadingByUser[user.id] == true;
                        final displayName = (user.name?.trim().isNotEmpty == true
                                ? user.name!.trim()
                                : user.username?.trim() ?? 'User')
                            .replaceFirst(RegExp(r'^@'), '');
                        final handle = _displayHandle(user.name, user.username);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Material(
                            color: const Color(0xFF131313),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => _openPublicProfile(user),
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 14),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    ClipOval(
                                      child: SizedBox(
                                        width: 48,
                                        height: 48,
                                        child: (user.avatarUrl != null &&
                                                user.avatarUrl!.isNotEmpty)
                                            ? Image.network(
                                                AppConstants.buildImageUrl(
                                                    user.avatarUrl!),
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) =>
                                                    GradientAvatar(
                                                  seed: user.id,
                                                  size: 48,
                                                  child: const Icon(
                                                    Icons.person,
                                                    color: Colors.white,
                                                    size: 24,
                                                  ),
                                                ),
                                              )
                                            : GradientAvatar(
                                                seed: user.id,
                                                size: 48,
                                                child: const Icon(
                                                  Icons.person,
                                                  color: Colors.white,
                                                  size: 24,
                                                ),
                                              ),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            displayName,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 16,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            handle,
                                            style: TextStyle(
                                              color: Colors.grey[400],
                                              fontSize: 14,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Material(
                                      color: isFollowing
                                          ? const Color(0xFF2A2A2A)
                                          : const Color(0xFF2A2A2A),
                                      borderRadius: BorderRadius.circular(10),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: (isFollowing || isFollowingLoading)
                                            ? null
                                            : () => _followUser(user),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 20, vertical: 10),
                                          child: isFollowingLoading
                                              ? const SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    valueColor:
                                                        AlwaysStoppedAnimation<
                                                            Color>(Colors
                                                            .white),
                                                  ),
                                                )
                                              : Text(
                                                  isFollowing
                                                      ? 'Following'
                                                      : 'Follow',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight:
                                                        FontWeight.w500,
                                                    fontSize: 14,
                                                  ),
                                                ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  void _showTradeSheet(BuildContext context, PredictionMarket market, bool isYes) {
    if (market.outcomes.isEmpty) return;
    
    // Create outcome from market data if outcomes array is empty
    MarketOutcome outcome;
    
    if (market.outcomes.isNotEmpty) {
      // Use the first outcome if available
      outcome = market.outcomes.first;
    } else {
      // Create synthetic outcome for binary market
      outcome = MarketOutcome(
        title: isYes ? 'Yes' : 'No',
        volume: market.volume,
        yesPrice: isYes ? market.yesPrice : (1 - market.yesPrice),
      );
    }
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => ChangeNotifierProvider(
        create: (_) => TradeViewModel(
          market: market,
          outcome: outcome,
          isYes: isYes,
          balanceNotifier: Provider.of<BalanceNotifier>(context, listen: false),
        ),
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: const TradeBottomSheet(),
        ),
      ),
    );
  }
}