import 'dart:js_interop';

@JS('driftGoogle')
external JSPromise<JSString> _signIn();
Future<String> googleSession() async => (await _signIn().toDart).toDart;
