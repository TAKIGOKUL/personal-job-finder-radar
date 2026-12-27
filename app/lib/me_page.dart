import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import 'alerts.dart';
import 'apply.dart';
import 'job_card.dart';
import 'kit_page.dart';
import 'mail_page.dart';
import 'rules.dart';
import 'store.dart';
import 'theme.dart';
import 'today_page.dart';
import 'updater.dart';

class MePage extends StatelessWidget {
  const MePage({super.key, required this.store, required this.updater});
  final Store store;
  final Updater updater;

  Future<void> _pickCv(BuildContext context) async {
    try {
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['pdf', 'doc', 'docx']);
      if (f == null) return;
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/cv');
      if (await dir.exists()) await dir.delete(recursive: true);
      await dir.create(recursive: true);
      final out = File('${dir.path}/${f.name.replaceAll(RegExp(r'[^\w.\- ]'), '_')}');
      await out.writeAsBytes(await f.readAsBytes());
      store.cvPath = out.path;
    } catch (e) {
      if (context.mounted) toast(context, 'Couldn’t save that file: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final cv = store.cvPath;
    Widget gap(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 28, 4, 12), child: Text(t, style: context.t.titleLarge));
    return Page640(children: [
      Row(children: [
        Expanded(child: Text('Me', style: context.t.headlineMedium)),
        IconButton(tooltip: 'Settings', onPressed: () => openSettings(context, store, updater), icon: const Icon(Icons.settings_outlined)),
      ]),
      const SizedBox(height: 6),
      Text('Used to fill in applications. These details${canFill ? ' and your CV' : ''} stay on this device.', style: context.t.bodySmall),
      const SizedBox(height: 16),
      for (final (k, label) in profileFields)
        Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TextFormField(
                key: ValueKey(k),
                initialValue: store.pf(k),
                onChanged: (v) => store.setProfile(k, v),
                keyboardType: switch (k) { 'email' => TextInputType.emailAddress, 'phone' => TextInputType.phone, 'linkedin' || 'github' || 'portfolio' => TextInputType.url, _ => TextInputType.text },
                decoration: InputDecoration(labelText: label))),
      if (canFill) ...[
        gap('CV'),
        Panel(
          child: Row(children: [
            Expanded(child: Text(cv == null ? 'Add a PDF or Word file. The app attaches it to forms for you.' : cv.split('/').last, style: cv == null ? context.t.bodySmall : context.t.titleMedium)),
            const SizedBox(width: 12),
            OutlinedButton(onPressed: () => _pickCv(context), child: Text(cv == null ? 'Add CV' : 'Replace')),
          ]),
        ),
      ],
      gap('Application style'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(store.kit == null ? 'Import your style file' : plural(store.kit!.resumes.length, 'resume'), style: context.t.titleMedium),
          const SizedBox(height: 4),
          Text(store.kit == null ? 'The app then writes the email, cover letter and resume for each job.' : store.kit!.resumes.map((r) => r['name']).join(', '), style: context.t.bodySmall),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (store.kit != null) FilledButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => KitPage(store: store))), child: const Text('Edit')),
            OutlinedButton(onPressed: () => importKit(context, store), child: Text(store.kit == null ? 'Import' : 'Replace')),
          ]),
        ]),
      ),
      gap('Cover note'),
      TextFormField(initialValue: store.note, onChanged: (v) => store.note = v, minLines: 6, maxLines: 14),
      Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text('{role} and {company} change with each job. {name}, {phone} and {skills} come from above.', style: context.t.bodySmall)),
      gap('Resume text'),
      TextFormField(initialValue: store.resumeText, onChanged: (v) => store.resumeText = v, minLines: 4, maxLines: 12, decoration: const InputDecoration(hintText: 'Paste your resume as text. It is added to your message when you tailor for a job.')),
    ]);
  }
}

void openSettings(BuildContext context, Store store, Updater updater) => Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => ListenableBuilder(listenable: Listenable.merge([store, updater]), builder: (_, _) => SettingsPage(store: store, updater: updater))));

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.store, required this.updater});
  final Store store;
  final Updater updater;

  Future<void> _import(BuildContext context) async {
    try {
      final f = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['json', 'txt']);
      if (f == null) return;
      final done = store.importData(utf8.decode(await f.readAsBytes(), allowMalformed: true));
      if (store.user != null) await store.syncNow();
      if (!context.mounted) return;
      toast(context, store.user == null ? '$done Sign in to sync it.' : store.syncError == null ? '$done Synced with your account.' : '$done Sync will try again later.');
    } on FormatException catch (e) {
      if (context.mounted) toast(context, e.message);
    } catch (e) {
      if (context.mounted) toast(context, 'Couldn’t read that file: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final u = store.user;
    Widget gap(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 28, 4, 12), child: Text(t, style: context.t.titleLarge));
    return Scaffold(
        appBar: AppBar(backgroundColor: C.bg, title: Text('Settings', style: context.t.titleLarge)),
        body: Page640(children: [
      Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 12), child: Text('App updates', style: context.t.titleLarge)),
      if (Updater.supported) UpdatePanel(store: store, updater: updater) else Text('The website is always the latest version.', style: context.t.bodySmall),
      if (canFill) ...[
        gap('Job mail'),
        Panel(
          onTap: () => openMail(context, store),
          child: Row(children: [
            Expanded(child: Text(store.mailAccounts.isEmpty ? 'Add Gmail accounts to find jobs in their alert emails' : '${store.mailAccounts.length} Gmail ${store.mailAccounts.length == 1 ? 'account' : 'accounts'} connected', style: context.t.titleMedium)),
            const Icon(Icons.chevron_right_rounded, color: C.dim),
          ]),
        ),
      ],
      gap('City priority'),
      Text('Jobs in these cities come first everywhere, in this order.', style: context.t.bodySmall),
      const SizedBox(height: 10),
      CityOrder(store: store),
      if (canFill) ...[
        gap('Job alerts'),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(store.alertsPerDay == 0 ? 'Off' : '${store.alertsPerDay} a day for ${store.cities.isEmpty ? 'all cities' : cityLabel(store.cities.first)}, 9 AM to 9 PM', style: context.t.titleMedium),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final n in const [0, 5, 7, 10])
                ChoiceChip(
                    backgroundColor: C.raised,
                    label: Text(n == 0 ? 'Off' : '$n'),
                    selected: store.alertsPerDay == n,
                    onSelected: (_) async {
                      store.alertsPerDay = n;
                      if (n > 0 && !await askToNotify() && context.mounted) toast(context, 'Allow notifications for Job Radar in Android settings to get alerts.');
                    }),
              if (store.alertsPerDay > 0) ActionChip(backgroundColor: C.raised, label: const Text('Send one now'), onPressed: () => sendAlertNow(store)),
            ]),
          ]),
        ),
      ],
      gap('Daily goal'),
      Panel(
        padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
        child: Row(children: [
          Expanded(child: Text('${store.goal} applications a day', style: context.t.titleMedium)),
          IconButton(tooltip: 'Fewer', onPressed: store.goal > 1 ? () => store.goal-- : null, icon: const Icon(Icons.remove_rounded)),
          IconButton(tooltip: 'More', onPressed: store.goal < 50 ? () => store.goal++ : null, icon: const Icon(Icons.add_rounded)),
        ]),
      ),
      if (store.syncReady) ...[
        gap('Sync'),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(u == null ? 'Sign in to share your queue, applications and referrals with the website.' : 'Signed in as ${u.email ?? 'you'}', style: u == null ? context.t.bodySmall : context.t.titleMedium),
            if (store.syncError != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text('Sync failed: ${store.syncError}', style: context.t.bodySmall?.copyWith(color: C.coral))),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (u == null)
                FilledButton(onPressed: () => store.signIn().catchError((Object e) => context.mounted ? toast(context, 'Couldn’t start sign-in: $e') : null), child: const Text('Sign in with Google'))
              else ...[
                FilledButton(onPressed: store.syncing ? null : store.syncNow, child: Text(store.syncing ? 'Syncing…' : 'Sync now')),
                OutlinedButton(onPressed: store.signOut, child: const Text('Sign out')),
              ],
            ]),
          ]),
        ),
      ],
      gap('Your data'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Bring in job-radar-marks.json from the website, or your referral posts. ${u == null ? 'Sign in above to sync them with your account.' : 'They sync with your account.'}', style: context.t.bodySmall),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => _import(context), child: const Text('Import a file')),
        ]),
      ),
      gap('Job data'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Jobs refresh every day at 7:00 AM. To search again now, press “Run workflow” on GitHub.', style: context.t.bodySmall),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => launchUrl(Uri.parse(refreshUrl), mode: LaunchMode.externalApplication), child: const Text('Open on GitHub')),
        ]),
      ),
    ]));
  }
}

/// Locked until "Edit order" is tapped, and only the handle drags, so scrolling never changes the order.
class CityOrder extends StatefulWidget {
  const CityOrder({super.key, required this.store});
  final Store store;
  @override
  State<CityOrder> createState() => _CityOrderState();
}

class _CityOrderState extends State<CityOrder> {
  bool _edit = false;

  @override
  Widget build(BuildContext context) {
    final store = widget.store, on = store.cities;
    if (!_edit) {
      return Panel(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
        child: Row(children: [
          Expanded(child: Text(on.isEmpty ? 'No city first' : [for (final (i, c) in on.indexed) '${i + 1}.\u00A0${cityLabel(c).replaceAll(' ', '\u00A0')}'].join('   '), style: context.t.titleMedium)),
          const SizedBox(width: 8),
          TextButton(onPressed: () => setState(() => _edit = true), child: const Text('Edit order')),
        ]),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ReorderableListView(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        onReorderItem: (from, to) {
          final l = [...on];
          l.insert(to, l.removeAt(from));
          store.cities = l;
        },
        children: [
          for (final (i, c) in on.indexed)
            Padding(
              key: ValueKey(c),
              padding: const EdgeInsets.only(bottom: 8),
              child: Panel(
                padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
                child: Row(children: [
                  SizedBox(width: 28, child: Text('${i + 1}', style: context.t.titleMedium?.copyWith(color: C.accent))),
                  Expanded(child: Text(cityLabel(c), style: context.t.titleMedium)),
                  IconButton(tooltip: 'Remove ${cityLabel(c)}', onPressed: () => store.cities = [for (final x in on) if (x != c) x], icon: const Icon(Icons.close_rounded, color: C.dim)),
                  ReorderableDragStartListener(index: i, child: const SizedBox.square(dimension: 48, child: Icon(Icons.drag_handle_rounded, color: C.dim))),
                ]),
              ),
            ),
        ],
      ),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final c in cityChoices)
          if (!on.contains(c.id)) ActionChip(avatar: const Icon(Icons.add_rounded, size: 18, color: C.accent), label: Text(c.label), onPressed: () => store.cities = [...on, c.id]),
      ]),
      const SizedBox(height: 12),
      FilledButton(onPressed: () => setState(() => _edit = false), child: const Text('Done')),
    ]);
  }
}
