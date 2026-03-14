import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../models/user_model.dart';
import '../models/trade_model.dart';
import 'api_service.dart';
import 'polymarket_service.dart';
import '../core/constants/app_constants.dart';

/// User Service
class UserService {
  final ApiService _api = ApiService();
  final PolymarketService _polymarketService = PolymarketService();

  /// Get User Profile
  Future<UserModel> getProfile({String? timeFilter}) async {
    try {
      final queryParams = <String, String>{};
      if (timeFilter != null && timeFilter != 'All') {
        queryParams['timeFilter'] = timeFilter;
      }

      final response = await _api.get<Map<String, dynamic>>(
        '/users/profile',
        queryParams: queryParams.isNotEmpty ? queryParams : null,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get profile',
          error: response.error,
        );
      }

      return UserModel.fromJson(response.data!['user']);
    } on ApiException {
      rethrow;
    } catch (e) {
      print('❌ [UserService] getProfile failed: $e');
      throw ApiException('Get profile error: $e');
    }
  }

  /// Get Public User Profile by polymarketAddress (uses Gamma public-profile + our stats for followers).
  /// [polymarketAddress] - Polymarket wallet address (e.g., "0xc2d9576f67db505cf2e74a9c82b8be2b09f81ef4")
  Future<UserModel> getPublicProfileByAddress(String polymarketAddress, {String? timeFilter}) async {
    try {
      final profile = await _polymarketService.getUserProfile(polymarketAddress);
      if (profile == null || profile.isEmpty) {
        throw ApiException('Public profile not found', error: {'code': 'not_found'});
      }
      final userModel = UserModel.fromGammaPublicProfileJson(profile);
      
      // Fetch follower/following counts from our system
      try {
        final stats = await getUserStats(polymarketAddress: polymarketAddress);
        return userModel.copyWith(
          followers: stats['followers']?.toString(),
          following: stats['following']?.toString(),
        );
      } catch (e) {
        // If stats fail, return profile without counts
        print('⚠️ Failed to fetch stats: $e');
        return userModel;
      }
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get public profile error: $e');
    }
  }

  /// Get Public User Profile by username (uses Gamma public-search + public-profile + our stats).
  /// [username] - Username with or without @ (e.g., "RN1" or "@RN1")
  Future<UserModel> getPublicProfile(String username, {String? timeFilter}) async {
    try {
      final cleanUsername = username.startsWith('@') ? username.substring(1) : username;
      if (cleanUsername.isEmpty) throw ApiException('Username required');
      final profiles = await _polymarketService.searchProfilesByUsername(cleanUsername);
      if (profiles.isEmpty) {
        throw ApiException('No profile found for $username', error: {'code': 'not_found'});
      }
      final first = profiles.first;
      final address = first['polymarketAddress'] as String?;
      if (address == null || address.isEmpty) {
        throw ApiException('Profile has no address', error: {'code': 'not_found'});
      }
      final profile = await _polymarketService.getUserProfile(address);
      if (profile == null || profile.isEmpty) {
        throw ApiException('Public profile not found', error: {'code': 'not_found'});
      }
      final userModel = UserModel.fromGammaPublicProfileJson(profile);
      
      // Fetch follower/following counts from our system
      try {
        final stats = await getUserStats(polymarketAddress: address);
        return userModel.copyWith(
          followers: stats['followers']?.toString(),
          following: stats['following']?.toString(),
        );
      } catch (e) {
        // If stats fail, return profile without counts
        print('⚠️ Failed to fetch stats: $e');
        return userModel;
      }
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get public profile error: $e');
    }
  }

  /// Get user stats (followers/following) from our backend.
  Future<Map<String, dynamic>> getUserStats({String? polymarketAddress, String? userId}) async {
    try {
      final queryParams = <String, String>{};
      final walletAddress = polymarketAddress ?? userId;
      if (walletAddress != null &&
          RegExp(r'^0x[a-fA-F0-9]{40}$').hasMatch(walletAddress)) {
        queryParams['polymarketAddress'] = walletAddress;
      } else {
        return {'followers': 0, 'following': null, 'trades': null};
      }
      
      final response = await _api.get<Map<String, dynamic>>(
        '/users/stats',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        return {'followers': 0, 'following': null, 'trades': null};
      }

      return {
        'followers': response.data!['followers'] ?? 0,
        'following': response.data!['following'],
        'trades': response.data!['trades'],
      };
    } catch (e) {
      print('⚠️ Error fetching user stats: $e');
      return {'followers': 0, 'following': null, 'trades': null};
    }
  }

  /// Update User Profile
  /// When no avatar file: sends JSON so backend can save name/username/bio. When avatar provided: sends multipart (server would need multer to persist avatar).
  Future<UserModel> updateProfile({
    String? name,
    String? username,
    String? bio,
    File? avatarFile,
  }) async {
    try {
      final token = await _api.getToken();
      if (token == null) {
        throw ApiException('No authentication token found');
      }

      if (avatarFile == null) {
        final body = <String, dynamic>{};
        if (name != null) body['name'] = name;
        if (username != null) body['username'] = username;
        if (bio != null) body['bio'] = bio;

        final response = await _api.put<Map<String, dynamic>>(
          '/users/profile',
          body: body.isNotEmpty ? body : null,
          dataParser: (data) => data as Map<String, dynamic>,
        );

        if (!response.success || response.data == null) {
          throw ApiException(
            response.message ?? 'Failed to update profile',
            error: response.error,
          );
        }
        return UserModel.fromJson(response.data!['user']);
      }

      // Avatar file provided: use multipart (backend does not parse multipart yet — only updated_at will change unless you add multer)
      final request = http.MultipartRequest(
        'PUT',
        Uri.parse('${AppConstants.baseUrl}/users/profile'),
      );

      // Add authorization header
      request.headers['Authorization'] = 'Bearer $token';

      // Add text fields
      if (name != null) {
        request.fields['name'] = name;
      }
      if (username != null) {
        request.fields['username'] = username;
      }
      if (bio != null) {
        request.fields['bio'] = bio;
      }

      // Add avatar file (multipart branch only runs when avatarFile is non-null)
      final extension = avatarFile.path.split('.').last.toLowerCase();
      MediaType contentType = MediaType('image', 'jpeg');
      if (extension == 'png') {
        contentType = MediaType('image', 'png');
      } else if (extension == 'gif') {
        contentType = MediaType('image', 'gif');
      } else if (extension == 'webp') {
        contentType = MediaType('image', 'webp');
      } else if (extension == 'jpg' || extension == 'jpeg') {
        contentType = MediaType('image', 'jpeg');
      }

      String filename = avatarFile.path.split('/').last;
      if (!filename.toLowerCase().endsWith('.jpg') &&
          !filename.toLowerCase().endsWith('.jpeg') &&
          !filename.toLowerCase().endsWith('.png') &&
          !filename.toLowerCase().endsWith('.gif') &&
          !filename.toLowerCase().endsWith('.webp')) {
        if (contentType.subtype == 'jpeg') {
          filename = '$filename.jpg';
        } else if (contentType.subtype == 'png') {
          filename = '$filename.png';
        } else if (contentType.subtype == 'gif') {
          filename = '$filename.gif';
        } else if (contentType.subtype == 'webp') {
          filename = '$filename.webp';
        }
      }

      final fileStream = avatarFile.openRead();
      final fileLength = await avatarFile.length();
      final multipartFile = http.MultipartFile(
        'avatar',
        fileStream,
        fileLength,
        filename: filename,
        contentType: contentType,
      );
      request.files.add(multipartFile);

      // Send request
      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      // Parse response manually since we're using MultipartRequest
      final responseBody = response.body;
      final jsonData = jsonDecode(responseBody) as Map<String, dynamic>;
      
      final success = jsonData['success'] == true;
      
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (!success || jsonData['data'] == null) {
          throw ApiException(
            jsonData['message'] ?? 'Failed to update profile',
            error: jsonData['error'] is Map
                ? Map<String, dynamic>.from(jsonData['error'])
                : null,
          );
        }
        
        return UserModel.fromJson(jsonData['data']['user']);
      } else {
        throw ApiException(
          jsonData['message'] ?? 'Failed to update profile',
          statusCode: response.statusCode,
          error: jsonData['error'] is Map
              ? Map<String, dynamic>.from(jsonData['error'])
              : null,
        );
      }
    } on ApiException {
      rethrow;
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException('Update profile error: $e');
    }
  }

  /// Get User Positions
  Future<List<Position>> getPositions({
    String type = 'open', // "open" or "closed"
    String timeFilter = 'All', // "All", "24h", "7d", "30d"
  }) async {
    try {
      final queryParams = <String, String>{
        'type': type,
        'timeFilter': timeFilter,
      };

      final response = await _api.get<Map<String, dynamic>>(
        '/users/positions',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get positions',
          error: response.error,
        );
      }

      final positions = (response.data!['positions'] as List)
          .map((p) => Position.fromJson(p))
          .toList();

      return positions;
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get positions error: $e');
    }
  }

  /// Get User Balance
  Future<Balance> getBalance() async {
    try {
      final response = await _api.get<Map<String, dynamic>>(
        '/users/balance',
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        throw ApiException(
          response.message ?? 'Failed to get balance',
          error: response.error,
        );
      }

      return Balance.fromJson(response.data!);
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException('Get balance error: $e');
    }
  }

  /// Get Public User Positions/Trades
  /// Supports both polymarketAddress and username
  /// [polymarketAddress] - Polymarket wallet address (preferred)
  /// [username] - Username (fallback)
  /// [type] - "open" or "closed" or "all" (default: "all")
  /// [timeFilter] - "All", "24h", "7d", "30d" (default: "All")
  Future<List<Position>> getPublicPositions({
    String? polymarketAddress,
    String? username,
    String type = 'all', // "open", "closed", or "all"
    String timeFilter = 'All',
  }) async {
    try {
      final queryParams = <String, String>{};
      
      if (polymarketAddress != null) {
        queryParams['polymarketAddress'] = polymarketAddress;
      } else if (username != null) {
        final cleanUsername = username.startsWith('@') ? username.substring(1) : username;
        queryParams['username'] = cleanUsername;
      } else {
        throw ApiException('Either polymarketAddress or username must be provided');
      }
      
      queryParams['type'] = type;
      if (timeFilter != 'All') {
        queryParams['timeFilter'] = timeFilter;
      }

      final response = await _api.get<Map<String, dynamic>>(
        '/users/public/positions',
        queryParams: queryParams,
        dataParser: (data) => data as Map<String, dynamic>,
      );

      if (!response.success || response.data == null) {
        return [];
      }

      final positions = (response.data!['positions'] as List? ?? [])
          .map((p) => Position.fromJson(p as Map<String, dynamic>))
          .toList();

      return positions;
    } on ApiException {
      return [];
    } catch (e) {
      return [];
    }
  }
}

