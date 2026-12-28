/// Outside the browser there is no web push: the Android app uses local notifications.
String webPushState() => 'unsupported';
Future<String> webAskPush() async => 'unsupported';
Future<String?> webSubscribe(String vapidKey) async => null;
Future<void> webShow(String title, String body, String key) async {}
void webOnTap(void Function(String key) onTap) {}
String? webLaunchJob() => null;
