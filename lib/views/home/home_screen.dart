import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../viewmodels/home_viewmodel.dart';
import '../../viewmodels/setup_viewmodel.dart';
import '../../viewmodels/market_detail_viewmodel.dart';
import '../../viewmodels/search_viewmodel.dart';
import '../../viewmodels/trade_viewmodel.dart';
import '../../services/balance_notifier.dart';
import '../../services/wallet_service.dart';
import '../market_detail/market_detail_screen.dart';
import '../deposit/deposit_screen.dart';
import '../search/search_screen.dart';
import '../following/following_screen.dart';
import '../feed/feed_screen.dart';
import '../profile/profile_screen.dart';
import '../market_detail/widgets/trade_bottom_sheet.dart';
import '../referrals/referrals_screen.dart';
import '../setup/setup_screen.dart';
import 'widgets/prediction_card.dart';
import 'widgets/glass_bottom_nav.dart';

import '../../models/prediction_market_model.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _walletCheckComplete = false;
  bool _redirectToSetup = false;
  bool _redirectScheduled = false;

  @override
  void initState() {
    super.initState();
    _verifyWalletAndEnforceSetup();
  }

  /// Enforce: if wallet is not set up, redirect to Setup so user cannot use the app.
  Future<void> _verifyWalletAndEnforceSetup() async {
    try {
      final status = await WalletService().getWalletStatus();
      if (!mounted) return;
      // Dev bypass: skip redirect when you don't have backend to mark wallet activated
      if (!status.walletActivated && !kDebugMode) {
        setState(() {
          _walletCheckComplete = true;
          _redirectToSetup = true;
        });
        return;
      }
    } catch (_) {
      // On error (e.g. network), allow access to avoid locking user out
      if (!mounted) return;
      setState(() => _walletCheckComplete = true);
      return;
    }
    if (!mounted) return;
    setState(() => _walletCheckComplete = true);
  }

  @override
  Widget build(BuildContext context) {
    if (_redirectToSetup) {
      if (!_redirectScheduled) {
        _redirectScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => ChangeNotifierProvider(
                create: (_) => SetupViewModel(),
                child: const SetupScreen(),
              ),
            ),
          );
        });
      }
      return const Scaffold(
        backgroundColor: AppColors.backgroundColor,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (!_walletCheckComplete) {
      return const Scaffold(
        backgroundColor: AppColors.backgroundColor,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return _HomeScreenContent();
  }
}

class _HomeScreenContent extends StatelessWidget {
  /// Tab order: 0 Home, 1 Leaderboard, 2 Feed, 3 Search, 4 Profile
  Widget _buildTabByIndex(int index) {
    switch (index) {
      case 0:
        return const HomeTab();
      case 1:
        return const FollowingScreen(); // Leaderboard
      case 2:
        return const FeedScreen();
      case 3:
        return ChangeNotifierProvider(
          create: (_) => SearchViewModel(),
          child: const SearchScreen(),
        );
      case 4:
        return const ProfileScreen();
      default:
        return const HomeTab();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Initialize BalanceNotifier in HomeViewModel after build
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final viewModel = Provider.of<HomeViewModel>(context, listen: false);
      viewModel.initializeBalanceNotifier(context);
    });

    return Scaffold(
      backgroundColor: AppColors.backgroundColor,
      body: SafeArea(
        child: Consumer<HomeViewModel>(
          builder: (context, viewModel, child) {
            // Rebuild selected tab widget on every tab switch so each screen reloads.
            return _buildTabByIndex(viewModel.selectedIndex);
          },
        ),
      ),
      bottomNavigationBar: Consumer<HomeViewModel>(
        builder: (context, viewModel, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              iconTheme: const IconThemeData(
                color: Colors.white,
                size: 22,
                opacity: 1.0,
              ),
            ),
            child: GlassBottomNav(
              currentIndex: viewModel.selectedIndex,
              onTap: viewModel.setIndex,
            ),
          );
        },
      ),
    );
  }
}

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<HomeViewModel>(
      builder: (context, viewModel, child) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10),
          child: RefreshIndicator(
            onRefresh: () async {
              final balanceNotifier = Provider.of<BalanceNotifier>(context, listen: false);
              await viewModel.loadMarkets(refresh: true);
              await balanceNotifier.loadBalance();
            },
            child: CustomScrollView(
              slivers: [
                // Step 1: Logo left, Deposit button right — button style: 107x47, radius 12, padding 14/24, bg #94949433
                SliverToBoxAdapter(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Image.asset(
                        AppConstants.logoPath,
                        width: 60,
                        height: 60,
                      ),
                      GestureDetector(
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => const DepositScreen(),
                            ),
                          );
                          if (context.mounted) {
                            Provider.of<BalanceNotifier>(context, listen: false).loadBalance();
                          }
                        },
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 107, minHeight: 47),
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0x33949494),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text(
                            'Deposit',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 20)),
                // Step 2: Total balance, dollar value, % — all centered; Inter, styles as per Figma
                SliverToBoxAdapter(
                  child: Consumer<BalanceNotifier>(
                    builder: (context, balanceNotifier, _) {
                      final balanceStr = AppConstants.formatVolume(balanceNotifier.balance);
                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            'Total balance',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: AppConstants.fontFamily,
                              fontWeight: FontWeight.w500,
                              fontSize: 16,
                              height: 1.0,
                              letterSpacing: -0.24,
                              color: const Color(0xFFD1D1D6),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            balanceStr,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: AppConstants.fontFamily,
                              fontWeight: FontWeight.w600,
                              fontSize: 38,
                              height: 1.0,
                              letterSpacing: -0.24,
                              color: Color(0xFFFFFFFF),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '+0.00%',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: AppConstants.fontFamily,
                              fontWeight: FontWeight.w500,
                              fontSize: 14,
                              height: 1.0,
                              letterSpacing: -0.24,
                              color: Color(0xFF2EAF4E),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
                // Step 3: Tabs Trending | Expiring | New — same design as Following/Leaderboard (gradient active, border inactive)
                SliverToBoxAdapter(
                  child: Row(
                    children: [
                      for (int i = 0; i < viewModel.filters.length; i++) ...[
                        Expanded(
                          child: _HomeFilterTab(
                            text: viewModel.filters[i],
                            isSelected: viewModel.selectedFilter == viewModel.filters[i],
                            onTap: () => viewModel.setFilter(viewModel.filters[i]),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 20)),
                // Categories: All, Sport, Politics & World, Crypto & Finance — no bg, border #282828, icon in gradient circle
                SliverToBoxAdapter(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        _CategoryChip(
                          label: 'All',
                          categoryValue: 'All',
                          icon: Icons.apps,
                          isSelected: viewModel.selectedCategory == 'All',
                          onTap: () => viewModel.setCategory('All'),
                        ),
                        const SizedBox(width: 10),
                        _CategoryChip(
                          label: 'Sport',
                          categoryValue: 'Sports',
                          icon: Icons.emoji_events_outlined,
                          isSelected: viewModel.selectedCategory == 'Sports',
                          onTap: () => viewModel.setCategory('Sports'),
                        ),
                        const SizedBox(width: 10),
                        _CategoryChip(
                          label: 'Politics & World',
                          categoryValue: 'Politics',
                          icon: Icons.public_outlined,
                          isSelected: viewModel.selectedCategory == 'Politics',
                          onTap: () => viewModel.setCategory('Politics'),
                        ),
                        const SizedBox(width: 10),
                        _CategoryChip(
                          label: 'Crypto & Finance',
                          categoryValue: 'Crypto',
                          icon: Icons.currency_bitcoin,
                          isSelected: viewModel.selectedCategory == 'Crypto',
                          onTap: () => viewModel.setCategory('Crypto'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 20)),
                // Markets list or loading/error/empty state
                ..._buildMarketsSlivers(context, viewModel),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Builds slivers for the markets section (loading/error/empty or list of cards).
  List<Widget> _buildMarketsSlivers(BuildContext context, HomeViewModel viewModel) {
    if (viewModel.isLoading) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: const Center(
            child: CircularProgressIndicator(
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF007AFF)),
            ),
          ),
        ),
      ];
    }

    if (viewModel.error != null && viewModel.markets.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Colors.red,
                  size: 48,
                ),
                const SizedBox(height: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Text(
                    viewModel.error!,
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => viewModel.refresh(),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ];
    }

    if (viewModel.markets.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: const Center(
            child: Text(
              'No markets available',
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
          ),
        ),
      ];
    }

    // Exclude markets that show 0% chance
    final filteredMarkets = viewModel.markets.where((m) => m.chance > 0).toList();
    if (filteredMarkets.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: const Center(
            child: Text(
              'No markets available',
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
          ),
        ),
      ];
    }

    final itemCount = filteredMarkets.length;
    return [
      SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final market = filteredMarkets[index];
            final isMatch = PredictionCard.isMatchStyle(market);
            final isMulti = PredictionCard.isMultiOption(market);
            return PredictionCard(
              market: market,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => ChangeNotifierProvider(
                      create: (_) => MarketDetailViewModel.fromMarket(
                        market: market,
                      ),
                      child: const MarketDetailScreen(),
                    ),
                  ),
                );
              },
              onYesTap: (isMatch || isMulti) ? null : () => HomeTab.showTradeSheet(context, market, true),
              onNoTap: (isMatch || isMulti) ? null : () => HomeTab.showTradeSheet(context, market, false),
              onOutcomeTap: isMulti
                  ? (outcomeIndex, isYes) => HomeTab.showTradeSheetForOutcome(
                        context,
                        market,
                        outcomeIndex,
                        isYes,
                      )
                  : null,
              onMatchOutcomeTap: isMatch
                  ? (outcomeIndex) => HomeTab.showTradeSheetForOutcome(context, market, outcomeIndex, true)
                  : null,
            );
          },
          childCount: itemCount,
        ),
      ),
    ];
  }

  static void showTradeSheetForOutcome(
    BuildContext context,
    PredictionMarket market,
    int outcomeIndex,
    bool isYes,
  ) {
    if (outcomeIndex < 0 || outcomeIndex >= market.outcomes.length) return;
    final outcome = market.outcomes[outcomeIndex];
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

  static void showTradeSheet(BuildContext context, PredictionMarket market, bool isYes) {
    // Create outcome from market data if outcomes array is empty
    // For binary markets, we can create Yes/No outcomes from yesPrice
    MarketOutcome outcome;

    if (market.outcomes.isNotEmpty) {
      // Use the first outcome if available
      outcome = market.outcomes.first;
    } else {
      // Create synthetic outcome for binary market
      // For "Yes": use market's yesPrice
      // For "No": use 1 - yesPrice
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

/// Category chip: no bg, border #282828, icon in 24px circle with radial gradient + inset shadow.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.categoryValue,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final String categoryValue;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0x1A2380EA) : Colors.transparent,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            width: 1,
            color: isSelected ? const Color(0xFF2380EA) : const Color(0xFF282828),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const RadialGradient(
                  center: Alignment(0.5, 0),
                  radius: 1.0875,
                  colors: [
                    Color(0xFF060817),
                    Color(0xFF060817),
                    Color(0xFF2380EA),
                  ],
                  stops: [0.0, 0.45, 1.0],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xB2F1F1FD),
                    offset: const Offset(0, 1.2),
                    blurRadius: 2,
                  ),
                ],
              ),
              child: Center(
                child: Icon(icon, color: Colors.white, size: 13),
              ),
            ),
            const SizedBox(width: 3),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Same design as Following/Leaderboard tabs: active = bottom gradient #0B4383, inactive = 1px border #242424.
class _HomeFilterTab extends StatelessWidget {
  const _HomeFilterTab({
    required this.text,
    required this.isSelected,
    required this.onTap,
  });

  final String text;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          gradient: isSelected
              ? const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x00060606),
                    Color(0x00060606),
                    Color(0xFF0B4383),
                  ],
                  stops: [0.0, 0.4444, 0.865],
                )
              : null,
          border: isSelected ? null : const Border(bottom: BorderSide(width: 1, color: Color(0xFF242424))),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: AppConstants.fontFamily,
            fontWeight: FontWeight.w600,
            fontSize: 16,
            height: 1.0,
            letterSpacing: -0.24,
            color: isSelected ? const Color(0xFFFFFFFF) : Colors.grey[500],
          ),
        ),
      ),
    );
  }
}
