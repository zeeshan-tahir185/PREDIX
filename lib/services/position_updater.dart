import 'dart:async';
import 'package:flutter/material.dart';
import '../models/trade_model.dart';
import '../services/user_service.dart';
import '../services/balance_notifier.dart';
import 'api_service.dart' show ApiException;

/// Position Updater Service
/// Handles real-time updates for open positions and balance
class PositionUpdater extends ChangeNotifier {
  final UserService _userService = UserService();
  BalanceNotifier? _balanceNotifier;
  
  List<Position> _positions = [];
  List<Position> get positions => _positions;
  
  double _previousTotalValue = 0;
  double get totalPositionValue => _calculateTotalPositionValue();
  
  Timer? _updateTimer;
  bool _isUpdating = false;
  bool get isUpdating => _isUpdating;
  
  Duration _updateInterval = const Duration(seconds: 5); // Default: 5 seconds
  Duration get updateInterval => _updateInterval;
  
  bool _isActive = false;
  bool get isActive => _isActive;
  
  String? _error;
  String? get error => _error;
  
  /// Start automatic position updates
  void startAutoUpdate({Duration? interval}) {
    if (_isActive) return;
    
    if (interval != null) {
      _updateInterval = interval;
    }
    
    _isActive = true;
    _error = null;
    notifyListeners();
    
    // Update immediately
    updatePositions();
    
    // Then update periodically
    _updateTimer = Timer.periodic(_updateInterval, (_) {
      updatePositions();
    });
  }
  
  /// Stop automatic position updates
  void stopAutoUpdate() {
    _isActive = false;
    _updateTimer?.cancel();
    _updateTimer = null;
    notifyListeners();
  }
  
  /// Set BalanceNotifier for balance updates
  void setBalanceNotifier(BalanceNotifier balanceNotifier) {
    _balanceNotifier = balanceNotifier;
  }
  
  /// Calculate total value of all positions
  double _calculateTotalPositionValue() {
    double total = 0;
    for (var position in _positions) {
      // Parse value string (e.g., "$100.00" -> 100.00)
      final valueString = position.value.replaceAll(RegExp(r'[^\d.]'), '');
      final value = double.tryParse(valueString) ?? 0.0;
      total += value;
    }
    return total;
  }
  
  /// Calculate total profit/loss from positions
  double _calculateTotalProfitLoss() {
    double totalPL = 0;
    for (var position in _positions) {
      // Parse change percentage (e.g., "5.2 %" -> 5.2)
      final changeString = position.change.replaceAll(RegExp(r'[^\d.-]'), '');
      final changePercent = double.tryParse(changeString) ?? 0.0;
      
      // Parse value to calculate actual profit/loss
      final valueString = position.value.replaceAll(RegExp(r'[^\d.]'), '');
      final value = double.tryParse(valueString) ?? 0.0;
      
      // Calculate profit/loss: value * (changePercent / 100)
      // If isProfit is false, changePercent is negative
      final pl = value * (changePercent / 100);
      totalPL += pl;
    }
    return totalPL;
  }
  
  /// Manually update positions
  Future<void> updatePositions() async {
    if (_isUpdating) return;
    
    _isUpdating = true;
    _error = null;
    notifyListeners();
    
    try {
      final updatedPositions = await _userService.getPositions(type: 'open');
      
      // Calculate total value before update (using current positions)
      // Use _previousTotalValue if available, otherwise calculate from current positions
      final oldTotalValue = _previousTotalValue > 0 
          ? _previousTotalValue 
          : _calculateTotalPositionValue();
      
      // Always update positions (even if values are the same, in case positions were added/removed)
      // The comparison is mainly for optimization, but we still update to ensure consistency
      final hasChanged = _hasPositionsChanged(_positions, updatedPositions);
      _positions = updatedPositions;
      
      // Calculate new total value (using updated positions)
      final newTotalValue = _calculateTotalPositionValue();
      final valueChange = newTotalValue - oldTotalValue;
      
      // Update _previousTotalValue for next comparison
      _previousTotalValue = newTotalValue;
      
      if (hasChanged) {
        notifyListeners();
        
        // Update balance if BalanceNotifier is available and value changed significantly
        if (_balanceNotifier != null && valueChange.abs() > 0.01) {
          // Calculate the new balance: current balance + value change
          // This reflects the change in unrealized P/L from positions
          final currentBalance = _balanceNotifier!.balance;
          final newBalance = currentBalance + valueChange;
          
          print('🔄 Position Update: Old Total: \$${oldTotalValue.toStringAsFixed(2)}, New Total: \$${newTotalValue.toStringAsFixed(2)}, Change: \$${valueChange.toStringAsFixed(2)}');
          print('💰 Balance Update: Current: \$${currentBalance.toStringAsFixed(2)}, New: \$${newBalance.toStringAsFixed(2)}');
          
          // Update balance immediately for real-time feedback
          _balanceNotifier!.updateBalance(newBalance);
        }
      }
      
      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to update positions';
      // Don't clear positions on error, keep last known values
    } finally {
      _isUpdating = false;
      // Always notify to update loading state
      notifyListeners();
    }
  }
  
  /// Initialize total value (call this after first position load)
  /// This should be called after positions are loaded to track changes
  void initializeTotalValue() {
    if (_positions.isNotEmpty) {
      _previousTotalValue = _calculateTotalPositionValue();
    }
  }
  
  /// Set positions directly (for initialization)
  void setPositions(List<Position> positions) {
    _positions = positions;
    final totalValue = _calculateTotalPositionValue();
    _previousTotalValue = totalValue;
    print('📊 Position Updater Initialized: ${positions.length} positions, Total Value: \$${totalValue.toStringAsFixed(2)}');
  }
  
  /// Check if positions have changed (by comparing values)
  bool _hasPositionsChanged(List<Position> old, List<Position> updated) {
    if (old.length != updated.length) return true;
    
    // Create maps for quick lookup
    final oldMap = {for (var p in old) p.id: p};
    
    for (var updatedPos in updated) {
      final oldPos = oldMap[updatedPos.id];
      if (oldPos == null) return true;
      
      // Compare key fields that change in real-time
      if (oldPos.price != updatedPos.price ||
          oldPos.value != updatedPos.value ||
          oldPos.change != updatedPos.change ||
          oldPos.isProfit != updatedPos.isProfit) {
        return true;
      }
    }
    
    return false;
  }
  
  /// Set update interval
  void setUpdateInterval(Duration interval) {
    _updateInterval = interval;
    if (_isActive) {
      stopAutoUpdate();
      startAutoUpdate(interval: interval);
    }
  }
  
  @override
  void dispose() {
    stopAutoUpdate();
    super.dispose();
  }
}

