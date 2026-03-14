import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/wallet_service.dart';
import '../services/referral_service.dart';
import '../models/wallet_model.dart';
import '../models/referral_model.dart';
import '../services/api_service.dart' show ApiException;

class SetupViewModel extends ChangeNotifier {
  final WalletService _walletService = WalletService();
  final ReferralService _referralService = ReferralService();

  bool _isPrivateKeyRevealed = false;
  bool _isCheckingAuthorization = false;
  bool _isLoadingWallet = false;
  bool _isPrivateKeyCopied = false;
  
  String? _privateKey;
  WalletAddress? _walletAddress;
  WalletStatus? _walletStatus;
  AuthorizationCheck? _authorizationCheck;
  
  bool get isPrivateKeyRevealed => _isPrivateKeyRevealed;
  bool get isCheckingAuthorization => _isCheckingAuthorization;
  bool get isLoadingWallet => _isLoadingWallet;
  bool get isPrivateKeyCopied => _isPrivateKeyCopied;
  String? get privateKey => _privateKey;
  WalletAddress? get walletAddress => _walletAddress;
  WalletStatus? get walletStatus => _walletStatus;
  AuthorizationCheck? get authorizationCheck => _authorizationCheck;

  /// True only after checkAuthorization() returns isAuthorized. Used to enforce: no navigation to app until wallet is set up.
  bool get isWalletSetupComplete =>
      _authorizationCheck != null && _authorizationCheck!.isAuthorized;

  String? _error;
  String? get error => _error;

  // Referral code state
  String? _referralCode;
  bool _isValidatingCode = false;
  bool _isApplyingCode = false;
  String? _codeValidationError;
  ReferralCodeInfo? _codeInfo;

  String? get referralCode => _referralCode;
  bool get isValidatingCode => _isValidatingCode;
  bool get isApplyingCode => _isApplyingCode;
  String? get codeValidationError => _codeValidationError;
  ReferralCodeInfo? get codeInfo => _codeInfo;

  SetupViewModel() {
    debugPrint('🔍 [SetupViewModel] Constructor called - Initializing wallet status and address');
    loadWalletStatus();
    loadWalletAddress();
  }

  Future<void> loadWalletStatus() async {
    debugPrint('🔍 [SetupViewModel] loadWalletStatus() called');
    _isLoadingWallet = true;
    _error = null;
    notifyListeners();

    try {
      debugPrint('🔍 [SetupViewModel] Calling walletService.getWalletStatus()...');
      _walletStatus = await _walletService.getWalletStatus();
      debugPrint('✅ [SetupViewModel] Wallet status loaded successfully');
      debugPrint('   - walletActivated: ${_walletStatus?.walletActivated}');
      debugPrint('   - balance: ${_walletStatus?.balance}');
      _error = null;
    } catch (e, stackTrace) {
      debugPrint('❌ [SetupViewModel] Error in loadWalletStatus()');
      debugPrint('   - Error type: ${e.runtimeType}');
      debugPrint('   - Error message: $e');
      debugPrint('   - Stack trace: $stackTrace');
      
      if (e is ApiException) {
        debugPrint('   - ApiException details:');
        debugPrint('     * Status Code: ${e.statusCode}');
        debugPrint('     * Message: ${e.message}');
        debugPrint('     * Error Map: ${e.error}');
        debugPrint('     * Full Error Object: ${e.toString()}');
      }
      
      _error = e is ApiException ? e.message : 'Failed to load wallet status';
      debugPrint('   - Final error message (shown to user): $_error');
    } finally {
      _isLoadingWallet = false;
      notifyListeners();
      debugPrint('🔍 [SetupViewModel] loadWalletStatus() completed');
    }
  }

  Future<void> loadWalletAddress() async {
    debugPrint('🔍 [SetupViewModel] loadWalletAddress() called');
    try {
      debugPrint('🔍 [SetupViewModel] Calling walletService.getWalletAddress()...');
      _walletAddress = await _walletService.getWalletAddress();
      debugPrint('✅ [SetupViewModel] Wallet address loaded successfully');
      debugPrint('   - address: ${_walletAddress?.address}');
      notifyListeners();
    } catch (e, stackTrace) {
      debugPrint('❌ [SetupViewModel] Error in loadWalletAddress()');
      debugPrint('   - Error type: ${e.runtimeType}');
      debugPrint('   - Error message: $e');
      debugPrint('   - Stack trace: $stackTrace');
      
      if (e is ApiException) {
        debugPrint('   - ApiException details:');
        debugPrint('     * Status Code: ${e.statusCode}');
        debugPrint('     * Message: ${e.message}');
        debugPrint('     * Error Map: ${e.error}');
      }
      // Handle error silently or show message
    }
  }

  Future<void> revealPrivateKey() async {
    if (_isPrivateKeyRevealed) return;

    debugPrint('🔍 [SetupViewModel] revealPrivateKey() called');
    _isLoadingWallet = true;
    _error = null;
    notifyListeners();

    try {
      debugPrint('🔍 [SetupViewModel] Calling walletService.revealPrivateKey()...');
      final privateKeyData = await _walletService.revealPrivateKey();
      _privateKey = privateKeyData.privateKey;
      _isPrivateKeyRevealed = true;
      _error = null;
      debugPrint('✅ [SetupViewModel] Private key revealed successfully');
    } catch (e, stackTrace) {
      debugPrint('❌ [SetupViewModel] Error in revealPrivateKey()');
      debugPrint('   - Error type: ${e.runtimeType}');
      debugPrint('   - Error message: $e');
      debugPrint('   - Stack trace: $stackTrace');
      
      if (e is ApiException) {
        debugPrint('   - ApiException details:');
        debugPrint('     * Status Code: ${e.statusCode}');
        debugPrint('     * Message: ${e.message}');
        debugPrint('     * Error Map: ${e.error}');
      }
      
      _error = e is ApiException 
          ? e.message 
          : 'Failed to reveal private key. Rate limit: 3 requests per hour.';
      debugPrint('   - Final error message (shown to user): $_error');
    } finally {
      _isLoadingWallet = false;
      notifyListeners();
      debugPrint('🔍 [SetupViewModel] revealPrivateKey() completed');
    }
  }

  Future<void> copyPrivateKey() async {
    if (_privateKey != null) {
      await Clipboard.setData(ClipboardData(text: _privateKey!));
      _isPrivateKeyCopied = true;
      notifyListeners();
    }
  }

  /// Reveal private key if needed, then copy to clipboard. Call from "Copy Private Key" button.
  Future<bool> revealAndCopyPrivateKey() async {
    if (!_isPrivateKeyRevealed) {
      await revealPrivateKey();
      if (_error != null) return false;
    }
    if (_privateKey != null) {
      await copyPrivateKey();
      return true;
    }
    return false;
  }

  Future<void> checkAuthorization() async {
    debugPrint('🔍 [SetupViewModel] checkAuthorization() called');
    _isCheckingAuthorization = true;
    _error = null;
    _authorizationCheck = null; // Clear previous check to avoid stale data
    debugPrint('🔍 [SetupViewModel] Cleared previous authorizationCheck');
    notifyListeners();

    try {
      debugPrint('🔍 [SetupViewModel] Calling walletService.checkAuthorization()...');
      _authorizationCheck = await _walletService.checkAuthorization();
      
      debugPrint('🔍 [SetupViewModel] API Response received:');
      debugPrint('   - authorizationCheck is null: ${_authorizationCheck == null}');
      if (_authorizationCheck != null) {
        debugPrint('   - walletAddress: ${_authorizationCheck!.walletAddress}');
        debugPrint('   - isAuthorized: ${_authorizationCheck!.isAuthorized}');
        debugPrint('   - isAuthorized type: ${_authorizationCheck!.isAuthorized.runtimeType}');
        debugPrint('   - isAuthorized == true: ${_authorizationCheck!.isAuthorized == true}');
        debugPrint('   - checkedAt: ${_authorizationCheck!.checkedAt}');
      }
      
      // If authorized, reload wallet status to get updated activation status
      if (_authorizationCheck != null && _authorizationCheck!.isAuthorized) {
        debugPrint('✅ [SetupViewModel] Wallet is authorized! Reloading wallet status...');
        await loadWalletStatus();
        debugPrint('✅ [SetupViewModel] Wallet status reloaded. walletActivated: ${_walletStatus?.walletActivated}');
      } else {
        debugPrint('❌ [SetupViewModel] Wallet is NOT authorized');
        if (_authorizationCheck == null) {
          debugPrint('   - Reason: authorizationCheck is null');
        } else {
          debugPrint('   - Reason: isAuthorized is false');
        }
      }
      
      _error = null;
    } catch (e) {
      debugPrint('❌ [SetupViewModel] Error in checkAuthorization(): $e');
      debugPrint('   - Error type: ${e.runtimeType}');
      if (e is ApiException) {
        debugPrint('   - ApiException message: ${e.message}');
        debugPrint('   - ApiException statusCode: ${e.statusCode}');
      }
      _authorizationCheck = null; // Clear on error
      _error = e is ApiException ? e.message : 'Failed to check authorization';
    } finally {
      _isCheckingAuthorization = false;
      debugPrint('🔍 [SetupViewModel] checkAuthorization() completed. isCheckingAuthorization: false');
      notifyListeners();
    }
  }

  Future<void> syncBalance() async {
    _isLoadingWallet = true;
    _error = null;
    notifyListeners();

    try {
      await _walletService.syncBalance();
      await loadWalletStatus(); // Reload status to get updated balance
      _error = null;
    } catch (e) {
      _error = e is ApiException 
          ? e.message 
          : 'Failed to sync balance. Rate limit: 10 requests per minute.';
    } finally {
      _isLoadingWallet = false;
      notifyListeners();
    }
  }

  void refresh() {
    loadWalletStatus();
    loadWalletAddress();
  }

  // Referral Code Methods
  Future<ReferralCodeInfo?> validateReferralCode(String code) async {
    if (code.isEmpty) {
      _codeValidationError = null;
      _codeInfo = null;
      notifyListeners();
      return null;
    }

    _isValidatingCode = true;
    _codeValidationError = null;
    notifyListeners();

    try {
      _codeInfo = await _referralService.validateReferralCode(code);
      _referralCode = code;
      _codeValidationError = _codeInfo!.valid ? null : 'Invalid referral code';
      return _codeInfo;
    } catch (e) {
      _codeValidationError = e is ApiException ? e.message : 'Failed to validate code';
      _codeInfo = null;
      return null;
    } finally {
      _isValidatingCode = false;
      notifyListeners();
    }
  }

  Future<ReferralCodeResult?> applyReferralCode(String code) async {
    _isApplyingCode = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _referralService.applyReferralCode(code);
      if (result.success) {
        _referralCode = code;
      }
      return result;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to apply referral code';
      return null;
    } finally {
      _isApplyingCode = false;
      notifyListeners();
    }
  }

  void skipReferralCode() {
    _referralCode = null;
    _codeInfo = null;
    _codeValidationError = null;
    notifyListeners();
  }
}
