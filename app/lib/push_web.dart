import 'dart:js_interop';

/// Web push through web/push.js and the service worker (web/sw.js).
@JS('jrPush')
external _JrPush? get _push;

extension type _JrPush._(JSObject _) implements JSObject {
  external JSString state();
  external JSPromise<JSString> ask();
  external JSPromise<JSString?> subscribe(JSString vapidKey);
  external JSPromise<JSAny?> show(JSString title, JSString body, JSString key);
  external void onTap(JSFunction onTap);
}

/// default, granted or denied; ios-install on an iPhone or iPad until the app is on the Home Screen; unsupported in other browsers.
String webPushState() => _push?.state().toDart ?? 'unsupported';

/// Must be called straight from a tap: browsers only show the question then.
Future<String> webAskPush() async {
  final p = _push;
  if (p == null) return 'unsupported';
  return (await p.ask().toDart).toDart;
}

/// The browser's push subscription as JSON, made when needed. Null without permission.
Future<String?> webSubscribe(String vapidKey) async => (await _push?.subscribe(vapidKey.toJS).toDart)?.toDart;

Future<void> webShow(String title, String body, String key) async => await _push?.show(title.toJS, body.toJS, key.toJS).toDart;

void webOnTap(void Function(String key) onTap) => _push?.onTap(((JSString k) => onTap(k.toDart)).toJS);

/// The job of the alert that opened the app (sw.js opens the app with `?job=key`).
String? webLaunchJob() => Uri.base.queryParameters['job'];
