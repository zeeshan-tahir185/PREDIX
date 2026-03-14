import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/api_service.dart' show ApiException;
import '../models/user_model.dart';

class LoginViewModel extends ChangeNotifier {
  final TextEditingController emailController = TextEditingController();
  final AuthService _authService = AuthService();
  
  bool _isLoading = false;
  String? _emailError;
  String? _generalError;
  UserModel? _currentUser;

  bool get isLoading => _isLoading;
  String? get emailError => _emailError;
  String? get generalError => _generalError;
  UserModel? get currentUser => _currentUser;

  void validateEmail(String email) {
    if (email.isEmpty) {
      _emailError = null;
    } else if (!email.contains('@') || !email.contains('.')) {
      _emailError = 'Please enter a valid email address';
    } else {
      _emailError = null;
    }
    notifyListeners();
  }

  Future<AuthResponse?> login() async {
    if (emailController.text.isEmpty) {
      _emailError = 'Please enter your email';
      notifyListeners();
      return null;
    }

    if (!emailController.text.contains('@') || !emailController.text.contains('.')) {
      _emailError = 'Please enter a valid email address';
      notifyListeners();
      return null;
    }

    _isLoading = true;
    _emailError = null;
    _generalError = null;
    notifyListeners();

    try {
      final response = await _authService.login(emailController.text.trim());
      _currentUser = response.user;
      _isLoading = false;
      notifyListeners();
      return response;
    } catch (e) {
      _isLoading = false;
      if (e is ApiException) {
        if (e.statusCode == 404) {
          _generalError = 'User not found. Please sign up first.';
        } else {
          _generalError = e.message;
        }
      } else {
        _generalError = 'An error occurred. Please try again.';
      }
      notifyListeners();
      return null;
    }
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
