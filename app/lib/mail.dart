import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:enough_mail/enough_mail.dart' show MimeMessage;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

import 'mail_parse.dart';

const _days = 14, _max = 60;
// Same senders as the scraper's Gmail search, plus answers to applications.
const _query = 'in:inbox newer_than:${_days}d {from:indeed.com from:linkedin.com from:naukri.com from:wellfound.com from:internshala.com from:unstop.news from:instahyre.com '
    'from:foundit.in from:glassdoor.com subject:hiring subject:walk-in subject:interview subject:shortlisted subject:assessment subject:application}';

/// What one mailbox gave. [jobs] and [replies] are plain maps, so they can be stored.
typedef MailResult = ({List<Map<String, dynamic>> jobs, List<Map<String, dynamic>> replies, int read});

class MailError implements Exception {
  const MailError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Google Cloud has no client for this app yet.
class MailSetup extends MailError {
  const MailSetup() : super('Google Cloud needs a one-time setup for this app first.');
}

/// Google's permission screen closed without access: declined, or the address isn't a test user yet.
class MailBlocked extends MailError {
  const MailBlocked(this.email) : super('Google didn’t give access to this account.');
  final String email;
}

/// Google's own account picker and permission screen. The app never sees a password and stores no token.
class GoogleMail {
  static const _ch = MethodChannel('job_radar/install');

  /// The chosen account's address, or null when the picker was closed.
  static Future<String?> pick() => _ch.invokeMethod<String>('pickAccount');

  /// A short-lived, read-only token. With [ask] Google may show its permission screen; without it the call stays silent.
  static Future<String> token(String email, {bool ask = false, String? expired}) async {
    try {
      final t = await _ch.invokeMethod<String>('gmailToken', {'email': email, 'ask': ask, 'expired': expired});
      if (t != null) return t;
      if (ask) throw MailBlocked(email);
      throw const MailError('Google needs your permission again. Tap Reconnect.');
    } on PlatformException catch (e) {
      final m = '${e.message}';
      if (RegExp(r'^10:|\b10: |DEVELOPER_ERROR|UNREGISTERED|not registered', caseSensitive: false).hasMatch(m)) {
        throw const MailSetup();
      }
      if (m.startsWith('7:')) throw const MailError('Couldn’t reach Google. Check your connection.');
      throw MailError('Google sign-in didn’t work: $m');
    }
  }
}

Future<Map<String, dynamic>> _get(http.Client c, String token, String path) async {
  final r = await c.get(Uri.parse('https://gmail.googleapis.com/gmail/v1/users/me/$path'), headers: {'Authorization': 'Bearer $token'}).timeout(const Duration(seconds: 30));
  if (r.statusCode == 200) return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
  if (r.statusCode == 401) throw const _Expired();
  if (r.statusCode == 403 && r.body.contains('SERVICE_DISABLED')) throw const MailSetup();
  if (r.statusCode == 403) throw const MailError('Google didn’t allow reading this mailbox. Remove the account, add it again and tick the Gmail permission.');
  throw MailError('Gmail answered with an error (${r.statusCode}). Try again later.');
}

class _Expired implements Exception {
  const _Expired();
}

/// Reads recent job mail. The permission is read-only, so nothing can be sent, changed or deleted.
Future<MailResult> readMailbox(String email, {bool ask = false}) async {
  var token = await GoogleMail.token(email, ask: ask);
  try {
    try {
      return await _read(email, token);
    } on _Expired {
      token = await GoogleMail.token(email, ask: ask, expired: token);
      return await _read(email, token);
    }
  } on _Expired {
    throw const MailError('Google needs your permission again. Tap Reconnect.');
  } on TimeoutException {
    throw const MailError('Gmail took too long to answer. Try again.');
  } on SocketException {
    throw const MailError('Couldn’t reach Gmail. Check your connection.');
  } on http.ClientException {
    throw const MailError('Couldn’t reach Gmail. Check your connection.');
  }
}

Future<MailResult> _read(String email, String token) async {
  final c = http.Client();
  try {
    final list = await _get(c, token, 'messages?maxResults=$_max&q=${Uri.encodeQueryComponent(_query)}');
    final ids = [for (final m in (list['messages'] as List?) ?? const []) '${(m as Map)['id']}'];
    final raw = <String>[];
    for (var i = 0; i < ids.length; i += 6) {
      raw.addAll(await Future.wait([for (final id in ids.skip(i).take(6)) _get(c, token, 'messages/$id?format=raw').then((m) => '${m['raw']}')]));
    }
    return await compute(_parse, (email, raw));
  } finally {
    c.close();
  }
}

MailResult _parse((String, List<String>) input) => readMessages(input.$1, input.$2);

/// [raw] holds whole messages, base64url as Gmail sends them, newest first.
MailResult readMessages(String email, List<String> raw) {
  final jobs = <String, Map<String, dynamic>>{}, replies = <Map<String, dynamic>>[];
  for (final r in raw) {
    final m = MimeMessage.parseFromData(base64Url.decode(base64Url.normalize(r)));
    final date = m.decodeDate() ?? DateTime.now(), subject = m.decodeSubject() ?? '';
    final mail = jobsInEmail(m.decodeTextPlainPart() ?? '', date);
    for (final j in mail) {
      jobs.putIfAbsent('${j['apply_url']}', () => {...j, 'account': email});
    }
    if (mail.isEmpty && isReply(subject)) {
      final f = m.from?.firstOrNull;
      replies.add({
        'account': email, 'subject': subject, 'from': (f?.personalName?.isNotEmpty ?? false) ? f!.personalName : m.fromEmail ?? '',
        'date': date.toUtc().toIso8601String(), 'id': (m.getHeaderValue('message-id') ?? '').replaceAll(RegExp('[<>]'), ''),
      });
    }
  }
  return (jobs: jobs.values.toList(), replies: replies, read: raw.length);
}
