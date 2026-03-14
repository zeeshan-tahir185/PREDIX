/// Prediction Market model matching API response structure
class PredictionMarket {
  final String id;
  final String title;
  final String? imageUrl;
  final double yesPrice; // Represents chance (e.g., 0.35 for 35%) - Mid price (average of bid/ask)
  final double? bidPrice; // Price when selling shares (what buyers are willing to pay)
  final double? askPrice; // Price when buying shares (what sellers are asking for)
  final bool isTrending;
  final bool isNew;
  final bool isExpiring;
  final String category;
  final double volume;
  final DateTime? endDate;
  final String? description;
  final List<MarketOutcome> outcomes;
  final List<MarketHolder> holders;
  final List<PredictionMarket>? relatedMarkets;
  final List<String>? clobTokenIds; // Token IDs for CLOB API calls
  final String? conditionId; // Market condition ID (from condition_id in JSON)
  final String? eventId; // Event ID for fetching all markets in a multi-outcome event
  final List<MarketTag>? tags; // Tag objects with IDs and labels for fetching related markets

  PredictionMarket({
    required this.id,
    required this.title,
    this.imageUrl,
    required this.yesPrice,
    this.bidPrice,
    this.askPrice,
    this.isTrending = false,
    this.isNew = false,
    this.isExpiring = false,
    required this.category,
    this.volume = 0,
    this.endDate,
    this.description,
    this.outcomes = const [],
    this.holders = const [],
    this.relatedMarkets,
    this.clobTokenIds,
    this.conditionId,
    this.eventId,
    this.tags,
  });

  int get chance => (yesPrice * 100).round();

  double get totalVolume {
    if (outcomes.isEmpty) return volume;
    return outcomes.fold(0.0, (sum, outcome) => sum + outcome.volume);
  }

  factory PredictionMarket.fromJson(Map<String, dynamic> json) {
    return PredictionMarket(
      id: json['id'] ?? json['_id'] ?? '',
      title: json['title'] ?? '',
      imageUrl: json['imageUrl'],
      yesPrice: (json['yesPrice'] ?? 0.0).toDouble(),
      bidPrice: (json['bidPrice'] as num?)?.toDouble(),
      askPrice: (json['askPrice'] as num?)?.toDouble(),
      isTrending: json['isTrending'] ?? false,
      isNew: json['isNew'] ?? false,
      isExpiring: json['isExpiring'] ?? false,
      category: json['category'] ?? '',
      volume: (json['volume'] ?? 0).toDouble(),
      endDate: json['endDate'] != null
          ? DateTime.parse(json['endDate'])
          : null,
      description: json['description'],
      outcomes: json['outcomes'] != null
          ? (json['outcomes'] as List)
              .map((o) => MarketOutcome.fromJson(o))
              .toList()
          : [],
      holders: json['holders'] != null
          ? (json['holders'] as List)
              .map((h) => MarketHolder.fromJson(h))
              .toList()
          : [],
      relatedMarkets: json['relatedMarkets'] != null
          ? (json['relatedMarkets'] as List)
              .map((m) => PredictionMarket.fromJson(m))
              .toList()
          : null,
      clobTokenIds: json['clobTokenIds'] != null
          ? List<String>.from(json['clobTokenIds'])
          : null,
      conditionId: json['condition_id'] as String?,
      eventId: json['eventId'] as String?,
      tags: json['tags'] != null
          ? (json['tags'] as List).map((t) => MarketTag.fromJson(t)).toList()
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'imageUrl': imageUrl,
      'yesPrice': yesPrice,
      'bidPrice': bidPrice,
      'askPrice': askPrice,
      'isTrending': isTrending,
      'isNew': isNew,
      'isExpiring': isExpiring,
      'category': category,
      'volume': volume,
      'endDate': endDate?.toIso8601String(),
      'description': description,
      'outcomes': outcomes.map((o) => o.toJson()).toList(),
      'holders': holders.map((h) => h.toJson()).toList(),
      'relatedMarkets': relatedMarkets?.map((m) => m.toJson()).toList(),
      'clobTokenIds': clobTokenIds,
      'condition_id': conditionId,
      'eventId': eventId,
      'tags': tags?.map((t) => t.toJson()).toList(),
    };
  }
}

class MarketTag {
  final String id;
  final String label;
  
  MarketTag({required this.id, required this.label});
  
  factory MarketTag.fromJson(Map<String, dynamic> json) {
    return MarketTag(
      id: json['id']?.toString() ?? '',
      label: json['label'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
    };
  }
}

class MarketOutcome {
  final String title;
  final double volume;
  final double yesPrice;

  MarketOutcome({
    required this.title,
    required this.volume,
    required this.yesPrice,
  });

  int get chance => (yesPrice * 100).round();
  double get noPrice => 1.0 - yesPrice;

  factory MarketOutcome.fromJson(Map<String, dynamic> json) {
    return MarketOutcome(
      title: json['title'] ?? '',
      volume: (json['volume'] ?? 0).toDouble(),
      yesPrice: (json['yesPrice'] ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'volume': volume,
      'yesPrice': yesPrice,
    };
  }
}

class MarketHolder {
  final String name;
  final String imageUrl;
  final double shares; // Changed from int to double to handle decimal shares
  final bool isYesHolder;
  final String? address; // Polymarket proxy wallet (optional)

  MarketHolder({
    required this.name,
    required this.imageUrl,
    required this.shares,
    required this.isYesHolder,
    this.address,
  });

  factory MarketHolder.fromJson(Map<String, dynamic> json) {
    return MarketHolder(
      name: json['name'] ?? '',
      imageUrl: json['imageUrl'] ?? json['imagePath'] ?? '',
      shares: (json['shares'] as num?)?.toDouble() ?? 0.0,
      isYesHolder: json['isYesHolder'] ?? false,
      address: json['address'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'imageUrl': imageUrl,
      'shares': shares, // Now double instead of int
      'isYesHolder': isYesHolder,
      'address': address,
    };
  }
}

/// Market Activity model
class MarketActivity {
  final String userName;
  final String? userImage;
  final String action; // "bought" or "sold"
  final double amount;
  final bool isYes;
  final double price;
  final String timeAgo;
  final String date;

  MarketActivity({
    required this.userName,
    this.userImage,
    required this.action,
    required this.amount,
    required this.isYes,
    required this.price,
    required this.timeAgo,
    required this.date,
  });

  factory MarketActivity.fromJson(Map<String, dynamic> json) {
    return MarketActivity(
      userName: json['userName'] ?? '',
      userImage: json['userImage'],
      action: json['action'] ?? '',
      amount: (json['amount'] ?? 0).toDouble(),
      isYes: json['isYes'] ?? false,
      price: (json['price'] ?? 0.0).toDouble(),
      timeAgo: json['timeAgo'] ?? '',
      date: json['date'] ?? '',
    );
  }
}

/// Pagination model
class PaginationInfo {
  final int page;
  final int limit;
  final int total;
  final int totalPages;
  final int? pages;

  PaginationInfo({
    required this.page,
    required this.limit,
    required this.total,
    this.totalPages = 0,
    this.pages,
  });

  factory PaginationInfo.fromJson(Map<String, dynamic> json) {
    return PaginationInfo(
      page: json['page'] ?? 1,
      limit: json['limit'] ?? 20,
      total: json['total'] ?? 0,
      totalPages: json['totalPages'] ?? json['pages'] ?? 0,
      pages: json['pages'],
    );
  }

  bool get hasMore => page < totalPages;
  int get nextPage => page + 1;
}

/// Paginated Response wrapper
class PaginatedResponse<T> {
  final List<T> items;
  final PaginationInfo pagination;

  PaginatedResponse({
    required this.items,
    required this.pagination,
  });

  bool get hasMore => pagination.hasMore;
  int get nextPage => pagination.nextPage;
}
