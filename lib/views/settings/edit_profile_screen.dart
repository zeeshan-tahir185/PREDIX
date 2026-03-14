import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../services/user_service.dart';
import '../../services/api_service.dart' show ApiException;
import '../../viewmodels/profile_viewmodel.dart';

// Helper to safely get ProfileViewModel
ProfileViewModel? _getProfileViewModel(BuildContext context) {
  try {
    return Provider.of<ProfileViewModel>(context, listen: false);
  } catch (e) {
    return null;
  }
}

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final UserService _userService = UserService();
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _bioController = TextEditingController();
  
  bool _isLoading = true;
  bool _isSaving = false;
  String? _error;
  String? _avatarPath;
  File? _selectedImageFile;
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final profile = await _userService.getProfile();
      setState(() {
        // Use handle if name is not available (API returns handle as the display name)
        _nameController.text = profile.handle ?? profile.name ?? '';
        // Remove @ prefix if present, so user only edits the username part
        String username = profile.username ?? '';
        if (username.startsWith('@')) {
          username = username.substring(1);
        }
        _usernameController.text = username;
        _bioController.text = profile.bio ?? '';
        _avatarPath = profile.avatarUrl ?? profile.avatarPath ?? '';
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e is ApiException ? e.message : 'Failed to load profile';
        _isLoading = false;
      });
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _selectedImageFile = File(image.path);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error picking image: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _showImageSourceDialog() async {
    if (!mounted) return;
    
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1A1A1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[600],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: const Icon(Icons.photo_library, color: Colors.white),
                title: const Text(
                  'Choose from Gallery',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt, color: Colors.white),
                title: const Text(
                  'Take a Photo',
                  style: TextStyle(color: Colors.white),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
              if (_selectedImageFile != null)
                ListTile(
                  leading: const Icon(Icons.delete, color: Colors.red),
                  title: const Text(
                    'Remove Photo',
                    style: TextStyle(color: Colors.red),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      _selectedImageFile = null;
                    });
                  },
                ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Future<void> _saveProfile() async {
    if (_isSaving) return;

    print('=== Profile Update Started ===');
    print('Name: ${_nameController.text.trim()}');
    print('Username: ${_usernameController.text.trim()}');
    print('Bio: ${_bioController.text.trim()}');
    print('Has selected image: ${_selectedImageFile != null}');
    print('Current avatar path: $_avatarPath');

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      // Remove @ prefix before sending to API (API doesn't accept @ in username)
      String? usernameValue = _usernameController.text.trim();
      if (usernameValue.isNotEmpty) {
        // Remove @ if user added it (it's only for display)
        if (usernameValue.startsWith('@')) {
          usernameValue = usernameValue.substring(1);
        }
        // Don't add @ back - API expects username without @
      } else {
        usernameValue = null;
      }

      print('--- Profile Update Parameters ---');
      print('Name: ${_nameController.text.trim().isEmpty ? null : _nameController.text.trim()}');
      print('Username (without @): $usernameValue');
      print('Bio: ${_bioController.text.trim().isEmpty ? null : _bioController.text.trim()}');
      print('Avatar File: ${_selectedImageFile != null ? "Provided (${_selectedImageFile!.path})" : "Not provided"}');

      await _userService.updateProfile(
        name: _nameController.text.trim().isEmpty ? null : _nameController.text.trim(),
        username: usernameValue, // Send without @ prefix
        bio: _bioController.text.trim().isEmpty ? null : _bioController.text.trim(),
        avatarFile: _selectedImageFile, // Send File directly for multipart upload
      );

      print('--- Profile Update Success ---');
      print('Profile updated successfully via API');

      // Refresh the profile in the viewmodel if available
      final profileViewModel = _getProfileViewModel(context);
      if (profileViewModel != null) {
        print('Refreshing profile in viewmodel...');
        await profileViewModel.loadProfile();
        print('Profile refreshed in viewmodel');
      } else {
        print('ProfileViewModel not available in context');
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully'),
            backgroundColor: Color(0xFF34C759),
          ),
        );
      }
    } catch (e, stackTrace) {
      print('=== PROFILE UPDATE ERROR ===');
      print('Error Type: ${e.runtimeType}');
      print('Error Message: $e');
      print('Stack Trace: $stackTrace');
      
      if (e is ApiException) {
        print('--- API Exception Details ---');
        print('Status Code: ${e.statusCode}');
        print('Message: ${e.message}');
        print('Error Code: ${e.error?['code']}');
        print('Error Details: ${e.error?['details']}');
        print('Full Error Object: ${e.error}');
        
        // Try to extract more specific validation error messages
        if (e.error?['details'] != null) {
          print('--- Validation Error Details ---');
          final details = e.error!['details']!;
          print('Details Type: ${details.runtimeType}');
          print('Details Value: $details');
          // Details is always a String after ApiError parsing
          print('Details as String: $details');
        }
      } else {
        print('--- Non-API Exception ---');
        print('Exception: $e');
      }
      
      // Create a more user-friendly error message
      String errorMessage = 'Failed to update profile';
      if (e is ApiException) {
        if (e.error?['details'] != null) {
          // Try to extract field-specific error messages
          final details = e.error!['details']!;
          String detailsStr = details.toString();
          if (detailsStr.contains('username')) {
            errorMessage = 'Username validation failed. Please check the format.';
          } else if (detailsStr.contains('avatarUrl') || detailsStr.contains('avatar')) {
            errorMessage = 'Avatar image validation failed. Please try a different image.';
          } else if (detailsStr.contains('bio')) {
            errorMessage = 'Bio validation failed. Please check the length.';
          } else {
            errorMessage = e.message;
          }
        } else {
          errorMessage = e.message;
        }
      }
      
      print('Final Error Message (shown to user): $errorMessage');
      print('===========================');
      
      setState(() {
        _error = errorMessage;
        _isSaving = false;
      });
    }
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
          'Edit Profile',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Avatar
                    Center(
                      child: GestureDetector(
                        onTap: _showImageSourceDialog,
                        child: Stack(
                          children: [
                            ClipOval(
                              child: Container(
                                width: 100,
                                height: 100,
                                color: (_selectedImageFile == null && (_avatarPath == null || _avatarPath!.isEmpty))
                                    ? const Color(0xFF2A2A2A)
                                    : Colors.transparent,
                                child: _selectedImageFile != null
                                    ? Image.file(
                                        _selectedImageFile!,
                                        width: 100,
                                        height: 100,
                                        fit: BoxFit.cover,
                                        errorBuilder: (context, error, stackTrace) {
                                          return Container(
                                            color: const Color(0xFF2A2A2A),
                                            child: const Icon(
                                              Icons.person,
                                              size: 50,
                                              color: Colors.grey,
                                            ),
                                          );
                                        },
                                      )
                                    : (_avatarPath == null || _avatarPath!.isEmpty)
                                        ? const Icon(
                                            Icons.person,
                                            size: 50,
                                            color: Colors.grey,
                                          )
                                        : _avatarPath!.startsWith('data:')
                                            ? Image.network(
                                                _avatarPath!,
                                                width: 100,
                                                height: 100,
                                                fit: BoxFit.cover,
                                                errorBuilder: (context, error, stackTrace) {
                                                  return Container(
                                                    color: const Color(0xFF2A2A2A),
                                                    child: const Icon(
                                                      Icons.person,
                                                      size: 50,
                                                      color: Colors.grey,
                                                    ),
                                                  );
                                                },
                                              )
                                            : AppConstants.isNetworkUrl(_avatarPath)
                                                ? Image.network(
                                                    AppConstants.buildImageUrl(_avatarPath),
                                                    width: 100,
                                                    height: 100,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (context, error, stackTrace) {
                                                      return Container(
                                                        color: const Color(0xFF2A2A2A),
                                                        child: const Icon(
                                                          Icons.person,
                                                          size: 50,
                                                          color: Colors.grey,
                                                        ),
                                                      );
                                                    },
                                                  )
                                                : Image.asset(
                                                    _avatarPath!,
                                                    width: 100,
                                                    height: 100,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (context, error, stackTrace) {
                                                      return Container(
                                                        color: const Color(0xFF2A2A2A),
                                                        child: const Icon(
                                                          Icons.person,
                                                          size: 50,
                                                          color: Colors.grey,
                                                        ),
                                                      );
                                                    },
                                                  ),
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF131313),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.edit, color: Colors.white, size: 16),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Error message
                    if (_error != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.red.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.red, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: const TextStyle(color: Colors.red, fontSize: 14),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Name Field
                    _buildLabel('Name'),
                    const SizedBox(height: 8),
                    _buildTextField(
                      controller: _nameController,
                      hint: 'Enter name',
                    ),
                    const SizedBox(height: 24),

                    // Username Field
                    _buildLabel('Username'),
                    const SizedBox(height: 8),
                    _buildUsernameTextField(
                      controller: _usernameController,
                      hint: 'username',
                    ),
                    const SizedBox(height: 24),

                    // Bio Field
                    _buildLabel('Bio'),
                    const SizedBox(height: 8),
                    _buildTextField(
                      controller: _bioController,
                      hint: 'Enter bio',
                      maxLines: 5,
                    ),
                    const SizedBox(height: 40),

                    // Confirm Button
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _saveProfile,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          disabledBackgroundColor: Colors.grey,
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.black),
                                ),
                              )
                            : const Text(
                                'Save',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    int maxLines = 1,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF373737)),
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFFD1D1D6)),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(16),
        ),
      ),
    );
  }

  Widget _buildUsernameTextField({
    required TextEditingController controller,
    required String hint,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF373737)),
      ),
      child: TextField(
        controller: controller,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          prefixText: '@',
          prefixStyle: const TextStyle(
            color: Colors.white,
            fontSize: 16,
          ),
          hintText: hint,
          hintStyle: const TextStyle(color: Color(0xFFD1D1D6)),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.all(16),
        ),
      ),
    );
  }
}
