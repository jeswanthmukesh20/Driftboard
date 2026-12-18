import 'dart:convert';

import 'package:driftboard/data.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

void main() {
  test(
    'Google enabled for localhost, private database rejects unsigned reads',
    () async {
      final project = await http.get(
        Uri.parse(
          'https://identitytoolkit.googleapis.com/v1/projects?key=${Cloud.key}',
        ),
      );
      expect(project.statusCode, 200);
      expect(
        jsonDecode(project.body)['authorizedDomains'],
        contains('localhost'),
      );
      final result = await http.get(
        Uri.parse('${Cloud.url}/private/${id()}.json'),
      );
      expect(result.statusCode, 401);
    },
    skip: !const bool.fromEnvironment('LIVE_FIREBASE'),
  );
}
