class AppConstants {
  // Asset paths
  static const String logoPath = 'images/logo.png';
  
  // Font family
  static const String fontFamily = 'Inter';
  
  // App name
  static const String appName = 'Predix';
  
  // API Configuration
  static const String baseUrl = 'https://affected-simpson-grill-stated.trycloudflare.com/api/v1';
  static const String apiVersion = '/api/v1';

  // Get server base URL (without /api/v1)
  static String get serverBaseUrl {
    // Remove /api/v1 from baseUrl to get server base
    if (baseUrl.endsWith('/api/v1')) {
      return baseUrl.substring(0, baseUrl.length - '/api/v1'.length);
    }
    return baseUrl;
  }
  
  // Build full URL from relative path
  static String buildImageUrl(String? path) {
    if (path == null || path.isEmpty) {
      return '';
    }
    
    // If already a full URL (http/https), return as is
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    
    // If starts with /, it's a relative path from server root
    if (path.startsWith('/')) {
      return '$serverBaseUrl$path';
    }
    
    // Otherwise, treat as asset path (return as is for Image.asset)
    return path;
  }
  
  // Check if path is a network URL
  static bool isNetworkUrl(String? path) {
    if (path == null || path.isEmpty) return false;
    return path.startsWith('http://') || 
           path.startsWith('https://') || 
           path.startsWith('/');
  }
  
  // Storage Keys
  static const String tokenKey = 'auth_token';
  static const String userKey = 'user_data';

  /// Normalize followers/following count for display. Missing or not signed up → '0'.
  static String formatCount(String? value) {
    if (value == null || value.isEmpty || value == 'null') return '0';
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '0';
    return trimmed;
  }

  // ─── Number formatting (use these everywhere for consistent display) ───
  // • formatCompact(num)         → 1.2K, 3.5M, 500 (no space before K/M/B)
  // • formatCompactCurrency(num) → $1.2K, $3.5M, $500.00 (currency, no space)
  // • formatVolume(num)          → same as formatCompactCurrency for large, exact for small
  // • formatProfit(num)           → +$1.2K or -$500.00 (signed PnL string)

  /// Format a number in compact form: 1.2K, 3.5M, 500 (no space before suffix).
  static String formatCompact(num value, {int maxDecimals = 1}) {
    final n = value.toDouble();
    final abs = n.abs();
    final sign = n < 0 ? '-' : '';
    if (abs >= 1e9) {
      final v = abs / 1e9;
      return '$sign${_compactDecimal(v, maxDecimals)}B';
    }
    if (abs >= 1e6) {
      final v = abs / 1e6;
      return '$sign${_compactDecimal(v, maxDecimals)}M';
    }
    if (abs >= 1e3) {
      final v = abs / 1e3;
      return '$sign${_compactDecimal(v, maxDecimals)}K';
    }
    return '$sign${abs.toStringAsFixed(abs.truncateToDouble() == abs ? 0 : maxDecimals)}';
  }

  static String _compactDecimal(double v, int maxDecimals) {
    if (v.truncateToDouble() == v) return v.toInt().toString();
    return v.toStringAsFixed(maxDecimals).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  /// Format as compact currency: $1.2K, $3.5M, $500.00 (no space before K/M/B).
  static String formatCompactCurrency(double value, {bool forceCompact = false}) {
    final abs = value.abs();
    final sign = value < 0 ? '-' : '';
    if (forceCompact || abs >= 1e6) {
      return '$sign\$${formatCompact(abs, maxDecimals: 2)}';
    }
    if (abs >= 1e3) {
      final v = abs / 1e3;
      final s = _compactDecimal(v, 2);
      return '$sign\$${s}K';
    }
    return '$sign\$${abs.toStringAsFixed(2)}';
  }

  /// Format volume: compact for large numbers, exact for smaller. Use for "Vol" labels.
  static String formatVolume(double volume) {
    if (volume.abs() >= 1000) {
      return formatCompactCurrency(volume, forceCompact: true);
    }
    final s = volume.toStringAsFixed(2);
    final parts = s.split('.');
    final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
    final decPart = parts.length > 1 ? parts[1] : '00';
    return '\$$intPart.$decPart';
  }

  /// Format signed PnL for display: +$1.2K or -$500.00. Use for profit/PnL everywhere.
  static String formatProfit(double pnl) {
    if (pnl >= 0) {
      return '+${formatCompactCurrency(pnl)}';
    }
    return '-${formatCompactCurrency(-pnl)}';
  }
}