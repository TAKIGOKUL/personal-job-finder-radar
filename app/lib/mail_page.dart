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
        Text('Jobs from your alert emails join the lists in this app, and answers to your applications show below. Mail is read on this phone only and is never changed.', style: context.t.bodySmall),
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
                IconButton(tooltip: 'Remove $e', onPressed: () => _remove(context, e), icon: const Icon(Icons.close_rounded, color: C.dim)),
              ]),
            ),
          ),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton(onPressed: () => showModalBottomSheet<void>(context: context, isScrollControlled: true, builder: (_) => _AddMail(store: store)), child: const Text('Add Gmail account')),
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

class _AddMail extends StatefulWidget {
  const _AddMail({required this.store});
  final Store store;
  @override
  State<_AddMail> createState() => _AddMailState();
}

class _AddMailState extends State<_AddMail> {
  final _email = TextEditingController(), _pass = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final email = _email.text.trim().toLowerCase(), pass = _pass.text.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^[^@\s"\\]+@[^@\s"\\]+\.[^@\s"\\]+$').hasMatch(email)) return setState(() => _error = 'Enter the full email address.');
    if (!RegExp(r'^[a-zA-Z]{16}$').hasMatch(pass)) return setState(() => _error = 'An app password is 16 letters. Your normal Google password won’t work here.');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await readMailbox(email, pass, verifyOnly: true);
      await widget.store.addMail(email, pass);
      if (!mounted) return;
      Navigator.pop(context);
      toast(context, 'Verified $email. Reading its job mail now.');
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e is MailError ? e.message : 'Couldn’t add this account: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Add Gmail account', style: context.t.headlineSmall),
            const SizedBox(height: 8),
            Text('Google needs an app password for this: a 16-letter code you create once per account. 2-Step Verification must be on. You can cancel the code in your Google account at any time.', style: context.t.bodySmall),
            Align(alignment: Alignment.centerLeft, child: TextButton(onPressed: () => launchUrl(Uri.parse(appPasswordUrl), mode: LaunchMode.externalApplication), child: const Text('Create an app password'))),
            const SizedBox(height: 8),
            TextField(controller: _email, enabled: !_busy, keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: const InputDecoration(fillColor: C.raised, labelText: 'Gmail address')),
            const SizedBox(height: 10),
            TextField(controller: _pass, enabled: !_busy, obscureText: true, autocorrect: false, enableSuggestions: false, decoration: const InputDecoration(fillColor: C.raised, labelText: 'App password')),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: context.t.bodySmall?.copyWith(color: C.coral))),
            const SizedBox(height: 16),
            FilledButton(onPressed: _busy ? null : _add, child: Text(_busy ? 'Verifying…' : 'Verify and add')),
          ]),
        ),
      );
}
