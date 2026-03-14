import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';
import '../../controller/leaderboard_day_item.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../viewmodels/profile_viewmodel.dart';
import '../../services/markets_service.dart';
import '../../services/api_service.dart' show ApiException;
import '../../services/balance_notifier.dart';
import '../../viewmodels/trade_viewmodel.dart';
import '../../models/prediction_market_model.dart';
import '../settings/settings_screen.dart';
import '../settings/edit_profile_screen.dart';
import '../deposit/deposit_screen.dart';
import '../market_detail/widgets/trade_bottom_sheet.dart';
import '../referrals/referrals_screen.dart';
import '../widgets/gradient_avatar.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _selectedPositionsTab = 0; // 0 = Open Positions, 1 = Closed Positions

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) {
        final viewModel = ProfileViewModel();
        // Initialize BalanceNotifier after build
        WidgetsBinding.instance.addPostFrameCallback((_) {
          viewModel.initializeBalanceNotifier(context);
        });
        return viewModel;
      },
      child: Scaffold(
        backgroundColor: AppColors.backgroundColor,
        body: SafeArea(
          child: Consumer<ProfileViewModel>(
            builder: (context, viewModel, child) {
              if (viewModel.userProfile == null && viewModel.error != null) {
                return Padding(
                  padding: const EdgeInsets.all(20.0),
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 48, color: Colors.grey[600]),
                        const SizedBox(height: 16),
                        Text(
                          viewModel.error!,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey[400], fontSize: 14),
                        ),
                        const SizedBox(height: 24),
                        TextButton.icon(
                          onPressed: () => viewModel.loadProfile(),
                          icon: const Icon(Icons.refresh, color: Colors.white),
                          label: const Text('Retry', style: TextStyle(color: Colors.white)),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () async {
                  await viewModel.loadProfile();
                  await viewModel.loadPositions();
                },
                color: const Color(0xFF34C759),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: viewModel.userProfile == null
                        ? const Center(child: CircularProgressIndicator())
                        : Builder(
                    builder: (context) {
                      final profile = viewModel.userProfile!;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Header: gift left, share + settings right
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => const ReferralsScreen(),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.card_giftcard_outlined, color: Colors.white, size: 24),
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: () { /* share */ },
                                    icon: const Icon(Icons.ios_share, color: Colors.white, size: 22),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                                  ),
                                  IconButton(
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (context) => const SettingsScreen(),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.settings_outlined, color: Colors.white, size: 22),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Single card: from below header to above chart (chart not included)
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F0F0F),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: const Color(0xFF1F1F1F),
                                width: 1.03,
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Gradient banner card
                                  Stack(
                                    clipBehavior: Clip.none,
                                    alignment: Alignment.bottomCenter,
                                    children: [
                                      Container(
                                        height: 100,
                                        width: double.infinity,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(20),
                                          gradient: const LinearGradient(
                                            begin: Alignment.centerLeft,
                                            end: Alignment.centerRight,
                                            colors: [
                                              Color(0xFFFFFFFF),
                                              Color(0xFFE8EEFF),
                                              Color(0xFFD4DCF7),
                                            ],
                                          ),
                                        ),
                                      ),
                                      // Avatar overlapping bottom of banner
                                      Positioned(
                                        bottom: -48,
                                        child: GestureDetector(
                                          onTap: () {
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (context) => ChangeNotifierProvider.value(
                                                  value: viewModel,
                                                  child: const EditProfileScreen(),
                                                ),
                                              ),
                                            );
                                          },
                                          child: Container(
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(color: const Color(0xFF0F0F0F), width: 4.11),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black.withValues(alpha: 0.2),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 2),
                                                ),
                                              ],
                                            ),
                                            child: ClipOval(
                                              child: SizedBox(
                                                width: 96,
                                                height: 96,
                                                child: profile.avatarPath.isEmpty
                                                    ? GradientAvatar(
                                                        seed: profile.username.isNotEmpty ? profile.username : profile.handle,
                                                        size: 96,
                                                        child: const Icon(Icons.person, size: 48, color: Colors.white),
                                                      )
                                                    : AppConstants.isNetworkUrl(profile.avatarPath)
                                                        ? Image.network(
                                                            AppConstants.buildImageUrl(profile.avatarPath),
                                                            width: 96,
                                                            height: 96,
                                                            fit: BoxFit.cover,
                                                            errorBuilder: (_, __, ___) => GradientAvatar(
                                                                  seed: profile.username.isNotEmpty ? profile.username : profile.handle,
                                                                  size: 96,
                                                                  child: const Icon(Icons.person, size: 48, color: Colors.white),
                                                                ),
                                                          )
                                                        : Image.asset(
                                                            profile.avatarPath,
                                                            width: 96,
                                                            height: 96,
                                                            fit: BoxFit.cover,
                                                            errorBuilder: (_, __, ___) => Container(
                                                                  color: const Color(0xFF2A2A2A),
                                                                  child: const Icon(Icons.person, size: 48, color: Colors.grey),
                                                                ),
                                                          ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 56),

                                  // Name - centered
                                  Text(
                                    profile.handle,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  // Bio - centered, lighter grey
                                  GestureDetector(
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (context) => ChangeNotifierProvider.value(
                                            value: viewModel,
                                            child: const EditProfileScreen(),
                                          ),
                                        ),
                                      );
                                    },
                                    child: Text(
                                      profile.bio.isEmpty ? 'Add a bio' : profile.bio,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.grey[400],
                                        fontSize: 14,
                                        height: 1.3,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(height: 16),

                                  // Stats section: border + box-shadows (Trades, Followers, Following)
                                  Container(
                                    padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0F0F0F),
                                      borderRadius: BorderRadius.circular(20.54),
                                      border: Border.all(
                                        color: const Color(0xFF191919),
                                        width: 1.03,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x40151414),
                                          offset: Offset(-1.03, 7.19),
                                          blurRadius: 16.43,
                                        ),
                                        BoxShadow(
                                          color: Color(0x36151414),
                                          offset: Offset(-5.13, 28.75),
                                          blurRadius: 29.78,
                                        ),
                                        BoxShadow(
                                          color: Color(0x21151414),
                                          offset: Offset(-11.3, 65.72),
                                          blurRadius: 40.05,
                                        ),
                                        BoxShadow(
                                          color: Color(0x0A151414),
                                          offset: Offset(-19.51, 116.04),
                                          blurRadius: 47.24,
                                        ),
                                        BoxShadow(
                                          color: Color(0x00151414),
                                          offset: Offset(-29.78, 181.76),
                                          blurRadius: 51.34,
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                                      children: [
                                        _buildStatItem(profile.trades, 'Trades'),
                                        _buildStatItem(profile.followers, 'Followers'),
                                        _buildStatItem(profile.following, 'Following'),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Financial: balance + profit (outside card, with chart)
                          Text(
                            profile.balance,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                profile.profit.startsWith('-') ? Icons.arrow_drop_down : Icons.arrow_drop_up,
                                color: _getProfitColor(profile.profit),
                                size: 20,
                              ),
                              Text(
                                profile.profit,
                                style: TextStyle(
                                  color: _getProfitColor(profile.profit),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // Chart (same left/right padding as rest of content)
                          SizedBox(
                            height: 120,
                            width: double.infinity,
                            child: (viewModel.isLoading || viewModel.chartLoading)
                                ? Shimmer.fromColors(
                                    baseColor: const Color(0xFF2A2A2C),
                                    highlightColor: const Color(0xFF3A3A3C),
                                    child: Container(
                                      width: double.infinity,
                                      height: double.infinity,
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  )
                                : CustomPaint(
                                    key: ValueKey('${viewModel.selectedTimeFilter}_${profile.chartData.length}'),
                                    painter: ChartPainter(
                                      data: profile.chartData,
                                      color: _getProfitColor(profile.profit),
                                      timeFilter: viewModel.selectedTimeFilter,
                                      fillUnderLine: true,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 8),
                          // Dotted line below chart (4px dots, #272727)
                          LayoutBuilder(
                            builder: (context, constraints) {
                              const dotSize = 4.0;
                              const gap = 4.0;
                              final count = ((constraints.maxWidth + gap) / (dotSize + gap)).floor().clamp(1, 300);
                              return SizedBox(
                                height: dotSize,
                                child: Row(
                                  children: List.generate(count, (i) => Container(
                                    margin: EdgeInsets.only(right: i < count - 1 ? gap : 0),
                                    width: dotSize,
                                    height: dotSize,
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xFF272727),
                                    ),
                                  )),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 12),

                          // Time period: 1D, 1W, 1M, 1YR
                          _buildTimeFilters(viewModel),
                          const SizedBox(height: 16),

                          // Deposit button - full width
                          SizedBox(
                            width: double.infinity,
                            child: Material(
                              color: const Color(0xFF2A2A2A),
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => const DepositScreen(),
                                    ),
                                  );
                                },
                                borderRadius: BorderRadius.circular(12),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 14),
                                  child: Center(
                                    child: Text(
                                      'Deposit',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 28),

                          // Positions section
                          const Text(
                            'Positions',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Tabs: Open Positions | Closed Positions
                          Row(
                            children: [
                              _buildPositionsTab('Open Positions', _selectedPositionsTab == 0, () {
                                setState(() => _selectedPositionsTab = 0);
                                viewModel.loadOpenPositions();
                              }),
                              const SizedBox(width: 24),
                              _buildPositionsTab('Closed Positions', _selectedPositionsTab == 1, () {
                                setState(() => _selectedPositionsTab = 1);
                                viewModel.loadClosedPositions();
                              }),
                            ],
                          ),
                          const SizedBox(height: 16),
                          if (_selectedPositionsTab == 0) ...[
                            if (viewModel.isLoadingOpenPositions)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 32),
                                child: Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00C853)),
                                    ),
                                  ),
                                ),
                              )
                            else if (viewModel.openPositions.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Center(
                                  child: Text(
                                    'No open positions',
                                    style: TextStyle(color: Colors.grey[600], fontSize: 14),
                                  ),
                                ),
                              )
                            else
                              ..._buildGroupedPositions(viewModel.openPositions, viewModel, isOpen: true),
                          ] else ...[
                            if (viewModel.isLoadingClosedPositions)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 32),
                                child: Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00C853)),
                                    ),
                                  ),
                                ),
                              )
                            else if (viewModel.closedPositions.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Center(
                                  child: Text(
                                    'No closed positions',
                                    style: TextStyle(color: Colors.grey[600], fontSize: 14),
                                  ),
                                ),
                              )
                            else
                              ..._buildGroupedPositions(viewModel.closedPositions, viewModel, isOpen: false),
                          ],
                          const SizedBox(height: 88),
                        ],
                      );
                    },
                  ),
                ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  static const Map<String, String> _timeFilterLabels = {
    '24h': '1D',
    '7d': '1W',
    '30d': '1M',
    'All': '1YR',
  };

  Widget _buildTimeFilters(ProfileViewModel viewModel) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(viewModel.timeFilters.length, (index) {
        final filter = viewModel.timeFilters[index];
        final isSelected = viewModel.selectedTimeFilter == filter;
        final label = _timeFilterLabels[filter] ?? filter;

        return Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onTap: () => viewModel.setTimeFilter(filter),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isSelected ? const Color(0xFF1D1D1D) : Colors.transparent,
                  width: 0.93,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.grey[500],
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildPositionsTab(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: isSelected ? const Color(0xFF007BFF) : Colors.grey[400],
              fontSize: 15,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
          const SizedBox(height: 6),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 2,
            width: isSelected ? (label == 'Open Positions' ? 115 : 125) : 0,
            decoration: const BoxDecoration(
              color: Color(0xFF007BFF),
              borderRadius: BorderRadius.all(Radius.circular(1)),
            ),
          ),
        ],
      ),
    );
  }

  /// Get color for profit display (green for profit, red for loss)
  Color _getProfitColor(String profitString) {
    // Remove $ and parse the value
    final cleanString = profitString.replaceAll(RegExp(r'[^\d.-]'), '');
    final value = double.tryParse(cleanString) ?? 0.0;

    // Return green for positive, red for negative
    return value >= 0
        ? const Color(0xFF4ADE80) // Green for profit
        : const Color(0xFFE92F2F); // Red for loss
  }

  Widget _buildStatItem(String value, String label) {
    final display = value.isEmpty ? '0' : value;
    return Column(
      children: [
        Text(
          display,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            color: Colors.grey[400],
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  Widget _buildMenuItem(String title, String value,
      {bool showArrow = true, VoidCallback? onTap}) {
    Widget content = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF131313),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 16,
            ),
          ),
          Row(
            children: [
              if (value.isNotEmpty)
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              if (showArrow) ...[
                const SizedBox(width: 8),
                Icon(
                    Icons.arrow_forward_ios, color: Colors.grey[600], size: 16),
              ],
            ],
          ),
        ],
      ),
    );

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        child: content,
      );
    }

    return content;
  }

  Widget _buildExpandableSection({
    required String title,
    required int count,
    required bool isExpanded,
    required VoidCallback onToggle,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF131313),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          GestureDetector(
            onTap: onToggle,
            child: Container(
              padding: const EdgeInsets.all(16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.grey[800],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$count',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Icon(
                    isExpanded ? Icons.keyboard_arrow_up : Icons
                        .keyboard_arrow_down,
                    color: Colors.grey[600],
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: child,
            ),
        ],
      ),
    );
  }

  List<Widget> _buildGroupedPositions(List<ClosedPositionModel> positions,
      ProfileViewModel viewModel, {
        required bool isOpen,
      }) {
    if (positions.isEmpty) {
      return [];
    }

    // For now, just show all positions in a list
    // TODO: Group by date when date fields are available in Position model
    return positions.map<Widget>((position) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: _buildPositionItem(position, viewModel, isOpen: isOpen),
      );
    }).toList();
  }

  Widget _buildPositionItem(ClosedPositionModel position,
      ProfileViewModel viewModel, {required bool isOpen}) {
    final sharesDisplay = position.shares.isEmpty ? '0' : _formatShares(position.shares);
    final subtitle = '${position.price} • $sharesDisplay Shares';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1A1A),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          ClipOval(
            child: SizedBox(
              width: 44,
              height: 44,
              child: position.iconPath.isEmpty
                  ? Container(
                      color: Colors.grey[800],
                      child: const Icon(Icons.image, size: 22, color: Colors.grey),
                    )
                  : AppConstants.isNetworkUrl(position.iconPath)
                      ? Image.network(
                          AppConstants.buildImageUrl(position.iconPath),
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => Container(
                            color: Colors.grey[800],
                            child: const Icon(Icons.image, size: 22, color: Colors.grey),
                          ),
                        )
                      : Image.asset(
                          position.iconPath,
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => Container(
                            color: Colors.grey[800],
                            child: const Icon(Icons.image, size: 22, color: Colors.grey),
                          ),
                        ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  position.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.grey[400],
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                position.value,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    position.isProfit ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                    color: position.isProfit ? const Color(0xFF00C853) : const Color(0xFFE92F2F),
                    size: 18,
                  ),
                  Text(
                    position.change,
                    style: TextStyle(
                      color: position.isProfit ? const Color(0xFF00C853) : const Color(0xFFE92F2F),
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatShares(String shares) {
    final num? n = double.tryParse(shares.replaceAll(RegExp(r'[^\d.]'), ''));
    if (n == null) return shares;
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toStringAsFixed(0);
  }

  Future<void> _sellPosition(BuildContext context, ClosedPositionModel position,
      ProfileViewModel profileViewModel) async {
    try {
      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) =>
        const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // Use polymarketId if available, otherwise use marketId
      final marketIdToUse = position.polymarketId ?? position.marketId;

      // Fetch market details
      final marketsService = MarketsService();
      final market = await marketsService.getMarketDetails(marketIdToUse);

      if (!context.mounted) return;

      // Close loading dialog
      Navigator.of(context).pop();

      // Create outcome from market data if outcomes array is empty
      MarketOutcome outcome;
      if (market.outcomes.isNotEmpty) {
        outcome = market.outcomes.first;
      } else {
        // Create synthetic outcome for binary market
        // Default to 'Yes' outcome with market's yesPrice
        outcome = MarketOutcome(
          title: 'Yes',
          volume: market.volume,
          yesPrice: market.yesPrice,
        );
      }

      // Parse shares from position (use shares field for exact value)
      final shares = double.tryParse(position.shares) ?? 0.0;

      // Parse max sell amount from position value (remove $ and parse)
      final valueString = position.value.replaceAll(RegExp(r'[^\d.]'), '');
      final maxSellAmount = double.tryParse(valueString) ?? 0.0;

      // Show trade bottom sheet in sell mode
      if (!context.mounted) return;

      final tradeResult = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) =>
            MultiProvider(
              providers: [
                ChangeNotifierProvider(create: (_) => LeaderBoardDateItem()),
                ChangeNotifierProvider.value(
                  value: profileViewModel,
                ),
                ChangeNotifierProvider(
                  create: (_) {
                    final tradeViewModel = TradeViewModel(
                      market: market,
                      outcome: outcome,
                      isYes: true,
                      // Default to Yes, user can change in the sheet
                      balanceNotifier: Provider.of<BalanceNotifier>(
                          context, listen: false),
                      maxSellAmount: maxSellAmount,
                    );
                    // Set order side to sell
                    tradeViewModel.setOrderSide(OrderSide.sell);
                    // Pre-populate shares from position (for small positions)
                    if (shares > 0) {
                      tradeViewModel.setSharesFromPosition(shares);
                    }
                    return tradeViewModel;
                  },
                ),
              ],
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery
                      .of(context)
                      .viewInsets
                      .bottom,
                ),
                child: const TradeBottomSheet(),
              ),
            ),
      );

      // Only refresh if a trade was actually completed (result is true)
      // If result is null or false, the user just closed the sheet without trading
      if (tradeResult == true) {
        // Trade was successful - refresh positions and profile
        // Note: TradeBottomSheet already refreshes positions on success,
        // but we refresh here too to ensure consistency
        profileViewModel.loadOpenPositions();
        profileViewModel.loadProfile();
      }
      // If tradeResult is null/false, do nothing - user just closed the sheet
    } catch (e) {
      if (!context.mounted) return;

      // Close loading dialog if still open
      Navigator.of(context).pop();

      // Show error
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiException ? e.message : 'Failed to open sell dialog',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}

class ChartPainter extends CustomPainter {
  final List<double> data;
  final Color color;
  final String timeFilter;
  final bool fillUnderLine;

  ChartPainter({
    required this.data,
    required this.color,
    this.timeFilter = 'All',
    this.fillUnderLine = true,
  });

  /// Filter chart data based on time filter
  List<double> _getFilteredData() {
    if (data.isEmpty) return [];
    return data;
  }

  /// Backend already provides normalized data (0.0 to 1.0 range)
  /// This method just validates and returns the data as-is
  List<double> _normalizeData(List<double> rawData) {
    if (rawData.isEmpty) return [];
    
    // Backend provides normalized data (0-1 range), so we use it directly
    // Just ensure values are clamped to valid range
    return rawData.map((value) => value.clamp(0.0, 1.0)).toList();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final filteredData = _getFilteredData();
    if (filteredData.isEmpty) {
      _drawEmptyState(canvas, size);
      return;
    }

    final normalizedData = _normalizeData(filteredData);
    
    const verticalPadding = 8.0;
    const horizontalPadding = 0.0;
    final chartHeight = size.height - (verticalPadding * 2);
    final chartWidth = size.width - (horizontalPadding * 2);
    final chartTop = verticalPadding;
    final chartLeft = horizontalPadding;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path();
    
    // Backend provides 30 data points (or empty array)
    // Handle single point case
    if (normalizedData.length == 1) {
      final y = chartTop + (chartHeight / 2);
      path.moveTo(chartLeft, y);
      path.lineTo(chartLeft + chartWidth, y);
    } else {
      // Calculate step width based on number of points
      // Backend always provides 30 points (or empty array)
      final widthStep = normalizedData.length > 1 
          ? chartWidth / (normalizedData.length - 1)
          : chartWidth;
      
      // Start from first point (0.0 = bottom, 1.0 = top, so invert Y)
      final firstY = chartTop + chartHeight - (normalizedData[0] * chartHeight);
      path.moveTo(chartLeft, firstY);

      // Draw smooth curve through all points
      for (int i = 1; i < normalizedData.length; i++) {
        final x = chartLeft + (i * widthStep);
        // Invert Y: 0.0 = bottom, 1.0 = top
        final y = chartTop + chartHeight - (normalizedData[i] * chartHeight);
        
        if (i == 1) {
          // First segment - straight line
          path.lineTo(x, y);
        } else {
          // Use quadratic bezier for smooth curves
          final prevX = chartLeft + ((i - 1) * widthStep);
          final prevY = chartTop + chartHeight - (normalizedData[i - 1] * chartHeight);
          final controlX = (prevX + x) / 2;
          
          path.quadraticBezierTo(controlX, prevY, x, y);
        }
      }
    }

    if (fillUnderLine) {
      final fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.3),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTWH(
          chartLeft,
          chartTop,
          chartWidth,
          chartHeight,
        ));

      final fillPath = Path.from(path)
        ..lineTo(chartLeft + chartWidth, chartTop + chartHeight)
        ..lineTo(chartLeft, chartTop + chartHeight)
        ..close();

      canvas.drawPath(fillPath, fillPaint);
    }
    canvas.drawPath(path, paint);
  }

  void _drawEmptyState(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.grey.withValues(alpha: 0.3)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final path = Path();
    final centerY = size.height / 2;
    path.moveTo(0, centerY);
    path.lineTo(size.width, centerY);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant ChartPainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.color != color ||
        oldDelegate.timeFilter != timeFilter ||
        oldDelegate.fillUnderLine != fillUnderLine;
  }
}
