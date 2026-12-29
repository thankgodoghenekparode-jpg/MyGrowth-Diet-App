import 'dart:js_interop';

@JS('myGrowthWebPush.isSupported')
external JSBoolean _isSupported();

@JS('myGrowthWebPush.subscribe')
external JSPromise<JSString> _subscribe(JSString publicKey);

@JS('myGrowthWebPush.unsubscribe')
external JSPromise<JSBoolean> _unsubscribe();

bool get supported => _isSupported().toDart;

Future<String?> subscribe(String publicKey) async {
  final subscription = (await _subscribe(publicKey.toJS).toDart).toDart;
  return subscription.isEmpty ? null : subscription;
}

Future<void> unsubscribe() async {
  await _unsubscribe().toDart;
}
