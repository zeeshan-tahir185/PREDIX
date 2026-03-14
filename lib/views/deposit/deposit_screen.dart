import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_colors.dart';
import '../../services/wallet_service.dart';
import '../../services/api_service.dart' show ApiException;
import '../../models/wallet_model.dart';
import '../widgets/custom_snackbar.dart';

class DepositScreen extends StatefulWidget {
  const DepositScreen({super.key});

  @override
  State<DepositScreen> createState() => _DepositScreenState();
}

class _DepositScreenState extends State<DepositScreen> {
  final WalletService _walletService = WalletService();
  
  WalletAddress? _walletAddress;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadWalletAddress();
  }

  Future<void> _loadWalletAddress() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final address = await _walletService.getWalletAddress();
      setState(() {
        _walletAddress = address;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e is ApiException ? e.message : 'Failed to load wallet address';
        _isLoading = false;
      });
    }
  }

  Uint8List? _decodeQrCode(String? qrCodeBase64) {
    if (qrCodeBase64 == null || qrCodeBase64.isEmpty) return null;
    
    try {
      // Remove data URL prefix if present (e.g., "data:image/png;base64,")
      String base64String = qrCodeBase64;
      if (base64String.contains(',')) {
        base64String = base64String.split(',').last;
      }
      return base64Decode(base64String);
    } catch (e) {
      print('Error decoding QR code: $e');
      return null;
    }
  }

  String _formatAddress(String address) {
    if (address.length <= 10) return address;
    return '${address.substring(0, 6)}...${address.substring(address.length - 4)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundColor,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Deposit',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline, color: Colors.red, size: 48),
                      const SizedBox(height: 16),
                      Text(
                        _error!,
                        style: const TextStyle(color: Colors.white, fontSize: 16),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _loadWalletAddress,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _walletAddress == null
                  ? const Center(
                      child: Text(
                        'No wallet address available',
                        style: TextStyle(color: Colors.white),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        children: [
                          // Warning Banner
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF3A1D1D), // Dark red background
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline, color: Color(0xFFFF453A), size: 20),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Minimum ${_walletAddress!.currency} deposit is \$${_walletAddress!.minimumDeposit.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      color: Color(0xFFFF453A), // Red text
                                      fontWeight: FontWeight.w500,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 32),

                          // QR Code
                          Container(
                            width: 200,
                            height: 200,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            padding: const EdgeInsets.all(16),
                            child: _decodeQrCode(_walletAddress!.qrCode) != null
                                ? ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.memory(
                                      _decodeQrCode(_walletAddress!.qrCode)!,
                                      fit: BoxFit.contain,
                                    ),
                                  )
                                : const Center(
                                    child: Icon(
                                      Icons.qr_code_2,
                                      size: 160,
                                      color: Colors.black,
                                    ),
                                  ),
                          ),
                          const SizedBox(height: 32),

                          // Currency Selector
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF131313),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Image.asset(
                                  'images/usdc.png',
                                  width: 24,
                                  height: 24,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: Colors.grey[800],
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(Icons.currency_bitcoin, size: 16, color: Colors.white),
                                    );
                                  },
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Center(
                                    child: Text(
                                      _walletAddress!.currency,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 24), // Balance spacing
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Address Field
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF131313),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    _formatAddress(_walletAddress!.address),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () {
                                    Clipboard.setData(ClipboardData(text: _walletAddress!.address));
                                    CustomSnackbar.show(
                                      context,
                                      message: 'Address copied to clipboard',
                                      type: SnackbarType.success,
                                    );
                                  },
                                  child: const Icon(Icons.copy, color: Colors.blue, size: 20),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          // Info Section
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2C1E1E), // Darker brown/red
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                _buildInfoRow(
                                  'Minimum deposit \$${_walletAddress!.minimumDeposit.toStringAsFixed(0)} (${_walletAddress!.minimumDeposit.toStringAsFixed(0)} ${_walletAddress!.currency}) is the minimum amount accepted.',
                                ),
                                const SizedBox(height: 16),
                                _buildInfoRow(
                                  'This wallet address is exclusively for receiving on the ${_walletAddress!.network} blockchain.',
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),

                          // Done Button
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () => Navigator.pop(context),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 0,
                                shadowColor: Colors.blue.withValues(alpha: 0.5),
                              ),
                              child: const Text(
                                'Done',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
    );
  }

  Widget _buildInfoRow(String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 6),
          width: 6,
          height: 6,
          decoration: const BoxDecoration(
            color: Color(0xFFFF453A),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Color(0xFFFF453A),
              fontSize: 15,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
