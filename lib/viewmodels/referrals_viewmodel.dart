import 'package:flutter/material.dart';
import '../models/referral_model.dart';
import '../services/referral_service.dart';
import '../services/api_service.dart' show ApiException;

class ReferralsViewModel extends ChangeNotifier {
  final ReferralService _referralService = ReferralService();

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _error;
  String? get error => _error;

  Referrals? _referrals;
  Referrals? get referrals => _referrals;

  String get totalEarned => _referrals?.totalEarned ?? '0.00';
  String get earnedLast7d => _referrals?.earnedLast7d ?? '0.00';
  int get friendsReferred => _referrals?.friendsReferred ?? 0;
  String get referralLink => _referrals?.referralLink ?? '';
  List<ReferralUser> get referralUsers => _referrals?.referrals ?? [];

  ReferralsViewModel() {
    loadReferrals();
  }

  Future<void> loadReferrals() async {
    if (_isLoading) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _referrals = await _referralService.getReferrals();
      _error = null;
    } catch (e) {
      _error = e is ApiException ? e.message : 'Failed to load referrals';
      debugPrint('Error loading referrals: $_error');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refresh() async {
    await loadReferrals();
  }
}

