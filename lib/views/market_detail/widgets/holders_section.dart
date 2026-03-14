import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../viewmodels/market_detail_viewmodel.dart';
import '../../profile/public_profile_screen.dart';
import '../../widgets/gradient_avatar.dart';

class HoldersSection extends StatelessWidget {
  const HoldersSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<MarketDetailViewModel>(
      builder: (context, viewModel, child) {
        return Column(
          children: [
            // Tabs (Comments, Holders, Activity)
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFF131313),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  _buildTab(context, viewModel, 'Comments'),
                  _buildTab(context, viewModel, 'Holders'),
                  _buildTab(context, viewModel, 'Activity'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            
            if (viewModel.selectedTab == 'Holders') ...[
              // Yes/No Holders Toggle
              Row(
                children: [
                  Expanded(
                    child: _buildHolderTypeToggle(
                      context,
                      viewModel,
                      'Yes Holders (${viewModel.yesHoldersCount})',
                      const Color(0xFF1B4D3E),
                      const Color(0xFF4ADE80),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildHolderTypeToggle(
                      context,
                      viewModel,
                      'No Holders (${viewModel.noHoldersCount})',
                      const Color(0xFF4A2828),
                      const Color(0xFFF87171),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              
              // Holders List
              if (viewModel.isLoadingHolders)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (viewModel.displayedHolders.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  alignment: Alignment.center,
                  child: const Text(
                    'No holders data available',
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: viewModel.displayedHolders.length,
                  itemBuilder: (context, index) {
                    final holder = viewModel.displayedHolders[index];
                    final address = holder.address?.toLowerCase() ?? '';
                    final hasValidAddress =
                        RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(address);

                    return GestureDetector(
                      onTap: hasValidAddress
                          ? () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => PublicProfileScreen(
                                    polymarketAddress: address,
                                  ),
                                ),
                              );
                            }
                          : null,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: Colors.grey,
                              child: holder.imageUrl.isEmpty
                                  ? GradientAvatar(
                                      seed: address.isNotEmpty
                                          ? address
                                          : holder.name,
                                      size: 40,
                                      child: const Icon(
                                        Icons.person,
                                        size: 20,
                                        color: Colors.white,
                                      ),
                                    )
                                  : AppConstants.isNetworkUrl(holder.imageUrl)
                                      ? ClipOval(
                                          child: Image.network(
                                            AppConstants.buildImageUrl(
                                                holder.imageUrl),
                                            width: 40,
                                            height: 40,
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error,
                                                stackTrace) {
                                              return GradientAvatar(
                                                seed: address.isNotEmpty
                                                    ? address
                                                    : holder.name,
                                                size: 40,
                                                child: const Icon(
                                                  Icons.person,
                                                  size: 20,
                                                  color: Colors.white,
                                                ),
                                              );
                                            },
                                          ),
                                        )
                                      : GradientAvatar(
                                          seed: address.isNotEmpty
                                              ? address
                                              : holder.name,
                                          size: 40,
                                          child: const Icon(
                                            Icons.person,
                                            size: 20,
                                            color: Colors.white,
                                          ),
                                        ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                  child: Text(
                                    holder.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 16,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    '${AppConstants.formatCompact(holder.shares, maxDecimals: 2)} SHARES',
                                    style: TextStyle(
                                      color: viewModel.selectedHolderType
                                              .startsWith('Yes Holders')
                                          ? const Color(0xFF4ADE80)
                                          : const Color(0xFFF87171),
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ] else if (viewModel.selectedTab == 'Activity') ...[
              // Filters
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _buildFilterButton(context, viewModel.activityFilter, () {}),
                  const SizedBox(width: 12),
                  _buildFilterButton(context, viewModel.minAmountFilter, () {}),
                ],
              ),
              const SizedBox(height: 16),

              // Activity List
              if (viewModel.isLoadingActivity)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (viewModel.activities.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  alignment: Alignment.center,
                  child: const Text(
                    'No activity data available',
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: viewModel.activities.length,
                  itemBuilder: (context, index) {
                    final activity = viewModel.activities[index];
                    final totalValue = activity.amount * activity.price;
                    
                    return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131313),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                          GradientAvatar(
                            seed:activity.userName + activity.timeAgo + activity.action + activity.amount.toString() + activity.date ,
                            size: 40,
                            child: const Icon(
                              Icons.person,
                              size: 20,
                              color: Colors.white,
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              RichText(
                                text: TextSpan(
                                  style: const TextStyle(color: Colors.white, fontSize: 14),
                                  children: [
                                    TextSpan(
                                      text: '${activity.userName} ',
                                      style: const TextStyle(fontWeight: FontWeight.w600),
                                    ),
                                    TextSpan(text: '${activity.action} '),
                                    TextSpan(
                                      text: '${activity.amount.toStringAsFixed(2)} ${activity.isYes ? "Yes" : "No"}',
                                      style: TextStyle(
                                        color: activity.isYes ? const Color(0xFF4ADE80) : const Color(0xFFF87171),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    TextSpan(text: ' shares for \$${totalValue.toStringAsFixed(2)}'),
                                  ],
                                ),
                              ),
                              Text(
                                activity.timeAgo,
                                style: const TextStyle(color: Colors.grey, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                  },
                ),
            ] else ...[
               // Comments tab
               if (viewModel.isLoadingComments)
                 const Center(
                   child: Padding(
                     padding: EdgeInsets.all(20),
                     child: CircularProgressIndicator(),
                   ),
                 )
               else if (viewModel.comments.isEmpty)
                 Container(
                   padding: const EdgeInsets.all(20),
                   alignment: Alignment.center,
                   child: const Text(
                     'No comments yet. Be the first to comment!',
                     style: TextStyle(color: Colors.grey),
                   ),
                 )
               else
                 ListView.builder(
                   shrinkWrap: true,
                   physics: const NeverScrollableScrollPhysics(),
                   itemCount: viewModel.comments.length,
                   itemBuilder: (context, index) {
                     final comment = viewModel.comments[index];
                     if (index == 0) {
                       print('🔍 Sample comment data: $comment');
                     }
                    
                    // Extract username from profile object
                    final profile = comment['profile'] as Map<String, dynamic>?;
                    String userName = 'Anonymous';
                    if (profile != null) {
                      if (profile['displayUsernamePublic'] == true) {
                        userName = profile['name']?.toString() ?? 
                                   profile['pseudonym']?.toString() ?? 
                                   'Anonymous';
                      }
                    }
                    
                    final body = comment['body']?.toString() ?? '';
                    final timestamp = comment['created_at'];
                    final timeAgo = _formatCommentTime(timestamp);
                     
                     return Container(
                       margin: const EdgeInsets.only(bottom: 12),
                       padding: const EdgeInsets.all(12),
                       decoration: BoxDecoration(
                         color: const Color(0xFF131313),
                         borderRadius: BorderRadius.circular(12),
                       ),
                       child: Column(
                         crossAxisAlignment: CrossAxisAlignment.start,
                         children: [
                           Row(
                             children: [
                               CircleAvatar(
                                 radius: 16,
                                 backgroundColor: Colors.grey[700],
                                 child: const Icon(Icons.person, color: Colors.white, size: 16),
                               ),
                               const SizedBox(width: 8),
                               Expanded(
                                 child: Column(
                                   crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      userName,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                     if (timeAgo.isNotEmpty)
                                       Text(
                                         timeAgo,
                                         style: const TextStyle(
                                           color: Colors.grey,
                                           fontSize: 12,
                                         ),
                                       ),
                                   ],
                                 ),
                               ),
                             ],
                           ),
                           if (body.isNotEmpty) ...[
                             const SizedBox(height: 8),
                             Text(
                               body,
                               style: const TextStyle(
                                 color: Colors.white,
                                 fontSize: 14,
                               ),
                             ),
                           ],
                         ],
                       ),
                     );
                   },
                 ),
            ],
          ],
        );
      },
    );
  }

  Widget _buildTab(BuildContext context, MarketDetailViewModel viewModel, String title) {
    final isSelected = viewModel.selectedTab == title;
    return Expanded(
      child: GestureDetector(
        onTap: () => viewModel.setSelectedTab(title),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? Colors.grey[700] : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.grey,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHolderTypeToggle(
    BuildContext context,
    MarketDetailViewModel viewModel,
    String type,
    Color activeColor,
    Color textColor,
  ) {
    final isSelected = viewModel.selectedHolderType.startsWith(type.split(' (')[0]);
    return GestureDetector(
      onTap: () => viewModel.setSelectedHolderType(type),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : const Color(0xFF131313),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? activeColor : Colors.transparent,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          type,
          style: TextStyle(
            color: isSelected ? textColor : Colors.grey,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildFilterButton(BuildContext context, String text, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF131313),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
        ),
        child: Row(
          children: [
            Text(
              text,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down, color: Colors.grey, size: 16),
          ],
        ),
      ),
    );
  }

  String _formatCommentTime(dynamic timestamp) {
    if (timestamp == null) return '';
    try {
      final DateTime dateTime;
      if (timestamp is int) {
        dateTime = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
      } else if (timestamp is String) {
        dateTime = DateTime.parse(timestamp);
      } else {
        return '';
      }
      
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
}
