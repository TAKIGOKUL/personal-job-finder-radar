import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'apply.dart';
import 'kit.dart';
import 'kit_pdf.dart';
import 'rules.dart';
import 'store.dart';

/// A new Gmail message on the web, from the account [from].
Uri gmailLink({required String from, required String to, required String subject, required String body}) {
  final q = {if (from.isNotEmpty) 'authuser': from, 'view': 'cm', 'fs': '1', 'tf': 'cm', if (to.isNotEmpty) 'to': to, 'su': subject, 'body': body};
  // Gmail reads a plus sign as a plus, so spaces are sent as %20.
  return Uri.parse('https://mail.google.com/mail/?${[for (final e in q.entries) '${e.key}=${Uri.encodeComponent(e.value)}'].join('&')}');
}

/// Opens a new message in Gmail from the email in your details. You press send there.
/// On the phone [files] are attached; websites can't attach files.
Future<bool> composeMail(Store store, {required String to, required String subject, required String body, List<(String, Uint8List)> files = const []}) async {
  final from = store.pf('email');
  if (!canFill) return launchUrl(gmailLink(from: from, to: to, subject: subject, body: body), mode: LaunchMode.externalApplication);
  final dir = Directory('${(await getTemporaryDirectory()).path}/mail');
  if (await dir.exists()) await dir.delete(recursive: true);
  await dir.create(recursive: true);
  final paths = [for (final (n, b) in files) (await File('${dir.path}/$n').writeAsBytes(b)).path];
  return await const MethodChannel('job_radar/install').invokeMethod<bool>('mail', {'from': from, 'to': to, 'subject': subject, 'body': body, 'files': paths}) ?? false;
}

/// The message for one job: your own style and best resume when they are imported, else your cover note and CV.
Future<bool> composeFor(Store store, Job j, [String description = '']) async {
  final kit = store.kit, d = kit?.write(j, description), cv = store.cvPath, asked = '${j.raw['apply_subject'] ?? ''}';
  final found = applyEmail('$description\n${j.details}');
  final files = <(String, Uint8List)>[];
  if (canFill && d != null) {
    files.add((kitFileName(kit!, cleanRole(j.title), 'Resume'), (await resumePdf(d.resume)).bytes));
  } else if (canFill && cv != null && await File(cv).exists()) {
    files.add((cv.split('/').last, await File(cv).readAsBytes()));
  }
  return composeMail(store,
      to: j.applyEmail.isNotEmpty ? j.applyEmail : found,
      subject: asked.isNotEmpty ? asked : d?.subject ?? 'Application for ${j.title}',
      body: d?.email ?? store.noteFor(j),
      files: files);
}
