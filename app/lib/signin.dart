import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

const _ch = MethodChannel('job_radar/install');

HttpServer? _open;

/// Google sign-in for sync. The browser returns to a short-lived address on this phone (RFC 8252), which Supabase
/// accepts without extra settings. The code it carries is useless without the verifier kept in this app (PKCE).
Future<void> signInOnDevice() async {
  await _open?.close(force: true); // an earlier try that was left unfinished
  final server = _open = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  try {
    final auth = Supabase.instance.client.auth;
    final res = await auth.getOAuthSignInUrl(provider: OAuthProvider.google, redirectTo: 'http://127.0.0.1:${server.port}/signin', queryParams: {'prompt': 'select_account'});
    if (!await launchUrl(Uri.parse(res.url), mode: LaunchMode.inAppBrowserView)) throw Exception('no browser could be opened');
    final code = await waitForCode(server).timeout(const Duration(minutes: 5));
    if (code == null) return; // replaced by a newer try
    // Android cuts an app's network while it sits behind the browser, so come to the front first.
    await _ch.invokeMethod('front');
    for (var i = 0; ; i++) {
      await Future<void>.delayed(Duration(milliseconds: 400 + 600 * i));
      try {
        await auth.exchangeCodeForSession(code);
        return;
      } on AuthRetryableFetchException {
        if (i == 5) throw Exception('the connection dropped. Try again.');
      }
    }
  } on TimeoutException {
    throw Exception('it took too long. Try again.');
  } finally {
    await server.close(force: true);
    if (_open == server) _open = null;
  }
}

/// Answers the browser and gives the sign-in code. Null when the server closes first.
Future<String?> waitForCode(HttpServer server) async {
  await for (final r in server) {
    final q = r.uri.queryParameters, code = q['code'], ours = r.uri.path == '/signin' && (code != null || q['error'] != null);
    r.response
      ..statusCode = ours ? 200 : 404
      ..headers.contentType = ContentType.html
      ..write(ours
          ? '<!doctype html><meta name="viewport" content="width=device-width"><title>Job Radar</title><body style="background:#0A0B0F;color:#fff;font:18px sans-serif;padding:48px 24px"><p>${code != null ? 'You’re signed in.' : 'Sign-in was cancelled.'}</p><p><a style="color:#B4BEFF" href="jobradar://open">Return to Job Radar</a></p>'
          : '');
    await r.response.close();
    if (!ours) continue;
    if (code == null) throw Exception(q['error_description'] ?? 'Google didn’t finish it');
    return code;
  }
  return null;
}

/// Only browsers have data from the earlier website.
String? oldSiteData(String key) => null;
