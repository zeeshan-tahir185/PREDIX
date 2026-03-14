import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../viewmodels/following_viewmodel.dart';
import '../../models/social_model.dart';
import '../profile/public_profile_screen.dart';

import '../widgets/gradient_avatar.dart';

class FollowingScreen extends StatelessWidget {
  const FollowingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => FollowingViewModel(),
      child: Scaffold(
        backgroundColor: AppColors.backgroundColor,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Consumer<FollowingViewModel>(
              builder: (context, viewModel, _) {
                return Column(
                  children: [
                    // Tabs: Following / Leaderboard — active = bottom gradient #0B4383, inactive = 1px border #242424
                    Row(
                      children: [
                        Expanded(
                          child: _buildFollowingTab(context, 'Following', 0, viewModel),
                        ),
                        Expanded(
                          child: _buildFollowingTab(context, 'Leaderboard', 1, viewModel),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 20),

                    // Content
                    Expanded(
                      child: viewModel.selectedTab == 0
                          ? _buildFollowingView(context, viewModel)
                          : _buildLeaderboardView(context, viewModel),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFollowingView(BuildContext context, FollowingViewModel viewModel) {
    if (viewModel.isLoading && viewModel.currentLeaderboard == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (viewModel.error != null && viewModel.currentLeaderboard == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              viewModel.error!,
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => viewModel.refresh(),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final leaderboard = viewModel.currentLeaderboard;
    if (leaderboard == null || leaderboard.users.isEmpty) {
      return Center(
        child: Text(
          'No users followed',
          style: TextStyle(color: Colors.grey[600]),
        ),
      );
    }

    return Column(
      children: [
        _buildTimeFilters(context, viewModel),
        const SizedBox(height: 24),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => viewModel.refresh(),
            child: ListView.builder(
              itemCount: leaderboard.users.length,
              itemBuilder: (context, index) {
                final user = leaderboard.users[index];
                final pnlIsPlaceholder = user.pnlDisplay == r'+$0.00' || user.pnlDisplay == r'$0.00';
                final showPnlLoading = viewModel.isLoadingProfit && pnlIsPlaceholder;
                return GestureDetector(
                  onTap: () => _navigateToProfile(context, user),
                  child: _buildRankItem(
                    context,
                    user,
                    showRank: false,
                    showPnlLoading: showPnlLoading,
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimeFilters(BuildContext context, FollowingViewModel viewModel) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: viewModel.timeFilters.map((filter) {
        final isSelected = viewModel.selectedTimeFilter == filter;
        return GestureDetector(
          onTap: () => viewModel.setTimeFilter(filter),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            margin: const EdgeInsets.only(left: 8),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF131313) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                width: 1,
                color: isSelected ? const Color(0xFF282828) : Colors.transparent,
              ),
            ),
            child: Text(
              filter,
              style: TextStyle(
                color: isSelected ? Colors.white : Colors.grey[500],
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                fontSize: 14,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildLeaderboardView(BuildContext context, FollowingViewModel viewModel) {
    if (viewModel.isLoading && viewModel.currentLeaderboard == null) {
      return const Center(child: CircularProgressIndicator());
    }

    if (viewModel.error != null && viewModel.currentLeaderboard == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              viewModel.error!,
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () => viewModel.refresh(),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final leaderboard = viewModel.currentLeaderboard;
    if (leaderboard == null || leaderboard.users.isEmpty) {
      return Center(
        child: Text(
          'No leaderboard data',
          style: TextStyle(color: Colors.grey[600]),
        ),
      );
    }

    final podium = leaderboard.podium;
    final remainingUsers = leaderboard.remainingUsers;

    // Make entire leaderboard (filters + podium + list) scroll together.
    final hasPodium = podium.length >= 3;
    final headerCount = hasPodium ? 2 : 1; // filters + optional podium

    return RefreshIndicator(
      onRefresh: () => viewModel.refresh(),
      child: ListView.builder(
        itemCount: headerCount + remainingUsers.length,
        itemBuilder: (context, index) {
          // Index 0: time filters
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTimeFilters(context, viewModel),
                const SizedBox(height: 24),
              ],
            );
          }

          // Index 1: podium (if present)
          if (hasPodium && index == 1) {
            return Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  decoration: BoxDecoration(
                    color: const Color(0xFF131313),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(width: 1, color: const Color(0xFF282828)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      GestureDetector(
                        onTap: () => _navigateToProfile(context, podium[2]),
                        child: _buildPodiumItem(user: podium[2], rank: 3),
                      ),
                      GestureDetector(
                        onTap: () => _navigateToProfile(context, podium[0]),
                        child: _buildPodiumItem(user: podium[0], rank: 1, isWinner: true),
                      ),
                      GestureDetector(
                        onTap: () => _navigateToProfile(context, podium[1]),
                        child: _buildPodiumItem(user: podium[1], rank: 2),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            );
          }

          // Remaining users — no rank number before profile (design: number only on podium)
          final userIndex = index - headerCount;
          final user = remainingUsers[userIndex];
          return GestureDetector(
            onTap: () => _navigateToProfile(context, user),
            child: _buildRankItem(context, user, showRank: false),
          );
        },
      ),
    );
  }

  /// PnL color: green positive, red negative, gray zero.
  Color _pnlColor(SocialUser user) {
    final display = user.pnlDisplay;
    if (display == r'$0.00' || display == r'+$0.00') {
      return Colors.grey;
    }
    final value = user.pnl ?? user.pnlValue ?? 0.0;
    if (value < 0) return const Color(0xFFFF0A2B); // red
    return const Color(0xFF00C853); // green
  }

  Widget _buildPodiumItem({
    required SocialUser user,
    required int rank,
    bool isWinner = false,
  }) {
    final avatarUrl = user.avatarUrl;
    final hasImage = avatarUrl != null && avatarUrl.isNotEmpty;
    final double avatarSize = (isWinner ? 114 : 74) - 1.1;

    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: avatarSize,
              height: avatarSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasImage ? Colors.transparent : Colors.grey[800],
                border: Border.all(
                  color: isWinner ? Colors.blue : Colors.transparent,
                  width: 2,
                ),
              ),
              child: hasImage && AppConstants.isNetworkUrl(avatarUrl)
                  ? ClipOval(
                      child: Image.network(
                        AppConstants.buildImageUrl(avatarUrl),
                        width: avatarSize,
                        height: avatarSize,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return GradientAvatar(
                            seed: user.displayName.isNotEmpty ? user.displayName : user.id.toString(),
                            size: avatarSize,
                            child: Icon(
                              Icons.person,
                              size: avatarSize / 2,
                              color: Colors.white,
                            ),
                          );
                        },
                      ),
                    )
                  : GradientAvatar(
                      seed: user.displayName.isNotEmpty ? user.displayName : user.id.toString(),
                      size: avatarSize,
                      child: Icon(
                        Icons.person,
                        size: avatarSize / 2,
                        color: Colors.white,
                      ),
                    ),
            ),
            Positioned(
              top: 5,
              left: (isWinner || rank == 3) ? 2 : null,
              right: (isWinner || rank == 3) ? null : 2,
              child: Container(
                width: isWinner ? 26 : 22,
                height: isWinner ? 26 : 22,
                decoration: const BoxDecoration(
                  color: Color(0xFF0A84FF),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  rank.toString(),
                    style: TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.w900,
                    fontSize: isWinner ? 18 : 16,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          width: avatarSize,
          child: Text(
            user.displayName,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
        ),
        Text(
          user.pnlDisplay,
          style: TextStyle(
            color: _pnlColor(user),
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ],
    );
  }

  Widget _buildRankItem(BuildContext context, SocialUser user, {bool showRank = true, bool showPnlLoading = false}) {
    final avatarUrl = user.avatarUrl;
    final hasImage = avatarUrl != null && avatarUrl.isNotEmpty;
    final rank = user.rank ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF131313),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(width: 1, color: const Color(0xFF282828)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (showRank) ...[
            SizedBox(
              width: 28,
              child: Text(
                rank > 0 ? rank.toString() : '',
                style: TextStyle(
                  fontFamily: AppConstants.fontFamily,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.transparent,
            ),
            child: hasImage && AppConstants.isNetworkUrl(avatarUrl)
                ? ClipOval(
                    child: Image.network(
                      AppConstants.buildImageUrl(avatarUrl),
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return GradientAvatar(
                          seed: user.displayName.isNotEmpty ? user.displayName : user.id.toString(),
                          size: 48.0,
                          child: const Icon(Icons.person, size: 24, color: Colors.white),
                        );
                      },
                    ),
                  )
                : GradientAvatar(
                    seed: user.displayName.isNotEmpty ? user.displayName : user.id.toString(),
                    size: 48.0,
                    child: const Icon(Icons.person, size: 24, color: Colors.white),
                  ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  user.displayName,
                  style: const TextStyle(
                    fontFamily: AppConstants.fontFamily,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  user.displayUsername,
                  style: TextStyle(
                    fontFamily: AppConstants.fontFamily,
                    color: Colors.grey[500],
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 4),
          showPnlLoading
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.grey),
                  ),
                )
              : Flexible(
                  child: Text(
                    user.pnlDisplay,
                    style: TextStyle(
                      fontFamily: AppConstants.fontFamily,
                      color: _pnlColor(user),
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildFollowingTab(BuildContext context, String text, int index, FollowingViewModel viewModel) {
    final isSelected = viewModel.selectedTab == index;
    return GestureDetector(
      onTap: () => viewModel.setSelectedTab(index),
      child: Container(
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
        alignment: Alignment.center,
        child: Text(
          text,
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

  /// Navigate to public profile (same as FeedScreen: only by polymarketAddress / proxyWallet)
  void _navigateToProfile(BuildContext context, SocialUser user) {
    final polymarketAddress = user.polymarketAddress ?? user.id;
    final isValidAddress = polymarketAddress != null &&
        polymarketAddress.isNotEmpty &&
        RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(polymarketAddress);

    if (isValidAddress) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => PublicProfileScreen(
            polymarketAddress: polymarketAddress,
          ),
        ),
      );
    } else {
      _showCustomSnackbar(context, 'Public Profile Not Available', isSuccess: false);
    }
  }

  void _showCustomSnackbar(BuildContext context, String message, {required bool isSuccess}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isSuccess
                    ? const Color(0xFF34C759).withValues(alpha: 0.2)
                    : const Color(0xFFE92F2F).withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isSuccess ? Icons.check_circle : Icons.error,
                color: isSuccess ? const Color(0xFF34C759) : const Color(0xFFE92F2F),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF1C1C1E),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        duration: const Duration(seconds: 3),
        elevation: 4,
      ),
    );
  }
}
