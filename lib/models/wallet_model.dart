import 'package:flutter/foundation.dart';

/// Wallet Status model
class WalletStatus {
  final bool hasWallet;
  final String? walletAddress;
  final bool walletActivated;
  final DateTime? walletActivatedAt;
  final double balance;
  final DateTime? lastBalanceSync;
  final String currency;

  WalletStatus({
    required this.hasWallet,
    this.walletAddress,
    required this.walletActivated,
    this.walletActivatedAt,
    required this.balance,
    this.lastBalanceSync,
    this.currency = 'USDC',
  });

  factory WalletStatus.fromJson(Map<String, dynamic> json) {
    return WalletStatus(
      hasWallet: json['hasWallet'] ?? false,
      walletAddress: json['walletAddress'],
      walletActivated: json['walletActivated'] ?? false,
      walletActivatedAt: json['walletActivatedAt'] != null
          ? DateTime.parse(json['walletActivatedAt'])
          : null,
      balance: (json['balance'] ?? 0).toDouble(),
      lastBalanceSync: json['lastBalanceSync'] != null
          ? DateTime.parse(json['lastBalanceSync'])
          : null,
      currency: json['currency'] ?? 'USDC',
    );
  }
}

/// Wallet Address model
class WalletAddress {
  final String address;
  final String currency;
  final String network;
  final double minimumDeposit;
  final String qrCode; // base64 encoded PNG

  WalletAddress({
    required this.address,
    required this.currency,
    required this.network,
    required this.minimumDeposit,
    required this.qrCode,
  });

  factory WalletAddress.fromJson(Map<String, dynamic> json) {
    return WalletAddress(
      address: json['address'] ?? '',
      currency: json['currency'] ?? 'USDC',
      network: json['network'] ?? 'Polygon',
      minimumDeposit: (json['minimumDeposit'] ?? 5).toDouble(),
      qrCode: json['qrCode'] ?? '',
    );
  }
}

/// Private Key Reveal model
class PrivateKeyReveal {
  final String privateKey;
  final String walletAddress;
  final String warning;

  PrivateKeyReveal({
    required this.privateKey,
    required this.walletAddress,
    required this.warning,
  });

  factory PrivateKeyReveal.fromJson(Map<String, dynamic> json) {
    return PrivateKeyReveal(
      privateKey: json['privateKey'] ?? '',
      walletAddress: json['walletAddress'] ?? '',
      warning: json['warning'] ?? '',
    );
  }
}

/// Authorization Check model
class AuthorizationCheck {
  final String walletAddress;
  final bool isAuthorized;
  final DateTime checkedAt;

  AuthorizationCheck({
    required this.walletAddress,
    required this.isAuthorized,
    required this.checkedAt,
  });

  factory AuthorizationCheck.fromJson(Map<String, dynamic> json) {
    debugPrint('🔍 [AuthorizationCheck] Parsing from JSON:');
    debugPrint('   - json: $json');
    debugPrint('   - json keys: ${json.keys.toList()}');
    
    final isAuthorizedRaw = json['isAuthorized'];
    debugPrint('   - isAuthorized raw value: $isAuthorizedRaw');
    debugPrint('   - isAuthorized raw type: ${isAuthorizedRaw?.runtimeType}');
    
    final isAuthorized = json['isAuthorized'] ?? false;
    debugPrint('   - isAuthorized parsed: $isAuthorized');
    debugPrint('   - isAuthorized parsed type: ${isAuthorized.runtimeType}');
    debugPrint('   - isAuthorized == true: ${isAuthorized == true}');
    debugPrint('   - isAuthorized == false: ${isAuthorized == false}');
    
    return AuthorizationCheck(
      walletAddress: json['walletAddress'] ?? '',
      isAuthorized: isAuthorized,
      checkedAt: json['checkedAt'] != null
          ? DateTime.parse(json['checkedAt'])
          : DateTime.now(),
    );
  }
}

/// Balance Sync model
class BalanceSync {
  final double balance;
  final DateTime syncedAt;

  BalanceSync({
    required this.balance,
    required this.syncedAt,
  });

  factory BalanceSync.fromJson(Map<String, dynamic> json) {
    return BalanceSync(
      balance: (json['balance'] ?? 0).toDouble(),
      syncedAt: json['syncedAt'] != null
          ? DateTime.parse(json['syncedAt'])
          : DateTime.now(),
    );
  }
}

/// Transaction model
class Transaction {
  final String id;
  final String userId;
  final String type; // "deposit" or "withdrawal"
  final double amount;
  final String status; // "pending", "completed", "failed", "cancelled"
  final String? transactionHash;
  final String? toAddress;
  final String? fromAddress;
  final String network;
  final String currency;
  final DateTime createdAt;
  final DateTime updatedAt;

  Transaction({
    required this.id,
    required this.userId,
    required this.type,
    required this.amount,
    required this.status,
    this.transactionHash,
    this.toAddress,
    this.fromAddress,
    required this.network,
    required this.currency,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Transaction.fromJson(Map<String, dynamic> json) {
    return Transaction(
      id: json['_id'] ?? json['id'] ?? '',
      userId: json['userId'] ?? '',
      type: json['type'] ?? '',
      amount: (json['amount'] ?? 0).toDouble(),
      status: json['status'] ?? '',
      transactionHash: json['transactionHash'],
      toAddress: json['toAddress'],
      fromAddress: json['fromAddress'],
      network: json['network'] ?? 'Polygon',
      currency: json['currency'] ?? 'USDC',
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'])
          : DateTime.now(),
    );
  }
}

/// Withdrawal Request model
class WithdrawalRequest {
  final String transactionId;
  final double amount;
  final String toAddress;
  final String status;

  WithdrawalRequest({
    required this.transactionId,
    required this.amount,
    required this.toAddress,
    required this.status,
  });

  factory WithdrawalRequest.fromJson(Map<String, dynamic> json) {
    return WithdrawalRequest(
      transactionId: json['transactionId'] ?? json['_id'] ?? '',
      amount: (json['amount'] ?? 0).toDouble(),
      toAddress: json['toAddress'] ?? '',
      status: json['status'] ?? 'pending',
    );
  }
}

