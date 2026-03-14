import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../services/wallet_service.dart';
import '../../viewmodels/setup_viewmodel.dart';
import '../../viewmodels/home_viewmodel.dart';
import '../setup/setup_screen.dart';
import '../setup/widgets/referral_code_input.dart';
import '../home/home_screen.dart';

class ReferralCodeScreen extends StatelessWidget {
  const ReferralCodeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => SetupViewModel(),
      child: Scaffold(
        backgroundColor: AppColors.backgroundColor,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header: logo left, back arrow right
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Image.asset(
                      AppConstants.logoPath,
                      height: 40,
                      width: 40,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(Icons.loop, color: Colors.white, size: 40),
                    ),
                    // IconButton(
                    //   icon: const Icon(Icons.arrow_back_ios_new, color: Colors.white, size: 22),
                    //   onPressed: () => _skipToSetup(context),
                    //   padding: EdgeInsets.zero,
                    //   constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                    // ),
                  ],
                ),
              ),
              // Main content: title, description, input
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(height: 24),
                      // Title
                      const Text(
                        'Enter referral code',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Description
                      const Text(
                        'Enter a referral code to be eligible for future rewards and features.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF999999),
                          fontSize: 16,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 32),
                      Consumer<SetupViewModel>(
                        builder: (context, viewModel, _) {
                          return ReferralCodeInput(
                            onCodeSubmitted: (code) async {
                              final result = await viewModel.applyReferralCode(code);
                              if (result != null && result.success && context.mounted) {
                                _showCustomSnackbar(context, 'Referral code applied successfully', isSuccess: true);
                                Future.delayed(const Duration(milliseconds: 1500), () async {
                                  if (context.mounted) await _navigateAfterReferral(context);
                                });
                              } else if (result != null && !result.success && context.mounted) {
                                _showCustomSnackbar(context, result.message, isSuccess: false);
                              }
                            },
                            onSkip: () async => _navigateAfterReferral(context),
                          );
                        },
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _navigateAfterReferral(BuildContext context) async {
    if (!context.mounted) return;
    try {
      final walletStatus = await WalletService().getWalletStatus();
      if (!context.mounted) return;
      if (walletStatus.hasWallet) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => ChangeNotifierProvider(
              create: (_) => HomeViewModel(),
              child: const HomeScreen(),
            ),
          ),
        );
        return;
      }
    } catch (_) {}
    if (!context.mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => ChangeNotifierProvider(
          create: (_) => SetupViewModel(),
          child: const SetupScreen(),
        ),
      ),
    );
  }

  void _showCustomSnackbar(BuildContext context, String message, {required bool isSuccess}) {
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
        ),
        backgroundColor: const Color(0xFF1C1C1E),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        duration: const Duration(seconds: 2),
        elevation: 4,
      ),
    );
  }
}
