import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/prediction_market_model.dart';
import '../services/trade_service.dart';
import '../services/api_service.dart' show ApiException;
import '../services/balance_notifier.dart';

enum OrderType { market, limit }
enum OrderSide { buy, sell }
enum ExpirationType { untilCancelled, endOfDay, custom }

class TradeViewModel extends ChangeNotifier {
  final TradeService _tradeService = TradeService();
  final PredictionMarket market;
  final MarketOutcome outcome;
  final bool isYes; // Initial side based on what button was clicked
  BalanceNotifier? _balanceNotifier;

  OrderType _orderType = OrderType.market;
  OrderType get orderType => _orderType;

  OrderSide _orderSide = OrderSide.buy;
  OrderSide get orderSide => _orderSide;

  // Balance from BalanceNotifier
  double get balance => _balanceNotifier?.balance ?? 0;

  // Max sell amount (for position selling - limits to position value)
  double? _maxSellAmount;
  double? get maxSellAmount => _maxSellAmount;
  
  // Effective max amount (balance for buy, maxSellAmount for sell)
  double get maxAmount {
    if (_orderSide == OrderSide.sell && _maxSellAmount != null) {
      return _maxSellAmount!;
    }
    return balance;
  }

  // Market Order State
  double _amount = 0;
  double get amount => _amount;
  final TextEditingController _amountController = TextEditingController();
  TextEditingController get amountController => _amountController;

  // Limit Order State
  double _limitPrice = 0;
  double get limitPrice => _limitPrice;
  
  double _shares = 0;
  double get shares => _shares;

  bool _expirationEnabled = false;
  bool get expirationEnabled => _expirationEnabled;

  ExpirationType _expirationType = ExpirationType.untilCancelled;
  ExpirationType get expirationType => _expirationType;

  DateTime? _expirationDate;
  DateTime? get expirationDate => _expirationDate;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isSubmitting = false;
  bool get isSubmitting => _isSubmitting;

  String? _error;
  String? get error => _error;

  /// Optional comment for the order (only stored when non-empty; empty does not register)
  String? _orderComment;
  String? get orderComment => _orderComment;

  void setOrderComment(String? text) {
    final v = text?.trim();
    _orderComment = (v != null && v.isNotEmpty) ? v : null;
    notifyListeners();
  }

  TradeViewModel({
    required this.market,
    required this.outcome,
    required this.isYes,
    BalanceNotifier? balanceNotifier,
    double? maxSellAmount, // Maximum amount that can be sold (position value)
  }) : _balanceNotifier = balanceNotifier,
       _maxSellAmount = maxSellAmount {
    // Initialize default values
    _limitPrice = (isYes ? outcome.yesPrice : (1 - outcome.yesPrice)) * 100;
    // Initialize order side to buy by default (can be changed via dropdown)
    _orderSide = OrderSide.buy;
    // Initialize amount controller
    _amountController.text = _amount.toStringAsFixed(0);
    // Don't load balance in constructor - defer to after build phase
    // Balance will be loaded via initializeBalanceNotifier or when needed
  }
  
  bool _balanceNotifierInitialized = false;
  
  /// Initialize BalanceNotifier from context (called from widget)
  /// This should be called from WidgetsBinding.instance.addPostFrameCallback
  void initializeBalanceNotifier(BuildContext context) {
    // Prevent multiple initializations
    if (_balanceNotifierInitialized) return;
    
    if (_balanceNotifier == null) {
      _balanceNotifier = Provider.of<BalanceNotifier>(context, listen: false);
    }
    
    _balanceNotifierInitialized = true;
    
    // Defer loadBalance to next microtask to ensure we're completely out of build phase
    // Only load balance if it's 0 and not already loading
    if (_balanceNotifier != null && _balanceNotifier!.balance == 0 && !_balanceNotifier!.isLoading) {
      // Use scheduleMicrotask to defer even further, ensuring we're out of build
      Future.microtask(() {
        _balanceNotifier?.loadBalance();
      });
    }
  }
  
  void setMaxSellAmount(double? amount) {
    _maxSellAmount = amount;
    notifyListeners();
  }

  Future<bool> submitOrder() async {
    if (_isSubmitting) return false;

    print('=== Trade Order Submission ===');
    print('Order Side: ${_orderSide == OrderSide.buy ? "Buy" : "Sell"}');
    print('Order Type: ${_orderType == OrderType.market ? "Market" : "Limit"}');
    print('Is Yes: $isYes');
    print('Amount: $_amount');
    print('Shares: $_shares');
    print('Limit Price: $_limitPrice');
    print('Balance: $balance');
    print('Market ID: ${market.id}');

    // Validation
    if (_orderSide == OrderSide.buy) {
      // Buy order validation
      if (_orderType == OrderType.market) {
        if (_amount <= 0) {
          _error = 'Please enter an amount';
          print('ERROR: $_error');
          notifyListeners();
          return false;
        }
        if (_amount > maxAmount) {
          _error = _orderSide == OrderSide.sell 
              ? 'Amount exceeds position value' 
              : 'Insufficient balance';
          print('ERROR: $_error (Amount: $_amount, Max: $maxAmount)');
          notifyListeners();
          return false;
        }
      } else {
        // Limit buy order
        if (_shares <= 0) {
          _error = 'Please enter number of shares';
          print('ERROR: $_error');
          notifyListeners();
          return false;
        }
        if (_limitPrice < 1 || _limitPrice > 99) {
          _error = 'Limit price must be between 1 and 99';
          print('ERROR: $_error (Limit Price: $_limitPrice)');
          notifyListeners();
          return false;
        }
      }
    } else {
      // Sell order validation
      if (_orderType == OrderType.market) {
        // For market sell: amount, shares, or all (both null)
        // If both amount and shares are 0/null, it means sell all (backend handles)
        // If amount > 0, validate it
        // If shares > 0, validate it
        // No validation needed for sell all (both null/0)
        if (_amount > 0 && _shares > 0) {
          _error = 'Please specify either amount or shares, not both';
          print('ERROR: $_error');
          notifyListeners();
          return false;
        }
      } else {
        // Limit sell order
        if (_shares <= 0) {
          _error = 'Please enter number of shares';
          print('ERROR: $_error');
          notifyListeners();
          return false;
        }
        if (_limitPrice < 1 || _limitPrice > 99) {
          _error = 'Limit price must be between 1 and 99';
          print('ERROR: $_error (Limit Price: $_limitPrice)');
          notifyListeners();
          return false;
        }
      }
    }

    _isSubmitting = true;
    _error = null;
    notifyListeners();

    try {
      // Prepare order parameters
      double? orderAmount;
      double? orderShares;
      
      if (_orderSide == OrderSide.buy) {
        // Buy orders
        if (_orderType == OrderType.market) {
          orderAmount = _amount;
        } else {
          orderShares = _shares;
        }
      } else {
        // Sell orders
        if (_orderType == OrderType.market) {
          // For market sell: prefer shares if available (for small positions), 
          // else amount if > 0, else null (sell all)
          if (_shares > 0) {
            // Use shares for exact value (important for small positions)
            orderShares = _shares;
          } else if (_amount > 0) {
            orderAmount = _amount;
          }
          // If both are 0/null, don't send either (sell all)
        } else {
          // Limit sell
          orderShares = _shares;
        }
      }

      // Ensure marketId is sent as string (can be Polymarket ID or MongoDB ObjectId)
      final marketId = market.id.toString();

      print('--- Order Parameters ---');
      print('Market ID: $marketId');
      print('Order Type: ${_orderType == OrderType.market ? "market" : "limit"}');
      print('Order Side: ${_orderSide == OrderSide.buy ? "buy" : "sell"}');
      print('Is Yes: $isYes');
      print('Amount: $orderAmount');
      print('Shares: $orderShares');
      print('Limit Price: ${_orderType == OrderType.limit ? _limitPrice.toInt() : null}');
      print('Expiration Enabled: $_expirationEnabled');
      print('Expiration Type: ${_expirationEnabled ? _expirationType : null}');
      print('Expiration Date: ${_expirationEnabled ? _expirationDate : null}');

      final order = await _tradeService.createOrder(
        marketId: marketId,
        outcomeId: null, // Can be added if needed
        tokenId: (market.clobTokenIds != null && market.clobTokenIds!.isNotEmpty)
            ? (isYes
                ? market.clobTokenIds!.first
                : (market.clobTokenIds!.length > 1
                    ? market.clobTokenIds![1]
                    : market.clobTokenIds!.first))
            : null,
        clobTokenIds: market.clobTokenIds,
        yesPrice: market.yesPrice,
        bidPrice: market.bidPrice,
        askPrice: market.askPrice,
        tickSize: '0.01',
        negRisk: false,
        orderType: _orderType == OrderType.market ? 'market' : 'limit',
        orderSide: _orderSide == OrderSide.buy ? 'buy' : 'sell',
        isYes: isYes,
        amount: orderAmount,
        limitPrice: _orderType == OrderType.limit ? _limitPrice.toInt() : null,
        shares: orderShares,
        expirationEnabled: _expirationEnabled,
        expirationType: _expirationEnabled ? _getExpirationTypeString() : null,
        expirationDate: _expirationEnabled ? _expirationDate : null,
      );

      print('--- Order Response ---');
      print('Order ID: ${order.id}');
      print('Order Status: ${order.status}');
      print('Order created successfully!');

      // Reload balance after successful order via BalanceNotifier
      if (_balanceNotifier != null) {
        await _balanceNotifier!.loadBalance();
      }

      // Reset form
      _amount = 0;
      _shares = 0;
      _orderComment = null;
      _error = null;
      _isSubmitting = false;
      notifyListeners();

      return order.status == 'completed';
    } catch (e, stackTrace) {
      // Print full error details to console
      print('=== ORDER CREATION ERROR ===');
      print('Error Type: ${e.runtimeType}');
      print('Error Message: $e');
      print('Stack Trace: $stackTrace');
      
      // Handle specific error codes
      String errorMessage = 'Failed to create order';
      
      if (e is ApiException) {
        print('--- API Exception Details ---');
        print('Status Code: ${e.statusCode}');
        print('Message: ${e.message}');
        print('Error Code: ${e.error?['code']}');
        print('Error Details: ${e.error?['details']}');
        print('Full Error Object: ${e.error}');
        
        // Check for HTTP server errors (502, 503, 504, etc.)
        // Get status code from exception or error map
        final statusCode = e.statusCode ?? (e.error?['statusCode'] as int?);
        if (statusCode != null) {
          switch (statusCode) {
            case 502:
            case 503:
            case 504:
              errorMessage = 'Service temporarily unavailable. Please try again in a moment.';
              break;
            case 500:
              errorMessage = 'Server error. Please try again later.';
              break;
            case 429:
              errorMessage = 'Too many requests. Please wait a moment and try again.';
              break;
            case 408:
              errorMessage = 'Request timed out. Please check your connection and try again.';
              break;
            default:
              // Continue to check error codes below
              break;
          }
        }
        
        // If we haven't set a message from status code, check error codes
        if (errorMessage == 'Failed to create order') {
          final errorCode = e.error?['code'] as String?;
          
          switch (errorCode) {
            case 'INSUFFICIENT_BALANCE':
              errorMessage = 'Not enough USDC. Please check your balance.';
              break;
            case 'NO_POSITION':
              errorMessage = 'You don\'t have any shares to sell.';
              break;
            case 'INSUFFICIENT_SHARES':
              errorMessage = 'You don\'t have enough shares to sell.';
              break;
            case 'VALIDATION_ERROR':
              errorMessage = e.message;
              break;
            default:
              // Check if message contains technical server error info
              final message = e.message;
              if (message.contains('502') || message.contains('Bad Gateway')) {
                errorMessage = 'Service temporarily unavailable. Please try again in a moment.';
              } else if (message.contains('503') || message.contains('Service Unavailable')) {
                errorMessage = 'Service temporarily unavailable. Please try again in a moment.';
              } else if (message.contains('504') || message.contains('Gateway Timeout')) {
                errorMessage = 'Request timed out. Please check your connection and try again.';
              } else if (message.contains('cloudflared') || message.contains('origin service')) {
                errorMessage = 'Service temporarily unavailable. Please try again in a moment.';
              } else {
                errorMessage = message;
              }
          }
        }
      } else {
        print('--- Non-API Exception ---');
        print('Exception: $e');
        errorMessage = 'An unexpected error occurred. Please try again.';
      }
      
      print('Final Error Message (shown to user): $errorMessage');
      print('===========================');
      
      _error = errorMessage;
      _isSubmitting = false;
      notifyListeners();
      return false;
    }
  }

  /// Clear error message
  void clearError() {
    _error = null;
    notifyListeners();
  }

  void setOrderType(OrderType type) {
    _orderType = type;
    notifyListeners();
  }

  void setOrderSide(OrderSide side) {
    _orderSide = side;
    notifyListeners();
  }

  void updateAmount(double value) {
    _amount = value.clamp(0, maxAmount);
    _amountController.text = _amount.toStringAsFixed(0);
    _error = null;
    notifyListeners();
  }

  void addToAmount(double value) {
    _amount = (_amount + value).clamp(0, maxAmount);
    _amountController.text = _amount.toStringAsFixed(0);
    notifyListeners();
  }

  void setAmount(double amount) {
    _amount = amount.clamp(0, maxAmount);
    _amountController.text = _amount.toStringAsFixed(0);
    notifyListeners();
  }

  void setMaxAmount() {
    _amount = maxAmount;
    _amountController.text = _amount.toStringAsFixed(0);
    notifyListeners();
  }

  void setAmountFromText(String text) {
    if (text.isEmpty) {
      _amount = 0;
      notifyListeners();
      return;
    }
    // Remove $ sign and any non-numeric characters except decimal point
    final cleaned = text.replaceAll(RegExp(r'[^\d.]'), '');
    if (cleaned.isEmpty) {
      _amount = 0;
      notifyListeners();
      return;
    }
    final parsed = double.tryParse(cleaned);
    if (parsed != null) {
      _amount = parsed.clamp(0, maxAmount);
      _amountController.text = _amount.toStringAsFixed(0);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  void updateLimitPrice(double value) {
    _limitPrice = value.clamp(1, 99);
    notifyListeners();
  }
  
  void incrementLimitPrice() {
    if (_limitPrice < 99) {
      _limitPrice++;
      notifyListeners();
    }
  }

  void decrementLimitPrice() {
    if (_limitPrice > 1) {
      _limitPrice--;
      notifyListeners();
    }
  }

  void updateShares(double value) {
    _shares = value;
    notifyListeners();
  }
  
  /// Set shares from position (for selling)
  void setSharesFromPosition(double shares) {
    _shares = shares;
    notifyListeners();
  }

  void toggleExpiration(bool value) {
    _expirationEnabled = value;
    if (!value) {
      _expirationDate = null;
      _expirationType = ExpirationType.untilCancelled;
    }
    notifyListeners();
  }

  void setExpirationType(ExpirationType type) {
    _expirationType = type;
    
    // Set expiration date based on type
    if (type == ExpirationType.endOfDay) {
      // Set to end of today (23:59:59)
      final now = DateTime.now();
      _expirationDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
    } else if (type == ExpirationType.untilCancelled) {
      _expirationDate = null;
    }
    // For custom, date is set separately via setExpirationDate
    
    notifyListeners();
  }

  void setExpirationDate(DateTime date) {
    _expirationDate = date;
    _expirationType = ExpirationType.custom;
    notifyListeners();
  }
  
  /// Convert expiration type to string for API
  String _getExpirationTypeString() {
    switch (_expirationType) {
      case ExpirationType.untilCancelled:
        return 'untilCancelled';
      case ExpirationType.endOfDay:
        return 'endOfDay';
      case ExpirationType.custom:
        return 'custom';
    }
  }
  
  // Derived getters
  Color get primaryColor => isYes 
      ? const Color(0xFF4ADE80) // Green
      : const Color(0xFFF87171); // Red
      
  Color get buttonColor => isYes
      ? const Color(0xFF1B4D3E) // Dark Green
      : const Color(0xFF4A2828); // Dark Red
      
  String get actionText => _orderSide == OrderSide.buy ? 'Buy' : 'Sell';
  String get outcomeText => isYes ? 'Yes' : 'No';
  
  /// Get current market price (0.0 to 1.0)
  double get currentPrice => isYes ? outcome.yesPrice : (1 - outcome.yesPrice);
  
  /// Get average price in cents
  double get avgPriceInCents => currentPrice * 100;
  
  /// Calculate "To Win" amount based on current amount and price
  /// For buying: To Win = amount / price (total payout if outcome wins)
  /// For selling: To Win = amount (what you receive when selling)
  double get toWinAmount {
    if (_amount <= 0) return 0.0;
    
    if (_orderSide == OrderSide.buy) {
      // Buying: To Win = amount / price (total payout)
      // Example: $10 at 11.9¢ (0.119) = $10 / 0.119 ≈ $84.03
      if (currentPrice > 0 && currentPrice <= 1) {
        return _amount / currentPrice;
      }
    } else {
      // Selling: To Win = amount (what you receive)
      // For selling, the "To Win" is simply the amount you're selling for
      return _amount;
    }
    return 0.0;
  }
}
