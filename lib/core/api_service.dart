import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'auth_storage.dart';
import 'etag_http.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final String? code;
  ApiException(this.message, {this.statusCode, this.code});

  @override
  String toString() => message;
}

/// User-facing error text. Server-provided [ApiException] messages are shown
/// as-is; anything else (SocketException, TimeoutException, parse errors…) is
/// replaced by a generic message instead of leaking raw exception text.
String friendlyError(Object e, {bool isBn = true}) {
  if (e is ApiException && e.statusCode != null && e.statusCode! < 500 && e.message.trim().isNotEmpty) {
    return e.message;
  }
  if (e is ApiException && (e.statusCode ?? 0) >= 500) {
    // Server reachable but failing / suspended — not the user's internet.
    return isBn
        ? 'সার্ভারে সাময়িক সমস্যা হচ্ছে। কিছুক্ষণ পর আবার চেষ্টা করুন।'
        : 'The server is temporarily unavailable. Please try again later.';
  }
  return isBn
      ? 'কিছু একটা সমস্যা হয়েছে। ইন্টারনেট সংযোগ পরীক্ষা করে আবার চেষ্টা করুন।'
      : 'Something went wrong. Check your connection and try again.';
}

class CustomerApiService {
  static final CustomerApiService instance = CustomerApiService._internal();
  CustomerApiService._internal();

  String get _baseUrl => AuthStorage.getServerUrl();

  Map<String, String> _headers({bool withAuth = true}) {
    final map = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (withAuth) {
      final token = AuthStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        map['Authorization'] = 'Bearer $token';
      }
    }
    return map;
  }

  Map<String, dynamic> _parse(http.Response res) {
    try {
      final body = jsonDecode(res.body);
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return body is Map<String, dynamic> ? body : {'data': body, 'success': true};
      }

      String? msg;
      String? code;

      if (body is Map) {
        if (body['error'] is Map) {
          msg = body['error']['message']?.toString();
          code = body['error']['code']?.toString();
        } else if (body['error'] is String) {
          msg = body['error'].toString();
        }
        msg ??= body['message']?.toString();
        code ??= body['code']?.toString();
      }

      msg ??= 'Request failed (${res.statusCode})';
      throw ApiException(msg, statusCode: res.statusCode, code: code);
    } on FormatException {
      // Non-JSON body (e.g. hosting provider's HTML error page when the server is down).
      throw ApiException('সার্ভারে সাময়িক সমস্যা হচ্ছে। কিছুক্ষণ পর আবার চেষ্টা করুন। (${res.statusCode})', statusCode: res.statusCode);
    }
  }

  // ── 1. Authentication & Registration ─────────────────────────────────────

  /// Extract NID details (OCR) like bKash / Nagad
  Future<Map<String, dynamic>> extractNid({
    Uint8List? nidFrontBytes,
    String? nidFrontPath,
    Uint8List? nidBackBytes,
    String? nidBackPath,
    String? name,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/extract-nid');
    final req = http.MultipartRequest('POST', uri);

    if (name != null && name.isNotEmpty) {
      req.fields['name'] = name.trim();
    }

    if (nidFrontBytes != null) {
      req.files.add(http.MultipartFile.fromBytes(
        'nidFrontImage',
        nidFrontBytes,
        filename: 'nid_front.jpg',
        contentType: MediaType('image', 'jpeg'),
      ));
    } else if (nidFrontPath != null && nidFrontPath.isNotEmpty) {
      req.files.add(await http.MultipartFile.fromPath('nidFrontImage', nidFrontPath));
    }

    if (nidBackBytes != null) {
      req.files.add(http.MultipartFile.fromBytes(
        'nidBackImage',
        nidBackBytes,
        filename: 'nid_back.jpg',
        contentType: MediaType('image', 'jpeg'),
      ));
    } else if (nidBackPath != null && nidBackPath.isNotEmpty) {
      req.files.add(await http.MultipartFile.fromPath('nidBackImage', nidBackPath));
    }

    final streamedRes = await req.send();
    final res = await http.Response.fromStream(streamedRes);
    return _parse(res);
  }

  /// Multi-step registration with NID Front & Back files and full KYC attributes
  Future<Map<String, dynamic>> register({
    required String name,
    required String email,
    required String phone,
    required String pin,
    String? nidNumber,
    String? nameBn,
    String? fatherName,
    String? motherName,
    String? dateOfBirth,
    String? address,
    String? gender,
    Uint8List? nidFrontBytes,
    String? nidFrontPath,
    Uint8List? nidBackBytes,
    String? nidBackPath,
  }) async {
    final uri = Uri.parse('$_baseUrl/auth/register');
    final req = http.MultipartRequest('POST', uri);

    req.fields['name'] = name.trim();
    req.fields['email'] = email.trim();
    req.fields['phone'] = phone.trim();
    req.fields['pin'] = pin.trim();

    if (nidNumber != null) req.fields['nidNumber'] = nidNumber.trim();
    if (nameBn != null) req.fields['nameBn'] = nameBn.trim();
    if (fatherName != null) req.fields['fatherName'] = fatherName.trim();
    if (motherName != null) req.fields['motherName'] = motherName.trim();
    if (dateOfBirth != null) req.fields['dateOfBirth'] = dateOfBirth.trim();
    if (address != null) req.fields['address'] = address.trim();
    if (gender != null) req.fields['gender'] = gender.trim();

    if (nidFrontBytes != null) {
      req.files.add(http.MultipartFile.fromBytes(
        'nidFrontImage',
        nidFrontBytes,
        filename: 'nid_front.jpg',
        contentType: MediaType('image', 'jpeg'),
      ));
    } else if (nidFrontPath != null && nidFrontPath.isNotEmpty) {
      req.files.add(await http.MultipartFile.fromPath('nidFrontImage', nidFrontPath));
    }

    if (nidBackBytes != null) {
      req.files.add(http.MultipartFile.fromBytes(
        'nidBackImage',
        nidBackBytes,
        filename: 'nid_back.jpg',
        contentType: MediaType('image', 'jpeg'),
      ));
    } else if (nidBackPath != null && nidBackPath.isNotEmpty) {
      req.files.add(await http.MultipartFile.fromPath('nidBackImage', nidBackPath));
    }

    final streamedRes = await req.send();
    final res = await http.Response.fromStream(streamedRes);
    return _parse(res);
  }

  Future<Map<String, dynamic>> verifyRegistration({
    required String registrationId,
    required String code,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/register/verify'),
      headers: _headers(withAuth: false),
      body: jsonEncode({'registrationId': registrationId, 'code': code}),
    );
    final data = _parse(res);
    final payload = data['data'] ?? data;
    if (payload['accessToken'] != null) {
      await AuthStorage.saveTokens(
        accessToken: payload['accessToken'],
        refreshToken: payload['refreshToken'] ?? '',
      );
      if (payload['user'] != null) {
        final u = payload['user'];
        await AuthStorage.saveUser(
          id: u['id'] ?? u['_id'] ?? '',
          name: u['name'] ?? '',
          email: u['email'] ?? '',
          phone: u['phone'] ?? '',
          kycStatus: u['kycStatus'] ?? 'VERIFIED',
        );
      }
    }
    return data;
  }

  Future<Map<String, dynamic>> resendRegistrationOtp({
    required String registrationId,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/register/resend'),
      headers: _headers(withAuth: false),
      body: jsonEncode({'registrationId': registrationId}),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> login({
    required String emailOrPhone,
    required String pin,
    String? deviceId,
    String? deviceName,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/login'),
      headers: _headers(withAuth: false),
      body: jsonEncode({
        'email': emailOrPhone.trim(),
        'pin': pin.trim(),
        'deviceId': deviceId ?? 'device-${DateTime.now().millisecondsSinceEpoch}',
        'deviceName': deviceName ?? 'Mobile App',
        'platform': kIsWeb ? 'WEB' : (Platform.isAndroid ? 'ANDROID' : (Platform.isIOS ? 'IOS' : 'OTHER')),
        'appVersion': '1.0.0',
      }),
    );
    final data = _parse(res);
    final payload = data['data'] ?? data;
    if (payload['accessToken'] != null) {
      await AuthStorage.saveTokens(
        accessToken: payload['accessToken'],
        refreshToken: payload['refreshToken'] ?? '',
      );
      if (payload['user'] != null) {
        final u = payload['user'];
        await AuthStorage.saveUser(
          id: u['id'] ?? u['_id'] ?? '',
          name: u['name'] ?? '',
          email: u['email'] ?? '',
          phone: u['phone'] ?? '',
          kycStatus: u['kycStatus'] ?? 'UNVERIFIED',
        );
      }
    }
    return data;
  }

  Future<Map<String, dynamic>> forgotPin({required String emailOrPhone}) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/forgot-pin'),
      headers: _headers(withAuth: false),
      body: jsonEncode({'email': emailOrPhone.trim()}),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> getPin() async {
    final res = await etagGet(
      Uri.parse('$_baseUrl/users/me/pin'),
      headers: _headers(),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> verifyForgotPin({
    required String verificationId,
    required String code,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/forgot-pin/verify'),
      headers: _headers(withAuth: false),
      body: jsonEncode({'verificationId': verificationId, 'code': code}),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> resetPin({
    required String resetToken,
    required String newPin,
    required String confirmPin,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/auth/reset-pin'),
      headers: _headers(withAuth: false),
      body: jsonEncode({
        'resetToken': resetToken,
        'newPin': newPin,
        'confirmPin': confirmPin,
      }),
    );
    return _parse(res);
  }

  // ── 2. Profile & KYC ─────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getMe() async {
    final res = await etagGet(
      Uri.parse('$_baseUrl/users/me'),
      headers: _headers(),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> updateMe({String? name, String? phone}) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (phone != null) body['phone'] = phone;

    final res = await http.patch(
      Uri.parse('$_baseUrl/users/me'),
      headers: _headers(),
      body: jsonEncode(body),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> changePin({
    required String currentPin,
    required String newPin,
    required String confirmPin,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/users/me/change-pin'),
      headers: _headers(),
      body: jsonEncode({
        'currentPin': currentPin,
        'newPin': newPin,
        'confirmPin': confirmPin,
      }),
    );
    return _parse(res);
  }

  // ── 3. Offers & Operators ────────────────────────────────────────────────

  /// Fetches ALL active drive offers by walking every page (backend caps
  /// each page at 100), so older offers never disappear from the app.
  Future<Map<String, dynamic>> getDriveOffers({String? operator, String? category}) async {
    const limit = 100;
    final allDocs = <dynamic>[];
    Map<String, dynamic> last = {};
    for (var page = 1; page <= 100; page++) {
      final params = <String, String>{'page': '$page', 'limit': '$limit'};
      if (operator != null && operator != 'ALL') {
        params['operator'] = operator;
        params['operatorId'] = operator;
      }
      if (category != null && category != 'ALL') params['category'] = category;

      final uri = Uri.parse('$_baseUrl/drive-offers').replace(queryParameters: params);
      final res = await etagGet(uri, headers: _headers());
      last = _parse(res);

      final data = last['data'];
      final List docs = data is List
          ? data
          : (data is Map && data['docs'] is List ? data['docs'] as List : const []);
      allDocs.addAll(docs);

      final total = data is Map && data['total'] is num ? (data['total'] as num).toInt() : null;
      if (data is List || docs.length < limit || (total != null && allDocs.length >= total)) break;
    }
    return {
      ...last,
      'data': {'total': allDocs.length, 'page': 1, 'limit': allDocs.length, 'docs': allDocs},
    };
  }

  Future<Map<String, dynamic>> getRegularOffers({String? operator, String? category}) async {
    final params = <String, String>{};
    if (operator != null && operator != 'ALL') {
      params['operator'] = operator;
      params['operatorId'] = operator;
    }
    if (category != null && category != 'ALL') params['category'] = category;

    final uri = Uri.parse('$_baseUrl/offers').replace(queryParameters: params.isEmpty ? null : params);
    final res = await etagGet(uri, headers: _headers());
    return _parse(res);
  }

  Future<Map<String, dynamic>> getOperators() async {
    final res = await etagGet(
      Uri.parse('$_baseUrl/operators'),
      headers: _headers(),
    );
    return _parse(res);
  }

  // ── 4. Orders ────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> createOrder({
    required String offerId,
    required String offerType, // "DRIVE" or "REGULAR" or "NORMAL"
    required String recipientPhone,
    required String pin,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/orders'),
      headers: _headers(),
      body: jsonEncode({
        'offerId': offerId,
        'offerType': offerType,
        'phone': recipientPhone.trim(),
        'pin': pin.trim(),
      }),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> createRecharge({
    required String operatorId,
    required String recipientPhone,
    required int amount,
    required String pin,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/orders/recharge'),
      headers: _headers(),
      body: jsonEncode({
        'operatorId': operatorId,
        'phone': recipientPhone.trim(),
        'amount': amount,
        'pin': pin.trim(),
      }),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> getOrders({int page = 1, int limit = 20}) async {
    final res = await etagGet(
      Uri.parse('$_baseUrl/orders?page=$page&limit=$limit'),
      headers: _headers(),
    );
    return _parse(res);
  }

  // ── 5. Wallet & Add Money (Top-Up) ───────────────────────────────────────

  Future<Map<String, dynamic>> getPaymentMethods() async {
    final res = await etagGet(
      Uri.parse('$_baseUrl/payment-methods'),
      headers: _headers(),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> getSettings() async {
    try {
      final res = await etagGet(
        Uri.parse('$_baseUrl/settings/public'),
        headers: _headers(withAuth: false),
      );
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return _parse(res);
      }
    } catch (_) {}

    final res = await etagGet(
      Uri.parse('$_baseUrl/settings'),
      headers: _headers(withAuth: false),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> createTopUp({
    required String provider, // "BKASH", "NAGAD", "ROCKET", "UPAY"
    required double amount,
    String? transactionId,
    String? senderPhone,
  }) async {
    final payload = <String, dynamic>{
      'provider': provider.toUpperCase(),
      'amount': amount,
    };
    if (transactionId != null && transactionId.trim().isNotEmpty) {
      payload['transactionId'] = transactionId.trim().toUpperCase();
    }
    if (senderPhone != null && senderPhone.trim().isNotEmpty) {
      payload['senderPhone'] = senderPhone.trim();
    }
    final res = await http.post(
      Uri.parse('$_baseUrl/wallet/topups'),
      headers: _headers(),
      body: jsonEncode(payload),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> verifyTopUp({
    required String topUpId,
    required String transactionId,
  }) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/wallet/topups/$topUpId/verify'),
      headers: _headers(),
      body: jsonEncode({'transactionId': transactionId.trim()}),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> getTopUps({int page = 1, int limit = 50}) async {
    final res = await etagGet(
      Uri.parse('$_baseUrl/wallet/topups?page=$page&limit=$limit'),
      headers: _headers(),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> getWalletTransactions({int page = 1, int limit = 20}) async {
    final res = await etagGet(
      Uri.parse('$_baseUrl/wallet/transactions?page=$page&limit=$limit'),
      headers: _headers(),
    );
    return _parse(res);
  }

  // ── 6. Notifications ─────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getNotifications() async {
    final res = await etagGet(
      Uri.parse('$_baseUrl/notifications'),
      headers: _headers(),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> markNotificationRead(String id) async {
    final res = await http.post(
      Uri.parse('$_baseUrl/notifications/$id/read'),
      headers: _headers(),
    );
    return _parse(res);
  }

  // ── 7. Prayer Times ──────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getPrayerTimes({String district = 'Dhaka', double? lat, double? lng}) async {
    final params = <String, String>{};
    if (district.isNotEmpty) params['district'] = district;
    if (lat != null) params['lat'] = lat.toString();
    if (lng != null) params['lng'] = lng.toString();

    final uri = Uri.parse('$_baseUrl/prayer-times').replace(queryParameters: params.isEmpty ? null : params);
    final res = await etagGet(uri, headers: _headers(withAuth: false));
    return _parse(res);
  }

  Future<Map<String, dynamic>> getPrayerDistricts() async {
    final res = await etagGet(
      Uri.parse('$_baseUrl/prayer-times/districts'),
      headers: _headers(withAuth: false),
    );
    return _parse(res);
  }

  // ── 8. Profile & Account ──────────────────────────────────────────────────

  Future<Map<String, dynamic>> updateProfile({required String name}) async {
    final res = await http.patch(
      Uri.parse('$_baseUrl/users/me'),
      headers: _headers(),
      body: jsonEncode({'name': name.trim()}),
    );
    return _parse(res);
  }

  Future<Map<String, dynamic>> uploadProfileImage({
    Uint8List? bytes,
    String? path,
  }) async {
    final uri = Uri.parse('$_baseUrl/users/me/profile-image');
    final req = http.MultipartRequest('POST', uri);
    final headers = _headers();
    headers.remove('Content-Type');
    req.headers.addAll(headers);

    if (bytes != null) {
      req.files.add(http.MultipartFile.fromBytes('profileImage', bytes, filename: 'profile.jpg'));
    } else if (path != null) {
      req.files.add(await http.MultipartFile.fromPath('profileImage', path));
    }
    final streamedRes = await req.send();
    final res = await http.Response.fromStream(streamedRes);
    return _parse(res);
  }
}
