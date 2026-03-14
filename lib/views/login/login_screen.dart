import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../viewmodels/login_viewmodel.dart';
import '../../viewmodels/home_viewmodel.dart';
import '../../viewmodels/setup_viewmodel.dart';
import '../../services/wallet_service.dart';
import '../home/home_screen.dart';
import '../setup/setup_screen.dart';
import '../signup/signup_screen.dart';
import '../../viewmodels/signup_viewmodel.dart';

class LoginScreen extends StatefulWidget {
   LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final List<String> list = [
    "Mentions",
    "Crypto",
    "Sports",
    "Finance",
    "Politics",
    "World",
    "Politics"
  ];

  late PageController _pageController;
  Timer? _autoScrollTimer;
  static const int _itemCountMultiplier = 1000; // For infinite scrolling
  int get _totalItemCount => list.length * _itemCountMultiplier;
  int get _initialPage => (list.length * _itemCountMultiplier ~/ 2) + 3; // Start near middle

  double _currentPage = 0.0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: _initialPage,
      viewportFraction: 0.16, // Shows 6 items total (2 above + center + 2 below)
    );
    _currentPage = _initialPage.toDouble();
    _pageController.addListener(() {
      setState(() {
        _currentPage = _pageController.page ?? _initialPage.toDouble();
      });
    });

    // Start auto-scroll timer
    _startAutoScroll();
  }

  void _startAutoScroll() {
    _autoScrollTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (_pageController.hasClients) {
        final currentPage = _pageController.page ?? _initialPage.toDouble();
        final nextPage = (currentPage + 1).round();
        
        // If we're getting close to the end, jump back to equivalent position for seamless loop
        if (nextPage >= _totalItemCount - list.length) {
          // Jump to equivalent position in middle section (same content due to modulo)
          final equivalentPage = _initialPage + (nextPage % list.length);
          _pageController.jumpToPage(equivalentPage);
        } else {
          // Smooth scroll to next page
          _pageController.animateToPage(
            nextPage,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeInOut,
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _autoScrollTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: AppColors.backgroundColor,
      body: SafeArea(
        child: Consumer<LoginViewModel>(
          builder: (context, viewModel, child) {
            return LayoutBuilder(
              builder: (context, constraints) {
                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Background Image
                        SizedBox(height: 20),
                        Stack(
                          children: [
                            SizedBox(
                              height: 500, // Fixed height for PageView
                              child: PageView.builder(
                                controller: _pageController,
                                scrollDirection: Axis.vertical,
                                itemCount: _totalItemCount,
                                itemBuilder: (context, index) {
                                  // Get actual list index using modulo for infinite loop
                                  final actualIndex = index % list.length;
                                  
                                  // Calculate distance from center
                                  double difference = (index - _currentPage).abs();

                                  // Scale based on position
                                  double scale;
                                  if (difference < 0.5) {
                                    scale = 1.0; // Center item - full size
                                  } else if (difference < 1.5) {
                                    scale = 0.75; // Adjacent items (1 position away)
                                  } else {
                                    scale = 0.75; // Far items (2 positions away)
                                  }

                                  // Opacity based on position
                                  double opacity;
                                  if (difference < 0.5) {
                                    opacity = 1.0; // Center item - full opacity
                                  } else if (difference < 1.5) {
                                    opacity = 0.39; // Adjacent items
                                  } else if (difference < 2.0) {
                                    opacity = 0.16;
                                  } else {
                                    // Continue decreasing opacity for items further away
                                    // Use exponential decay: start at 0.16 at distance 2.0, decrease smoothly
                                    opacity = (0.16 * math.exp(-(difference - 2.0) * 0.3)).clamp(0.0, 0.16);
                                  }

                                  bool isCenterItem = difference < 0.5;

                                  return Center(
                                    child: Transform.scale(
                                      scale: scale,
                                      child: Opacity(
                                        opacity: opacity,
                                        child: Text(
                                          list[actualIndex],
                                          style: TextStyle(
                                            fontSize: 50,
                                            fontWeight: isCenterItem ? FontWeight.bold : FontWeight.bold,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            Positioned(
                              top: 30,
                                left: 40,
                                child: Image.asset('images/auth/Frame.png',height: 60,width: 70,fit: BoxFit.cover)),
                            Positioned(
                                top: 80,
                                right: 40,
                                child: Image.asset('images/auth/Frame (1).png',height: 60,width: 70,fit: BoxFit.cover)), Positioned(
                                top: 270,
                                left: 40,
                                child: Image.asset('images/auth/Frame (2).png',height: 60,width: 70,fit: BoxFit.cover)), Positioned(
                                top: 310,
                                right: 15,
                                child: Image.asset('images/auth/Frame (3).png',height: 60,width: 70,fit: BoxFit.cover)),

                          ],
                        ),
                        SizedBox(height: size.height * 0.03),

                        // Login Card
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: 20),
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                //color: AppColors.cardBackground,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Logo
                                  // Center(
                                  //   child: Image.asset(
                                  //     AppConstants.logoPath,
                                  //     width: 60,
                                  //     height: 60,
                                  //     fit: BoxFit.contain,
                                  //   ),
                                  // ),
                                  // // Title
                                  // const Text(
                                  //   'Log in',
                                  //   style: TextStyle(
                                  //     fontSize: 28,
                                  //     fontWeight: FontWeight.bold,
                                  //     color: AppColors.textPrimary,
                                  //   ),
                                  //   textAlign: TextAlign.center,
                                  // ),
                                  // const SizedBox(height: 32),
                                  // Email Input Field
                                  Container(
                                    decoration: BoxDecoration(
                                      color: Colors.transparent,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color(0x33FFFFFF), // #FFFFFF33
                                        width: 1,
                                      ),
                                    ),
                                    child: TextField(
                                      controller: viewModel.emailController,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        //color: AppColors.textPrimary,
                                        fontSize: 16,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: 'Enter email',
                                        hintStyle: const TextStyle(
                                          color: Colors.white,
                                          //color: AppColors.textSecondary,
                                          fontSize: 17,
                                        ),
                                        prefixIcon: const Icon(
                                          Icons.mail_outline,
                                          color: AppColors.textPrimary,
                                        ),
                                        border: InputBorder.none,
                                        contentPadding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 16,
                                        ),
                                      ),
                                      keyboardType: TextInputType.emailAddress,
                                      onChanged: (value) {
                                        viewModel.validateEmail(value);
                                      },
                                    ),
                                  ),
                                  if (viewModel.emailError != null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      viewModel.emailError!,
                                      style: const TextStyle(
                                        color: Colors.red,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 16),
                                  // Log In Button
                                  Container(
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryButton,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Material(
                                      color: Colors.transparent,
                                      child: InkWell(
                                        onTap: viewModel.isLoading
                                            ? null
                                            : () async {
                                                final response = await viewModel.login();
                                                if (!context.mounted) return;

                                                if (!viewModel.isLoading &&
                                                    response != null &&
                                                    viewModel.generalError == null &&
                                                    viewModel.currentUser != null) {
                                                  // Check wallet status to determine routing
                                                  try {
                                                    final walletService = WalletService();
                                                    final walletStatus = await walletService.getWalletStatus();

                                                    if (!context.mounted) return;

                                                    if (walletStatus.hasWallet) {
                                                      // Already have wallet - go to Home
                                                      Navigator.of(context).pushReplacement(
                                                        MaterialPageRoute(
                                                          builder: (context) => ChangeNotifierProvider(
                                                            create: (_) => HomeViewModel(),
                                                            child: const HomeScreen(),
                                                          ),
                                                        ),
                                                      );
                                                    } else {
                                                      // No wallet yet - go to Setup
                                                      Navigator.of(context).pushReplacement(
                                                        MaterialPageRoute(
                                                          builder: (context) => ChangeNotifierProvider(
                                                            create: (_) => SetupViewModel(),
                                                            child: const SetupScreen(),
                                                          ),
                                                        ),
                                                      );
                                                    }
                                                  } catch (e) {
                                                    // If wallet status check fails, default to Setup screen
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
                                                } else if (viewModel.generalError != null) {
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    SnackBar(
                                                      content: Text(viewModel.generalError!),
                                                      backgroundColor: Colors.red,
                                                    ),
                                                  );
                                                } else {
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    const SnackBar(
                                                      content: Text('Login failed. Please try again.'),
                                                      backgroundColor: Colors.red,
                                                    ),
                                                  );
                                                }
                                              },
                                        borderRadius: BorderRadius.circular(12),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(vertical: 16),
                                          alignment: Alignment.center,
                                          child: viewModel.isLoading
                                              ? const SizedBox(
                                                  height: 20,
                                                  width: 20,
                                                  child: CupertinoActivityIndicator()
                                                )
                                              : const Text(
                                                  'Log in',
                                                  style: TextStyle(
                                                    color: AppColors.textPrimary,
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                  textAlign: TextAlign.center,
                                                ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  // Sign Up Link
                                  RichText(
                                    textAlign: TextAlign.center,
                                    text: TextSpan(
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 14,
                                      ),
                                      children: [
                                        const TextSpan(
                                          text: "Don't have an account? ",
                                        ),
                                        TextSpan(
                                          text: 'Sign up',
                                          style: const TextStyle(
                                            color: AppColors.primaryButton,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          recognizer: TapGestureRecognizer()
                                            ..onTap = () {
                                              Navigator.of(context).pushReplacement(
                                                MaterialPageRoute(
                                                  builder: (context) => ChangeNotifierProvider(
                                                    create: (_) => SignUpViewModel(),
                                                    child: const SignUpScreen(),
                                                  ),
                                                ),
                                              );
                                            },
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  // Terms and Privacy Policy
                                  RichText(
                                    textAlign: TextAlign.center,
                                    text: TextSpan(
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 12,
                                      ),
                                      children: [
                                        const TextSpan(
                                          text: 'By using',
                                        ),  const TextSpan(
                                          text: ' Predix, ',
                                          style: const TextStyle(
                                            color: AppColors.primaryButton,
                                            fontSize: 12,
                                          ),
                                        ), const TextSpan(
                                          text: ' you agree to our ',
                                        ),

                                        TextSpan(
                                          text: 'Terms of Service',
                                          style: const TextStyle(
                                            color: AppColors.primaryButton,
                                            fontSize: 12,
                                          ),
                                          recognizer: TapGestureRecognizer()
                                            ..onTap = () {
                                              // Future: Navigate to Terms of Service
                                            },
                                        ),
                                        const TextSpan(text: ' and '),
                                        TextSpan(
                                          text: 'Privacy Policy',
                                          style: const TextStyle(
                                            color: AppColors.primaryButton,
                                            fontSize: 12,
                                          ),
                                          recognizer: TapGestureRecognizer()
                                            ..onTap = () {
                                              // Future: Navigate to Privacy Policy
                                            },
                                        ),
                                        const TextSpan(text: '.'),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

