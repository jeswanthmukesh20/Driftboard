import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';

final _googleReady = GoogleSignIn.instance.initialize(
  serverClientId: Cloud.settings['serverClientId'],
);

Future<String> googleSession() async {
  if (!Platform.isIOS && !Platform.isAndroid) return _desktopSession();
  await _googleReady;
  final account = await GoogleSignIn.instance.authenticate();
  final token = account.authentication.idToken;
  if (token == null || token.isEmpty) {
    throw StateError('Google did not return an ID token');
  }
  return exchangeGoogleToken(token);
}

Future<String> exchangeGoogleToken(String token, {http.Client? client}) async {
  final transport = client ?? http.Client();
  try {
    final result = await transport
        .post(
          Uri.https(
            'identitytoolkit.googleapis.com',
            '/v1/accounts:signInWithIdp',
            {'key': Cloud.key},
          ),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'requestUri': 'https://${Cloud.domain}',
            'postBody': Uri(
              queryParameters: {'id_token': token, 'providerId': 'google.com'},
            ).query,
            'returnSecureToken': true,
          }),
        )
        .timeout(const Duration(seconds: 25));
    if (result.statusCode != 200) {
      throw StateError('Firebase rejected Google sign-in');
    }
    final refresh = jsonDecode(result.body)['refreshToken'];
    if (refresh is! String || refresh.isEmpty) {
      throw StateError('No Firebase session');
    }
    return jsonEncode({'refresh': refresh});
  } finally {
    if (client == null) transport.close();
  }
}

// Keep the browser credential on loopback. The one-time secret lives in the
// URL fragment and must be echoed in a same-origin POST, never in a query.
Future<String> _desktopSession() async {
  final script = await rootBundle.loadString('web/google.js');
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final origin = 'http://localhost:${server.port}';
  final secret = id() + id();
  final result = Completer<String>();
  server.listen((req) async {
    final out = req.response;
    out.headers.set('Cache-Control', 'no-store');
    out.headers.set('X-Frame-Options', 'DENY');
    out.headers.set('Referrer-Policy', 'no-referrer');
    if (req.headers.host != 'localhost') {
      out.statusCode = 403;
    } else if (req.method == 'GET' && req.uri.path == '/') {
      out.headers.contentType = ContentType.html;
      out.write(
        '''<!doctype html><meta name="viewport" content="width=device-width,initial-scale=1"><title>Driftboard</title>
 <style>body{background:#100e24;color:white;display:grid;place-items:center;min-height:90vh;font:17px system-ui;text-align:center}button{font:600 16px system-ui;padding:16px 32px;border:0;border-radius:40px;background:white;color:#17132b}p{color:#beb9dc}</style>
 <main><h1>Driftboard</h1><p id="status">Use your Google account to sync your devices.</p>
 <button id="sign">Continue with Google</button></main>
 <script>window.driftConfig=${jsonEncode(Cloud.settings).replaceAll('<', r'\u003c')};
 $script
 const nonce=location.hash.slice(1);
 history.replaceState(null,'','/');
 const button=document.querySelector('#sign'), msg=document.querySelector('#status');
 button.onclick=async()=>{
 button.disabled=true;
 try{
 const body=await window.driftGoogle();
 const response=await fetch('/finish',{method:'POST',headers:{'X-Drift':nonce},body});
 if(!response.ok)throw Error();
 button.remove(); msg.textContent='All set. Return to Driftboard.';
 }catch(e){button.disabled=false;msg.textContent='Could not complete sign-in. Allow pop-ups and try again.'}
 };
 </script>''',
      );
    } else if (req.method == 'POST' &&
        req.uri.path == '/finish' &&
        req.headers.value('Origin') == origin &&
        req.headers.value('X-Drift') == secret &&
        !result.isCompleted) {
      final data = await utf8.decoder.bind(req).join();
      out.write('OK');
      await out.close();
      if (!result.isCompleted) result.complete(data);
      return;
    } else {
      out.statusCode = 404;
    }
    await out.close();
  });
  try {
    if (!await launchUrl(
      Uri.parse('$origin/#$secret'),
      mode: LaunchMode.externalApplication,
    )) {
      throw Exception('Browser unavailable');
    }
    return await result.future.timeout(const Duration(minutes: 4));
  } finally {
    await server.close(force: true);
  }
}
