import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:enough_mail/enough_mail.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'mail_parse.dart';

const appPasswordUrl = 'https://myaccount.google.com/apppasswords';
const _days = 14, _max = 60;
// Same senders as the scraper's Gmail search, plus answers to applications.
const _query = 'newer_than:${_days}d {from:indeed.com from:linkedin.com from:naukri.com from:wellfound.com from:internshala.com from:unstop.news from:instahyre.com '
    'from:foundit.in from:glassdoor.com subject:hiring subject:walk-in subject:interview subject:shortlisted subject:assessment subject:application}';

/// What one mailbox gave. [jobs] and [replies] are plain maps, so they can be stored.
typedef MailResult = ({List<Map<String, dynamic>> jobs, List<Map<String, dynamic>> replies, int read});

class MailError implements Exception {
  const MailError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// App passwords, encrypted by Android's keystore. They never leave the device except to sign in to Gmail.
class MailVault {
  static const _s = FlutterSecureStorage();
  static Future<void> save(String email, String password) => _s.write(key: 'mail.$email', value: password);
  static Future<String?> read(String email) => _s.read(key: 'mail.$email');
  static Future<void> remove(String email) => _s.delete(key: 'mail.$email');
}

/// Signs in to Gmail over an encrypted connection, opens the inbox read-only and reads recent job mail.
/// With [verifyOnly] it stops after signing in.
Future<MailResult> readMailbox(String email, String password, {bool verifyOnly = false}) => Isolate.run(() => _read(email, password, verifyOnly));

Future<MailResult> _read(String email, String password, bool verifyOnly) async {
  final c = ImapClient(isLogEnabled: false);
  try {
    await c.connectToServer('imap.gmail.com', 993, isSecure: true).timeout(const Duration(seconds: 20));
    try {
      await c.login(email, password).timeout(const Duration(seconds: 20));
    } on ImapException {
      throw const MailError('Gmail didn’t accept this address and app password. Check both, and that 2-Step Verification is on.');
    }
    // EXAMINE is read-only: nothing is marked as read, moved or deleted.
    final box = await c.examineMailbox(Mailbox(encodedName: 'INBOX', encodedPath: 'INBOX', flags: const [], pathSeparator: '/'));
    const empty = (jobs: <Map<String, dynamic>>[], replies: <Map<String, dynamic>>[], read: 0);
    if (verifyOnly || box.messagesExists == 0) return empty;
    final found = await c.searchMessages(searchCriteria: 'X-GM-RAW "$_query"', responseTimeout: const Duration(seconds: 30));
    final ids = found.matchingSequence?.toList() ?? const <int>[];
    if (ids.isEmpty) return empty;
    final jobs = <String, Map<String, dynamic>>{}, replies = <Map<String, dynamic>>[];
    final last = ids.length > _max ? ids.sublist(ids.length - _max) : ids;
    for (var i = 0; i < last.length; i += 10) {
      final part = MessageSequence.fromIds(last.sublist(i, i + 10 > last.length ? last.length : i + 10));
      final got = await c.fetchMessages(part, 'BODY.PEEK[]', responseTimeout: const Duration(seconds: 60));
      for (final m in got.messages) {
        final date = m.decodeDate() ?? DateTime.now(), subject = m.decodeSubject() ?? '';
        final mail = jobsInEmail(m.decodeTextPlainPart() ?? '', date);
        for (final j in mail) {
          jobs['${j['apply_url']}'] = {...j, 'account': email};
        }
        if (mail.isEmpty && isReply(subject)) {
          final f = m.from?.firstOrNull;
          replies.add({
            'account': email, 'subject': subject, 'from': (f?.personalName?.isNotEmpty ?? false) ? f!.personalName : m.fromEmail ?? '',
            'date': date.toUtc().toIso8601String(), 'id': (m.getHeaderValue('message-id') ?? '').replaceAll(RegExp('[<>]'), ''),
          });
        }
      }
    }
    return (jobs: jobs.values.toList(), replies: replies.reversed.toList(), read: last.length);
  } on MailError {
    rethrow;
  } on TimeoutException {
    throw const MailError('Gmail took too long to answer. Try again.');
  } on SocketException {
    throw const MailError('Couldn’t reach Gmail. Check your connection.');
  } on ImapException catch (e) {
    throw MailError('Gmail reported a problem: ${e.message}');
  } finally {
    unawaited(c.disconnect().catchError((_) {}));
  }
}
