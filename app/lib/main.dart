import 'package:material_ui/material_ui.dart';
import 'dart:async';

import 'package:flutter/services.dart';

import 'alerts.dart';
import 'job_card.dart';
import 'jobs_page.dart';
import 'me_page.dart';
import 'store.dart';
import 'theme.dart';
import 'today_page.dart';
import 'track_pages.dart';
import 'updater.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = Store();
  await store.init();
  unawaited(startAlerts(store));
  runApp(JobRadar(store: store, updater: Updater()..check()));
}

class JobRadar extends StatelessWidget {
  const JobRadar({super.key, required this.store, required this.updater});
  final Store store;
  final Updater updater;
  @override
  Widget build(BuildContext context) => AnnotatedRegion(
        value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: C.bg),
        child: MaterialApp(title: 'Job Radar', debugShowCheckedModeBanner: false, theme: appTheme(), home: Shell(store: store, updater: updater)),
      );
}

const _pages = [
  ('Today', Icons.radar_rounded),
  ('Jobs', Icons.work_outline_rounded),
  ('Queue', Icons.bookmark_border_rounded),
  ('Applied', Icons.check_circle_outline_rounded),
  ('Me', Icons.person_outline_rounded),
];

class Shell extends StatefulWidget {
  const Shell({super.key, required this.store, required this.updater});
  final Store store;
  final Updater updater;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _page = 0;
  late String _tab = widget.store.orderedTabs.first.id;

  late final AppLifecycleListener _life = AppLifecycleListener(onResume: () => unawaited(widget.updater.resumed()));

  @override
  void initState() {
    super.initState();
    _life;
    tappedAlert.addListener(_openAlert);
    widget.store.addListener(_openAlert); // the list may still be loading when an alert starts the app
    WidgetsBinding.instance.addPostFrameCallback((_) => _openAlert());
  }

  @override
  void dispose() {
    _life.dispose();
    tappedAlert.removeListener(_openAlert);
    widget.store.removeListener(_openAlert);
    super.dispose();
  }

  void _openAlert() {
    final key = tappedAlert.value;
    if (key == null || widget.store.jobs.isEmpty || !mounted) return;
    tappedAlert.value = null;
    final j = widget.store.jobs.where((j) => j.key == key).firstOrNull;
    if (j != null) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? showJob(context, widget.store, j) : null);
  }

  void _go(int i) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _page = i);
  }

  void _openTab(String t) => setState(() {
        _page = 1;
        _tab = t;
      });

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([widget.store, widget.updater]),
        builder: (context, _) {
          final s = widget.store;
          final body = switch (_page) {
            0 => TodayPage(store: s, updater: widget.updater, openPage: _go, openTab: _openTab),
            1 => JobsPage(store: s, tab: _tab, onTab: (t) => setState(() => _tab = t)),
            2 => QueuePage(store: s),
            3 => AppliedPage(store: s),
            _ => MePage(store: s, updater: widget.updater),
          };
          return PopScope(
            canPop: _page == 0,
            onPopInvokedWithResult: (did, _) => did ? null : _go(0),
            child: Scaffold(
              extendBody: true,
              body: SafeArea(bottom: false, child: body),
              bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0 ? null : _Nav(page: _page, queued: s.queue.length, onTap: _go),
            ),
          );
        },
      );
}

/// Floating pill; the current page shows its name.
class _Nav extends StatelessWidget {
  const _Nav({required this.page, required this.queued, required this.onTap});
  final int page, queued;
  final ValueChanged<int> onTap;
  @override
  Widget build(BuildContext context) => SafeArea(
        minimum: const EdgeInsets.only(bottom: 14),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Material(
            color: C.raised,
            elevation: 12,
            shadowColor: Colors.black,
            shape: const StadiumBorder(),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (final (i, (label, icon)) in _pages.indexed)
                  Semantics(
                    selected: i == page,
                    button: true,
                    label: label,
                    excludeSemantics: true,
                    child: Material(
                      color: i == page ? C.ink : Colors.transparent,
                      shape: const StadiumBorder(),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () => onTap(i),
                        child: Container(
                          height: 50,
                          constraints: const BoxConstraints(minWidth: 50),
                          padding: EdgeInsets.symmetric(horizontal: i == page ? 16 : 13),
                          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
                            Badge(isLabelVisible: i == 2 && queued > 0, label: Text('$queued'), backgroundColor: C.accent, textColor: C.onAccent, child: Icon(icon, size: 23, color: i == page ? C.bg : C.dim)),
                            if (i == page) ...[const SizedBox(width: 8), Text(label, textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15), style: const TextStyle(fontWeight: FontWeight.w600, color: C.bg))],
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      );
}
