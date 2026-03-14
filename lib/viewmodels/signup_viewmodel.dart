import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart' show ApiException;
import '../models/user_model.dart';

class SignUpViewModel extends ChangeNotifier {
  final TextEditingController emailController = TextEditingController();
  final AuthService _authService = AuthService();
  
  bool _isLoading = false;
  bool get isLoading => _isLoading;
  
  String? _emailError;
  String? get emailError => _emailError;
  
  String? _generalError;
  String? get generalError => _generalError;
  
  UserModel? _currentUser;
  UserModel? get currentUser => _currentUser;

  /// Sends 6-digit OTP to email. Returns true on success (then navigate to OTP screen).
  Future<bool> sendCode() async {
    if (emailController.text.isEmpty) {
      _emailError = 'Email is required';
      notifyListeners();
      return false;
    }

    if (!emailController.text.contains('@') || !emailController.text.contains('.')) {
      _emailError = 'Please enter a valid email';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _emailError = null;
    _generalError = null;
    notifyListeners();

    try {
      await _authService.sendCode(emailController.text.trim());
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      if (e is ApiException) {
        _generalError = e.message;
      } else {
        _generalError = 'An error occurred. Please try again.';
      }
      notifyListeners();
      return false;
    }
  }

  void validateEmail(String email) {
    if (email.isEmpty) {
      _emailError = 'Email is required';
    } else if (!email.contains('@') || !email.contains('.')) {
      _emailError = 'Please enter a valid email';
    } else {
      _emailError = null;
    }
    notifyListeners();
  }

  void clearErrors() {
    _emailError = null;
    _generalError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    emailController.dispose();
    super.dispose();
  }
}
