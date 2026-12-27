import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'apply_browser.dart';
import 'rules.dart';
import 'store.dart';
import 'theme.dart';

/// Sites where you are normally signed in already, in their app or your browser. Everything else opens inside the app, where forms can be filled.
final _signedInSites = RegExp(r'(^|\.)(linkedin\.com|indeed\.com|unstop\.com|foundit\.in|google\.com|naukri\.com|wellfound\.com|shine\.com|forms\.gle)$');
bool get canFill => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
bool opensInApp(Job j) => canFill && j.url != null && !_signedInSites.hasMatch(j.url!.host);

void toast(BuildContext context, String text, [VoidCallback? undo]) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), persist: false, duration: const Duration(seconds: 5), action: undo == null ? null : SnackBarAction(label: 'Undo', onPressed: undo)));
}

void copy(BuildContext context, String label, String value) {
  Clipboard.setData(ClipboardData(text: value));
  toast(context, '$label copied');
}

/// Opens the application, then asks how it went. Returns false when the user wants to stop.
Future<bool> applyTo(BuildContext context, Store store, Job j, {String? progress}) async {
  var opened = true;
  if (j.url != null) {
    if (opensInApp(j)) {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ApplyBrowser(store: store, job: j)));
    } else {
      opened = await launchUrl(j.url!, mode: LaunchMode.externalApplication);
    }
  } else if (j.applyEmail.isNotEmpty) {
    final subject = '${j.raw['apply_subject'] ?? ''}';
    String q(String s) => Uri.encodeComponent(s);
    opened = await launchUrl(Uri.parse('mailto:${j.applyEmail}?subject=${q(subject.isEmpty ? 'Application for ${j.title}' : subject)}&body=${q(store.noteFor(j))}'));
  } else {
    opened = false;
  }
  if (!context.mounted) return false;
  if (!opened) toast(context, 'Couldn’t open this listing. Its link may be missing.');
  final r = await showModalBottomSheet<String>(context: context, isScrollControlled: true, builder: (_) => _AfterApply(store: store, job: j, progress: progress));
  if (!context.mounted) return false;
  switch (r) {
    case 'applied':
      toast(context, 'Marked “${j.title}” as applied', store.mark(j, {'applied': true}));
    case 'later':
      store.mark(j, {'saved': true});
      toast(context, 'Kept in your queue');
    case 'delete':
      toast(context, 'Deleted “${j.title}”', store.mark(j, {'deleted': true, 'saved': false}));
    default:
      return false;
  }
  return true;
}

/// Goes through the queue one job at a time.
Future<void> applyQueue(BuildContext context, Store store) async {
  final list = store.queue;
  for (final (i, j) in list.indexed) {
    if (!context.mounted || !await applyTo(context, store, j, progress: '${i + 1} of ${list.length}')) return;
  }
}

class _AfterApply extends StatelessWidget {
  const _AfterApply({required this.store, required this.job, this.progress});
  final Store store;
  final Job job;
  final String? progress;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (progress != null) Text('Queue: $progress', style: context.t.bodySmall),
            Text('Did you apply?', style: context.t.headlineSmall),
            const SizedBox(height: 6),
            Text('${job.title}, ${job.company}', style: context.t.bodySmall),
            const SizedBox(height: 16),
            CopyKit(store: store, job: job),
            const SizedBox(height: 20),
            FilledButton(onPressed: () => Navigator.pop(context, 'applied'), child: const Text('Yes, I applied')),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context, 'later'), child: const Text('Later'))),
              const SizedBox(width: 10),
              Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(context, 'delete'), child: const Text('Not for me'))),
            ]),
          ]),
        ),
      );
}

/// One tap copies a saved detail, for sites the app can't fill in.
class CopyKit extends StatelessWidget {
  const CopyKit({super.key, required this.store, required this.job});
  final Store store;
  final Job job;
  @override
  Widget build(BuildContext context) {
    final items = [for (final (k, label) in profileFields) if (store.pf(k).isNotEmpty) (label.replaceAll(' link', ''), store.pf(k))];
    if (items.isEmpty) return Text('Add your details under Me to copy them here in one tap.', style: context.t.bodySmall);
    return Wrap(spacing: 8, runSpacing: 8, children: [
      ActionChip(avatar: const Icon(Icons.copy_rounded, size: 16, color: C.accent), backgroundColor: C.raised, label: const Text('Cover note'), onPressed: () => copy(context, 'Cover note', store.noteFor(job))),
      for (final (l, v) in items) ActionChip(backgroundColor: C.raised, label: Text(l), onPressed: () => copy(context, l, v)),
    ]);
  }
}
