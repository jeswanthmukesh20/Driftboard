import 'dart:convert';

import 'package:driftboard/data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const client = {
    'apiKey': 'example',
    'databaseURL': 'https://demo-default-rtdb.firebaseio.com',
    'authDomain': 'demo.firebaseapp.com',
    'projectId': 'demo',
    'appId': 'demo-web',
    'serverClientId': 'demo-client',
  };
  tearDown(() => Cloud.settings = {});
  test('Loads a complete Firebase client configuration', () {
    Cloud.configure(jsonEncode(client));
    expect(Cloud.ready, isTrue);
    expect(Cloud.domain, client['authDomain']);
    expect(Cloud.url, client['databaseURL']);
  });
  test(
    'Rejects private fields and unrelated hosts before applying settings',
    () {
      for (final patch in [
        {'private_key': 'forbidden'},
        {'authDomain': 'example.org'},
        {'databaseURL': 'https://demo.firebaseio.com.example.org'},
        {'apiKey': ''},
      ]) {
        expect(
          () => Cloud.configure(jsonEncode({...client, ...patch})),
          throwsFormatException,
        );
        expect(Cloud.settings, isEmpty);
      }
    },
  );
}
