import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../viewmodels/notifications_viewmodel.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => NotificationsViewModel(),
      child: Scaffold(
        backgroundColor: AppColors.backgroundColor,
        appBar: AppBar(
          backgroundColor: AppColors.backgroundColor,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text(
            'Notifications',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
        ),
        body: SafeArea(
          child: Consumer<NotificationsViewModel>(
            builder: (context, viewModel, child) {
              return Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  children: [
                    _buildNotificationItem(
                      title: 'Enabled notifications',
                      value: viewModel.enabledNotifications,
                      onChanged: (value) => viewModel.setEnabledNotifications(value),
                    ),
                    const SizedBox(height: 12),
                    _buildNotificationItem(
                      title: 'Price alerts',
                      value: viewModel.priceAlerts,
                      onChanged: (value) => viewModel.setPriceAlerts(value),
                    ),
                    const SizedBox(height: 12),
                    _buildNotificationItem(
                      title: 'New followers',
                      value: viewModel.newFollowers,
                      onChanged: (value) => viewModel.setNewFollowers(value),
                    ),
                    const SizedBox(height: 12),
                    _buildNotificationItem(
                      title: 'Following activity',
                      value: viewModel.followingActivity,
                      onChanged: (value) => viewModel.setFollowingActivity(value),
                    ),
                    const SizedBox(height: 12),
                    _buildNotificationItem(
                      title: 'Announcements',
                      subtitle: 'New features, News, etc.',
                      value: viewModel.announcements,
                      onChanged: (value) => viewModel.setAnnouncements(value),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationItem({
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF131313),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 14,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Transform.scale(
            scale: 0.8, // Adjust this (0.7, 0.6 etc.) to make the thumb smaller
            child: CupertinoSwitch(
              value: value,
              thumbIcon: WidgetStateProperty.resolveWith<Icon?>((Set<WidgetState> states) {
                if (states.contains(WidgetState.disabled)) {
                  return const Icon(Icons.close);
                }
                return null;
              }),
              inactiveThumbColor: Colors.white,
              trackColor: Color(0xFF2B2B2B),
              activeColor: Color(0xFF2B2B2B),
              thumbColor: Colors.blue,
              onChanged: onChanged,
            ),
          ),

        ],
      ),
    );
  }
}

