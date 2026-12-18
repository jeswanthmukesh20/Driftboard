import 'dart:convert';

import 'package:driftboard/google_native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';

void main() {
  test('Exchange Google ID token over HTTPS with Firebase and retain only session refresh', () async {
    final client = MockClient((request) async {
      expect(request.url.scheme, 'https');
      expect(request.url.host, 'identitytoolkit.googleapis.com');
      expect(request.url.path, '/v1/accounts:signInWithIdp');
      final body = jsonDecode(request.body);
      expect(Uri.splitQueryString(body['postBody']), {
        'id_token': 'fake+google/token',
        'providerId': 'google.com',
      });
      expect(body['requestUri'], 'https://demo-driftboard.firebaseapp.com');
      expect(body['returnSecureToken'], true);
      return Response('{"refreshToken":"session","idToken":"ignored"}', 200);
    });
    expect(
      jsonDecode(
        await exchangeGoogleToken('fake+google/token', client: client),
      ),
      {'refresh': 'session'},
    );
  });
  test(
    'Reject invalid Google responses without returning credentials',
    () async {
      for (final code in [400, 200]) {
        await expectLater(
          exchangeGoogleToken(
            'fake',
            client: MockClient((_) async => Response('{}', code)),
          ),
          throwsStateError,
        );
      }
    },
  );
}
