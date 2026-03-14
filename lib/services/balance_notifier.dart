import 'package:flutter/material.dart';
import '../services/trade_service.dart';
import 'api_service.dart';

/// Centralized Balance Notifier
/// Manages balance state globally and notifies all listeners when balance changes
class BalanceNotifier extends ChangeNotifier {
  final TradeService _tradeService = TradeService();

  double _balance = 0;
  bool _isLoading = false;
  String? _error;
  String _currency = 'USDC';

  double get balance => _balance;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String get currency => _currency;

  /// Load balance from API
  Future<void> loadBalance() async {
    if (_isLoading) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final balanceData = await _tradeService.getBalance();
      _balance = balanceData.balance;
      _currency = balanceData.currency;
      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load balance';
      // Don't clear balance on error, keep last known value
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Update balance directly (used after trades)
  void updateBalance(double newBalance) {
    if (_balance != newBalance) {
      _balance = newBalance;
      notifyListeners();
    }
  }

  /// Refresh balance (force reload)
  Future<void> refresh() async {
    await loadBalance();
  }
}

