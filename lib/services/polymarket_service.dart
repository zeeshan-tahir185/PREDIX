import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/prediction_market_model.dart';
import '../models/social_model.dart';

/// Polymarket Public Search Service
/// Handles calls to Polymarket's public search API
class PolymarketService {
  static const String _baseUrl = 'https://gamma-api.polymarket.com';
  static const String _dataApiUrl = 'https://data-api.polymarket.com';
  /// Polymarket user PnL chart API. Intervals: max, all, 1m, 1w, 1d, 12h, 6h
  static const String _pnlApiUrl = 'https://user-pnl-api.polymarket.com';
  
  // Cache for tag IDs to avoid repeated API calls
  static Map<String, String> _tagIdCache = {};
  static DateTime? _tagCacheTimestamp;
  static const Duration _tagCacheExpiry = Duration(hours: 24);
  static const Duration _searchCacheTtl = Duration(seconds: 2);
  String? _lastSearchQuery;
  DateTime? _lastSearchAt;
  Map<String, dynamic>? _lastSearchPayload;
  
  // Category to tag keywords mapping
  // Maps our broad categories to keywords that match Polymarket's actual tag system
  static final Map<String, List<String>> _categoryToKeywords = {
    'Politics': ['politics', 'political', 'election', 'congress', 'senate', 'president', 'trump', 'biden', 'democrat', 'republican', 'vote', 'cabinet', 'white-house', 'government'],
    'Sports': ['sports', 'nba', 'nfl', 'mlb', 'nhl', 'soccer', 'football', 'basketball', 'baseball', 'hockey', 'ncaa', 'championship', 'games', 'athletics'],
    'Finance': ['finance', 'financial', 'stock', 'market', 'trading', 'economy', 'economic', 'fed', 'interest', 'bank', 'wall-street', 'investment', 'money'],
    'Crypto': ['crypto', 'cryptocurrency', 'bitcoin', 'ethereum', 'blockchain', 'btc', 'eth', 'coin', 'token', 'defi', 'nft', 'web3'],
    'Geopolitics': ['geopolitics', 'geopolitical', 'international', 'foreign', 'war', 'conflict', 'diplomacy', 'treaty', 'military', 'defense', 'nato', 'un'],
    'Earnings': ['earnings', 'revenue', 'profit', 'quarterly', 'q1', 'q2', 'q3', 'q4', 'eps', 'financial-results'],
    'Tech': ['tech', 'technology', 'ai', 'artificial-intelligence', 'software', 'hardware', 'internet', 'digital', 'computer', 'innovation'],
    'Culture': ['culture', 'entertainment', 'movie', 'film', 'music', 'celebrity', 'awards', 'art', 'media', 'show'],
    'World': ['world', 'global', 'international', 'country', 'nation', 'continent', 'regional'],
    'Economy': ['economy', 'economic', 'gdp', 'inflation', 'unemployment', 'recession', 'growth', 'fiscal', 'monetary'],
    'Elections': ['election', 'electoral', 'vote', 'voting', 'ballot', 'primary', 'caucus', 'campaign', 'poll'],
    'Mentions': ['mention', 'social', 'media', 'viral', 'trending', 'community', 'online'],
  };

  /// Get tag ID for a category name
  /// Returns null if tag not found
  Future<String?> getTagId(String categoryName) async {
    // Check cache first
    final now = DateTime.now();
    if (_tagIdCache.containsKey(categoryName.toLowerCase()) && 
        _tagCacheTimestamp != null &&
        now.difference(_tagCacheTimestamp!) < _tagCacheExpiry) {
      return _tagIdCache[categoryName.toLowerCase()];
    }
    
    try {
      // Fetch tags from API
      final uri = Uri.parse('$_baseUrl/tags').replace(
        queryParameters: {'limit': '100'},
      );
      
      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
        },
      );

      if (response.statusCode != 200) {
        throw Exception('Polymarket tags API error: ${response.statusCode}');
      }

      final jsonData = json.decode(response.body) as List<dynamic>;
      
      print('🔍 Total tags from API: ${jsonData.length}');
      if (jsonData.isNotEmpty) {
        print('🔍 First tag example: ${jsonData[0]}');
      }
      
      // Search for matching tag
      final categoryLower = categoryName.toLowerCase();
      print('🔍 Looking for category: $categoryLower');
      
      for (var tag in jsonData) {
        final tagData = tag as Map<String, dynamic>;
        final label = (tagData['label'] as String? ?? '').toLowerCase();
        final slug = (tagData['slug'] as String? ?? '').toLowerCase();
        final tagId = tagData['id']?.toString();
        
        // Debug: print first few tags
        if (jsonData.indexOf(tag) < 5) {
          print('🔍 Tag ${jsonData.indexOf(tag)}: label=$label, slug=$slug, id=$tagId');
        }
        
        if (tagId != null && 
            (label == categoryLower || slug == categoryLower)) {
          print('🔍 ✅ Match found! Tag ID: $tagId');
          // Update cache
          _tagIdCache[categoryLower] = tagId;
          _tagCacheTimestamp = now;
          return tagId;
        }
      }
      
      print('🔍 ❌ No match found for: $categoryLower');
      
      // Update cache timestamp even if not found
      _tagCacheTimestamp = now;
      return null;
    } catch (e) {
      print('Error fetching tag ID for $categoryName: $e');
      return null;
    }
  }

  /// Get all markets with filter (New, Expiring, Trending)
  /// Uses Polymarket's /events endpoint with proper ordering
  /// Returns a list of PredictionMarket objects
  Future<List<PredictionMarket>> getAllMarkets({
    String? filter, // "New", "Expiring", "Trending"
    int limit = 200, // Increased default to get past recurring markets
  }) async {
    try {
      // Build query parameters
      final queryParams = <String, String>{
        'active': 'true',
        'closed': 'false',
        'limit': limit.toString(), // Fetch more events
      };
      
      // Set ordering based on filter
      switch (filter) {
        case 'New':
          queryParams['order'] = 'startDate';
          queryParams['ascending'] = 'false'; // Newest first
          break;
        case 'Expiring':
          queryParams['order'] = 'endDate';
          queryParams['ascending'] = 'true'; // Earliest end date first
          break;
        case 'Trending':
          queryParams['order'] = 'volume';
          queryParams['ascending'] = 'false'; // Highest volume first
          break;
        default:
          queryParams['order'] = 'startDate';
          queryParams['ascending'] = 'false';
      }
      
      final uri = Uri.parse('$_baseUrl/events').replace(
        queryParameters: queryParams,
      );
      
      print('🔍 getAllMarkets - Filter: $filter');
      print('🔍 API URL: $uri');
      
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );

      print('🔍 Response status: ${response.statusCode}');

      if (response.statusCode != 200) {
        throw Exception('Polymarket API error: ${response.statusCode}');
      }

      final List<dynamic> events = json.decode(response.body) as List<dynamic>;
      
      print('🔍 Total events from API: ${events.length}');
      
      // Convert events to markets
      final markets = <PredictionMarket>[];
      int skippedHideFromNew = 0;
      
      for (var event in events.take(limit)) {
        final eventData = event as Map<String, dynamic>;
        
        // Filter out markets with 'hide-from-new' tag when using 'New' filter
        if (filter == 'New') {
          final tags = eventData['tags'] as List<dynamic>? ?? [];
          final eventTags = tags
              .map((t) => (t['slug'] as String? ?? '').toLowerCase())
              .toList();
          
          if (eventTags.contains('hide-from-new')) {
            skippedHideFromNew++;
            continue;
          }
        }
        
        final marketsList = eventData['markets'] as List<dynamic>? ?? [];
        
        if (marketsList.isNotEmpty) {
          final marketData = marketsList[0] as Map<String, dynamic>;
          final market = _convertPolymarketMarketToPredictionMarket(
            marketData,
            eventData,
            filter,
          );
          if (market != null) {
            markets.add(market);
          }
        }
      }
      
      print('🔍 Skipped (hide-from-new): $skippedHideFromNew');
      print('🔍 Final markets: ${markets.length}');
      
      // If we got 0 markets after filtering hide-from-new, fetch without that filter
      if (markets.isEmpty && filter == 'New' && skippedHideFromNew > 0) {
        print('🔍 All markets were hide-from-new. Using fallback with diverse categories...');
        
        // Get a diverse mix - exclude crypto and recurring markets
        final seenCategories = <String>{};
        int addedCount = 0;
        
        for (var event in events) {
          if (addedCount >= 20) break;
          
          final eventData = event as Map<String, dynamic>;
          final tags = eventData['tags'] as List<dynamic>? ?? [];
          final eventTags = tags
              .map((t) => (t['slug'] as String? ?? '').toLowerCase())
              .toList();
          
          // Skip crypto markets
          final isCrypto = eventTags.any((tag) => 
            tag.contains('crypto') || 
            tag.contains('bitcoin') || 
            tag.contains('ethereum') ||
            tag.contains('btc') ||
            tag.contains('eth') ||
            tag.contains('xrp') ||
            tag.contains('solana') ||
            tag.contains('up-or-down') ||
            tag.contains('crypto-prices')
          );
          
          if (isCrypto) continue;
          
          // Skip recurring markets
          if (eventTags.contains('recurring')) continue;
          
          // Try to get diverse categories
          final title = (eventData['title'] as String? ?? '').toLowerCase();
          String category = 'other';
          
          if (eventTags.any((t) => t.contains('politics') || t.contains('election'))) {
            category = 'politics';
          } else if (eventTags.any((t) => t.contains('sports') || t.contains('nba') || t.contains('nfl'))) {
            category = 'sports';
          } else if (eventTags.any((t) => t.contains('entertainment') || t.contains('music'))) {
            category = 'entertainment';
          } else if (eventTags.any((t) => t.contains('tech') || t.contains('ai'))) {
            category = 'tech';
          }
          
          // Prefer diverse categories (max 5 per category)
          final categoryCount = seenCategories.where((c) => c == category).length;
          if (categoryCount >= 5) continue;
          
          final marketsList = eventData['markets'] as List<dynamic>? ?? [];
          
          if (marketsList.isNotEmpty) {
            final marketData = marketsList[0] as Map<String, dynamic>;
            final market = _convertPolymarketMarketToPredictionMarket(
              marketData,
              eventData,
              filter,
            );
            if (market != null) {
              markets.add(market);
              seenCategories.add(category);
              addedCount++;
            }
          }
        }
        
        print('🔍 Fallback markets (diverse, no crypto): ${markets.length}');
        print('🔍 Categories: ${seenCategories.toList()}');
      }
      
      return markets;
    } catch (e) {
      print('Error fetching Polymarket markets: $e');
      throw Exception('Failed to fetch markets from Polymarket: $e');
    }
  }

  /// Search markets by category with filter (New, Expiring, Trending)
  /// Uses the /events endpoint with proper ordering
  /// Client-side filters by category keywords since Polymarket doesn't have broad category tags
  /// Returns a list of PredictionMarket objects
  Future<List<PredictionMarket>> searchMarkets(
    String category, {
    String? filter, // "New", "Expiring", "Trending"
  }) async {
    try {
      // Build query parameters (no tag filtering at API level)
      final queryParams = <String, String>{
        'closed': 'false', // Exclude expired/resolved markets
        'limit': '100', // Fetch more events to filter through
      };
      
      // Set ordering based on filter
      switch (filter) {
        case 'New':
          queryParams['order'] = 'startDate';  // Changed from 'id' to 'startDate'
          queryParams['ascending'] = 'false'; // Newest first
          break;
        case 'Expiring':
          queryParams['order'] = 'endDate';
          queryParams['ascending'] = 'true'; // Earliest end date first
          break;
        case 'Trending':
          queryParams['order'] = 'volume';
          queryParams['ascending'] = 'false'; // Highest volume first
          break;
        default:
          // Default to newest
          queryParams['order'] = 'startDate';
          queryParams['ascending'] = 'false';
      }
      
      final uri = Uri.parse('$_baseUrl/events').replace(
        queryParameters: queryParams,
      );
      
      print('🔍 Filter: $filter, Category: $category');
      print('🔍 API URL: $uri');
      
      final response = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
        },
      );
      
      print('🔍 Response status: ${response.statusCode}');

      if (response.statusCode != 200) {
        throw Exception('Polymarket API error: ${response.statusCode}');
      }

      final decoded = json.decode(response.body);
      List<dynamic> events;
      
      // Handle both list and object responses
      if (decoded is List) {
        events = decoded;
      } else if (decoded is Map<String, dynamic>) {
        events = decoded['events'] as List<dynamic>? ?? [];
      } else {
        events = [];
      }
      
      // Convert Polymarket events to PredictionMarket objects
      final markets = <PredictionMarket>[];
      
      // Get keywords for the category
      final categoryKeywords = _categoryToKeywords[category]?.map((k) => k.toLowerCase()).toList() ?? [];
      
      print('🔍 Category: $category, Keywords: $categoryKeywords');
      print('🔍 Total events to filter: ${events.length}');
      
      int matchedCount = 0;
      int skippedCount = 0;
      
      for (var event in events) {
        final eventData = event as Map<String, dynamic>;
        
        final tags = eventData['tags'] as List<dynamic>? ?? [];
        final eventTags = tags
            .map((t) => (t['slug'] as String? ?? '').toLowerCase())
            .toList();
        
        // Filter out markets with 'hide-from-new' tag when using 'New' filter
        if (filter == 'New' && eventTags.contains('hide-from-new')) {
          skippedCount++;
          continue;
        }
        
        // Client-side filter by category keywords (skip if category is "All")
        if (categoryKeywords.isNotEmpty) {
          final title = (eventData['title'] as String? ?? '').toLowerCase();
          final description = (eventData['description'] as String? ?? '').toLowerCase();
          
          // Check if any keyword matches tags, title, or description
          final hasMatch = categoryKeywords.any((keyword) {
            // Check tags
            final tagMatch = eventTags.any((tag) => tag.contains(keyword) || keyword.contains(tag));
            // Check title
            final titleMatch = title.contains(keyword);
            // Check description
            final descMatch = description.contains(keyword);
            
            return tagMatch || titleMatch || descMatch;
          });
          
          if (matchedCount < 5 || (skippedCount < 5 && !hasMatch)) {
            final title = eventData['title'] as String? ?? '';
            print('🔍 Event: $title');
            print('   Tags: $eventTags');
            print('   Match: $hasMatch');
          }
          
          if (!hasMatch) {
            skippedCount++;
            continue; // Skip this event if it doesn't match category
          }
        }
        
        matchedCount++;
        
        final marketsList = eventData['markets'] as List<dynamic>? ?? [];
        
        // Use the first market from each event
        if (marketsList.isNotEmpty) {
          final marketData = marketsList[0] as Map<String, dynamic>;
          final market = _convertPolymarketMarketToPredictionMarket(
            marketData,
            eventData,
          );
          if (market != null) {
            markets.add(market);
          }
        }
      }
      
      print('🔍 Matched: $matchedCount, Skipped: $skippedCount, Final markets: ${markets.length}');

      return markets;
    } catch (e) {
      throw Exception('Failed to search Polymarket: $e');
    }
  }

  /// Convert Polymarket market data to PredictionMarket model
  PredictionMarket? _convertPolymarketMarketToPredictionMarket(
    Map<String, dynamic> marketData,
    Map<String, dynamic> eventData,
    [String? filter,]
  ) {
    try {
      String? asNullableString(dynamic value) {
        if (value == null) return null;
        if (value is String) return value;
        if (value is List || value is Map) return null;
        return value.toString();
      }

      // Parse outcomes (Gamma may return JSON strings or direct arrays)
      final outcomesRaw = marketData['outcomes'];
      final outcomePricesRaw = marketData['outcomePrices'];
      
      List<String> outcomes;
      List<double> outcomePrices;
      
      try {
        final outcomesList = outcomesRaw is String
            ? (json.decode(outcomesRaw) as List<dynamic>)
            : (outcomesRaw as List<dynamic>? ?? const <dynamic>['Yes', 'No']);
        final outcomePricesList = outcomePricesRaw is String
            ? (json.decode(outcomePricesRaw) as List<dynamic>)
            : (outcomePricesRaw as List<dynamic>? ?? const <dynamic>['0.5', '0.5']);

        outcomes = outcomesList.map((e) => e.toString()).toList();
        outcomePrices = outcomePricesList
            .map((e) => double.tryParse(e.toString()) ?? 0.5)
            .toList();
      } catch (e) {
        outcomes = ['Yes', 'No'];
        outcomePrices = [0.5, 0.5];
      }

      // Get Yes price (first outcome price)
      final yesPrice = outcomePrices.isNotEmpty ? outcomePrices[0] : 0.5;

      // Parse clobTokenIds
      List<String>? clobTokenIds;
      try {
        final clobRaw = marketData['clobTokenIds'];
        if (clobRaw is String) {
          clobTokenIds = (json.decode(clobRaw) as List<dynamic>)
              .map((e) => e.toString())
              .toList();
        } else if (clobRaw is List) {
          clobTokenIds = clobRaw.map((e) => e.toString()).toList();
        }
      } catch (e) {
        clobTokenIds = null;
      }

      // Get category and tags from event data (ignore system tags)
      String category = 'Uncategorized';
      List<MarketTag> tagObjects = [];
      try {
        final tags = eventData['tags'] as List<dynamic>?;
        if (tags != null && tags.isNotEmpty) {
          // System tags to ignore
          final systemTags = [
            'hide-from-new',
            'recurring',
            'up-or-down',
            '5m',
            '1h',
            '2h',
            '4h',
            '1d',
            '1w',
          ];
          
          for (var tag in tags) {
            final tagData = tag as Map<String, dynamic>;
            final slug = (asNullableString(tagData['slug']) ?? '').toLowerCase();
            final label = asNullableString(tagData['label']);
            final tagId = tagData['id']?.toString();
            
            // Skip system tags
            if (!systemTags.contains(slug) && tagId != null) {
              // Add MarketTag object for related markets
              tagObjects.add(MarketTag(
                id: tagId,
                label: label ?? slug,
              ));
              
              // Set category from first non-system tag
              if (category == 'Uncategorized') {
                category = label ?? slug;
              }
            }
          }
        }
      } catch (e) {
        // Keep default category
      }

      // Parse dates (check both market and event data)
      DateTime? endDate;
      try {
        // Try market data first
        var endDateStr = asNullableString(marketData['endDate']);
        // If not found, try event data
        if (endDateStr == null) {
          endDateStr = asNullableString(eventData['endDate']);
        }
        if (endDateStr != null) {
          endDate = DateTime.parse(endDateStr);
        }
      } catch (e) {
        endDate = null;
      }

      // Create outcomes list
      final marketOutcomes = <MarketOutcome>[];
      for (int i = 0; i < outcomes.length && i < outcomePrices.length; i++) {
        marketOutcomes.add(MarketOutcome(
          title: outcomes[i],
          volume: (marketData['volumeNum'] as num?)?.toDouble() ?? 
                  (double.tryParse(marketData['volume']?.toString() ?? '0') ?? 0),
          yesPrice: outcomePrices[i],
        ));
      }

      // Determine if market is new, trending, or expiring
      // Use startDate from event data if available, otherwise fall back to createdAt
      final startDateStr = asNullableString(eventData['startDate']) ??
          asNullableString(marketData['createdAt']);
      final isNew = _isNewMarket(startDateStr);
      final isExpiring = _isExpiringMarket(endDate);
      final competitiveValue = (marketData['competitive'] as num?)?.toDouble() ?? 0.0;
      final isTrending = competitiveValue > 0.5;

      // Get image URL
      final imageUrl = asNullableString(marketData['image']) ??
                      asNullableString(marketData['icon']) ??
                      asNullableString(eventData['image']) ??
                      asNullableString(eventData['icon']);

      // Parse volume
      final volume = (marketData['volumeNum'] as num?)?.toDouble() ?? 
                     (double.tryParse(marketData['volume']?.toString() ?? '0') ?? 0);

      // Parse liquidity
      final liquidity = (marketData['liquidityNum'] as num?)?.toDouble() ?? 
                        (double.tryParse(marketData['liquidity']?.toString() ?? '0') ?? 0);

      return PredictionMarket(
        id: marketData['id']?.toString() ?? '',
        title: asNullableString(marketData['question']) ??
               asNullableString(eventData['title']) ??
               'Untitled Market',
        imageUrl: imageUrl,
        yesPrice: yesPrice,
        bidPrice: (marketData['bestBid'] as num?)?.toDouble(),
        askPrice: (marketData['bestAsk'] as num?)?.toDouble(),
        isTrending: isTrending,
        isNew: isNew,
        isExpiring: isExpiring,
        category: category,
        volume: volume,
        endDate: endDate,
        description: asNullableString(marketData['description']) ??
                     asNullableString(eventData['description']),
        outcomes: marketOutcomes,
        holders: [], // Polymarket API doesn't provide holders
        clobTokenIds: clobTokenIds,
        conditionId: marketData['conditionId']?.toString(),
        eventId: eventData['id']?.toString(),
        tags: tagObjects.isNotEmpty ? tagObjects : null,
      );
    } catch (e) {
      print('Error converting Polymarket market: $e');
      return null;
    }
  }

  /// Check if market is new (created within last 7 days)
  bool _isNewMarket(String? createdAt) {
    if (createdAt == null) return false;
    try {
      final created = DateTime.parse(createdAt);
      final now = DateTime.now();
      final difference = now.difference(created);
      return difference.inDays <= 7;
    } catch (e) {
      return false;
    }
  }

  /// Check if market is expiring (ends within next 7 days)
  bool _isExpiringMarket(DateTime? endDate) {
    if (endDate == null) return false;
    final now = DateTime.now();
    final difference = endDate.difference(now);
    return difference.inDays >= 0 && difference.inDays <= 7;
  }

  /// Search markets using Polymarket search-v2 API.
  /// We render one item per event and include closed entries.
  Future<List<PredictionMarket>> searchMarketsPublic(String query) async {
    final combined = await searchEventsAndProfilesPublic(query);
    return combined['markets'] as List<PredictionMarket>? ?? [];
  }

  /// Search events + profiles using a single Gamma search-v2 call.
  /// Returns map with:
  /// - markets: List<PredictionMarket> (one row per event)
  /// - profiles: List<Map<String, dynamic>>
  Future<Map<String, dynamic>> searchEventsAndProfilesPublic(String query) async {
    if (query.isEmpty) {
      return {'markets': <PredictionMarket>[], 'profiles': <Map<String, dynamic>>[]};
    }

    try {
      final payload = await _fetchSearchV2Payload(query);
      final markets = _mapSearchEventsToMarkets(payload['events']);
      final profileResults = _mapSearchProfiles(payload['profiles']);

      return {
        'markets': markets,
        'profiles': profileResults,
      };
    } catch (e) {
      print('Error searching events + profiles: $e');
      return {'markets': <PredictionMarket>[], 'profiles': <Map<String, dynamic>>[]};
    }
  }

  Future<Map<String, dynamic>> _fetchSearchV2Payload(String query) async {
    final normalizedQuery = query.trim();
    final now = DateTime.now();
    if (_lastSearchPayload != null &&
        _lastSearchQuery == normalizedQuery &&
        _lastSearchAt != null &&
        now.difference(_lastSearchAt!) < _searchCacheTtl) {
      return _lastSearchPayload!;
    }

    final uri = Uri.parse('$_baseUrl/search-v2').replace(
      queryParameters: {
        'q': normalizedQuery,
        'optimized': 'true',
        'limit_per_type': '3',
        'type': 'events',
        'search_tags': 'true',
        'search_profiles': 'true',
        'cache': 'true',
      },
    );
    final response = await http.get(
      uri,
      headers: {'Accept': 'application/json'},
    );
    if (response.statusCode != 200) {
      throw Exception('Polymarket search-v2 API error: ${response.statusCode}');
    }
    final payload = json.decode(response.body) as Map<String, dynamic>;
    _lastSearchQuery = normalizedQuery;
    _lastSearchAt = now;
    _lastSearchPayload = payload;
    return payload;
  }

  List<PredictionMarket> _mapSearchEventsToMarkets(dynamic eventsRaw) {
    final events = eventsRaw as List<dynamic>? ?? [];
    final markets = <PredictionMarket>[];

    for (final event in events) {
      if (event is! Map<String, dynamic>) continue;
      final marketsList = event['markets'] as List<dynamic>? ?? [];
      if (marketsList.isNotEmpty) {
        final marketData = marketsList.first;
        if (marketData is! Map<String, dynamic>) continue;
        final market = _convertPolymarketMarketToPredictionMarket(
          marketData,
          event,
          null,
        );
        if (market != null) markets.add(market);
      } else {
        final fallback = PredictionMarket(
          id: event['id']?.toString() ?? '',
          title: event['title']?.toString() ?? 'Untitled Event',
          imageUrl: event['image']?.toString(),
          yesPrice: 0.5,
          category: 'Events',
          volume: 0,
          endDate: DateTime.tryParse(event['endDate']?.toString() ?? ''),
          description: null,
          outcomes: const [],
          holders: const [],
          clobTokenIds: null,
          conditionId: null,
          eventId: event['id']?.toString(),
          tags: null,
        );
        if (fallback.id.isNotEmpty) markets.add(fallback);
      }
    }

    markets.sort((a, b) {
      if (a.endDate == null && b.endDate == null) return 0;
      if (a.endDate == null) return 1;
      if (b.endDate == null) return -1;
      return b.endDate!.compareTo(a.endDate!);
    });
    return markets;
  }

  List<Map<String, dynamic>> _mapSearchProfiles(dynamic profilesRaw) {
    final profiles = profilesRaw as List<dynamic>? ?? [];
    final results = <Map<String, dynamic>>[];
    for (final p in profiles) {
      if (p is! Map<String, dynamic>) continue;
      final rawAddress =
          p['proxyWallet'] ?? p['wallet'] ?? p['polymarketAddress'] ?? p['address'];
      final address = rawAddress?.toString();
      if (address == null || address.isEmpty || !address.startsWith('0x')) continue;
      final name = p['name']?.toString();
      final pseudonym = p['pseudonym']?.toString();
      final username = p['username']?.toString() ?? pseudonym ?? name;
      results.add({
        'name': name,
        'username': username,
        'polymarketAddress': address,
        'avatarUrl': p['profileImage']?.toString(),
        'bio': p['bio']?.toString(),
      });
    }
    return results;
  }

  /// Get top holders for a market
  /// Returns list of holders with their positions
  Future<List<Map<String, dynamic>>> getMarketHolders(String conditionId) async {
    try {
      final uri = Uri.parse('$_dataApiUrl/holders').replace(
        queryParameters: {'market': conditionId},
      );
      
      print('🔍 Fetching holders for: $conditionId');
      
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode != 200) {
        throw Exception('Polymarket holders API error: ${response.statusCode}');
      }

      final List<dynamic> holders = json.decode(response.body) as List<dynamic>;
      print('🔍 Holders found: ${holders.length}');
      if (holders.isNotEmpty) {
        print('🔍 First holder keys: ${(holders[0] as Map<String, dynamic>).keys.toList()}');
        print('🔍 First holder data: ${holders[0]}');
      }
      
      return holders.map((h) => h as Map<String, dynamic>).toList();
    } catch (e) {
      print('Error fetching holders: $e');
      return [];
    }
  }

  /// Get leaderboard from Polymarket data-api (OVERALL, ordered by PNL).
  /// [timePeriod] - DAY, WEEK, MONTH, or ALL (default DAY for 24h).
  /// [limit] - Max results (default 50).
  /// [offset] - Pagination offset (default 0).
  Future<LeaderboardResponse> getLeaderboard({
    String timePeriod = 'DAY',
    int limit = 50,
    int offset = 0,
  }) async {
    final queryParams = <String, String>{
      'category': 'OVERALL',
      'orderBy': 'PNL',
      'limit': limit.toString(),
      'offset': offset.toString(),
      'timePeriod': timePeriod,
    };
    final uri = Uri.parse('$_dataApiUrl/v1/leaderboard').replace(
      queryParameters: queryParams,
    );
    final response = await http.get(
      uri,
      headers: {'Content-Type': 'application/json'},
    );
    if (response.statusCode != 200) {
      throw Exception('Polymarket leaderboard API error: ${response.statusCode}');
    }
    final List<dynamic> list = json.decode(response.body) as List<dynamic>;
    return LeaderboardResponse.fromPolymarketLeaderboardArray(
      list,
      timeFilter: timePeriod,
    );
  }

  /// Get positions for a user from data-api (open = redeemable false, closed = redeemable true).
  /// Uses https://data-api.polymarket.com/positions per Polymarket docs.
  /// [user] - Wallet address (required).
  /// [redeemable] - false = open positions, true = closed/resolved positions.
  /// [limit] - Max results (default 20).
  /// [offset] - Pagination offset (default 0).
  /// [sizeThreshold] - Minimum position size; 0 to include all (default 0).
  Future<List<Map<String, dynamic>>> getPositions(
    String user, {
    required bool redeemable,
    int limit = 20,
    int offset = 0,
    double sizeThreshold = 0,
  }) async {
    final queryParams = <String, String>{
      'user': user,
      'sizeThreshold': sizeThreshold.toString(),
      'redeemable': redeemable.toString(),
      'limit': limit.clamp(0, 500).toString(),
      'offset': offset.clamp(0, 10000).toString(),
    };
    final uri = Uri.parse('$_dataApiUrl/positions').replace(
      queryParameters: queryParams,
    );
    final response = await http.get(
      uri,
      headers: {'Content-Type': 'application/json'},
    );
    if (response.statusCode != 200) {
      throw Exception('Polymarket positions API error: ${response.statusCode}');
    }
    final List<dynamic> list = json.decode(response.body) as List<dynamic>;
    return list.map((e) => e as Map<String, dynamic>).toList();
  }

  /// Get closed positions for a user from data-api (dedicated endpoint, not /positions?redeemable=true).
  /// Uses https://data-api.polymarket.com/closed-positions per Polymarket docs.
  /// Response has: avgPrice, totalBought, realizedPnl, curPrice, timestamp, title, icon, conditionId, asset.
  /// [limit] - Max 50 per docs (default 20).
  Future<List<Map<String, dynamic>>> getClosedPositions(
    String user, {
    int limit = 20,
    int offset = 0,
  }) async {
    final queryParams = <String, String>{
      'user': user,
      'limit': limit.clamp(0, 50).toString(),
      'offset': offset.clamp(0, 100000).toString(),
    };
    final uri = Uri.parse('$_dataApiUrl/closed-positions').replace(
      queryParameters: queryParams,
    );
    final response = await http.get(
      uri,
      headers: {'Content-Type': 'application/json'},
    );
    if (response.statusCode != 200) {
      throw Exception('Polymarket closed-positions API error: ${response.statusCode}');
    }
    final List<dynamic> list = json.decode(response.body) as List<dynamic>;
    return list.map((e) => e as Map<String, dynamic>).toList();
  }

  /// Get trades/activity for a market
  /// Returns list of recent trades
  /// [limit] - Maximum number of trades to return (max 500)
  /// [offset] - Number of trades to skip (max 1000)
  Future<List<Map<String, dynamic>>> getMarketActivity(
    String conditionId, {
    int limit = 500,
    int offset = 0,
  }) async {
    try {
      // Try CLOB API first (public endpoint)
      final clobQueryParams = <String, String>{
        'market': conditionId,
        'limit': limit.clamp(1, 500).toString(),
        'offset': offset.clamp(0, 1000).toString(),
      };
      
      final clobUri = Uri.parse('https://clob.polymarket.com/data/trades').replace(
        queryParameters: clobQueryParams,
      );
      
      print('🔍 Fetching activity from CLOB API for: $conditionId (limit: $limit, offset: $offset)');
      print('🔍 CLOB URL: $clobUri');
      
      final clobResponse = await http.get(
        clobUri,
        headers: {'Content-Type': 'application/json'},
      );

      print('🔍 CLOB API response status: ${clobResponse.statusCode}');
      print('🔍 CLOB API response body length: ${clobResponse.body.length}');
      
      if (clobResponse.statusCode == 200) {
        try {
          final responseBody = clobResponse.body;
          if (responseBody.isEmpty) {
            print('⚠️ CLOB API returned empty body');
          } else {
            final decoded = json.decode(responseBody);
            if (decoded is List) {
              final List<dynamic> trades = decoded;
              print('🔍 Trades found from CLOB API: ${trades.length}');
              if (trades.isNotEmpty) {
                print('🔍 First trade keys: ${(trades[0] as Map<String, dynamic>).keys.toList()}');
                return trades.map((t) => t as Map<String, dynamic>).toList();
              } else {
                print('⚠️ CLOB API returned empty trades list');
                print('🔍 Response body: $responseBody');
              }
            } else {
              print('⚠️ CLOB API returned non-list response: ${decoded.runtimeType}');
              print('🔍 Response body: $responseBody');
            }
          }
        } catch (e) {
          print('❌ Error parsing CLOB API response: $e');
          print('🔍 Response body: ${clobResponse.body}');
        }
      } else {
        print('⚠️ CLOB API returned status ${clobResponse.statusCode}');
        print('🔍 CLOB API response body: ${clobResponse.body}');
        print('⚠️ Trying Data API...');
      }

      // Fallback to Data API
      final dataQueryParams = <String, String>{
        'market': conditionId,
        'limit': limit.clamp(1, 500).toString(),
        'offset': offset.clamp(0, 1000).toString(),
      };
      
      final dataUri = Uri.parse('$_dataApiUrl/trades').replace(
        queryParameters: dataQueryParams,
      );
      
      print('🔍 Fetching activity from Data API for: $conditionId');
      print('🔍 Data API URL: $dataUri');
      
      final dataResponse = await http.get(
        dataUri,
        headers: {'Content-Type': 'application/json'},
      );

      print('🔍 Data API response status: ${dataResponse.statusCode}');
      print('🔍 Data API response body length: ${dataResponse.body.length}');
      
      if (dataResponse.statusCode != 200) {
        print('❌ Data API error: ${dataResponse.statusCode}');
        print('❌ Response body: ${dataResponse.body}');
        throw Exception('Polymarket trades API error: ${dataResponse.statusCode}');
      }

      try {
        final responseBody = dataResponse.body;
        if (responseBody.isEmpty) {
          print('⚠️ Data API returned empty body');
          return [];
        }
        
        final decoded = json.decode(responseBody);
        if (decoded is List) {
          final List<dynamic> trades = decoded;
          print('🔍 Trades found from Data API: ${trades.length}');
          if (trades.isNotEmpty) {
            print('🔍 First trade keys: ${(trades[0] as Map<String, dynamic>).keys.toList()}');
          } else {
            print('⚠️ Data API returned empty trades list');
            print('🔍 Response body: $responseBody');
          }
          return trades.map((t) => t as Map<String, dynamic>).toList();
        } else {
          print('⚠️ Data API returned non-list response: ${decoded.runtimeType}');
          print('🔍 Response body: $responseBody');
          return [];
        }
      } catch (e) {
        print('❌ Error parsing Data API response: $e');
        print('🔍 Response body: ${dataResponse.body}');
        return [];
      }
    } catch (e, stackTrace) {
      print('❌ Error fetching trades: $e');
      print('❌ Stack trace: $stackTrace');
      return [];
    }
  }

  /// Get trades for a specific user from Data API
  /// GET https://data-api.polymarket.com/trades?user=0xADDRESS&limit=100
  /// Returns list of trades (proxyWallet, side, size, price, timestamp, title, etc.)
  Future<List<Map<String, dynamic>>> getTradesByUser(String userAddress, {int limit = 100}) async {
    try {
      if (userAddress.isEmpty || !userAddress.startsWith('0x')) {
        print('⚠️ [PolymarketService] Invalid user address: $userAddress');
        return [];
      }
      final queryParams = <String, String>{
        'user': userAddress,
        'limit': limit.clamp(1, 100).toString(),
      };
      final uri = Uri.parse('$_dataApiUrl/trades').replace(
        queryParameters: queryParams,
      );
      print('🔍 [PolymarketService] Fetching trades for user: $userAddress');
      print('🔍 [PolymarketService] URL: $uri');
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );
      if (response.statusCode != 200) {
        print('❌ [PolymarketService] Error ${response.statusCode}: ${response.body}');
        return [];
      }
      final decoded = json.decode(response.body);
      if (decoded is List) {
        final trades = decoded.map((t) => t as Map<String, dynamic>).toList();
        print('✅ [PolymarketService] Got ${trades.length} trades for $userAddress');
        return trades;
      }
      print('⚠️ [PolymarketService] Unexpected response format');
      return [];
    } catch (e) {
      print('❌ [PolymarketService] Error fetching trades for $userAddress: $e');
      return [];
    }
  }

  /// Get comments for a user address
  /// Returns list of comments
  Future<List<Map<String, dynamic>>> getUserComments(String userAddress) async {
    try {
      final uri = Uri.parse('$_baseUrl/comments/user_address/$userAddress');
      
      print('🔍 Fetching comments for user: $userAddress');
      
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode != 200) {
        throw Exception('Polymarket comments API error: ${response.statusCode}');
      }

      final List<dynamic> comments = json.decode(response.body) as List<dynamic>;
      print('🔍 Comments found: ${comments.length}');
      
      return comments.map((c) => c as Map<String, dynamic>).toList();
    } catch (e) {
      print('Error fetching comments: $e');
      return [];
    }
  }

  /// Get comments for a specific event/market
  /// Returns list of comments on the event
  Future<List<Map<String, dynamic>>> getMarketComments(String eventId) async {
    try {
      final uri = Uri.parse('$_baseUrl/comments').replace(
        queryParameters: {
          'parent_entity_type': 'Event',  // Note: Must be capitalized
          'parent_entity_id': eventId,
        },
      );
      
      print('🔍 Fetching comments for event: $eventId');
      print('🔍 URL: $uri');
      
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode != 200) {
        print('❌ Comments API error: ${response.statusCode}');
        print('❌ Response body: ${response.body}');
        throw Exception('Polymarket comments API error: ${response.statusCode}');
      }

      final List<dynamic> comments = json.decode(response.body) as List<dynamic>;
      print('✅ Event comments found: ${comments.length}');
      
      return comments.map((c) => c as Map<String, dynamic>).toList();
    } catch (e) {
      print('Error fetching market comments: $e');
      return [];
    }
  }

  /// Get related markets based on tag IDs
  /// Fetches markets that share the same tags as the current market
  Future<List<PredictionMarket>> getRelatedMarkets({
    required String eventId,
    required List<String> tagIds,
    int limit = 10,
  }) async {
    try {
      print('🔍 Fetching related markets for tag IDs: $tagIds');
      
      List<PredictionMarket> allRelatedMarkets = [];
      final now = DateTime.now();
      int expiredCount = 0;
      
      // Fetch markets for each tag
      for (var tagId in tagIds.take(2)) { // Limit to first 2 tags to avoid too many requests
        print('🔍 Fetching markets for tag ID: $tagId');
        
        final uri = Uri.parse('$_baseUrl/events').replace(
          queryParameters: {
            'tag_id': tagId,
            'limit': (limit * 3).toString(), // Fetch more to account for filtering
            'closed': 'false',
            'active': 'true',
          },
        );
        
        final response = await http.get(uri);
        
        if (response.statusCode == 200) {
          final List<dynamic> events = json.decode(response.body) as List<dynamic>;
          
          for (var eventData in events) {
            final event = eventData as Map<String, dynamic>;
            
            // Skip the current event
            if (event['id'] == eventId) continue;
            
            // Check if event is closed
            final eventClosed = event['closed'] as bool? ?? false;
            if (eventClosed) {
              expiredCount++;
              continue;
            }
            
            // Check event endDate
            DateTime? eventEndDate;
            try {
              final endDateStr = event['endDate'] as String?;
              if (endDateStr != null) {
                eventEndDate = DateTime.parse(endDateStr);
                if (eventEndDate.isBefore(now)) {
                  expiredCount++;
                  continue;
                }
              }
            } catch (e) {
              // Ignore date parsing errors
            }
            
            final marketsList = event['markets'] as List<dynamic>? ?? [];
            if (marketsList.isNotEmpty) {
              final marketData = marketsList[0] as Map<String, dynamic>;
              
              // Check if market is closed
              final marketClosed = marketData['closed'] as bool? ?? false;
              if (marketClosed) {
                expiredCount++;
                continue;
              }
              
              // Check market endDate
              DateTime? marketEndDate;
              try {
                final marketEndDateStr = marketData['endDate'] as String? ?? event['endDate'] as String?;
                if (marketEndDateStr != null) {
                  marketEndDate = DateTime.parse(marketEndDateStr);
                  if (marketEndDate.isBefore(now)) {
                    expiredCount++;
                    continue;
                  }
                }
              } catch (e) {
                // Ignore date parsing errors
              }
              
              final market = _convertPolymarketMarketToPredictionMarket(
                marketData,
                event,
              );
              if (market != null && !allRelatedMarkets.any((m) => m.id == market.id)) {
                allRelatedMarkets.add(market);
              }
            }
          }
        }
      }
      
      print('🔍 Found ${allRelatedMarkets.length} related markets (filtered out $expiredCount expired/closed markets)');
      
      // Return limited number of markets
      return allRelatedMarkets.take(limit).toList();
    } catch (e) {
      print('Error fetching related markets: $e');
      return [];
    }
  }

  /// Get all markets/outcomes for a specific event (for multi-outcome markets)
  /// This is used when an event has multiple possible outcomes (like elections with multiple candidates)
  Future<List<MarketOutcome>> getEventMarkets(String eventId) async {
    try {
      final uri = Uri.parse('$_baseUrl/events/$eventId');
      
      print('🔍 Fetching all markets for event: $eventId');
      
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode != 200) {
        throw Exception('Polymarket event API error: ${response.statusCode}');
      }

      final eventData = json.decode(response.body) as Map<String, dynamic>;
      final marketsList = eventData['markets'] as List<dynamic>? ?? [];
      
      print('🔍 Found ${marketsList.length} markets in event');
      
      List<MarketOutcome> outcomes = [];
      final now = DateTime.now();
      int expiredCount = 0;
      
      for (var marketData in marketsList) {
        final market = marketData as Map<String, dynamic>;
        
        // Check if market is closed/expired
        final isClosed = market['closed'] as bool? ?? false;
        
        // Check endDate for expiration
        DateTime? marketEndDate;
        try {
          final endDateStr = market['endDate'] as String? ?? eventData['endDate'] as String?;
          if (endDateStr != null) {
            marketEndDate = DateTime.parse(endDateStr);
          }
        } catch (e) {
          marketEndDate = null;
        }
        
        // Skip expired markets
        if (isClosed || (marketEndDate != null && marketEndDate.isBefore(now))) {
          expiredCount++;
          print('🔍 Skipping expired market: ${market['question'] ?? market['id']}');
          continue;
        }
        
        // Get the outcome name/title (the question field contains the candidate name)
        String outcomeTitle = market['question'] as String? ?? market['groupItemTitle'] as String? ?? '';
        
        // Get outcome prices
        final outcomePricesStr = market['outcomePrices'] as String? ?? '["0.5", "0.5"]';
        List<double> outcomePrices;
        
        try {
          outcomePrices = (json.decode(outcomePricesStr) as List)
              .map((e) => double.tryParse(e.toString()) ?? 0.5)
              .toList();
        } catch (e) {
          outcomePrices = [0.5, 0.5];
        }
        
        // Get volume
        final volumeNum = market['volumeNum'] as num? ?? market['volume24hr'] as num? ?? 0;
        final volume = volumeNum.toDouble();
        
        // Get Yes price (first outcome price)
        final yesPrice = outcomePrices.isNotEmpty ? outcomePrices[0] : 0.5;
        
        outcomes.add(MarketOutcome(
          title: outcomeTitle,
          volume: volume,
          yesPrice: yesPrice,
        ));
      }
      
      print('🔍 Created ${outcomes.length} outcome objects (filtered out $expiredCount expired markets)');
      return outcomes;
    } catch (e) {
      print('Error fetching event markets: $e');
      return [];
    }
  }

  /// Get active markets/events from Polymarket
  /// Returns list of active events with their markets
  /// [limit] - Maximum number of events to return (default: 100)
  Future<List<Map<String, dynamic>>> getActiveMarkets({int limit = 100}) async {
    try {
      final uri = Uri.parse('$_baseUrl/events').replace(
        queryParameters: {
          'order': 'id',
          'ascending': 'false',
          'closed': 'false',
          'limit': limit.toString(),
        },
      );
      
      print('🔍 Fetching active markets (limit: $limit)');
      
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode != 200) {
        throw Exception('Polymarket events API error: ${response.statusCode}');
      }

      final List<dynamic> events = json.decode(response.body) as List<dynamic>;
      print('🔍 Active events found: ${events.length}');
      
      return events.map((e) => e as Map<String, dynamic>).toList();
    } catch (e) {
      print('Error fetching active markets: $e');
      return [];
    }
  }

  /// Get user profile from Polymarket
  /// Returns user profile information including username, profile_picture, pseudonym
  /// [walletAddress] - Wallet address of the user
  Future<Map<String, dynamic>?> getUserProfile(String walletAddress) async {
    try {
      final uri = Uri.parse('$_baseUrl/public-profile').replace(
        queryParameters: {'address': walletAddress},
      );
      
      print('🔍 Fetching user profile for: $walletAddress');
      
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode != 200) {
        if (response.statusCode == 404) {
          print('⚠️ User profile not found for: $walletAddress');
          return null;
        }
        throw Exception('Polymarket user profile API error: ${response.statusCode}');
      }

      final Map<String, dynamic> profile = json.decode(response.body) as Map<String, dynamic>;
      print('✅ User profile found');
      print('🔍 Gamma public-profile response keys: ${profile.keys.toList()}');
      // Log nested structures that might contain stats
      if (profile['users'] != null) {
        print('🔍 users array length: ${(profile['users'] as List?)?.length ?? 0}');
        if ((profile['users'] as List?)?.isNotEmpty == true) {
          print('🔍 First user keys: ${((profile['users'] as List)[0] as Map<String, dynamic>?)?.keys.toList()}');
        }
      }
      
      return profile;
    } catch (e) {
      print('Error fetching user profile: $e');
      return null;
    }
  }

  /// Search user profiles by username (Gamma search-v2, profiles payload).
  /// Returns list of { name, username, polymarketAddress } for matching profiles.
  Future<List<Map<String, dynamic>>> searchProfilesByUsername(String query) async {
    final combined = await searchEventsAndProfilesPublic(query);
    return combined['profiles'] as List<Map<String, dynamic>>? ?? [];
  }

  /// Get user PnL chart from Polymarket user-pnl API (by wallet/proxy address).
  /// [userAddress] - Polymarket user address (e.g. proxy wallet).
  /// [interval] - One of: 'max', 'all', '1m', '1w', '1d', '12h', '6h'.
  /// Returns map with chartData (normalized 0-1), rawValues, lastPnl; or empty on failure.
  Future<Map<String, dynamic>> getUserPnlChart(String userAddress, String interval) async {
    try {
      final uri = Uri.parse('$_pnlApiUrl/user-pnl').replace(
        queryParameters: {
          'user_address': userAddress,
          'interval': interval.toLowerCase(),
        },
      );
      final response = await http.get(
        uri,
        headers: {'Accept': 'application/json'},
      );
      if (response.statusCode != 200) {
        throw Exception('user-pnl API error: ${response.statusCode}');
      }
      final list = json.decode(response.body) as List<dynamic>?;
      if (list == null || list.isEmpty) {
        return {'chartData': <double>[], 'rawValues': <double>[], 'rawTimestamps': <int>[], 'lastPnl': null};
      }
      final rawFromApi = list
          .map((e) => (e is Map && e['p'] != null)
              ? (e['p'] is num ? (e['p'] as num).toDouble() : 0.0)
              : 0.0)
          .toList();
      final rawTimestamps = list
          .map((e) => (e is Map && e['t'] != null)
              ? (e['t'] is num ? (e['t'] as num).toInt() : 0)
              : 0)
          .toList();
      // Recalc p for this interval: relative to first point (PnL change over the interval)
      final p0 = rawFromApi.isNotEmpty ? rawFromApi.first : 0.0;
      final rawValues = rawFromApi.map((p) => p - p0).toList();
      final min = rawValues.isEmpty ? 0.0 : rawValues.reduce((a, b) => a < b ? a : b);
      final max = rawValues.isEmpty ? 0.0 : rawValues.reduce((a, b) => a > b ? a : b);
      final span = max - min;
      final chartData = span == 0
          ? rawValues.map((_) => 0.5).toList()
          : rawValues.map((p) => (p - min) / span).toList();
      final lastPnl = rawValues.isNotEmpty ? rawValues.last : null;
      return {
        'chartData': chartData,
        'rawValues': rawValues,
        'rawTimestamps': rawTimestamps,
        'lastPnl': lastPnl,
      };
    } catch (e) {
      print('Error fetching user PnL chart: $e');
      return {'chartData': <double>[], 'rawValues': <double>[], 'rawTimestamps': <int>[], 'lastPnl': null};
    }
  }

  /// Get market details by condition ID
  /// Returns market information including question, icon, slug
  /// [conditionId] - Condition ID of the market
  Future<Map<String, dynamic>?> getMarketDetailsByConditionId(String conditionId) async {
    try {
      // Search through active events to find the market
      // We'll search a reasonable number of events
      final uri = Uri.parse('$_baseUrl/events').replace(
        queryParameters: {
          'closed': 'false',
          'limit': '100', // Search through top 100 active events
        },
      );
      
      print('🔍 Fetching market details for condition: $conditionId');
      
      final response = await http.get(
        uri,
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode != 200) {
        throw Exception('Polymarket market details API error: ${response.statusCode}');
      }

      final List<dynamic> events = json.decode(response.body) as List<dynamic>;
      
      // Search through events and their markets
      for (var eventData in events) {
        final event = eventData as Map<String, dynamic>;
        final markets = event['markets'] as List<dynamic>?;
        
        if (markets != null) {
          for (var market in markets) {
            final marketData = market as Map<String, dynamic>;
            final marketConditionId = marketData['condition_id']?.toString();
            
            if (marketConditionId == conditionId) {
              return {
                'question': marketData['question'] ?? event['question'] ?? '',
                'icon': marketData['icon'] ?? event['icon'] ?? '',
                'slug': marketData['slug'] ?? event['slug'] ?? '',
                'condition_id': conditionId,
              };
            }
          }
        }
      }
      
      print('⚠️ Market not found for condition: $conditionId');
      return null;
    } catch (e) {
      print('Error fetching market details: $e');
      return null;
    }
  }

  /// Format Unix timestamp string to human-readable time ago
  /// Returns formatted string like "2h ago", "5m ago", etc.
  /// [matchTime] - Unix timestamp as string (e.g., "1672290701")
  String formatTimeAgo(String matchTime) {
    try {
      final timestamp = int.tryParse(matchTime);
      if (timestamp == null) return '';
      
      final dateTime = DateTime.fromMillisecondsSinceEpoch(timestamp * 1000);
      final difference = DateTime.now().difference(dateTime);
      
      if (difference.inDays > 365) {
        return '${(difference.inDays / 365).floor()}y ago';
      } else if (difference.inDays > 30) {
        return '${(difference.inDays / 30).floor()}mo ago';
      } else if (difference.inDays > 0) {
        return '${difference.inDays}d ago';
      } else if (difference.inHours > 0) {
        return '${difference.inHours}h ago';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes}m ago';
      } else {
        return 'Just now';
      }
    } catch (e) {
      print('Error formatting time ago: $e');
      return '';
    }
  }
}

