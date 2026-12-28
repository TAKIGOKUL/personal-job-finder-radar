import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'alerts.dart';
import 'apply.dart';
import 'cv_parse.dart';
import 'cv_text.dart';
import 'job_card.dart';
import 'kit_page.dart';
import 'mail_page.dart';
import 'rules.dart';
import 'home_widgets.dart';
import 'store.dart';
import 'streak_card.dart';
import 'tailor_page.dart';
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
      if (context.mounted) await _readCv(context, out.path);
    } catch (e) {
      if (context.mounted) toast(context, 'Couldn’t save that file: $e');
    }
  }

  /// Reads the CV on this device and fills the empty details.
  Future<void> _readCv(BuildContext context, String path) async {
    if (!path.toLowerCase().endsWith('.pdf')) return toast(context, 'CV saved. Details can only be read from a PDF.');
    try {
      final text = await pdfText(path);
      if (!context.mounted) return;
      if (text.trim().length < 40) return toast(context, 'This PDF has no text to read. It may be a scan.');
      final n = store.fillFromCv(cvDetails(text), text);
      toast(context, n == 0 ? 'CV read. Your details were already filled in.' : 'Filled ${plural(n, 'detail')} from your CV. Check them below.');
    } catch (e) {
      if (context.mounted) toast(context, 'Couldn’t read this PDF: $e');
    }
  }

  static const _groups = [
    ('Contact', ['name', 'email', 'phone', 'city']),
    ('Links', ['linkedin', 'github', 'portfolio']),
    ('Education', ['degree', 'college', 'gradYear', 'cgpa']),
    ('Work and pay', ['skills', 'experience', 'expected', 'current', 'notice']),
  ];

  @override
  Widget build(BuildContext context) {
    final cv = store.cvPath, kit = store.kit, labels = {for (final (k, l) in profileFields) k: l};
    final name = store.pf('name');
    Widget gap(String t, [double top = 28]) => Padding(padding: EdgeInsets.fromLTRB(4, top, 4, 12), child: Text(t, style: context.t.titleLarge));
    Widget fold(String title, String note, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Material(
            color: C.card,
            borderRadius: BorderRadius.circular(rCard),
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              iconColor: C.dim,
              collapsedIconColor: C.dim,
              tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
              childrenPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              title: Text(title, style: context.t.titleMedium),
              subtitle: Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.bodySmall),
              children: children,
            ),
          ),
        );
    Widget field(String k) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextFormField(
            key: ValueKey('$k${store.filled}'),
            initialValue: store.pf(k),
            onChanged: (v) => store.setProfile(k, v),
            keyboardType: switch (k) { 'email' => TextInputType.emailAddress, 'phone' => TextInputType.phone, 'linkedin' || 'github' || 'portfolio' => TextInputType.url, _ => TextInputType.text },
            decoration: InputDecoration(fillColor: C.raised, labelText: labels[k])));

    final wide = MediaQuery.sizeOf(context).width >= 1100;
    final top = [
      StreakCard(store: store),
      if (canFill) ...[
        const SizedBox(height: 10),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(cv == null ? 'Add your CV' : cv.split('/').last, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.titleMedium),
            const SizedBox(height: 4),
            Text(cv == null ? 'A PDF fills in your details below. Forms then attach it for you.' : 'Attached to application forms for you.', style: context.t.bodySmall),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (cv == null) FilledButton(onPressed: () => _pickCv(context), child: const Text('Choose file')) else ...[
                FilledButton(onPressed: () => _readCv(context, cv), child: const Text('Fill my details')),
                OutlinedButton(onPressed: () => _pickCv(context), child: const Text('Replace')),
              ],
            ]),
          ]),
        ),
      ],
    ];
    final details = [
      gap('My details', wide ? 6 : 28),
      for (final (title, keys) in _groups)
        fold(title, keys.map(store.pf).where((v) => v.isNotEmpty).join(', ').ifEmpty('Not filled in yet'), [for (final k in keys) field(k)]),
    ];
    final apps = [
      gap('My applications'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(kit == null ? 'Import your style file' : 'Application style', style: context.t.titleMedium),
          const SizedBox(height: 4),
          Text(kit == null ? 'The app then writes the email, cover letter and resume for each job.' : '${plural(kit.resumes.length, 'resume')}: ${kit.resumes.map((r) => r['name']).join(', ')}', style: context.t.bodySmall),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (kit != null) FilledButton(onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => KitPage(store: store))), child: const Text('Edit')),
            OutlinedButton(onPressed: () => importKit(context, store), child: Text(kit == null ? 'Import' : 'Replace')),
          ]),
        ]),
      ),
      const SizedBox(height: 10),
      fold('Cover note', 'A short note to paste into forms', [
        TextFormField(key: ValueKey('note${store.filled}'), initialValue: store.note, onChanged: (v) => store.note = v, minLines: 6, maxLines: 14, decoration: const InputDecoration(fillColor: C.raised)),
        Padding(padding: const EdgeInsets.fromLTRB(4, 8, 4, 0), child: Text('{role} and {company} change with each job. {name}, {phone} and {skills} come from your details.', style: context.t.bodySmall)),
      ]),
      fold('Resume text', store.resumeText.isEmpty ? 'Not added yet' : 'Included when you ask your AI assistant about a job', [
        TextFormField(
            key: ValueKey('resume${store.filled}'),
            initialValue: store.resumeText,
            onChanged: (v) => store.resumeText = v,
            minLines: 4,
            maxLines: 12,
            decoration: const InputDecoration(fillColor: C.raised, hintText: 'Paste your resume as text')),
      ]),
    ];
    return Page640(maxWidth: wide ? listWidth : 720, children: [
      Row(children: [
        Expanded(child: Text(name.isEmpty ? 'Me' : name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.t.headlineMedium)),
        IconButton(tooltip: 'Settings', onPressed: () => openSettings(context, store, updater), icon: const Icon(Icons.settings_outlined)),
      ]),
      const SizedBox(height: 16),
      if (wide)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [...top, ...apps])),
          const SizedBox(width: 24),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: details)),
        ])
      else ...[...top, ...details, ...apps],
      Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 0), child: Text(store.user == null ? 'Sign in under Settings to have your details on all your devices.' : 'Your details sync with your own account.${canFill ? ' The CV file stays on this phone.' : ''}', style: context.t.bodySmall)),
    ]);
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

String sourceLine(Map s) => switch (s['ok']) { true => (s['found'] ?? 0) == 0 ? 'Nothing today' : '${s['found']} found, ${s['new'] ?? 0} new', null => 'Not connected', _ => 'Failed' };

void openSettings(BuildContext context, Store store, Updater updater) => Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => ListenableBuilder(listenable: Listenable.merge([store, updater]), builder: (_, _) => SettingsPage(store: store, updater: updater))));

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.store, required this.updater});
  final Store store;
  final Updater updater;

  /// The same file the website saves, so either can read it.
  Future<void> _backup(BuildContext context) async {
    final (text, n) = store.backup();
    if (n == 0) return toast(context, 'Nothing to back up yet.');
    try {
      final at = await FilePicker.saveFile(fileName: 'job-radar-marks.json', bytes: utf8.encode(text));
      if ((at != null || kIsWeb) && context.mounted) toast(context, 'Saved ${plural(n, 'job')} to job-radar-marks.json');
    } catch (e) {
      if (context.mounted) toast(context, 'Couldn’t save the backup: $e');
    }
  }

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
      if (canFill || kIsWeb) ...[
        gap('Job alerts'),
        Panel(child: _AlertsPanel(store: store)),
      ],
      if (canFill) ...[
        gap('Home screen widgets'),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Tap one to add it to your home screen.', style: context.t.bodySmall),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final (id, label) in homeWidgets)
                ActionChip(
                    backgroundColor: C.raised,
                    avatar: const Icon(Icons.add_rounded, size: 18, color: C.accent),
                    label: Text(label),
                    onPressed: () async {
                      final ok = await addWidget(store, id);
                      if (!ok && context.mounted) toast(context, 'Hold an empty spot on your home screen, choose Widgets, then Job Radar.');
                    }),
            ]),
          ]),
        ),
      ],
      gap('AI assistant'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Used by the Ask buttons to write your email and resume for a job.', style: context.t.bodySmall),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (id, label) in const [('claude', 'Claude'), ('gemini', 'Gemini'), ('both', 'Show both')])
              ChoiceChip(backgroundColor: C.raised, label: Text(label), selected: store.assistant == id, onSelected: (_) => store.assistant = id),
          ]),
          if (store.assistant != 'gemini') ...[
            const SizedBox(height: 14),
            OutlinedButton(onPressed: () => editChatLink(context, store), child: Text(store.claudeChat.isEmpty ? 'Use one Claude chat for every job' : 'Change my Claude chat')),
          ],
        ]),
      ),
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
            Text(u == null ? 'Sign in with the same Google account on each device to share your jobs, details and settings.' : 'Signed in as ${u.email ?? 'you'}', style: u == null ? context.t.bodySmall : context.t.titleMedium),
            if (u != null) Text(store.lastSync == null ? 'Not synced yet' : 'Last synced at ${TimeOfDay.fromDateTime(store.lastSync!).format(context)}. Use this account on every device.', style: context.t.bodySmall),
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
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton(onPressed: () => _import(context), child: const Text('Import a file')),
            OutlinedButton(onPressed: () => _backup(context), child: const Text('Save backup')),
          ]),
        ]),
      ),
      gap('Job data'),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(store.searchNote ?? 'Every job site is searched each day at 7:00 AM.', style: context.t.bodySmall),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: () => refreshJobs(context, store), child: const Text('Refresh now')),
        ]),
      ),
      if (store.sources.isNotEmpty) ...[
        const SizedBox(height: 10),
        Material(
          color: C.card,
          borderRadius: BorderRadius.circular(rCard),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: C.dim,
            collapsedIconColor: C.dim,
            tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            title: Text('Sources', style: context.t.titleMedium),
            subtitle: Text(store.sourcesFailed == 0 ? '${store.sources.length} checked on each refresh' : '${store.sourcesFailed} of ${store.sources.length} failed last time', style: context.t.bodySmall),
            children: [
              for (final e in store.sources.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Expanded(child: Text(e.key.replaceAll(RegExp(r'\s*\(.*\)'), ''), style: context.t.bodyMedium)),
                    const SizedBox(width: 12),
                    Text(sourceLine(e.value), style: context.t.bodySmall?.copyWith(color: e.value['ok'] == false ? C.coral : null)),
                  ]),
                ),
            ],
          ),
        ),
      ],
      Padding(
          padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
          child: Text('Listings come from job boards, company sites, Telegram channels and emails. Confirm each one on the employer’s own site before you apply.', style: context.t.bodySmall)),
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

/// Daily job alerts: notifications in the Android app, web push in the browser.
class _AlertsPanel extends StatefulWidget {
  const _AlertsPanel({required this.store});
  final Store store;

  @override
  State<_AlertsPanel> createState() => _AlertsPanelState();
}

class _AlertsPanelState extends State<_AlertsPanel> {
  Store get store => widget.store;

  Future<void> _turnOn(int n) async {
    // In the browser the question must come straight from the tap, so it is asked before anything else.
    final asked = n > 0 ? askToNotify() : null;
    store.alertsPerDay = n;
    if (asked == null) return;
    final ok = await asked;
    if (!mounted) return;
    setState(() {});
    if (!ok) toast(context, kIsWeb ? 'Allow notifications for this site in your browser settings to get alerts.' : 'Allow notifications for Job Radar in Android settings to get alerts.');
  }

  @override
  Widget build(BuildContext context) {
    final web = kIsWeb ? webAlertState : 'granted';
    final head = Text(store.alertsPerDay == 0 ? 'Off' : '${store.alertsPerDay} a day for ${store.cities.isEmpty ? 'all cities' : cityLabel(store.cities.first)}, 9 AM to 9 PM', style: context.t.titleMedium);
    if (web == 'ios-install' || web == 'unsupported') {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Job alerts', style: context.t.titleMedium),
        const SizedBox(height: 6),
        Text(web == 'ios-install' ? 'On iPhone and iPad, alerts work once Job Radar is on your Home Screen. In Safari, tap Share, then Add to Home Screen, and open it from there.' : "This browser can't show job alerts. Try Chrome, Edge, Firefox or Safari.", style: context.t.bodySmall),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      head,
      if (kIsWeb && web != 'granted') ...[
        const SizedBox(height: 6),
        Text(web == 'denied' ? "Notifications are blocked for this site. Allow them in your browser's site settings to get alerts." : 'Tap Turn on to get these alerts in this browser, also when Job Radar is closed.', style: context.t.bodySmall),
      ],
      if (kIsWeb && web == 'granted') ...[
        const SizedBox(height: 6),
        Text('Kochi walk-in drives come as soon as they are found.', style: context.t.bodySmall),
      ],
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        if (kIsWeb && web == 'default') ActionChip(backgroundColor: C.raised, label: const Text('Turn on'), onPressed: () => _turnOn(store.alertsPerDay == 0 ? 5 : store.alertsPerDay)),
        for (final n in const [0, 5, 7, 10]) ChoiceChip(backgroundColor: C.raised, label: Text(n == 0 ? 'Off' : '$n'), selected: store.alertsPerDay == n, onSelected: (_) => _turnOn(n)),
        if (store.alertsPerDay > 0 && web == 'granted') ActionChip(backgroundColor: C.raised, label: const Text('Send one now'), onPressed: () => sendAlertNow(store)),
      ]),
    ]);
  }
}
