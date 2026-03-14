import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/wallet_service.dart';
import '../models/wallet_model.dart';
import '../services/api_service.dart' show ApiException;

class SplashViewModel extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final WalletService _walletService = WalletService();

  bool _isInitializing = true;
  bool get isInitializing => _isInitializing;

  bool _isAuthenticated = false;
  bool get isAuthenticated => _isAuthenticated;

  WalletStatus? _walletStatus;
  WalletStatus? get walletStatus => _walletStatus;

  String? _error;
  String? get error => _error;

  SplashViewModel() {
    initialize();
  }

  Future<void> initialize() async {
    _isInitializing = true;
    _error = null;
    notifyListeners();

    try {
      // Check if user is authenticated
      _isAuthenticated = await _authService.isAuthenticated();
      
      // If authenticated, check wallet status
      if (_isAuthenticated) {
        await checkWalletStatus();
      }
      
      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Initialization error';
      _isAuthenticated = false;
      _walletStatus = null;
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  Future<void> checkWalletStatus() async {
    try {
      _walletStatus = await _walletService.getWalletStatus();
    } catch (e) {
      // If wallet status check fails, set to null
      // This could happen if token is invalid or network error
      _walletStatus = null;
      // Don't set error here - we'll handle it gracefully
      // If token is invalid, user will be sent to signup
    }
  }

  Future<void> logout() async {
    try {
      await _authService.logout();
      _isAuthenticated = false;
      notifyListeners();
    } catch (e) {
      _error = e is ApiException ? e.message : 'Logout error';
      notifyListeners();
    }
  }
}
