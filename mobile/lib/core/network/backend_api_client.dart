import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:reelgatha/core/config/app_config.dart';

class BackendApiException implements Exception {
  const BackendApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.details,
  });

  final int statusCode;
  final String code;
  final String message;
  final Map<String, dynamic>? details;

  @override
  String toString() => message;
}

class BackendApiClient {
  BackendApiClient({
    String? baseUrl,
    http.Client? httpClient,
  }) : baseUrl = (baseUrl ?? AppConfig.apiBaseUrl).replaceAll(RegExp(r'/+$'), ''),
       _http = httpClient ?? http.Client();

  final String baseUrl;
  final http.Client _http;

  String? _accessToken;
  String? _refreshToken;
  Future<void> Function(String? access, String? refresh)? onTokensChanged;

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;
  bool get hasTokens => _accessToken != null && _accessToken!.isNotEmpty;

  void setTokens({String? accessToken, String? refreshToken}) {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  void clearTokens() {
    _accessToken = null;
    _refreshToken = null;
    onTokensChanged?.call(null, null);
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool retryOn401 = true,
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (_accessToken != null && _accessToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }
    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }

    late http.Response res;
    final encoded = body != null ? jsonEncode(body) : null;
    switch (method) {
      case 'GET':
        res = await _http.get(uri, headers: headers).timeout(const Duration(seconds: 12));
        break;
      case 'POST':
        res = await _http
            .post(uri, headers: headers, body: encoded)
            .timeout(const Duration(seconds: 12));
        break;
      case 'PATCH':
        res = await _http
            .patch(uri, headers: headers, body: encoded)
            .timeout(const Duration(seconds: 12));
        break;
      case 'DELETE':
        res = await _http.delete(uri, headers: headers).timeout(const Duration(seconds: 12));
        break;
      default:
        throw UnsupportedError('HTTP method $method not supported');
    }

    if (res.statusCode == 401 && retryOn401 && _refreshToken != null) {
      final refreshed = await _tryRefreshToken();
      if (refreshed) {
        return _request(method, path, body: body, retryOn401: false);
      }
    }

    final rawBody = res.bodyBytes.isNotEmpty ? utf8.decode(res.bodyBytes) : '';
    final parsed = rawBody.isNotEmpty
        ? jsonDecode(rawBody) as Map<String, dynamic>
        : <String, dynamic>{};

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return parsed;
    }

    final errObj = parsed['error'] as Map<String, dynamic>?;
    throw BackendApiException(
      statusCode: res.statusCode,
      code: (errObj?['code'] ?? 'HTTP_${res.statusCode}').toString(),
      message: (errObj?['message'] ?? 'Request failed (${res.statusCode})').toString(),
      details: errObj?['details'] as Map<String, dynamic>?,
    );
  }

  Future<bool> _tryRefreshToken() async {
    if (_refreshToken == null || _refreshToken!.isEmpty) return false;
    try {
      final res = await _http
          .post(
            Uri.parse('$baseUrl/api/v1/auth/refresh'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'refreshToken': _refreshToken}),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) {
        clearTokens();
        return false;
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      final nextAccess = data['accessToken']?.toString();
      final nextRefresh = data['refreshToken']?.toString();
      if (nextAccess == null || nextAccess.isEmpty) {
        clearTokens();
        return false;
      }
      _accessToken = nextAccess;
      if (nextRefresh != null) _refreshToken = nextRefresh;
      await onTokensChanged?.call(_accessToken, _refreshToken);
      return true;
    } catch (_) {
      return false;
    }
  }

  // Auth
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) => _request(
    'POST',
    '/api/v1/auth/login',
    body: {'email': email, 'password': password},
    retryOn401: false,
  );

  Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String password,
    String? phoneNumber,
    String preferredLanguage = 'en',
    String? referralCode,
  }) => _request(
    'POST',
    '/api/v1/auth/register',
    body: {
      'fullName': fullName,
      'email': email,
      'password': password,
      'phoneNumber': ?phoneNumber?.trim().isNotEmpty == true
          ? phoneNumber!.trim()
          : null,
      'preferredLanguage': preferredLanguage,
      'referralCode': ?referralCode?.trim().isNotEmpty == true
          ? referralCode!.trim()
          : null,
    },
    retryOn401: false,
  );

  Future<Map<String, dynamic>> fetchMe() => _request('GET', '/api/v1/auth/me');

  Future<Map<String, dynamic>> updateProfile({
    String? fullName,
    String? phoneNumber,
    String? preferredLanguage,
    int? avatarIndex,
  }) => _request(
    'PATCH',
    '/api/v1/auth/me',
    body: {
      'fullName': ?fullName,
      'phoneNumber': ?phoneNumber,
      'preferredLanguage': ?preferredLanguage,
      'avatarIndex': ?avatarIndex,
    },
  );

  // Catalog & Streams
  Future<Map<String, dynamic>> fetchBootstrap() =>
      _request('GET', '/api/v1/catalog/bootstrap');

  Future<Map<String, dynamic>> fetchSeriesDetail(
    String seriesId, {
    int page = 1,
    int limit = 15,
  }) => _request(
    'GET',
    '/api/v1/catalog/series/$seriesId?page=$page&limit=$limit',
  );

  Future<Map<String, dynamic>> fetchFeed({int page = 1, int limit = 10}) =>
      _request('GET', '/api/v1/catalog/feed?page=$page&limit=$limit');

  Future<Map<String, dynamic>> createPlaybackSession(String episodeId) =>
      _request('POST', '/api/v1/episodes/$episodeId/playback-session');

  // Watch History & Watchlist
  Future<Map<String, dynamic>> fetchWatchHistory() =>
      _request('GET', '/api/v1/watch/history');

  Future<Map<String, dynamic>> recordWatchProgress({
    required String episodeId,
    required int progressSeconds,
    required int durationSeconds,
  }) => _request(
    'POST',
    '/api/v1/watch/progress',
    body: {
      'episodeId': episodeId,
      'progressSeconds': progressSeconds,
      'durationSeconds': durationSeconds,
    },
  );

  Future<Map<String, dynamic>> removeWatchHistoryItem(String episodeId) =>
      _request('DELETE', '/api/v1/watch/history/$episodeId');

  Future<Map<String, dynamic>> clearWatchHistory() =>
      _request('DELETE', '/api/v1/watch/history');

  Future<Map<String, dynamic>> fetchWatchlist() =>
      _request('GET', '/api/v1/watchlist');

  Future<Map<String, dynamic>> addToWatchlist(String seriesId) =>
      _request('POST', '/api/v1/watchlist/$seriesId');

  Future<Map<String, dynamic>> removeFromWatchlist(String seriesId) =>
      _request('DELETE', '/api/v1/watchlist/$seriesId');

  // Wallet & Rewards
  Future<Map<String, dynamic>> fetchWalletSummary() =>
      _request('GET', '/api/v1/wallet/summary');

  Future<Map<String, dynamic>> claimDailyCheckin() =>
      _request('POST', '/api/v1/wallet/checkin');

  Future<Map<String, dynamic>> unlockEpisodeWithCoins(String episodeId) =>
      _request(
        'POST',
        '/api/v1/wallet/unlock-episode',
        body: {'episodeId': episodeId},
      );

  Future<Map<String, dynamic>> applyReferralCode(String referralCode) =>
      _request(
        'POST',
        '/api/v1/wallet/apply-referral',
        body: {'referralCode': referralCode},
      );

  // Monetization & Razorpay
  Future<Map<String, dynamic>> fetchMonetizationSummary() =>
      _request('GET', '/api/v1/monetization/summary');

  Future<Map<String, dynamic>> verifyRewardedAdUnlock({
    required String episodeId,
    required String adVerificationId,
  }) => _request(
    'POST',
    '/api/v1/monetization/rewarded-ad/verify',
    body: {
      'episodeId': episodeId,
      'adVerificationId': adVerificationId,
      'rewardBonusCoins': true,
    },
  );

  Future<Map<String, dynamic>> createRazorpayOrder({
    required String productType,
    String? seriesId,
    String? planCode,
  }) => _request(
    'POST',
    '/api/v1/payments/razorpay/create-order',
    body: {
      'productType': productType,
      'seriesId': ?seriesId,
      'planCode': ?planCode,
    },
  );

  Future<Map<String, dynamic>> verifyRazorpayPayment({
    required String orderId,
    required String paymentId,
    required String signature,
  }) => _request(
    'POST',
    '/api/v1/payments/razorpay/verify',
    body: {
      'razorpay_order_id': orderId,
      'razorpay_payment_id': paymentId,
      'razorpay_signature': signature,
    },
  );

  Future<Map<String, dynamic>> completeSandboxRazorpayOrder(String orderId) =>
      _request(
        'POST',
        '/api/v1/payments/razorpay/sandbox-complete',
        body: {'razorpay_order_id': orderId},
      );

  Future<Map<String, dynamic>> cancelSubscription([String? subscriptionId]) =>
      _request(
        'POST',
        '/api/v1/subscriptions/cancel',
        body: {'subscriptionId': ?subscriptionId},
      );

  // Notifications & Support
  Future<Map<String, dynamic>> fetchNotifications() =>
      _request('GET', '/api/v1/notifications');

  Future<Map<String, dynamic>> markAllNotificationsRead() =>
      _request('POST', '/api/v1/notifications/read-all');

  Future<Map<String, dynamic>> submitSupportTicket({
    required String category,
    required String subject,
    required String description,
  }) => _request(
    'POST',
    '/api/v1/support/tickets',
    body: {
      'category': category,
      'subject': subject,
      'description': description,
    },
  );
}
