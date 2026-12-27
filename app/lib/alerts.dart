import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:workmanager/workmanager.dart';

import 'job_card.dart' show fmtDate;
import 'rules.dart';
import 'home_widgets.dart';
import 'store.dart';

final _n = FlutterLocalNotificationsPlugin();
bool get _on => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
AndroidFlutterLocalNotificationsPlugin? get _android => _n.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

/// Key of the job whose alert was tapped.
final tappedAlert = ValueNotifier<String?>(null);

const _days = 4, _testId = 999;
const _style = AndroidNotificationDetails('jobs', 'Job alerts', channelDescription: 'New and closing jobs in your first city', icon: 'ic_alert', importance: Importance.high, priority: Priority.high);

const _walkinStyle = AndroidNotificationDetails('walkins', 'Kochi walk-in drives', channelDescription: 'As soon as a walk-in drive in Kochi is found', icon: 'ic_alert', importance: Importance.max, priority: Priority.max);

typedef Alert = ({DateTime at, String title, String body, String key});

/// The coming alerts: [perDay] a day, spread evenly from 9 AM to 9 PM, for the first city in the user's order.
/// Closing jobs come first, then new ones, then the rest. The list starts over once every job has had a turn.
List<Alert> planAlerts(List<Job> open, List<String> cities, int perDay, DateTime now, {int days = _days}) {
  if (perDay <= 0) return [];
  final city = cities.firstOrNull;
  final jobs = sortJobs(open.where((j) => city == null || j.places.contains(city)), 'newest', cities);
  int weight(Job j) => j.isKochiWalkin ? 0 : j.closingSoon ? 1 : j.isNew ? 2 : 3;
  final list = [for (var w = 0; w < 4; w++) ...jobs.where((j) => weight(j) == w)];
  if (list.isEmpty) return [];
  final where = city == null ? '' : ' in ${cityLabel(city)}';
  final out = <Alert>[];
  // Starting from the day keeps the same jobs from leading every morning.
  var turn = 0;
  for (var d = 0; d < days; d++) {
    for (var i = 0; i < perDay; i++) {
      final at = DateTime(now.year, now.month, now.day + d, 9).add(Duration(minutes: perDay == 1 ? 0 : 720 * i ~/ (perDay - 1)));
      if (!at.isAfter(now)) continue;
      // Skip jobs that will have closed by then.
      Job? j;
      for (var k = 0; k < list.length && j == null; k++) {
        final c = list[turn++ % list.length];
        if (c.deadline == null || !c.deadline!.isBefore(DateTime.utc(at.year, at.month, at.day))) j = c;
      }
      if (j == null) return out;
      final left = j.deadline?.difference(DateTime.utc(at.year, at.month, at.day)).inDays;
      final facts = [if (j.isKochiWalkin) 'Walk-in drive', if (left != null && left <= 3) left == 0 ? 'Last day to apply' : 'Closes in $left ${left == 1 ? 'day' : 'days'}', if (j.salary != null) j.pay, '${list.length} open$where'];
      out.add((at: at, title: '${j.title} at ${j.company}', body: facts.join(' · '), key: j.key));
    }
  }
  return out;
}

bool _ready = false;
Future<void> _init() async {
  if (_ready) return;
  await _n.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('ic_alert')), onDidReceiveNotificationResponse: (r) => tappedAlert.value = r.payload);
  _ready = true;
}

Future<void> startAlerts(Store store) async {
  if (!_on) return;
  await _init();
  final launch = await _n.getNotificationAppLaunchDetails();
  if (launch?.didNotificationLaunchApp ?? false) tappedAlert.value = launch!.notificationResponse?.payload;
  await Workmanager().initialize(alertWorker);
  await Workmanager().registerPeriodicTask('refresh-jobs', 'refresh-jobs', frequency: const Duration(hours: 6), constraints: Constraints(networkType: NetworkType.connected), existingWorkPolicy: ExistingPeriodicWorkPolicy.keep);
  if (store.alertsPerDay > 0) await askToNotify();
  await scheduleAlerts(store);
}

Future<bool> askToNotify() async => !_on || (await _android?.requestNotificationsPermission() ?? false);

Future<void> _queue = Future.value();

/// Replaces the planned alerts. Runs one at a time, because several changes can come together.
Future<void> scheduleAlerts(Store store) => _queue = _queue.then((_) => _schedule(store)).catchError((Object e) => debugPrint('Alerts: $e'));

Future<void> _schedule(Store store) async {
  if (!_on || store.jobs.isEmpty) return;
  await _init();
  await _tellWalkins(store);
  await _n.cancelAllPendingNotifications();
  final plan = planAlerts(store.allOpen, store.cities, store.alertsPerDay, DateTime.now());
  for (final (i, a) in plan.indexed) {
    await _n.zonedSchedule(
        id: i, title: a.title, body: a.body, payload: a.key, scheduledDate: tz.TZDateTime.from(a.at, tz.UTC), notificationDetails: const NotificationDetails(android: _style), androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle);
  }
}

/// One notification for each walk-in drive in Kochi, as soon as it is found. Also sent when daily alerts are off.
Future<void> _tellWalkins(Store store) async {
  final now = store.kochiWalkins, told = store.toldWalkins;
  final fresh = now.where((j) => !told.contains(j.key)).toList();
  if (fresh.isEmpty || !(await _android?.areNotificationsEnabled() ?? false)) return;
  // Kept for good: a drive that leaves the list and comes back isn't news.
  store.toldWalkins = {...told, for (final j in fresh) j.key};
  for (final j in fresh.take(5)) {
    await _n.show(id: 1000 + j.key.hashCode % 100000, title: 'Walk-in in Kochi: ${j.title}', body: walkinLine(j), payload: j.key, notificationDetails: const NotificationDetails(android: _walkinStyle));
  }
}

/// "Example Ltd, Infopark Kochi. Last date 9 Jan"
String walkinLine(Job j) => '${j.company}, ${j.location}${j.deadline == null ? '' : '. Last date ${fmtDate(j.deadline!)}'}';

Future<void> sendAlertNow(Store store) async {
  if (!await askToNotify()) return;
  await _init();
  final a = planAlerts(store.allOpen, store.cities, 5, DateTime.now()).firstOrNull;
  if (a != null) await _n.show(id: _testId, title: a.title, body: a.body, payload: a.key, notificationDetails: const NotificationDetails(android: _style));
}

/// Runs every few hours, even with the app closed: gets the latest jobs and plans the next alerts.
@pragma('vm:entry-point')
void alertWorker() => Workmanager().executeTask((_, _) async {
      final s = Store();
      await s.init(background: true);
      await s.refresh(mailToo: false);
      await scheduleAlerts(s);
      await saveWidgets(s);
      return s.loadError == null;
    });
