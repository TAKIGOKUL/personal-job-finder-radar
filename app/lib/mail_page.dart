import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'apply.dart';
import 'job_card.dart';
import 'mail.dart';
import 'store.dart';
import 'theme.dart';

void openMail(BuildContext context, Store store) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ListenableBuilder(listenable: store, builder: (_, _) => MailPage(store: store))));

class MailPage extends StatelessWidget {
  const MailPage({super.key, required this.store});
  final Store store;

  Future<void> _add(BuildContext context, [String? known]) async {
    try {
      final email = known ?? await GoogleMail.pick();
      if (email == null) return;
      final n = await store.addMail(email);
      if (context.mounted) toast(context, 'Connected $email. ${plural(n, 'job')} found.');
    } on MailBlocked catch (e) {
      if (context.mounted) await _blocked(context, e.email);
    } on MailSetup {
      if (context.mounted) await _setup(context);
    } catch (e) {
      if (context.mounted) toast(context, e is MailError ? e.message : 'Couldn’t add this account: $e');
    }
  }

  Future<void> _blocked(BuildContext context, String email) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Google didn’t give access', style: context.t.headlineSmall),
                const SizedBox(height: 8),
                Text('Did it say the app hasn’t completed verification? Then add $email as a test user: open the page, choose Add users under Test users, paste the address and save. Then add the account here again.', style: context.t.bodyMedium),
                const SizedBox(height: 16),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton(onPressed: () => launchUrl(Uri.parse('https://console.cloud.google.com/auth/audience'), mode: LaunchMode.externalApplication), child: const Text('Open page')),
                  OutlinedButton(onPressed: () => copy(context, 'Address', email), child: const Text('Copy address')),
                ]),
                const SizedBox(height: 16),
                Text('If Google says “Google hasn’t verified this app”, tap Continue. It is your own app. Keep the Gmail permission ticked.', style: context.t.bodySmall),
              ]),
            ),
          ));

  Future<void> _setup(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        Widget step(int n, String text, String path, [List<(String, String)> copies = const []]) => Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 28, child: Text('$n', style: context.t.titleMedium?.copyWith(color: C.accent))),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(text, style: context.t.bodyMedium),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    ActionChip(backgroundColor: C.card, label: const Text('Open page'), onPressed: () => launchUrl(Uri.parse('https://console.cloud.google.com/$path'), mode: LaunchMode.externalApplication)),
                    for (final (l, v) in copies) ActionChip(backgroundColor: C.card, avatar: const Icon(Icons.copy_rounded, size: 16, color: C.accent), label: Text(l), onPressed: () => copy(context, l, v)),
                  ]),
                ])),
              ]),
            );
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Set up Gmail once', style: context.t.headlineSmall),
              const SizedBox(height: 8),
              Text('Google only lets apps it knows read mail. This is free. Use the Google Cloud project that your sync sign-in uses.', style: context.t.bodySmall),
              const SizedBox(height: 20),
              step(1, 'Turn on the Gmail API.', 'apis/library/gmail.googleapis.com'),
              step(2, 'Create a client of type Android with this package name and SHA-1.', 'auth/clients/create', const [('Package name', 'com.takigokul.job_radar'), ('SHA-1', '6A:F4:19:B1:34:53:24:B9:41:93:D9:FA:65:16:B9:3B:60:66:E9:4F')]),
              step(3, 'Under Data access, add the read-only Gmail scope.', 'auth/scopes', const [('Scope', 'https://www.googleapis.com/auth/gmail.readonly')]),
              step(4, 'Under Audience, add each Gmail address as a test user.', 'auth/audience'),
              Text('Changes can take a few minutes. Then tap Add Gmail account again.', style: context.t.bodySmall),
            ]),
          ),
        );
      });

  Future<void> _remove(BuildContext context, String email) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
              backgroundColor: C.card,
              title: Text('Remove this account?', style: context.t.titleLarge),
              content: Text('$email and the jobs found in it leave this app. Your Gmail isn’t changed.'),
              actions: [TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')), TextButton(onPressed: () => Navigator.pop(d, true), child: const Text('Remove'))],
            ));
    if (ok == true) await store.removeMail(email);
  }

  @override
  Widget build(BuildContext context) {
    final replies = store.mailReplies;
    Widget gap(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 28, 4, 12), child: Text(t, style: context.t.titleLarge));
    return Scaffold(
      appBar: AppBar(backgroundColor: C.bg, title: Text('Job mail', style: context.t.titleLarge)),
      body: Page640(children: [
        Text('Jobs from your alert emails join the lists in this app, and answers to your applications show below. You sign in with Google and allow read-only access. Mail is read on this phone only and is never changed.', style: context.t.bodySmall),
        const SizedBox(height: 16),
        for (final e in store.mailAccounts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(20, 14, 8, 14),
              child: Row(children: [
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.titleMedium),
                  const SizedBox(height: 4),
                  Text(store.mailErrors[e] ?? '${plural(store.mailJobCount(e), 'job')} found', style: context.t.bodySmall?.copyWith(color: store.mailErrors[e] == null ? null : C.coral)),
                ])),
                if (store.mailErrors[e] != null) TextButton(onPressed: store.mailBusy ? null : () => _add(context, e), child: const Text('Reconnect')),
                IconButton(tooltip: 'Remove $e', onPressed: () => _remove(context, e), icon: const Icon(Icons.close_rounded, color: C.dim)),
              ]),
            ),
          ),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton(onPressed: store.mailBusy ? null : () => _add(context), child: const Text('Add Gmail account')),
          if (store.mailAccounts.isNotEmpty) OutlinedButton(onPressed: store.mailBusy ? null : store.checkMail, child: Text(store.mailBusy ? 'Checking…' : 'Check now')),
        ]),
        if (store.mailAccounts.isNotEmpty) ...[
          gap('Answers to your applications'),
          if (replies.isEmpty) Padding(padding: const EdgeInsets.only(left: 4), child: Text('None in the last 14 days.', style: context.t.bodySmall)),
          for (final r in replies)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                onTap: () => launchUrl(Uri.parse('https://mail.google.com/mail/?authuser=${Uri.encodeQueryComponent('${r['account']}')}#search/${Uri.encodeComponent('rfc822msgid:${r['id']}')}'), mode: LaunchMode.externalApplication),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r['subject']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: context.t.titleMedium),
                  const SizedBox(height: 4),
                  Text('${r['from']}, ${fmtDate(DateTime.parse('${r['date']}').toLocal())}', style: context.t.bodySmall),
                  if (store.mailAccounts.length > 1) Text('${r['account']}', style: context.t.bodySmall),
                ]),
              ),
            ),
        ],
      ]),
    );
  }
}
