import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_web_auth_2/flutter_web_auth_2.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

typedef Data = Map<String, dynamic>;
const host = 'ui.yackorder.org';
const scheme = 'org.yackorder.toyo';
const api = '/api/v1/mobile';

class Problem implements Exception {
  final String message;
  final int status;
  Problem(this.message, [this.status = 0]);
  @override
  String toString() => message;
}

String _random() {
  final rng = Random.secure();
  return base64Url
      .encode(List.generate(32, (_) => rng.nextInt(256)))
      .replaceAll('=', '');
}

Future<void> openSite(String path) async {
  if (!path.startsWith('/') || path.startsWith('//') || path.contains('\\')) {
    throw Problem('Invalid TOYO page.');
  }
  final uri = Uri.https(host, '/').resolve(path);
  if (uri.origin != 'https://$host' ||
      !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
    throw Problem('Could not open TOYO.');
  }
}

class Toyo {
  final http.Client httpClient;
  final FlutterSecureStorage vault;
  Toyo({http.Client? client, this.vault = const FlutterSecureStorage()})
    : httpClient = client ?? http.Client();
  String? member;
  String? guest;
  String? receipt;
  Data? account;
  bool get signedIn => member != null;
  String get identity => member ?? guest!;
  Future<void> restore() async {
    member = await vault.read(key: 'session');
    guest = await vault.read(key: 'guest');
    if (member == null && guest == null) {
      guest = _random();
      await vault.write(key: 'guest', value: guest);
    }
    receipt = await vault.read(
      key: 'receipt:${sha256.convert(utf8.encode(identity)).toString()}',
    );
  }

  Future<Data> request(
    String path, {
    Data? body,
    String? verb,
    String? token,
  }) async {
    final uri = Uri.https(host, '$api/$path');
    final req = http.Request(verb ?? (body == null ? 'GET' : 'POST'), uri)
      ..followRedirects = false;
    if (token != null || member != null) {
      req.headers['Authorization'] = 'Bearer ${token ?? member}';
    } else if (guest != null) {
      req.headers['Authorization'] = 'Guest $guest';
    }
    req.headers['Accept'] = 'application/json';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.bodyBytes = utf8.encode(jsonEncode(body));
    }
    try {
      final res = await http.Response.fromStream(
        await httpClient.send(req).timeout(const Duration(seconds: 25)),
      ).timeout(const Duration(seconds: 25));
      if (res.statusCode == 401) {
        throw Problem('Your session ended. Sign in again to continue.', 401);
      }
      if (res.statusCode == 429) {
        throw Problem('Too many attempts. Please wait and try again.', 429);
      }
      if (res.statusCode >= 500) {
        throw Problem(
          'TOYO is temporarily unavailable. Try again shortly.',
          res.statusCode,
        );
      }
      final payload = jsonDecode(utf8.decode(res.bodyBytes)) as Data;
      if (res.statusCode >= 400) {
        throw Problem(
          payload['message'] ??
              payload['error'] ??
              'Check your details and retry.',
          res.statusCode,
        );
      }
      return payload;
    } on Problem {
      rethrow;
    } catch (_) {
      throw Problem(
        'Could not reach TOYO. Check your connection and try again.',
      );
    }
  }

  Future<void> authenticate() async {
    final verifier = _random(), state = _random();
    final challenge = sha256.convert(utf8.encode(verifier)).toString();
    final url = Uri.https(host, '/mobile/connect', {
      'challenge': challenge,
      'state': state,
    });
    final response = Uri.parse(
      await FlutterWebAuth2.authenticate(
        url: url.toString(),
        callbackUrlScheme: scheme,
        options: const FlutterWebAuth2Options(preferEphemeral: true),
      ),
    );
    final params = response.queryParameters;
    if (response.scheme != scheme ||
        response.host != 'session' ||
        params['state'] != state ||
        params['code'] == null) {
      throw Problem('Sign-in did not finish. Try again.');
    }
    final result = await request(
      'exchange',
      body: {'code': params['code'], 'verifier': verifier, 'state': state},
    );
    final session = result['token'] as String;
    final pending = receipt;
    await vault.write(key: 'session', value: session);
    member = session;
    account = null;
    if (guest != null && pending != null) await remember(pending);
    guest = null;
    await vault.delete(key: 'guest');
  }

  Future<void> remember(String id) async {
    receipt = id;
    await vault.write(
      key: 'receipt:${sha256.convert(utf8.encode(identity)).toString()}',
      value: id,
    );
  }

  Future<void> signOut() async {
    try {
      await request('logout', body: {});
    } catch (_) {
      // Expiry or an offline phone must still allow private state to be cleared.
      // A remote session can be ended under Profile > Security on TOYO.
    }
    await vault.deleteAll();
    member = null;
    guest = null;
    account = null;
    receipt = null;
    await restore();
  }

  Future<void> reload() async {
    account = await request('account');
  }

  Future<void> save(String name, Data preferences) async {
    if (name != account?['user']['name']) {
      await request('profile', verb: 'PATCH', body: {'name': name});
    }
    await request('preferences', verb: 'PATCH', body: preferences);
    await reload();
  }
}

class Submission {
  final List<String> urls;
  final String notes;
  final String? recipient;
  String? _key;
  String? _fingerprint;
  Submission(this.urls, this.notes, this.recipient);
  static List<String> parse(String raw) {
    final list = const LineSplitter()
        .convert(raw)
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (list.isEmpty || list.length > 50) {
      throw Problem('Enter 1 to 50 links, one per line.');
    }
    for (final (i, value) in list.indexed) {
      final u = Uri.tryParse(value);
      if (u == null ||
          !['https', 'http'].contains(u.scheme) ||
          u.host.isEmpty ||
          u.userInfo.isNotEmpty ||
          value.length > 4096 ||
          RegExp(r'\s').hasMatch(value)) {
        throw Problem('Check link ${i + 1}. Paste the complete web address.');
      }
    }
    return list;
  }

  Data body(String owner, {String? termsVersion}) {
    final input = {
      'urls': urls,
      'notes': notes,
      if (recipient != null)
        'recipient': {'kind': 'email', 'identifier': recipient},
    };
    final fingerprint = sha256
        .convert(utf8.encode(jsonEncode([owner, input])))
        .toString();
    if (fingerprint != _fingerprint) {
      _key = const Uuid().v4();
      _fingerprint = fingerprint;
    }
    return {...input, 'requestKey': _key, 'termsVersion': ?termsVersion};
  }
}
