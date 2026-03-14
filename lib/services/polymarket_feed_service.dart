import '../models/feed_model.dart';
import '../models/prediction_market_model.dart';
import 'polymarket_service.dart';
import 'social_service.dart';

/// Polymarket Feed Service
/// Aggregates trades from multiple Polymarket markets and enriches with user profiles and market details
class PolymarketFeedService {
  final PolymarketService _polymarketService = PolymarketService();
  final SocialService _socialService = SocialService();

  // Caching for user profiles and market details
  final Map<String, Map<String, dynamic>> _userProfileCache = {};
  final Map<String, Map<String, dynamic>> _marketDetailCache = {};
  final Map<String, DateTime> _cacheTimestamps = {};
  static const Duration _cacheExpiry = Duration(hours: 1);

  /// Get feed items from Polymarket
  /// [filter] - "All" or "Following"
  /// [limit] - Number of items to return
  /// [offset] - Number of items to skip
  Future<FeedResponse> getFeed({
    String filter = 'All',
    int limit = 20,
    int offset = 0,
  }) async {
    try {
      print('🔍 [PolymarketFeed] Starting feed fetch (filter: $filter, limit: $limit, offset: $offset)');

      List<Map<String, dynamic>> trades;

      if (filter == 'Following') {
        // Following feed: fetch trades from each followed user via Data API
        print('🔍 [PolymarketFeed] Fetching Following feed from Data API...');
        trades = await _fetchTradesFromFollowingUsers();
        print('🔍 [PolymarketFeed] Got ${trades.length} trades from followed users');
      } else {
        // All feed: fetch trades from active markets
        trades = await _fetchTradesFromMarkets(
          limit: limit + offset,
          tradesPerMarket: 30,
        );
      }

      if (trades.isEmpty) {
        return FeedResponse(
          feedItems: [],
          pagination: PaginationInfo(
            page: 1,
            limit: limit,
            total: 0,
            totalPages: 1,
          ),
          source: 'polymarket',
        );
      }

      // Enrich trades with user profiles and market details
      final enrichedTrades = await _enrichTrades(trades);

      // Transform to FeedItems
      final feedItems = _transformToFeedItems(enrichedTrades);

      // Sort by match_time descending (newest first)
      feedItems.sort((a, b) {
        // Extract timestamp from timeAgo for sorting
        // Since we don't have direct access to timestamp, we'll keep original order
        // Trades are already sorted by match_time from API
        return 0;
      });

      // Apply pagination
      print('🔍 [PolymarketFeed] Applying pagination (offset: $offset, limit: $limit)...');
      final paginatedItems = feedItems.skip(offset).take(limit).toList();
      final hasMore = feedItems.length > offset + limit;
      print('🔍 [PolymarketFeed] Paginated result: ${paginatedItems.length} items (${feedItems.length} total, hasMore: $hasMore)');

      print('✅ [PolymarketFeed] Successfully fetched feed: ${paginatedItems.length} items');

      final currentPage = (offset ~/ limit) + 1;
      final totalPages = (feedItems.length / limit).ceil().clamp(1, double.infinity).toInt();

      return FeedResponse(
        feedItems: paginatedItems,
        pagination: PaginationInfo(
          page: currentPage,
          limit: limit,
          total: feedItems.length,
          totalPages: totalPages,
        ),
        source: 'polymarket',
      );
    } catch (e, stackTrace) {
      print('❌ [PolymarketFeed] Error fetching Polymarket feed: $e');
      print('❌ [PolymarketFeed] Stack trace: $stackTrace');
      // Return empty feed with error state
      // The ViewModel will handle displaying error messages
      return FeedResponse(
        feedItems: [],
        pagination: PaginationInfo(
          page: 1,
          limit: limit,
          total: 0,
          totalPages: 1,
        ),
        source: 'polymarket',
      );
    }
  }

  /// Get list of followed user addresses
  Future<Set<String>> _getFollowingAddresses() async {
    try {
      print('🔍 [PolymarketFeed] Calling SocialService.getLeaderboard(type: following)...');
      final response = await _socialService.getLeaderboard(
        type: 'following',
        timeFilter: 'All',
      );

      print('🔍 [PolymarketFeed] Leaderboard response: ${response.users.length} users');
      final addresses = <String>{};
      int usersWithoutAddress = 0;
      
      for (var user in response.users) {
        if (user.polymarketAddress != null && user.polymarketAddress!.isNotEmpty) {
          addresses.add(user.polymarketAddress!.toLowerCase());
        } else {
          usersWithoutAddress++;
        }
      }

      print('🔍 [PolymarketFeed] Found ${addresses.length} followed users with Polymarket addresses (${usersWithoutAddress} without addresses)');
      if (addresses.isNotEmpty) {
        print('🔍 [PolymarketFeed] Sample addresses: ${addresses.take(3).toList()}');
      }
      return addresses;
    } catch (e) {
      print('❌ [PolymarketFeed] Error fetching following addresses: $e');
      return <String>{};
    }
  }

  /// Fetch trades from followed users via Data API
  /// For each followed user: GET /trades?user=0xADDRESS&limit=100
  /// Aggregates all trades, sorts by timestamp descending, returns top 100 most recent
  Future<List<Map<String, dynamic>>> _fetchTradesFromFollowingUsers() async {
    try {
      print('🔍 [PolymarketFeed] Fetching followed users...');
      final addresses = await _getFollowingAddresses();
      if (addresses.isEmpty) {
        print('⚠️ [PolymarketFeed] No followed users found');
        return [];
      }

      print('🔍 [PolymarketFeed] Fetching trades for ${addresses.length} followed users...');
      final allTrades = <Map<String, dynamic>>[];
      int successfulFetches = 0;
      int failedFetches = 0;

      for (final address in addresses) {
        try {
          print('🔍 [PolymarketFeed] Fetching trades for user: $address');
          final trades = await _polymarketService.getTradesByUser(address, limit: 100);
          if (trades.isNotEmpty) {
            successfulFetches++;
            print('✅ [PolymarketFeed] Got ${trades.length} trades for $address');
            // Normalize each trade to match expected format
            for (final trade in trades) {
              final normalized = _normalizeDataApiTrade(trade);
              if (normalized != null) {
                allTrades.add(normalized);
              }
            }
          }
          // Small delay to respect rate limits
          await Future.delayed(const Duration(milliseconds: 50));
        } catch (e) {
          failedFetches++;
          print('❌ [PolymarketFeed] Error fetching trades for $address: $e');
          continue;
        }
      }

      print('🔍 [PolymarketFeed] Aggregated ${allTrades.length} trades from ${successfulFetches} users (${failedFetches} failed)');

      // Sort by timestamp descending (most recent first)
      allTrades.sort((a, b) {
        final tsA = int.tryParse(a['match_time']?.toString() ?? '0') ?? 0;
        final tsB = int.tryParse(b['match_time']?.toString() ?? '0') ?? 0;
        return tsB.compareTo(tsA); // Descending order
      });

      // Return top 100 most recent trades
      final top100 = allTrades.take(100).toList();
      print('✅ [PolymarketFeed] Returning top ${top100.length} most recent trades');
      return top100;
    } catch (e, stackTrace) {
      print('❌ [PolymarketFeed] Error fetching trades from followed users: $e');
      print('❌ [PolymarketFeed] Stack trace: $stackTrace');
      return [];
    }
  }

  /// Normalize Data API trade format to match market activity format (maker, taker, match_time, condition_id)
  Map<String, dynamic>? _normalizeDataApiTrade(Map<String, dynamic> t) {
    final ts = t['timestamp'];
    if (ts == null) return null;
    final proxy = t['proxyWallet']?.toString();
    if (proxy == null || proxy.isEmpty) return null;

    final side = (t['side']?.toString() ?? '').toUpperCase();
    final out = Map<String, dynamic>.from(t);
    out['condition_id'] = t['conditionId'] ?? t['condition_id'];
    out['match_time'] = ts is int ? ts : int.tryParse(ts.toString()) ?? 0;
    out['transaction_hash'] = t['transactionHash'] ?? t['transaction_hash'];
    out['proxyWallet'] = proxy;
    if (side == 'BUY') {
      out['taker'] = proxy;
      out['maker'] = '';
    } else {
      out['maker'] = proxy;
      out['taker'] = '';
    }
    // Pre-fill user_profile from trade (Data API includes name, pseudonym, profileImage)
    out['user_profile'] = {
      'name': t['name'],
      'username': t['name'],
      'pseudonym': t['pseudonym'],
      'profileImage': t['profileImage'] ?? t['profileImageOptimized'],
    };
    // Use title as market question fallback
    if (t['title'] != null && t['title'].toString().isNotEmpty) {
      out['market_details'] = {'question': t['title']};
    }
    return out;
  }

  /// Fetch trades from multiple active markets
  Future<List<Map<String, dynamic>>> _fetchTradesFromMarkets({
    int limit = 50,
    int tradesPerMarket = 30,
  }) async {
    try {
      print('🔍 [PolymarketFeed] Fetching active markets (limit: $limit)...');
      // Fetch active markets
      final activeMarkets = await _polymarketService.getActiveMarkets(limit: limit);
      print('🔍 [PolymarketFeed] Found ${activeMarkets.length} active markets/events');

      if (activeMarkets.isEmpty) {
        print('⚠️ [PolymarketFeed] No active markets found!');
        return [];
      }

      // Extract condition IDs from markets
      final conditionIds = <String>[];
      int eventsWithMarkets = 0;
      int eventsWithoutMarkets = 0;
      
      print('🔍 [PolymarketFeed] Inspecting first event structure...');
      if (activeMarkets.isNotEmpty) {
        final firstEvent = activeMarkets[0];
        print('🔍 [PolymarketFeed] First event keys: ${firstEvent.keys.toList()}');
        final firstEventMarkets = firstEvent['markets'];
        print('🔍 [PolymarketFeed] First event markets type: ${firstEventMarkets.runtimeType}');
        if (firstEventMarkets is List && firstEventMarkets.isNotEmpty) {
          print('🔍 [PolymarketFeed] First event has ${firstEventMarkets.length} markets');
          final firstMarket = firstEventMarkets[0];
          if (firstMarket is Map) {
            print('🔍 [PolymarketFeed] First market keys: ${firstMarket.keys.toList()}');
            print('🔍 [PolymarketFeed] First market condition_id: ${firstMarket['condition_id']}');
            print('🔍 [PolymarketFeed] First market conditionId: ${firstMarket['conditionId']}');
            print('🔍 [PolymarketFeed] First market id: ${firstMarket['id']}');
          }
        }
      }
      
      for (var event in activeMarkets) {
        final markets = event['markets'] as List<dynamic>?;
        if (markets != null && markets.isNotEmpty) {
          eventsWithMarkets++;
          for (var market in markets) {
            final marketData = market as Map<String, dynamic>;
            // Try different field names for condition ID
            final conditionId = marketData['condition_id']?.toString() ?? 
                                marketData['conditionId']?.toString() ??
                                marketData['id']?.toString();
            if (conditionId != null && conditionId.isNotEmpty) {
              conditionIds.add(conditionId);
            } else {
              print('⚠️ [PolymarketFeed] Market has no condition_id: ${marketData.keys.toList()}');
            }
          }
        } else {
          eventsWithoutMarkets++;
        }
      }

      print('🔍 [PolymarketFeed] Extracted ${conditionIds.length} condition IDs from ${eventsWithMarkets} events (${eventsWithoutMarkets} events without markets)');
      if (conditionIds.isNotEmpty) {
        print('🔍 [PolymarketFeed] Sample condition IDs: ${conditionIds.take(3).toList()}');
      }

      if (conditionIds.isEmpty) {
        print('⚠️ [PolymarketFeed] No condition IDs found in active markets!');
        print('🔍 [PolymarketFeed] Sample event structure: ${activeMarkets.isNotEmpty ? activeMarkets[0].keys.toList() : "no events"}');
        return [];
      }

      print('🔍 [PolymarketFeed] Fetching trades from ${conditionIds.length} markets (${conditionIds.length.clamp(0, 50)} will be processed)...');

      // Fetch trades from each market (limit to avoid rate limits)
      final allTrades = <Map<String, dynamic>>[];
      final marketsToFetch = conditionIds.take(50).toList(); // Limit to 50 markets
      int successfulFetches = 0;
      int failedFetches = 0;
      int marketsWithNoTrades = 0;

      print('🔍 [PolymarketFeed] Processing ${marketsToFetch.length} markets...');
      
      for (int i = 0; i < marketsToFetch.length; i++) {
        final conditionId = marketsToFetch[i];
        try {
          print('🔍 [PolymarketFeed] Fetching trades for market ${i + 1}/${marketsToFetch.length}: $conditionId');
          final trades = await _polymarketService.getMarketActivity(
            conditionId,
            limit: tradesPerMarket,
            offset: 0,
          );

          if (trades.isEmpty) {
            marketsWithNoTrades++;
            print('⚠️ [PolymarketFeed] Market $conditionId returned 0 trades');
          } else {
            successfulFetches++;
            print('✅ [PolymarketFeed] Market $conditionId returned ${trades.length} trades');
          }

          // Add condition_id to each trade for later enrichment
          for (var trade in trades) {
            trade['condition_id'] = conditionId;
            allTrades.add(trade);
          }

          // Small delay to respect rate limits (200 req/10s = ~50ms between requests)
          await Future.delayed(const Duration(milliseconds: 50));
        } catch (e) {
          failedFetches++;
          print('❌ [PolymarketFeed] Error fetching trades for market $conditionId: $e');
          // Continue with other markets even if one fails
          continue;
        }
      }

      print('🔍 [PolymarketFeed] Trade fetch summary: ${allTrades.length} total trades, $successfulFetches successful, $failedFetches failed, $marketsWithNoTrades with no trades');

      // Sort by match_time descending (newest first)
      if (allTrades.isNotEmpty) {
        print('🔍 [PolymarketFeed] Sorting trades by match_time...');
        allTrades.sort((a, b) {
          final timeA = int.tryParse(a['match_time']?.toString() ?? '0') ?? 0;
          final timeB = int.tryParse(b['match_time']?.toString() ?? '0') ?? 0;
          return timeB.compareTo(timeA);
        });
        print('🔍 [PolymarketFeed] Sample trade match_time: ${allTrades.first['match_time']}');
      }

      print('✅ [PolymarketFeed] Fetched ${allTrades.length} trades from ${marketsToFetch.length} markets');
      return allTrades;
    } catch (e, stackTrace) {
      print('❌ [PolymarketFeed] Error fetching trades from markets: $e');
      print('❌ [PolymarketFeed] Stack trace: $stackTrace');
      return [];
    }
  }

  /// Enrich trades with user profiles and market details
  Future<List<Map<String, dynamic>>> _enrichTrades(
    List<Map<String, dynamic>> trades,
  ) async {
    if (trades.isEmpty) return trades;

    // Extract unique user addresses and condition IDs
    final userAddresses = <String>{};
    final conditionIds = <String>{};

    for (var trade in trades) {
      // Get user address from maker or taker
      final side = trade['side']?.toString().toUpperCase();
      String? userAddress;
      if (side == 'BUY') {
        userAddress = trade['taker']?.toString();
      } else if (side == 'SELL') {
        userAddress = trade['maker']?.toString();
      } else {
        userAddress = trade['maker']?.toString() ?? trade['taker']?.toString();
      }

      if (userAddress != null && userAddress.isNotEmpty) {
        userAddresses.add(userAddress.toLowerCase());
      }

      final conditionId = trade['condition_id']?.toString();
      if (conditionId != null && conditionId.isNotEmpty) {
        conditionIds.add(conditionId);
      }
    }

    print('🔍 [PolymarketFeed] Enriching ${trades.length} trades with ${userAddresses.length} unique users and ${conditionIds.length} unique markets');
    if (userAddresses.isEmpty) {
      print('⚠️ [PolymarketFeed] No user addresses found in trades!');
    }
    if (conditionIds.isEmpty) {
      print('⚠️ [PolymarketFeed] No condition IDs found in trades!');
    }

    // Fetch user profiles (with caching)
    print('🔍 [PolymarketFeed] Fetching ${userAddresses.length} user profiles...');
    final userProfiles = <String, Map<String, dynamic>>{};
    int profilesFound = 0;
    int profilesNotFound = 0;
    int profileErrors = 0;
    
    for (int i = 0; i < userAddresses.length; i++) {
      final address = userAddresses.elementAt(i);
      try {
        if (i % 10 == 0) {
          print('🔍 [PolymarketFeed] Fetching profile ${i + 1}/${userAddresses.length}...');
        }
        final profile = await _getUserProfileCached(address);
        if (profile != null) {
          userProfiles[address] = profile;
          profilesFound++;
        } else {
          profilesNotFound++;
        }
        // Small delay to avoid rate limits
        await Future.delayed(const Duration(milliseconds: 10));
      } catch (e) {
        profileErrors++;
        print('⚠️ [PolymarketFeed] Error fetching profile for $address: $e');
        continue;
      }
    }
    print('🔍 [PolymarketFeed] User profiles: $profilesFound found, $profilesNotFound not found, $profileErrors errors');

    // Fetch market details (with caching)
    print('🔍 [PolymarketFeed] Fetching ${conditionIds.length} market details...');
    final marketDetails = <String, Map<String, dynamic>>{};
    int detailsFound = 0;
    int detailsNotFound = 0;
    int detailErrors = 0;
    
    for (int i = 0; i < conditionIds.length; i++) {
      final conditionId = conditionIds.elementAt(i);
      try {
        if (i % 10 == 0) {
          print('🔍 [PolymarketFeed] Fetching market details ${i + 1}/${conditionIds.length}...');
        }
        final details = await _getMarketDetailsCached(conditionId);
        if (details != null) {
          marketDetails[conditionId] = details;
          detailsFound++;
        } else {
          detailsNotFound++;
        }
        // Small delay to avoid rate limits
        await Future.delayed(const Duration(milliseconds: 10));
      } catch (e) {
        detailErrors++;
        print('⚠️ [PolymarketFeed] Error fetching market details for $conditionId: $e');
        continue;
      }
    }
    print('🔍 [PolymarketFeed] Market details: $detailsFound found, $detailsNotFound not found, $detailErrors errors');

    // Enrich trades
    for (var trade in trades) {
      // Add user profile
      final side = trade['side']?.toString().toUpperCase();
      String? userAddress;
      if (side == 'BUY') {
        userAddress = trade['taker']?.toString();
      } else if (side == 'SELL') {
        userAddress = trade['maker']?.toString();
      } else {
        userAddress = trade['maker']?.toString() ?? trade['taker']?.toString();
      }

      if (userAddress != null) {
        final profile = userProfiles[userAddress.toLowerCase()];
        if (profile != null) {
          trade['user_profile'] = profile;
        }
      }

      // Add market details
      final conditionId = trade['condition_id']?.toString();
      if (conditionId != null) {
        final details = marketDetails[conditionId];
        if (details != null) {
          trade['market_details'] = details;
        }
      }
    }

    print('🔍 [PolymarketFeed] Enrichment complete: ${trades.length} trades enriched');
    return trades;
  }

  /// Get user profile with caching
  Future<Map<String, dynamic>?> _getUserProfileCached(String address) async {
    final now = DateTime.now();
    final cacheKey = address.toLowerCase();

    // Check cache
    if (_userProfileCache.containsKey(cacheKey)) {
      final timestamp = _cacheTimestamps[cacheKey];
      if (timestamp != null && now.difference(timestamp) < _cacheExpiry) {
        return _userProfileCache[cacheKey];
      }
    }

    // Fetch from API
    final profile = await _polymarketService.getUserProfile(address);
    if (profile != null) {
      _userProfileCache[cacheKey] = profile;
      _cacheTimestamps[cacheKey] = now;
    }

    return profile;
  }

  /// Get market details with caching
  Future<Map<String, dynamic>?> _getMarketDetailsCached(String conditionId) async {
    final now = DateTime.now();
    final cacheKey = conditionId;

    // Check cache
    if (_marketDetailCache.containsKey(cacheKey)) {
      final timestamp = _cacheTimestamps[cacheKey];
      if (timestamp != null && now.difference(timestamp) < _cacheExpiry) {
        return _marketDetailCache[cacheKey];
      }
    }

    // Fetch from API
    final details = await _polymarketService.getMarketDetailsByConditionId(conditionId);
    if (details != null) {
      _marketDetailCache[cacheKey] = details;
      _cacheTimestamps[cacheKey] = now;
    }

    return details;
  }

  /// Transform enriched trades to FeedItems
  List<FeedItem> _transformToFeedItems(List<Map<String, dynamic>> enrichedTrades) {
    print('🔍 [PolymarketFeed] Transforming ${enrichedTrades.length} trades to FeedItems...');
    int successCount = 0;
    int errorCount = 0;
    
    final items = enrichedTrades.map((trade) {
      try {
      // Extract user info
      final userProfile = trade['user_profile'] as Map<String, dynamic>?;
      String userName = 'Unknown';
      String userImage = '';

      if (userProfile != null) {
        // Try different field names for username
        userName = userProfile['name']?.toString() ??
            userProfile['username']?.toString() ??
            userProfile['pseudonym']?.toString() ??
            'Unknown';

        // Get profile image
        userImage = userProfile['profileImage']?.toString() ??
            userProfile['profile_picture']?.toString() ??
            userProfile['avatar']?.toString() ??
            '';
      } else {
        // Fallback to address if no profile
        final side = trade['side']?.toString().toUpperCase();
        String? address;
        if (side == 'BUY') {
          address = trade['taker']?.toString();
        } else if (side == 'SELL') {
          address = trade['maker']?.toString();
        } else {
          address = trade['maker']?.toString() ?? trade['taker']?.toString();
        }

        if (address != null && address.length > 10) {
          userName = '${address.substring(0, 6)}...${address.substring(address.length - 4)}';
        }
      }

      // Extract action (bought/sold)
      final side = trade['side']?.toString().toUpperCase();
      final action = side == 'BUY' ? 'bought' : 'sold';

      // Extract and format price
      double price = 0.0;
      final priceValue = trade['price'];
      if (priceValue is String) {
        price = double.tryParse(priceValue) ?? 0.0;
      } else if (priceValue is num) {
        price = priceValue.toDouble();
      }

      // Extract and format size (shares)
      double size = 0.0;
      final sizeValue = trade['size'];
      if (sizeValue is String) {
        size = double.tryParse(sizeValue) ?? 0.0;
      } else if (sizeValue is num) {
        size = sizeValue.toDouble();
      }

      // Calculate total value
      final totalValue = price * size;

      // Format currency values
      final priceFormatted = '\$${price.toStringAsFixed(2)}';
      final valueFormatted = '\$${totalValue.toStringAsFixed(2)}';
      final amountFormatted = '\$${totalValue.toStringAsFixed(2)}';
      final sharesFormatted = size.toStringAsFixed(2);

      // Extract market question
      final marketDetails = trade['market_details'] as Map<String, dynamic>?;
      String marketQuestion = '';
      if (marketDetails != null) {
        marketQuestion = marketDetails['question']?.toString() ?? '';
      }

      if (marketQuestion.isEmpty) {
        marketQuestion = 'Market ${trade['condition_id']?.toString() ?? 'Unknown'}';
      }

      // Format time ago
      final matchTime = trade['match_time']?.toString() ?? '';
      final timeAgo = matchTime.isNotEmpty
          ? _polymarketService.formatTimeAgo(matchTime)
          : '';

      // Determine if profit (for now, set to false - can be enhanced later)
      final isProfit = false;

      return FeedItem(
        id: trade['id']?.toString() ?? trade['transaction_hash']?.toString() ?? '',
        type: 'trade',
        userName: userName,
        userImage: userImage,
        action: action,
        amount: amountFormatted,
        timeAgo: timeAgo,
        marketQuestion: marketQuestion,
        price: priceFormatted,
        value: valueFormatted,
        shares: sharesFormatted,
        isProfit: isProfit,
      );
      } catch (e) {
        errorCount++;
        print('❌ [PolymarketFeed] Error transforming trade: $e');
        print('❌ [PolymarketFeed] Trade data: ${trade.keys.toList()}');
        // Return a placeholder FeedItem to avoid breaking the list
        return FeedItem(
          id: trade['id']?.toString() ?? '',
          type: 'trade',
          userName: 'Unknown',
          userImage: '',
          action: 'bought',
          amount: '\$0.00',
          timeAgo: '',
          marketQuestion: 'Unknown Market',
          price: '\$0.00',
          value: '\$0.00',
          shares: '0',
          isProfit: false,
        );
      }
    }).toList();
    
    // Count successful items (non-placeholder items)
    successCount = items.length - errorCount;
    print('🔍 [PolymarketFeed] Transformation complete: $successCount successful, $errorCount errors');
    return items;
  }

  /// Filter trades by following list (before transformation)
  List<Map<String, dynamic>> _filterTradesByFollowing(
    List<Map<String, dynamic>> trades,
    Set<String> followingAddresses,
  ) {
    return trades.where((trade) {
      // Get user address from maker or taker based on side
      final side = trade['side']?.toString().toUpperCase();
      String? userAddress;
      if (side == 'BUY') {
        userAddress = trade['taker']?.toString();
      } else if (side == 'SELL') {
        userAddress = trade['maker']?.toString();
      } else {
        userAddress = trade['maker']?.toString() ?? trade['taker']?.toString();
      }

      if (userAddress == null || userAddress.isEmpty) {
        return false;
      }

      return followingAddresses.contains(userAddress.toLowerCase());
    }).toList();
  }

  /// Clear caches
  void clearCache() {
    _userProfileCache.clear();
    _marketDetailCache.clear();
    _cacheTimestamps.clear();
    print('✅ Cleared Polymarket feed caches');
  }
}
