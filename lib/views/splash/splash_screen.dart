import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../viewmodels/splash_viewmodel.dart';
import '../../viewmodels/signup_viewmodel.dart';
import '../../viewmodels/setup_viewmodel.dart';
import '../../viewmodels/home_viewmodel.dart';
import '../signup/signup_screen.dart';
import '../setup/setup_screen.dart';
import '../home/home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _hasNavigated = false;

  void _navigateBasedOnAuth(SplashViewModel viewModel) {
    if (!mounted || _hasNavigated) return;
    
    // Only navigate when initialization is complete
    if (viewModel.isInitializing) return;

    _hasNavigated = true;

    if (!viewModel.isAuthenticated) {
      // Not authenticated - go to SignUp
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => ChangeNotifierProvider(
            create: (_) => SignUpViewModel(),
            child: const SignUpScreen(),
          ),
        ),
      );
    } else {
      // Authenticated - check wallet status
      final walletStatus = viewModel.walletStatus;
      
      if (walletStatus == null || !walletStatus.hasWallet) {
        // No wallet yet - go to Setup (first-time flow)
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => ChangeNotifierProvider(
              create: (_) => SetupViewModel(),
              child: const SetupScreen(),
            ),
          ),
        );
      } else {
        // Already have wallet - go to Home (skip PK/setup)
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => ChangeNotifierProvider(
              create: (_) => HomeViewModel(),
              child: const HomeScreen(),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundColor,
      body: SafeArea(
        child: Consumer<SplashViewModel>(
          builder: (context, viewModel, child) {
            // Navigate when initialization is complete
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _navigateBasedOnAuth(viewModel);
            });
            
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..scale(-1.0, 1.0),
                    child: Image.asset(
                      AppConstants.logoPath,
                      width: 200,
                      height: 200,
                      fit: BoxFit.contain,
                      errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) {
                        return Container(
                          width: 200,
                          height: 200,
                          decoration: BoxDecoration(
                            color: AppColors.primaryButton.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.error_outline,
                            color: AppColors.primaryButton,
                            size: 60,
                          ),
                        );
                      },
                    ),
                  ),
                  if (viewModel.isInitializing) ...[
                    const SizedBox(height: 32),
                    const CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryButton),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

