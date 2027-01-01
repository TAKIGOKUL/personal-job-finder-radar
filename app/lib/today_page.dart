import 'dart:async';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'alerts.dart';
import 'apply.dart';
import 'job_card.dart';
import 'mail_page.dart';
import 'me_page.dart';
import 'rules.dart';
import 'store.dart';
import 'theme.dart';
import 'updater.dart';

/// Today at a glance: applications against your goal, and what needs you next.
class TodayPage extends StatelessWidget {
  const TodayPage({super.key, required this.store, required this.updater, required this.openTab, required this.openPage});
  final Store store;
  final Updater updater;
  final ValueChanged<String> openTab;
  final ValueChanged<int> openPage;

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 760;
    final open = store.allOpen, week = store.week, done = week.last, goal = store.goal;
    // The first city in the user's order leads this page.
    final top = store.cities.firstOrNull ?? 'kochi', city = cityLabel(top);
    final cityJobs = open.where((j) => j.places.contains(top)).toList();
    void openCity() => openTab(tabs.any((t) => t.id == top) ? top : 'elsewhere');
    final closing = store.sorted(open.where((j) => j.closingSoon), 'deadline');
    final follow = store.applications.where((e) => Store.needsFollowUp(e.value)).length;
    final queue = store.queue, walkins = store.kochiWalkins;
    final shown = wide ? 6 : 3;
    final fresh = store.sorted(cityJobs.where((j) => j.isNew && !store.saved(j)), 'newest');
    // On a quiet day the section stays, with the latest roles of the city.
    final picks = (fresh.isNotEmpty ? fresh : store.sorted(cityJobs.where((j) => !store.saved(j)), 'newest')).take(shown).toList();
    void openClosing() => _list(context, 'Closing within 3 days', () => store.sorted(store.allOpen.where((j) => j.closingSoon), 'deadline'));
    final built = store.builtAt;
    final hours = built == null ? null : DateTime.now().difference(built).inHours;

    Widget tile(String n, String label, Color c, VoidCallback onTap) => Panel(
            onTap: onTap,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n, style: context.t.headlineMedium?.copyWith(color: c)),
              const SizedBox(height: 6),
              Text(label, style: context.t.bodySmall),
            ]));

    return RefreshIndicator(
      onRefresh: store.refresh,
      child: Page640(maxWidth: listWidth, children: [
        Row(children: [
          Expanded(child: Text('Today', style: context.t.headlineMedium)),
          if (store.loading) const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          IconButton(tooltip: 'Settings', onPressed: () => openSettings(context, store, updater), icon: const Icon(Icons.settings_outlined)),
        ]),
        const SizedBox(height: 4),
        if (store.loadError == null && hours != null && hours > 36) Text('The last daily refresh didn’t run. Start one under Settings > Job data.', style: context.t.bodySmall?.copyWith(color: C.amber)),
        Row(children: [
          Expanded(child: Text(store.searchNote ?? store.loadError ?? (hours == null ? 'Loading jobs…' : 'Jobs updated ${hours < 1 ? 'less than an hour' : hours < 36 ? plural(hours, 'hour') : plural((hours / 24).round(), 'day')} ago'), style: context.t.bodySmall)),
          TextButton(onPressed: () => refreshJobs(context, store), child: const Text('Refresh now')),
        ]),
        const SizedBox(height: 16),
        if (updater.state == UpdateState.available && updater.release!.build != store.skippedBuild || updater.state == UpdateState.downloading || updater.state == UpdateState.ready) ...[
          UpdatePanel(store: store, updater: updater),
          const SizedBox(height: 10),
        ],
        if (walkins.isNotEmpty) ...[
          Panel(
            color: C.raised,
            onTap: () => walkins.length == 1 ? showJob(context, store, walkins.first) : _list(context, 'Walk-in drives in Kochi', () => store.kochiWalkins),
            child: Row(children: [
              const Icon(Icons.campaign_rounded, color: C.amber),
              const SizedBox(width: 14),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(walkins.length == 1 ? 'Walk-in drive in Kochi' : '${walkins.length} walk-in drives in Kochi', style: context.t.titleMedium?.copyWith(color: C.amber)),
                const SizedBox(height: 4),
                Text(walkins.first.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.t.bodyMedium),
                Text(walkinLine(walkins.first), maxLines: 2, overflow: TextOverflow.ellipsis, style: context.t.bodySmall),
              ])),
              const Icon(Icons.chevron_right_rounded, color: C.dim),
            ]),
          ),
          const SizedBox(height: 10),
        ],
        Panel(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(children: [
            Expanded(
              child: Semantics(
                label: '$done of $goal applications sent today',
                excludeSemantics: true,
                child: Row(children: [
                  SizedBox.square(
                    dimension: 48,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: math.min(1, done / goal)),
                      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 700),
                      curve: Curves.easeOutCubic,
                      builder: (_, v, child) => CustomPaint(painter: _Ring(v), child: child),
                      child: Center(child: Text('$done', style: context.t.titleMedium)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(done >= goal ? 'Goal reached' : 'of $goal applied', style: context.t.bodySmall)),
                ]),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(onPressed: () => queue.isEmpty ? openCity() : applyQueue(context, store), child: Text(queue.isEmpty ? 'Find $city roles' : 'Apply to ${queue.length} queued')),
          ]),
        ),
        const SizedBox(height: 10),
        for (final r in CardRow.rows([
          tile('${cityJobs.length}', '$city roles open', C.ink, openCity),
          tile('${open.where((j) => j.isNew).length}', 'New in 3 days', C.accent, () {
            store.sort = 'newest';
            openTab('elsewhere');
          }),
          tile('${closing.length}', 'Closing within 3 days', closing.isEmpty ? C.ink : C.amber, openClosing),
          tile('$follow', 'Need a follow-up', follow == 0 ? C.ink : C.mint, () => openPage(3)),
        ], wide ? 4 : 2)) CardRow(columns: wide ? 4 : 2, children: r),
        if (store.mailReplies.isNotEmpty) ...[
          Panel(
            onTap: () => openMail(context, store),
            child: Row(children: [
              Expanded(child: Text('${store.mailReplies.length} ${store.mailReplies.length == 1 ? 'answer' : 'answers'} to your applications', style: context.t.titleMedium)),
              const Icon(Icons.chevron_right_rounded, color: C.dim),
            ]),
          ),
        ],
        if (!store.profileReady) ...[
          if (store.mailReplies.isNotEmpty) const SizedBox(height: 10),
          Panel(
            onTap: () => openPage(4),
            child: Row(children: [
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Save your details once', style: context.t.titleMedium),
                const SizedBox(height: 4),
                Text('Then application forms fill in with one tap.', style: context.t.bodySmall),
              ])),
              const Icon(Icons.chevron_right_rounded, color: C.dim),
            ]),
          ),
        ],
        _Section('New in $city', fresh.isNotEmpty ? null : 'Nothing new in the last 3 days.${picks.isEmpty ? '' : ' These are the latest.'}', () {
          store.sort = 'newest';
          openCity();
        }),
        JobGrid(store: store, jobs: picks),
        _Section('Closing soon', closing.isEmpty ? 'No deadlines in the next 3 days.' : null, closing.length > shown ? openClosing : null),
        JobGrid(store: store, jobs: closing.take(shown).toList()),
      ]),
    );
  }

  void _list(BuildContext context, String title, List<Job> Function() jobs) => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ListenableBuilder(
          listenable: store,
          builder: (context, _) => Scaffold(
              appBar: AppBar(backgroundColor: C.bg, title: Text(title, style: context.t.titleLarge)),
              body: Page640(maxWidth: listWidth, children: [
                JobGrid(store: store, jobs: jobs()),
                if (jobs().isEmpty) Padding(padding: const EdgeInsets.only(top: 60), child: Text('Nothing here right now.', textAlign: TextAlign.center, style: context.t.bodySmall)),
              ])))));
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.note, this.seeAll);
  final String title;
  final String? note;
  final VoidCallback? seeAll;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 0, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: 48,
            child: Row(children: [
              Expanded(child: Text(title, style: context.t.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (seeAll != null) TextButton(onPressed: seeAll, child: const Text('See all')),
            ]),
          ),
          if (note != null) Text(note!, style: context.t.bodySmall),
        ]),
      );
}

class _Ring extends CustomPainter {
  _Ring(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    const w = 5.0, start = -math.pi / 2, sweep = math.pi * 2;
    final r = (Offset.zero & size).deflate(w / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w;
    canvas.drawArc(r, start, sweep, false, p..color = C.raised);
    if (v > 0) canvas.drawArc(r, start, sweep * v, false, p..color = v >= 1 ? C.mint : C.accent);
  }

  @override
  bool shouldRepaint(_Ring old) => old.v != v;
}

class UpdatePanel extends StatelessWidget {
  const UpdatePanel({super.key, required this.store, required this.updater});
  final Store store;
  final Updater updater;
  @override
  Widget build(BuildContext context) {
    final u = updater, r = u.release;
    final (title, note) = switch (u.state) {
      UpdateState.checking => ('Checking for updates…', null),
      UpdateState.available => ('Version ${r!.name} is ready', '${(r.size / 1048576).round()} MB from GitHub'),
      UpdateState.downloading => ('Downloading ${r!.name}', '${(u.progress * 100).round()}%'),
      UpdateState.ready => ('Version ${r!.name} is downloaded', u.error ?? 'Android will ask you to confirm the update.'),
      UpdateState.failed => ('Update didn’t finish', u.error),
      UpdateState.current => ('You have the latest version', 'Version ${u.version}'),
      UpdateState.idle => ('App updates', u.version.isEmpty ? null : 'Version ${u.version}'),
    };
    return Panel(
      color: C.raised,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: context.t.titleMedium),
        if (note != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(note, style: context.t.bodySmall)),
        const SizedBox(height: 12),
        if (u.state == UpdateState.downloading)
          LinearProgressIndicator(value: u.progress, minHeight: 6, borderRadius: BorderRadius.circular(3), backgroundColor: C.line)
        else
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (u.state == UpdateState.available) ...[
              FilledButton(onPressed: u.download, child: const Text('Update now')),
              if (r!.build != store.skippedBuild) OutlinedButton(onPressed: () => store.skippedBuild = r.build, child: const Text('Skip')),
            ] else if (u.state == UpdateState.ready)
              FilledButton(onPressed: u.install, child: const Text('Install'))
            else if (u.state != UpdateState.checking)
              OutlinedButton(onPressed: u.check, child: const Text('Check for updates')),
          ]),
      ]),
    );
  }
}

/// Loads the newest list, or starts a new search on GitHub.
void refreshJobs(BuildContext context, Store store) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Refresh jobs', style: context.t.headlineSmall),
              const SizedBox(height: 8),
              Text('A search of every job site runs each day at 7:00 AM. To run one now, press “Run workflow” twice on GitHub, signed in as the owner. New jobs then load here by themselves.', style: context.t.bodySmall),
              const SizedBox(height: 18),
              FilledButton(
                  onPressed: () {
                    Navigator.pop(sheet);
                    unawaited(store.watchSearch());
                    unawaited(launchUrl(Uri.parse(refreshUrl), mode: LaunchMode.externalApplication));
                  },
                  child: const Text('Search job sites now')),
              const SizedBox(height: 10),
              OutlinedButton(
                  onPressed: () {
                    Navigator.pop(sheet);
                    unawaited(store.refresh());
                  },
                  child: const Text('Load the latest list')),
            ]),
          ),
        ));
