import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../viewmodels/feed_viewmodel.dart';
import '../../models/feed_model.dart';
import '../profile/public_profile_screen.dart';
import '../widgets/gradient_avatar.dart';

class FeedScreen extends StatelessWidget {
  const FeedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => FeedViewModel(),
      child: Scaffold(
        backgroundColor: AppColors.backgroundColor,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 10),
                // Header: Feed title + Following dropdown (design exact)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Text(
                      'Feed',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Consumer<FeedViewModel>(
                      builder: (context, viewModel, child) {
                        return GestureDetector(
                          onTap: () {
                            showModalBottomSheet(
                              context: context,
                              backgroundColor: Colors.transparent,
                              builder: (context) => Container(
                                padding: const EdgeInsets.all(20),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF121212),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(24),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    ListTile(
                                      title: const Text(
                                        'All',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                      onTap: () {
                                        viewModel.setFilter('All');
                                        Navigator.pop(context);
                                      },
                                      selected: viewModel.filter == 'All',
                                    ),
                                    ListTile(
                                      title: const Text(
                                        'Following',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                      onTap: () {
                                        viewModel.setFilter('Following');
                                        Navigator.pop(context);
                                      },
                                      selected: viewModel.filter == 'Following',
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFF212121),
                                width: 1.01,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  viewModel.filter,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Icon(
                                  Icons.keyboard_arrow_down,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                // Feed List
                Expanded(
                  child: Consumer<FeedViewModel>(
                    builder: (context, viewModel, child) {
                      return RefreshIndicator(
                        onRefresh: () async {
                          await viewModel.loadFeed(refresh: true);
                        },
                        color: Colors.white,
                        backgroundColor: const Color(0xFF131313),
                        child:
                            viewModel.isLoading && viewModel.feedItems.isEmpty
                                ? ListView(
                                    physics: const AlwaysScrollableScrollPhysics(),
                                    children: const [
                                      SizedBox(
                                        height: 320,
                                        child: Center(
                                          child: CircularProgressIndicator(),
                                        ),
                                      ),
                                    ],
                                  )
                                : viewModel.feedItems.isEmpty
                                    ? ListView(
                                        physics:
                                            const AlwaysScrollableScrollPhysics(),
                                        children: [
                                          SizedBox(
                                            height: 320,
                                            child: Center(
                                              child: Column(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Icon(
                                                    Icons.inbox_outlined,
                                                    size: 64,
                                                    color: Colors.grey[600],
                                                  ),
                                                  const SizedBox(height: 16),
                                                  Text(
                                                    'No feed items',
                                                    style: TextStyle(
                                                      color: Colors.grey[600],
                                                      fontSize: 15,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      )
                                    : ListView.builder(
                                        physics:
                                            const AlwaysScrollableScrollPhysics(),
                                        padding: const EdgeInsets.only(
                                            bottom: 24, top: 4),
                                        itemCount:
                                            viewModel.feedItems.length +
                                                (viewModel.pagination?.hasMore ==
                                                        true
                                                    ? 1
                                                    : 0),
                                        itemBuilder: (context, index) {
                                          if (index ==
                                              viewModel.feedItems.length) {
                                            WidgetsBinding.instance
                                                .addPostFrameCallback((_) {
                                              viewModel.loadMore();
                                            });
                                            return const Padding(
                                              padding: EdgeInsets.all(16.0),
                                              child: Center(
                                                child:
                                                    CircularProgressIndicator(),
                                              ),
                                            );
                                          }
                                          return _buildFeedItem(
                                            context,
                                            viewModel.feedItems[index],
                                          );
                                        },
                                      ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeedItem(BuildContext context, FeedItem item) {
    final isBuy = item.isBought;
    // Design: Buy = bg #0C3216, text #34C759; Sell = bg #FA707033, text #FF0A2B
    const buyBg = Color(0xFF0C3216);
    const buyText = Color(0xFF34C759);
    const sellBg = Color(0x33FA7070); // #FA707033
    const sellText = Color(0xFFFF0A2B);

    const double sectionGap = 20;
    return Container(
      margin: const EdgeInsets.only(bottom: sectionGap),
      padding: const EdgeInsets.only(bottom: sectionGap),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: const Color(0xFF2D2D2D).withValues(alpha: 0.4),
            width: 1.01,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // User row: Avatar | Username + timestamp | Buy/Sell button (button vertically centered)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () => _navigateToProfile(context, item),
                child: ClipOval(
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: item.userImage.isNotEmpty &&
                            AppConstants.isNetworkUrl(item.userImage)
                        ? Image.network(
                            AppConstants.buildImageUrl(item.userImage),
                            width: 40,
                            height: 40,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                GradientAvatar(
                              seed: item.polymarketAddress?.trim().isEmpty ==
                                      false
                                  ? item.polymarketAddress!
                                  : item.userName.trim(),
                              size: 40,
                              child: const Icon(
                                Icons.person,
                                size: 20,
                                color: Colors.white,
                              ),
                            ),
                          )
                        : GradientAvatar(
                            seed: item.polymarketAddress?.trim().isEmpty ==
                                    false
                                ? item.polymarketAddress!
                                : item.userName.trim(),
                            size: 40,
                            child: const Icon(
                              Icons.person,
                              size: 20,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: () => _navigateToProfile(context, item),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.userName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.timeAgo,
                        style: TextStyle(
                          color: Colors.grey[500],
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: isBuy ? buyBg : sellBg,
                borderRadius: BorderRadius.circular(7.05),
                child: InkWell(
                  onTap: () {
                    // TODO: open trade sheet for this market if needed
                  },
                  borderRadius: BorderRadius.circular(7.05),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8.06, vertical: 4.03),
                    child: Text(
                      isBuy ? 'Buy' : 'Sell',
                      style: TextStyle(
                        color: isBuy ? buyText : sellText,
                        fontSize: 14.1,
                        fontWeight: FontWeight.w500,
                        height: 1.0,
                        fontFamily: AppConstants.fontFamily,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Optional post text
          if (item.postText != null && item.postText!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              item.postText!.trim(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                height: 1.4,
              ),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ],

          const SizedBox(height: 12),

          // Embedded prediction card — background #090909 (confirmed), shadow 0 4px 4px #11111140 & #00000040
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF090909), // design: background #090909
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  offset: const Offset(0, 4.03),
                  blurRadius: 4.03,
                  color: const Color(0xFF111111).withValues(alpha: 0.25),
                ),
                BoxShadow(
                  offset: const Offset(0, 4.03),
                  blurRadius: 4.03,
                  color: const Color(0xFF000000).withValues(alpha: 0.25),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Left: market icon + question + Yes/No chip
                ClipOval(
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: GradientAvatar(
                      seed: item.marketQuestion,
                      size: 36,
                      child: const Icon(
                        Icons.trending_up,
                        size: 18,
                        color: Colors.white,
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
                        item.marketQuestion,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: item.isBought
                              ? const Color(0xFF2E7D32).withValues(alpha: 0.3)
                              : const Color(0xFFC62828).withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          item.isBought ? 'Yes' : 'No',
                          style: TextStyle(
                            color: item.isBought
                                ? const Color(0xFF81C784)
                                : const Color(0xFFE57373),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Right: profit (if any), value, at price
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (item.profitDisplay != null &&
                        item.profitDisplay!.isNotEmpty) ...[
                      Text(
                        item.profitDisplay!,
                        style: TextStyle(
                          color: item.isProfit
                              ? const Color(0xFF81C784)
                              : const Color(0xFFE57373),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      item.value,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'at ${item.price}',
                      style: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToProfile(BuildContext context, FeedItem item) {
    if (item.polymarketAddress != null &&
        item.polymarketAddress!.isNotEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) =>
              PublicProfileScreen(polymarketAddress: item.polymarketAddress),
        ),
      );
    } else {
      _showCustomSnackbar(
        context,
        'Public Profile Not Available',
        isSuccess: false,
      );
    }
  }

  void _showCustomSnackbar(
    BuildContext context,
    String message, {
    required bool isSuccess,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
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
                  color: isSuccess
                      ? const Color(0xFF34C759)
                      : const Color(0xFFE92F2F),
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
        ),
        backgroundColor: const Color(0xFF1C1C1E),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
        elevation: 4,
      ),
    );
  }
}
