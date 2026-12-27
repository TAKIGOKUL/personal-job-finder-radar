import 'dart:js_interop';

/// The web app signs in through the page itself.
Future<void> signInOnDevice() async => throw UnsupportedError('Only in the Android app');

@JS('localStorage.getItem')
external JSString? _saved(JSString key);

/// What the earlier website kept in this browser, at the same address.
String? oldSiteData(String key) => _saved('jr.$key'.toJS)?.toDart;
