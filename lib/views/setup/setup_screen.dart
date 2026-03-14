import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_constants.dart';
import '../../viewmodels/setup_viewmodel.dart';
import '../../viewmodels/home_viewmodel.dart';
import '../home/home_screen.dart';

class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    debugPrint('🔍 [SetupScreen] Screen built');
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Consumer<SetupViewModel>(
          builder: (context, viewModel, child) {
            debugPrint('🔍 [SetupScreen] Consumer builder called');
            debugPrint('   - isLoadingWallet: ${viewModel.isLoadingWallet}');
            debugPrint('   - error: ${viewModel.error}');
            debugPrint('   - walletStatus: ${viewModel.walletStatus}');
            debugPrint('   - isPrivateKeyRevealed: ${viewModel.isPrivateKeyRevealed}');
            // Show error if any
            if (viewModel.error != null && !viewModel.isLoadingWallet) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                debugPrint('⚠️ [SetupScreen] Showing error snackbar: ${viewModel.error}');
                _showCustomSnackbar(context, viewModel.error!, isSuccess: false);
              });
            }

            return Column(
              children: [
                // Back arrow
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 22),
                    onPressed: () => Navigator.maybePop(context),
                    padding: const EdgeInsets.only(left: 8),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (viewModel.isLoadingWallet && viewModel.walletStatus == null)
                          const Center(
                            child: Padding(
                              padding: EdgeInsets.all(20.0),
                              child: CircularProgressIndicator(),
                            ),
                          )
                        else ...[
                        const SizedBox(height: 8),
                        // Logo — centered
                        Center(
                          child: Image.asset(
                            AppConstants.logoPath,
                            width: 64,
                            height: 64,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(height: 20),
                        // Title
                        const Text(
                          'Predix Setup Needed',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 14),
                        // Introductory text with bold sentence
                        RichText(
                          text: TextSpan(
                            style: GoogleFonts.inter(
                              fontSize: 15,
                              color: Colors.grey[400],
                              height: 1.45,
                            ),
                            children: const [
                              TextSpan(
                                text: 'Activate your Polymarket trading wallet to use Predix. ',
                              ),
                              TextSpan(
                                text: 'Your private key is yours and you are responsible for keeping it safe.',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        // Step 1
                        _buildStep(
                          number: '1',
                          title: 'Copy your private key',
                          content: 'Press the button to copy the private key linked to your account. Anyone with this key has full access to the wallet, so keep it safe.',
                        ),
                        const SizedBox(height: 22),
                        // Step 2
                        _buildStep(
                          number: '2',
                          title: 'Import into a wallet app',
                          content: 'Open MetaMask, Phantom, or Coinbase Wallet. Use Import with Private Key and paste the key.',
                        ),
                        const SizedBox(height: 22),
                        // Step 3
                        _buildStep(
                          number: '3',
                          title: 'Activate on Polymarket',
                          content: 'Go to ',
                          linkText: 'polymarket.com',
                          linkUrl: 'https://polymarket.com',
                          contentAfter: ' and connect using that wallet. Make sure you have a small amount of MATIC on Polygon for gas fees.',
                        ),
                        const SizedBox(height: 22),
                        // Step 4
                        _buildStep(
                          number: '4',
                          title: 'Return and check',
                          content: 'After activating your wallet on Polymarket, return here and press and hold so we can detect it.',
                        ),
                        const SizedBox(height: 36),
                        // Copy Private Key / Private Key Copied button (grey, border)
                        _buildCopyPrivateKeyButton(context, viewModel),
                        const SizedBox(height: 14),
                        // Press and Hold to Continue (solid blue)
                        _buildPressAndHoldToContinue(context, viewModel),
                        const SizedBox(height: 32),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildStep({
    required String number,
    required String title,
    required String content,
    String? linkText,
    String? linkUrl,
    String? contentAfter,
  }) {
    return RichText(
      text: TextSpan(
        style: GoogleFonts.inter(
          fontSize: 15,
          color: Colors.grey[400],
          height: 1.45,
        ),
        children: [
          TextSpan(
            text: '$number. $title ',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          TextSpan(text: content),
          if (linkText != null && linkUrl != null)
            TextSpan(
              text: linkText,
              style: const TextStyle(
                color: Color(0xFF007AFF),
              ),
              recognizer: TapGestureRecognizer()
                ..onTap = () {
                  // Optional: use url_launcher to open linkUrl
                },
            ),
          if (contentAfter != null) TextSpan(text: contentAfter),
        ],
      ),
    );
  }

  Widget _buildCopyPrivateKeyButton(BuildContext context, SetupViewModel viewModel) {
    final isCopied = viewModel.isPrivateKeyCopied;
    final isLoading = viewModel.isLoadingWallet;
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isLoading
              ? null
              : () async {
                  final vm = Provider.of<SetupViewModel>(context, listen: false);
                  final ok = await vm.revealAndCopyPrivateKey();
                  if (context.mounted && vm.error != null) {
                    _showCustomSnackbar(context, vm.error!, isSuccess: false);
                  } else if (context.mounted && ok) {
                    _showCustomSnackbar(context, 'Private key copied to clipboard', isSuccess: true);
                  }
                },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF2A2A2A),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.grey[500]!,
                width: 1,
              ),
            ),
            alignment: Alignment.center,
            child: isLoading
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Text(
                    isCopied ? 'Private Key Copied' : 'Copy Private Key',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _onPressAndHoldContinue(BuildContext context, SetupViewModel viewModel) async {
    if (!viewModel.isPrivateKeyRevealed) return;
    await viewModel.checkAuthorization();
    if (!context.mounted) return;
    if (viewModel.isWalletSetupComplete) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => ChangeNotifierProvider(
            create: (_) => HomeViewModel(),
            child: const HomeScreen(),
          ),
        ),
      );
    } else if (viewModel.error != null) {
      _showCustomSnackbar(context, viewModel.error!, isSuccess: false);
    } else {
      // Dev bypass: when you don't have backend access to mark wallet authorized
      if (kDebugMode) {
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
      _showCustomSnackbar(
        context,
        'Wallet not yet authorized. Please complete the setup steps.',
        isSuccess: false,
      );
    }
  }

  Widget _buildPressAndHoldToContinue(BuildContext context, SetupViewModel viewModel) {
    return _PressAndHoldButton(
      isEnabled: viewModel.isPrivateKeyRevealed && !viewModel.isCheckingAuthorization,
      isLoading: viewModel.isCheckingAuthorization,
      onHoldComplete: () => _onPressAndHoldContinue(context, viewModel),
      onTapWhenDisabled: () {
        if (!viewModel.isPrivateKeyRevealed) {
          _showCustomSnackbar(context, 'Please reveal your private key first', isSuccess: false);
        }
      },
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
        duration: const Duration(seconds: 3),
        elevation: 4,
      ),
    );
  }
}

class _PressAndHoldButton extends StatefulWidget {
  const _PressAndHoldButton({
    required this.isEnabled,
    required this.isLoading,
    required this.onHoldComplete,
    required this.onTapWhenDisabled,
  });

  final bool isEnabled;
  final bool isLoading;
  final VoidCallback onHoldComplete;
  final VoidCallback onTapWhenDisabled;

  @override
  State<_PressAndHoldButton> createState() => _PressAndHoldButtonState();
}

class _PressAndHoldButtonState extends State<_PressAndHoldButton> {
  double _progress = 0.0;
  Timer? _timer;

  static const _holdDuration = Duration(milliseconds: 1200);
  static const _tickInterval = Duration(milliseconds: 40);

  void _startHold() {
    if (!widget.isEnabled || widget.isLoading) return;
    _timer?.cancel();
    setState(() => _progress = 0.0);
    final steps = _holdDuration.inMilliseconds / _tickInterval.inMilliseconds;
    final step = 1.0 / steps;
    _timer = Timer.periodic(_tickInterval, (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _progress += step;
        if (_progress >= 1.0) {
          _progress = 1.0;
          t.cancel();
          _timer = null;
          widget.onHoldComplete();
        }
      });
    });
  }

  void _cancelHold() {
    _timer?.cancel();
    _timer = null;
    if (mounted) setState(() => _progress = 0.0);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEnabled = widget.isEnabled && !widget.isLoading;
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: Listener(
        onPointerDown: (_) => _startHold(),
        onPointerUp: (_) => _cancelHold(),
        onPointerCancel: (_) => _cancelHold(),
        child: GestureDetector(
          onTap: () {
            if (!isEnabled) widget.onTapWhenDisabled();
          },
          child: Container(
            decoration: BoxDecoration(
              color: isEnabled
                  ? const Color(0xFF007AFF)
                  : const Color(0xFF007AFF).withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              boxShadow: isEnabled
                  ? [
                      BoxShadow(
                        color: const Color(0xFF007AFF).withValues(alpha: 0.35),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Fill progress (left to right)
                  if (_progress > 0 && _progress < 1)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            width: constraints.maxWidth * _progress,
                            height: double.infinity,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.white.withValues(alpha: 0),
                                    Colors.white.withValues(alpha: 0.28),
                                  ],
                                  begin: Alignment.centerLeft,
                                  end: Alignment.centerRight,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  // Label
                  Center(
                    child: widget.isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text(
                            'Press and hold to continue',
                            style: TextStyle(
                              color: isEnabled
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.6),
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
