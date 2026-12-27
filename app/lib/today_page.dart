import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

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
    final open = store.allOpen, week = store.week, done = week.last, goal = store.goal;
    // The first city in the user's order leads this page.
    final top = store.cities.firstOrNull ?? 'kochi', city = cityLabel(top);
    final cityJobs = open.where((j) => j.places.contains(top)).toList();
    void openCity() => openTab(tabs.any((t) => t.id == top) ? top : 'elsewhere');
    final closing = store.sorted(open.where((j) => j.closingSoon), 'deadline');
    final follow = store.applications.where((e) => Store.needsFollowUp(e.value)).length;
    final queue = store.queue;
    final picks = store.sorted(open.where((j) => j.places.contains(top) && j.isNew && !store.saved(j)), 'newest').take(3).toList();
    final built = store.builtAt;
    final hours = built == null ? null : DateTime.now().difference(built).inHours;

    Widget tile(String n, String label, Color c, VoidCallback onTap) => Expanded(
        child: Panel(
            onTap: onTap,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(n, style: context.t.headlineMedium?.copyWith(color: c)),
              const SizedBox(height: 6),
              Text(label, style: context.t.bodySmall),
            ])));

    return RefreshIndicator(
      onRefresh: store.refresh,
      child: Page640(children: [
        Row(children: [
          Expanded(child: Text('Today', style: context.t.headlineMedium)),
          if (store.loading) const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          IconButton(tooltip: 'Settings', onPressed: () => openSettings(context, store, updater), icon: const Icon(Icons.settings_outlined)),
        ]),
        const SizedBox(height: 4),
        Text(store.loadError ?? (hours == null ? 'Loading jobs…' : 'Jobs updated ${hours < 1 ? 'less than an hour' : hours < 36 ? plural(hours, 'hour') : plural((hours / 24).round(), 'day')} ago'), style: context.t.bodySmall),
        const SizedBox(height: 16),
        if (updater.state == UpdateState.available && updater.release!.build != store.skippedBuild || updater.state == UpdateState.downloading || updater.state == UpdateState.ready) ...[
          UpdatePanel(store: store, updater: updater),
          const SizedBox(height: 10),
        ],
        Panel(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
          child: Column(children: [
            Semantics(
              label: '$done of $goal applications sent today',
              excludeSemantics: true,
              child: SizedBox(
                height: 220,
                width: 220,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: math.min(1, done / goal)),
                  duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, child) => CustomPaint(painter: _Ring(v), child: child),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('$done', style: context.t.displayLarge),
                    const SizedBox(height: 4),
                    Text(done >= goal ? 'Goal reached' : 'of $goal applied', style: context.t.bodySmall),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 20),
            _Week(week, goal),
            const SizedBox(height: 20),
            SizedBox(
                width: double.infinity,
                child: FilledButton(
                    onPressed: () => queue.isEmpty ? openCity() : applyQueue(context, store), child: Text(queue.isEmpty ? 'Find $city roles' : 'Apply to ${plural(queue.length, 'queued role')}'))),
          ]),
        ),
        const SizedBox(height: 10),
        Row(children: [
          tile('${cityJobs.length}', '$city roles open', C.ink, openCity),
          const SizedBox(width: 10),
          tile('${open.where((j) => j.isNew).length}', 'New in 3 days', C.accent, () {
            store.sort = 'newest';
            openTab('elsewhere');
          }),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          tile('${closing.length}', 'Closing within 3 days', closing.isEmpty ? C.ink : C.amber, () => _list(context, 'Closing within 3 days', () => store.sorted(store.allOpen.where((j) => j.closingSoon), 'deadline'))),
          const SizedBox(width: 10),
          tile('$follow', 'Need a follow-up', follow == 0 ? C.ink : C.mint, () => openPage(3)),
        ]),
        if (store.mailReplies.isNotEmpty) ...[
          const SizedBox(height: 10),
          Panel(
            onTap: () => openMail(context, store),
            child: Row(children: [
              Expanded(child: Text('${store.mailReplies.length} ${store.mailReplies.length == 1 ? 'answer' : 'answers'} to your applications', style: context.t.titleMedium)),
              const Icon(Icons.chevron_right_rounded, color: C.dim),
            ]),
          ),
        ],
        if (!store.profileReady) ...[
          const SizedBox(height: 10),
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
        if (picks.isNotEmpty) Padding(padding: const EdgeInsets.fromLTRB(4, 28, 4, 12), child: Text('New in $city', style: context.t.titleLarge)),
        for (final j in picks) Padding(padding: const EdgeInsets.only(bottom: 10), child: JobCard(key: ValueKey(j.key), store: store, job: j)),
      ]),
    );
  }

  void _list(BuildContext context, String title, List<Job> Function() jobs) => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ListenableBuilder(
          listenable: store,
          builder: (context, _) => Scaffold(
              appBar: AppBar(backgroundColor: C.bg, title: Text(title, style: context.t.titleLarge)),
              body: Page640(children: [
                for (final j in jobs()) Padding(padding: const EdgeInsets.only(bottom: 10), child: JobCard(key: ValueKey(j.key), store: store, job: j)),
                if (jobs().isEmpty) Padding(padding: const EdgeInsets.only(top: 60), child: Text('Nothing is closing soon.', textAlign: TextAlign.center, style: context.t.bodySmall)),
              ])))));
}

class _Ring extends CustomPainter {
  _Ring(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    const w = 16.0, start = math.pi * .75, sweep = math.pi * 1.5;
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

class _Week extends StatelessWidget {
  const _Week(this.week, this.goal);
  final List<int> week;
  final int goal;
  @override
  Widget build(BuildContext context) {
    final top = math.max(goal, week.reduce(math.max)), now = DateTime.now();
    return Row(children: [
      for (final (i, n) in week.indexed)
        Expanded(
          child: Semantics(
            label: '${plural(n, 'application')}, ${6 - i} days ago',
            excludeSemantics: true,
            child: Column(children: [
              SizedBox(
                height: 44,
                child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Container(width: 10, height: math.max(10, 44 * n / top), decoration: BoxDecoration(color: n == 0 ? C.raised : n >= goal ? C.mint : C.accent, borderRadius: BorderRadius.circular(5)))),
              ),
              const SizedBox(height: 6),
              Text(const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][now.subtract(Duration(days: 6 - i)).weekday - 1], style: TextStyle(fontSize: 12, color: i == 6 ? C.ink : C.dim)),
            ]),
          ),
        ),
    ]);
  }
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
              FilledButton(onPressed: u.download, child: const Text('Update')),
              if (r!.build != store.skippedBuild) OutlinedButton(onPressed: () => store.skippedBuild = r.build, child: const Text('Skip this version')),
            ] else if (u.state == UpdateState.ready)
              FilledButton(onPressed: u.install, child: const Text('Install'))
            else if (u.state != UpdateState.checking)
              OutlinedButton(onPressed: u.check, child: const Text('Check for updates')),
          ]),
      ]),
    );
  }
}
