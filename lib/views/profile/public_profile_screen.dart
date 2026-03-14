import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../viewmodels/public_profile_viewmodel.dart';
import '../../models/trade_model.dart';

import 'public_profile_shimmer.dart';

import '../widgets/gradient_avatar.dart';

class PublicProfileScreen extends StatelessWidget {
  final String? polymarketAddress;
  final String? username; // Optional, for backward compatibility

  const PublicProfileScreen({
    super.key,
    this.polymarketAddress,
    this.username,
  }) : assert(polymarketAddress != null || username != null, 'Either polymarketAddress or username must be provided');

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) {
        final viewModel = PublicProfileViewModel(
          polymarketAddress: polymarketAddress,
          username: username,
        );
        viewModel.loadProfile();
        return viewModel;
      },
      child: Scaffold(
        backgroundColor: AppColors.backgroundColor,
        body: SafeArea(
          child: Consumer<PublicProfileViewModel>(
            builder: (context, viewModel, child) {
              if (viewModel.isLoading && viewModel.userProfile == null) {
                return const PublicProfileShimmer();
              }

              if (viewModel.error != null && viewModel.userProfile == null) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.error_outline,
                        size: 64,
                        color: Colors.grey[600],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        viewModel.error ?? 'Failed to load profile',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => viewModel.loadProfile(),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                );
              }

              if (viewModel.userProfile == null) {
                return const Center(
                  child: Text(
                    'Profile not found',
                    style: TextStyle(color: Colors.grey),
                  ),
                );
              }

              final profile = viewModel.userProfile!;
              return RefreshIndicator(
                onRefresh: () => viewModel.loadProfile(),
                color: const Color(0xFF34C759),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Header: back left, share + settings right
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
                              onPressed: () => Navigator.of(context).pop(),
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
                                  onPressed: () { /* settings for other profile */ },
                                  icon: const Icon(Icons.settings_outlined, color: Colors.white, size: 22),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // Card: gradient banner to stats only (no chart, no balance inside)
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
                                // Gradient banner with + Follow button top-right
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
                                      child: Align(
                                        alignment: Alignment.topRight,
                                        child: Padding(
                                          padding: const EdgeInsets.only(top: 12, right: 12),
                                          child: _buildFollowButtonCompact(context, viewModel),
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      bottom: -48,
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
                                                    seed: profile.username.isNotEmpty ? profile.username : (profile.handle.isNotEmpty ? profile.handle : 'unknown'),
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
                                                          seed: profile.username.isNotEmpty ? profile.username : (profile.handle.isNotEmpty ? profile.handle : 'unknown'),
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
                                  ],
                                ),
                                const SizedBox(height: 56),

                                // Username (handle)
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
                                Text(
                                  profile.bio.isEmpty ? '' : profile.bio,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: 14,
                                    height: 1.3,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 16),

                                // Stats section: border + box-shadows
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
                                      BoxShadow(color: Color(0x40151414), offset: Offset(-1.03, 7.19), blurRadius: 16.43),
                                      BoxShadow(color: Color(0x36151414), offset: Offset(-5.13, 28.75), blurRadius: 29.78),
                                      BoxShadow(color: Color(0x21151414), offset: Offset(-11.3, 65.72), blurRadius: 40.05),
                                      BoxShadow(color: Color(0x0A151414), offset: Offset(-19.51, 116.04), blurRadius: 47.24),
                                      BoxShadow(color: Color(0x00151414), offset: Offset(-29.78, 181.76), blurRadius: 51.34),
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

                        // Balance + profit (outside card)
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

                        // Time filters: 1D, 1W, 1M, 1YR centered, border on active
                        _buildTimeFilters(viewModel),
                        const SizedBox(height: 28),

                        // Positions section
                        _buildTradesSection(context, viewModel),
                        const SizedBox(height: 88),
                      ],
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

  Widget _buildTimeFilters(PublicProfileViewModel viewModel) {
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

  /// Compact Follow button for banner top-right (+ Follow / Unfollow)
  Widget _buildFollowButtonCompact(BuildContext context, PublicProfileViewModel viewModel) {
    return Material(
      color: const Color(0xFF2A2A2A),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: viewModel.isFollowingLoading
            ? null
            : () async {
                try {
                  if (viewModel.isFollowing) {
                    await viewModel.unfollowUser();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Unfollowed successfully'), duration: Duration(seconds: 2)),
                      );
                    }
                  } else {
                    await viewModel.followUser();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Followed successfully'), duration: Duration(seconds: 2)),
                      );
                    }
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(e.toString()), backgroundColor: Colors.red, duration: const Duration(seconds: 3)),
                    );
                  }
                }
              },
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: viewModel.isFollowingLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)),
                )
              : Text(
                  viewModel.isFollowing ? 'Unfollow' : '+ Follow',
                  style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
                ),
        ),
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

  Widget _buildTradesSection(BuildContext context, PublicProfileViewModel viewModel) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Positions',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        // Tabs: Open Positions (blue + underline) / Closed Positions
        Row(
          children: [
            _buildPositionTab('Open Positions', viewModel.positionTabIndex == 0, () => viewModel.setPositionTab(0)),
            const SizedBox(width: 24),
            _buildPositionTab('Closed Positions', viewModel.positionTabIndex == 1, () => viewModel.setPositionTab(1)),
          ],
        ),
        const SizedBox(height: 16),
        viewModel.positionTabIndex == 0
            ? _buildPositionsList(
                context,
                viewModel.openPositions,
                viewModel.openLoading,
                viewModel.openError,
                'No open positions',
              )
            : _buildPositionsList(
                context,
                viewModel.closedPositions,
                viewModel.closedLoading,
                viewModel.closedError,
                'No closed positions',
              ),
      ],
    );
  }

  Widget _buildPositionTab(String label, bool isSelected, VoidCallback onTap) {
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

  Widget _buildPositionsList(
    BuildContext context,
    List<Position> positions,
    bool loading,
    String? error,
    String emptyMessage,
  ) {
    if (loading) {
      return const Padding(
        padding: EdgeInsets.all(24.0),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(24.0),
        child: Center(
          child: Text(
            error,
            style: TextStyle(color: Colors.grey[600]),
          ),
        ),
      );
    }
    if (positions.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24.0),
        child: Center(
          child: Text(
            emptyMessage,
            style: TextStyle(color: Colors.grey[600]),
          ),
        ),
      );
    }
    return Column(
      children: positions.map((trade) => _buildTradeItem(context, trade)).toList(),
    );
  }

  String _formatShares(String shares) {
    final num? n = double.tryParse(shares.replaceAll(RegExp(r'[^\d.]'), ''));
    if (n == null) return shares;
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toStringAsFixed(0);
  }

  Widget _buildTradeItem(BuildContext context, Position trade) {
    final sharesDisplay = trade.shares.isEmpty ? '0' : _formatShares(trade.shares);
    final subtitle = '${trade.price} • $sharesDisplay Shares';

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
              child: (trade.iconPath == null || trade.iconPath!.isEmpty)
                  ? Container(
                      color: Colors.grey[800],
                      child: const Icon(Icons.image, size: 22, color: Colors.grey),
                    )
                  : AppConstants.isNetworkUrl(trade.iconPath!)
                      ? Image.network(
                          AppConstants.buildImageUrl(trade.iconPath!),
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: Colors.grey[800],
                            child: const Icon(Icons.image, size: 22, color: Colors.grey),
                          ),
                        )
                      : Image.asset(
                          trade.iconPath!,
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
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
                  trade.title,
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
                  style: TextStyle(color: Colors.grey[400], fontSize: 13),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                trade.value,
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
                    trade.isProfit ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                    color: trade.isProfit ? const Color(0xFF00C853) : const Color(0xFFE92F2F),
                    size: 18,
                  ),
                  Text(
                    trade.change,
                    style: TextStyle(
                      color: trade.isProfit ? const Color(0xFF00C853) : const Color(0xFFE92F2F),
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

  Widget _buildFollowButton(BuildContext context, PublicProfileViewModel viewModel) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: viewModel.isFollowingLoading
            ? null
            : () async {
                try {
                  if (viewModel.isFollowing) {
                    await viewModel.unfollowUser();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Unfollowed successfully'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  } else {
                    await viewModel.followUser();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Followed successfully'),
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(e.toString()),
                        backgroundColor: Colors.red,
                        duration: const Duration(seconds: 3),
                      ),
                    );
                  }
                }
              },
        style: ElevatedButton.styleFrom(
          backgroundColor: viewModel.isFollowing
              ? Colors.grey[800]
              : const Color(0xFF007AFF),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
        ),
        child: viewModel.isFollowingLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              )
            : Text(
                viewModel.isFollowing ? 'Unfollow' : 'Follow',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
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
