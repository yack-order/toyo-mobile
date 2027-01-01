import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:toyo/main.dart';
import 'package:toyo/toyo.dart';

class Guest extends Toyo {
  Guest()
    : super(
        client: MockClient((req) async {
          expect(req.url.path, endsWith('/terms'));
          return http.Response(jsonEncode({'version': '1'}), 200);
        }),
      );
  @override
  Future<void> restore() async {
    guest = 'guest-for-test';
  }
}

void main() {
  test('preserves parameters and supports up to 50 complete links', () {
    const link = 'https://yoto.io/Ab123?a=B&c=42';
    expect(Submission.parse('  $link\n\n$link '), [link, link]);
    expect(Submission.parse(List.filled(50, link).join('\n')).length, 50);
    for (final bad in [
      '',
      List.filled(51, link).join('\n'),
      'https://user:pass@host',
      'x',
      'file:///tmp/doc',
    ]) {
      expect(() => Submission.parse(bad), throwsA(isA<Problem>()));
    }
  });
  test('reuse a request key only for the same identity and input', () {
    final attempt = Submission(['https://yoto.io/ABcd1'], '', null);
    final id = attempt.body('guest')['requestKey'];
    expect(attempt.body('guest')['requestKey'], id);
    expect(attempt.body('member')['requestKey'], isNot(id));
  });
  testWidgets('guest can see the form and keep the draft across tabs', (
    tester,
  ) async {
    await tester.pumpWidget(ToyoApp(api: Guest()));
    await tester.pumpAndSettle();
    expect(find.text('Submit links'), findsWidgets);
    await tester.enterText(
      find.byType(TextField).first,
      'https://yoto.io/Ab123',
    );
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Create account'), findsOneWidget);
    await tester.tap(find.text('Submit Links'));
    await tester.pumpAndSettle();
    expect(find.text('https://yoto.io/Ab123'), findsOneWidget);
  });

  test(
    'sends opaque credentials over TLS and preserves input on a failed request',
    () async {
      const demo = 'https://yoto.io/Ab123?foo=123&bar=7';
      final client = MockClient((req) async {
        expect(req.url.scheme, 'https');
        expect(req.url.host, host);
        expect(req.headers['Authorization'], 'Guest mobile-test');
        expect(req.method, 'POST');
        expect(req.followRedirects, isFalse);
        expect(jsonDecode(req.body)['urls'], [demo]);
        return http.Response('Unavailable', 503);
      });
      final service = Toyo(client: client)..guest = 'mobile-test';
      final payload = Submission(
        [demo],
        'note',
        null,
      ).body(service.identity, termsVersion: 'v1');
      await expectLater(
        service.request('submissions', body: payload),
        throwsA(isA<Problem>().having((e) => e.status, 'status', 503)),
      );
      expect(payload['urls'], [demo]);
    },
  );

  test('delegated credit uses the explicit email recipient only', () {
    const email = 'friend@example.test';
    final payload = Submission(
      ['https://yoto.io/Ab123'],
      '',
      email,
    ).body('member');
    expect(payload['recipient'], {'kind': 'email', 'identifier': email});
    expect(payload.containsKey('termsVersion'), isFalse);
    expect(payload.containsKey('email'), isFalse);
  });

  test('refuses network-path references and off-site account links', () async {
    for (final path in [
      '//other.example/profile',
      'https://other.example/profile',
      '/\\evil.invalid',
    ]) {
      await expectLater(openSite(path), throwsA(isA<Problem>()));
    }
  });
}
