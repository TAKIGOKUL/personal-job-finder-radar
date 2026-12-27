import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'apply.dart';
import 'kit.dart';
import 'kit_pdf.dart';
import 'job_card.dart';
import 'rules.dart';
import 'store.dart';
import 'theme.dart';

typedef MailFile = (String, Uint8List);

/// A new Gmail message on the web, from the account [from].
Uri gmailLink({required String from, required String to, required String subject, required String body}) {
  final q = {if (from.isNotEmpty) 'authuser': from, 'view': 'cm', 'fs': '1', 'tf': 'cm', if (to.isNotEmpty) 'to': to, 'su': subject, 'body': body};
  // Gmail reads a plus sign as a plus, so spaces are sent as %20.
  return Uri.parse('https://mail.google.com/mail/?${[for (final e in q.entries) '${e.key}=${Uri.encodeComponent(e.value)}'].join('&')}');
}

/// Opens a new message in Gmail from the email in your details. You press send there.
/// On the phone [files] are attached; websites can't attach files.
Future<bool> composeMail(Store store, {required String to, required String subject, required String body, List<MailFile> files = const []}) async {
  final from = store.pf('email');
  if (!canFill) return launchUrl(gmailLink(from: from, to: to, subject: subject, body: body), mode: LaunchMode.externalApplication);
  final dir = Directory('${(await getTemporaryDirectory()).path}/mail');
  if (await dir.exists()) await dir.delete(recursive: true);
  await dir.create(recursive: true);
  final paths = [for (final (n, b) in files) (await File('${dir.path}/$n').writeAsBytes(b)).path];
  return await const MethodChannel('job_radar/install').invokeMethod<bool>('mail', {'from': from, 'to': to, 'subject': subject, 'body': body, 'files': paths}) ?? false;
}

/// The message for one job: your own style and best resume when they are imported, else your cover note and CV.
Future<bool> composeFor(Store store, Job j, {String description = '', List<MailFile> extra = const []}) async {
  final kit = store.kit, d = kit?.write(j, description), cv = store.cvPath, asked = '${j.raw['apply_subject'] ?? ''}';
  final found = applyEmail('$description\n${j.details}');
  final files = <MailFile>[];
  if (canFill && d != null) {
    files.add((kitFileName(kit!, cleanRole(j.title), 'Resume'), (await resumePdf(d.resume)).bytes));
  } else if (canFill && cv != null && await File(cv).exists()) {
    files.add((cv.split('/').last, await File(cv).readAsBytes()));
  }
  return composeMail(store,
      to: j.applyEmail.isNotEmpty ? j.applyEmail : found,
      subject: asked.isNotEmpty ? asked : d?.subject ?? 'Application for ${j.title}',
      body: d?.email ?? store.noteFor(j),
      files: [...files, ...extra]);
}

/// Files you add to the email yourself: chips with a remove button, and Add files. Phone only.
class MoreFiles extends StatelessWidget {
  const MoreFiles({super.key, required this.files, required this.onChanged});
  final List<MailFile> files;
  final ValueChanged<List<MailFile>> onChanged;

  Future<void> _add(BuildContext context) async {
    try {
      final got = await FilePicker.pickFiles();
      if (got.isEmpty) return;
      final byName = {for (final f in files) f.$1: f};
      for (final f in got) {
        byName[f.name] = (f.name, await f.readAsBytes());
      }
      final all = byName.values.toList();
      // Gmail turns bigger attachments into Drive links.
      if (all.fold(0, (n, f) => n + f.$2.length) > 20 * 1024 * 1024) {
        if (context.mounted) toast(context, 'These files are over 20 MB together. Choose smaller ones.');
        return;
      }
      onChanged(all);
    } catch (e) {
      if (context.mounted) toast(context, 'Couldn’t add that file: $e');
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (final f in files)
          InputChip(
              backgroundColor: C.card,
              avatar: const Icon(Icons.attach_file_rounded, size: 16, color: C.dim),
              label: Text(cut(f.$1, 30)),
              deleteButtonTooltipMessage: 'Remove ${f.$1}',
              onDeleted: () => onChanged([for (final x in files) if (x.$1 != f.$1) x])),
        ActionChip(backgroundColor: C.card, avatar: const Icon(Icons.add_rounded, size: 18, color: C.accent), label: const Text('Add files'), onPressed: () => _add(context)),
      ]);
}

/// Buttons that stay at the bottom of the screen, above Android's own bar and the keyboard.
class BottomActions extends StatelessWidget {
  const BottomActions({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
        color: C.bg,
        child: SafeArea(
          top: false,
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 12), child: SizedBox(width: double.infinity, child: child))),
          ),
        ),
      );
}
