import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// The ANGAZA server (the API on Render). The phone only ever talks to this address;
/// the database password stays on the server.
const String baseUrl = 'https://angaza-2.onrender.com';

/// Render's free server sleeps after 15 minutes without use and takes up to about a minute to wake,
/// so requests are allowed plenty of time.
const Duration _timeout = Duration(seconds: 120);

/// A problem the teacher should see, in plain words.
class ApiException implements Exception {
  ApiException(this.message, {this.signedOut = false});
  final String message;
  final bool signedOut; // true when the sign-in expired and the teacher must sign in again
  @override
  String toString() => message;
}

/// The signed-in user, as the server describes them.
class AppUser {
  AppUser(this.username, this.fullName, this.role, this.schoolId, this.classId);
  final String username;
  final String fullName;
  final String role;
  final String schoolId;
  final String classId;

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        j['username'] ?? '',
        j['full_name'] ?? '',
        j['role'] ?? '',
        j['school_id'] ?? '',
        j['class_id'] ?? '',
      );

  Map<String, dynamic> toJson() => {
        'username': username,
        'full_name': fullName,
        'role': role,
        'school_id': schoolId,
        'class_id': classId,
      };
}

class Api {
  // ---------------------------------------------------------------- sign-in state
  static Future<String?> _token() async => (await SharedPreferences.getInstance()).getString('token');

  /// The user saved on this phone, or null if nobody is signed in (or the 7-day sign-in has expired).
  static Future<AppUser?> savedUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      final user = prefs.getString('user');
      final expires = DateTime.tryParse(prefs.getString('token_expires') ?? '');
      if (token == null || user == null || expires == null || DateTime.now().isAfter(expires)) return null;
      return AppUser.fromJson(jsonDecode(user) as Map<String, dynamic>);
    } on FormatException {
      return null; // damaged saved data -> simply sign in again
    }
  }

  static Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('user');
    await prefs.remove('token_expires');
    await prefs.remove('class_cache');
    // attendance and registrations waiting to sync are kept, so nothing is lost
  }

  static Future<AppUser> login(String username, String password) async {
    final r = await _send('POST', '/login', body: {'username': username, 'password': password}, auth: false);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', r['token'] as String);
    await prefs.setString('user', jsonEncode(r['user']));
    final days = (r['expires_days'] as num?)?.toInt() ?? 7;
    // expire a little early so the phone never sends a token the server has just rejected
    await prefs.setString('token_expires', DateTime.now().add(Duration(days: days, hours: -1)).toIso8601String());
    return AppUser.fromJson(r['user'] as Map<String, dynamic>);
  }

  // ---------------------------------------------------------------- reading
  /// The teacher's learners. Saved on the phone so the list still opens without internet.
  static Future<List<Map<String, dynamic>>> classList() async {
    final r = await _send('GET', '/class');
    final list = (r['learners'] as List).cast<Map<String, dynamic>>();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('class_cache', jsonEncode({'updated': r['updated'], 'learners': list}));
    return list;
  }

  /// The last class list downloaded, and when (for offline use).
  static Future<(List<Map<String, dynamic>>, String?)> cachedClass() async {
    final s = (await SharedPreferences.getInstance()).getString('class_cache');
    if (s == null) return (<Map<String, dynamic>>[], null);
    final j = jsonDecode(s) as Map<String, dynamic>;
    return ((j['learners'] as List).cast<Map<String, dynamic>>(), j['updated'] as String?);
  }

  /// One learner: risk, three reasons (SHAP), context and the action plan.
  static Future<Map<String, dynamic>> learner(String id) => _send('GET', '/learner/${Uri.encodeComponent(id)}');

  // ---------------------------------------------------------------- sending
  static Future<Map<String, dynamic>> sendAttendance(List<Map<String, dynamic>> days) =>
      _send('POST', '/attendance', body: {'days': days});

  static Future<Map<String, dynamic>> sendLearners(List<Map<String, dynamic>> learners) =>
      _send('POST', '/learners', body: {'learners': learners});

  static Future<void> setAction(String learnerId, String code, String status) =>
      _send('POST', '/actions', body: {'learner_id': learnerId, 'action_code': code, 'status': status});

  static Future<void> recordOutcome(String learnerId, String term, String outcome) =>
      _send('POST', '/outcomes', body: {'learner_id': learnerId, 'term': term, 'outcome': outcome});

  // ---------------------------------------------------------------- the actual request
  static Future<Map<String, dynamic>> _send(String method, String path,
      {Map<String, dynamic>? body, bool auth = true}) async {
    final headers = {'Content-Type': 'application/json'};
    if (auth) {
      final t = await _token();
      if (t == null) throw ApiException('Please sign in again.', signedOut: true);
      headers['Authorization'] = 'Bearer $t';
    }
    final uri = Uri.parse('$baseUrl$path');
    http.Response res;
    try {
      res = await (method == 'GET'
              ? http.get(uri, headers: headers)
              : http.post(uri, headers: headers, body: jsonEncode(body ?? {})))
          .timeout(_timeout);
    } on TimeoutException {
      throw ApiException('The ANGAZA server did not answer in time. Check the internet and try again.');
    } on SocketException {
      throw ApiException('No internet connection. Your work is saved on this phone and will sync later.');
    } on http.ClientException {
      throw ApiException('Could not reach the ANGAZA server. Check the internet and try again.');
    }
    Map<String, dynamic> data = {};
    try {
      final d = jsonDecode(utf8.decode(res.bodyBytes));
      if (d is Map<String, dynamic>) data = d;
    } catch (_) {}
    if (res.statusCode == 200) return data;
    final detail = data['detail'] is String ? data['detail'] as String : null;
    if (res.statusCode == 401) {
      if (auth) await signOut();
      throw ApiException(detail ?? 'Please sign in again.', signedOut: auth);
    }
    if (res.statusCode == 403) throw ApiException(detail ?? 'You do not have access to this.');
    if (res.statusCode >= 500) throw ApiException('The ANGAZA server had a problem (${res.statusCode}). Please try again.');
    throw ApiException(detail ?? 'Something went wrong (${res.statusCode}).');
  }
}

/// School term label for outcomes, e.g. 2027-T1 (Uganda: T1 Feb–Apr, T2 May–Aug, T3 Sep–Dec).
String currentTerm() {
  final n = DateTime.now();
  final t = n.month <= 4 ? 1 : (n.month <= 8 ? 2 : 3);
  return '${n.year}-T$t';
}
