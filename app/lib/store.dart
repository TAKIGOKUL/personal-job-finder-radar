import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'alerts.dart';
import 'kit.dart';
import 'mail.dart';
import 'referrals.dart';
import 'rules.dart';
import 'signin.dart' if (dart.library.js_interop) 'signin_web.dart';

const jobsUrl = 'https://takigokul.github.io/personal-job-finder-radar/data/jobs.json';
const _runsUrl = 'https://api.github.com/repos/TAKIGOKUL/personal-job-finder-radar/actions/workflows/refresh.yml/runs?per_page=10';
const _searching = 'Searching job sites now. New jobs load by themselves.';
const refreshUrl = 'https://github.com/TAKIGOKUL/personal-job-finder-radar/actions/workflows/refresh.yml';
// The website's public project address and publishable key (docs/sync-config.js); each account can read only its own rows.
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_KEY');
const _table = 'radar_items';

typedef Json = Map<String, dynamic>;

/// What you type once and reuse in every application. Kept on this device and in your own account.
const profileFields = [
  ('name', 'Full name'), ('email', 'Email'), ('phone', 'Phone'), ('city', 'City'), ('linkedin', 'LinkedIn link'), ('github', 'GitHub link'),
  ('portfolio', 'Portfolio link'), ('degree', 'Degree'), ('college', 'College'), ('gradYear', 'Graduation year'), ('cgpa', 'CGPA'),
  ('skills', 'Key skills'), ('experience', 'Years of experience'), ('expected', 'Expected pay'), ('current', 'Current pay'), ('notice', 'Notice period'),
];
const defaultNote = '''Hello,

I'm applying for the {role} role at {company}. I have hands-on experience with {skills}, and I'd like to bring that to your team.

My CV has the details. I'm available for an interview at your convenience.

Regards,
{name}
{phone}''';

const stages = {'applied': 'Applied', 'interview': 'Interview', 'offer': 'Offer', 'rejected': 'Closed'};

(String, List<Job>, Map<String, Json>) _parseJobs(String body) {
  final d = jsonDecode(body) as Json;
  final jobs = mergeJobs((d['jobs'] as List).cast())..forEach((j) => j.warm());
  return ('${d['built_at']}', jobs, {for (final e in ((d['sources'] as Map?) ?? const {}).entries) if (e.value case final Json s) '${e.key}': s});
}

class Store extends ChangeNotifier {
  late SharedPreferences _p;
  List<Job> jobs = [];
  DateTime? builtAt;
  bool loading = false;
  String? loadError;

  Json marks = {}, _markSnap = {}, _refsGone = {}, profile = {};
  List<Json> _refs = [];
  Map<String, String> _refSnap = {};

  Object? _get(String k) {
    final s = _p.getString('jr.$k');
    try {
      return s == null ? null : jsonDecode(s);
    } on FormatException {
      return null;
    }
  }

  void _set(String k, Object v) => unawaited(_p.setString('jr.$k', jsonEncode(v)));

  Future<void> init({bool background = false}) async {
    _p = await SharedPreferences.getInstance();
    marks = (_get('marks') as Json?) ?? {};
    _markSnap = {for (final e in marks.entries) e.key: _strip(e.value as Json)};
    _refsGone = (_get('refsGone') as Json?) ?? {};
    _refs = ((_get('refs') as List?) ?? []).cast<Json>();
    _snapRefs();
    profile = (_get('profile') as Json?) ?? {};
    final k = _get('kit');
    if (k is Json) kit = Kit(k);
    _setAt = (_get('setAt') as Json?) ?? {};
    _setSnap = _settings();
    _loadMail();
    if (background) return _readJobs(_p.getString('jr.jobs'));
    unawaited(_readJobs(_p.getString('jr.jobs')).then((_) => refresh(mailToo: false)));
    final last = DateTime.tryParse(_p.getString('jr.mailAt') ?? '');
    if (last == null || DateTime.now().difference(last).inHours >= 3) unawaited(checkMail());
    if (_p.getBool('jr.oldSite') != true) {
      importOldSite(oldSiteData('marks'), oldSiteData('refs'));
      unawaited(_p.setBool('jr.oldSite', true));
    }
    unawaited(_initSync());
  }

  // ---------- jobs ----------
  /// Read and sorted into tabs off the main thread, so the app opens without a stutter.
  Future<void> _readJobs(String? body) async {
    if (body == null) return;
    final (d, list, src) = await compute(_parseJobs, body);
    _feed = list;
    _merge();
    unawaited(scheduleAlerts(this));
    builtAt = DateTime.tryParse(d);
    sources = src;
    notifyListeners();
  }

  /// How the search started on GitHub is going, in words. Null when there is none.
  String? searchNote;
  bool _watching = false;

  /// Follows the newest search on GitHub and loads its jobs when it is done.
  Future<void> watchSearch() async {
    if (_watching) return;
    _watching = true;
    void say(String? s) {
      searchNote = s;
      notifyListeners();
    }

    say('Waiting for the search to start on GitHub');
    final from = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
    var seen = false;
    // GitHub allows 60 of these questions an hour.
    for (var i = 0; i < 45; i++) {
      await Future<void>.delayed(const Duration(seconds: 30));
      if (!seen && i >= 10) break; // it was never started
      try {
        final r = await http.get(Uri.parse(_runsUrl), headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 20));
        if (r.statusCode != 200) continue;
        final run = searchRun(jsonDecode(r.body) as Json, from);
        if (run == null) continue;
        seen = true;
        if (run['status'] != 'completed') {
          if (searchNote != _searching) say(_searching);
          continue;
        }
        _watching = false;
        if (run['conclusion'] != 'success') return say('The search didn’t finish. Open GitHub to see why.');
        say(null);
        await refresh();
        return;
      } catch (_) {
        // offline for a moment: ask again
      }
    }
    _watching = false;
    say(null);
  }

  /// The newest search that you or the daily timer started, still going or begun after [from].
  @visibleForTesting
  static Json? searchRun(Json reply, DateTime from) => (reply['workflow_runs'] as List? ?? const [])
      .cast<Json>()
      .where((r) => r['event'] != 'push' && (r['status'] != 'completed' || (DateTime.tryParse('${r['created_at']}')?.isAfter(from) ?? false)))
      .firstOrNull;

  /// How each job source did on the last refresh.
  Map<String, Json> sources = {};
  int get sourcesFailed => sources.values.where((s) => s['ok'] == false).length;

  Future<void> refresh({bool mailToo = true}) async {
    if (loading) return;
    if (mailToo) unawaited(checkMail());
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      final r = await http.get(Uri.parse('$jobsUrl?t=${DateTime.now().millisecondsSinceEpoch ~/ 60000}')).timeout(const Duration(seconds: 30));
      if (r.statusCode != 200) throw Exception('the site answered ${r.statusCode}');
      final body = utf8.decode(r.bodyBytes);
      if (body != _p.getString('jr.jobs') || jobs.isEmpty) await _readJobs(body);
      unawaited(_p.setString('jr.jobs', body).catchError((_) => false)); // offline copy; a full browser store is fine
    } catch (e) {
      loadError = jobs.isEmpty ? 'Couldn’t load the jobs. Check your connection and pull down to retry.' : 'Offline: showing the last saved list.';
    }
    loading = false;
    notifyListeners();
  }

  List<Job> get referrals => [for (final r in _refs) Job(r)].where((j) => !j.referralExpired).toList();
  List<Job> tab(String id) => id == 'referrals' ? referrals : jobs.where((j) => inTab(id, j)).toList();
  List<Job> get allOpen => {for (final j in jobs.where((j) => j.eligible || j.isGermany || j.isWalkin).followedBy(referrals)) j.key: j}.values.where((j) => viewOf(j) == 'open').toList();

  // ---------- marks: same ids and shape as the website ----------
  static String _strip(Json m) => jsonEncode({...m}..remove('at'));
  Json markOf(Job j) => (marks[j.markId] as Json?) ?? const {};
  bool saved(Job j) => markOf(j)['saved'] == true;
  String viewOf(Job j) {
    final m = markOf(j);
    return m['deleted'] == true ? 'deleted' : m['applied'] == true ? 'applied' : 'open';
  }

  /// Applies [patch] and returns an undo.
  VoidCallback mark(Job j, Json patch) {
    final before = marks[j.markId] as Json?;
    final next = <String, dynamic>{...?before, ...patch, 'key': j.key, 'title': j.title, 'company': j.company};
    if (patch['applied'] == true) {
      next['applied_at'] = DateTime.now().toUtc().toIso8601String();
      next['stage'] = 'applied';
      next['saved'] = false;
      next['job'] = {for (final k in const ['title', 'company', 'location', 'apply_url', 'category', 'source']) k: j.raw[k]}; // outlives the listing
      if (j.referral) next.remove('job');
    }
    final empty = next['applied'] != true && next['deleted'] != true && next['saved'] != true;
    _putMark(j.markId, empty ? null : next);
    return () => _putMark(j.markId, before);
  }

  void setStage(String id, String stage) => _putMark(id, {...marks[id] as Json, 'stage': stage, 'stage_at': DateTime.now().toUtc().toIso8601String()});
  void setNote(String id, String note) => _putMark(id, {...marks[id] as Json, 'note': note});
  void unapply(String id) => _putMark(id, null);

  /// A cleared mark stays as { at }, so the change reaches other devices.
  void _putMark(String id, Json? m) {
    final next = <String, dynamic>{...?m, 'at': DateTime.now().toUtc().toIso8601String()};
    marks[id] = next;
    _markSnap[id] = _strip(next);
    _set('marks', marks);
    _scheduleSync();
    _alertTimer?.cancel();
    _alertTimer = Timer(const Duration(seconds: 3), () => scheduleAlerts(this));
    notifyListeners();
  }

  Timer? _alertTimer;
  List<Job> get queue => sorted(jobs.followedBy(referrals).where((j) => saved(j) && viewOf(j) == 'open' && !j.expired), 'deadline');

  List<MapEntry<String, Json>> get applications => [
        for (final e in marks.entries)
          if ((e.value as Json)['applied'] == true && (e.value as Json)['deleted'] != true) MapEntry(e.key, e.value as Json),
      ]..sort((a, b) => '${b.value['applied_at'] ?? b.value['at']}'.compareTo('${a.value['applied_at'] ?? a.value['at']}'));

  static DateTime? appliedAt(Json m) => DateTime.tryParse('${m['applied_at'] ?? m['at']}')?.toLocal();

  /// Applied over a week ago with no news.
  static bool needsFollowUp(Json m) =>
      (m['stage'] ?? 'applied') == 'applied' && appliedAt(m) != null && DateTime.now().difference(appliedAt(m)!).inDays >= 7;

  /// Applications sent on each day.
  Map<DateTime, int> get perDay {
    final out = <DateTime, int>{};
    for (final e in applications) {
      final a = appliedAt(e.value);
      if (a != null) out.update(DateTime.utc(a.year, a.month, a.day), (n) => n + 1, ifAbsent: () => 1);
    }
    return out;
  }

  /// Days in a row with an application. Today still counts as open until it is over.
  static ({int now, int best}) streaks(Map<DateTime, int> days, DateTime today) {
    const one = Duration(days: 1);
    var best = 0, now = 0;
    for (final d in days.keys) {
      if (days.containsKey(d.subtract(one))) continue;
      var n = 1;
      while (days.containsKey(d.add(one * n))) {
        n++;
      }
      if (n > best) best = n;
      if (!d.add(one * (n - 1)).isBefore(today.subtract(one))) now = n;
    }
    return (now: now, best: best);
  }

  /// Applications sent on each of the last 7 days, today last.
  List<int> get week {
    final out = List.filled(7, 0), t = today();
    for (final e in applications) {
      final a = appliedAt(e.value);
      if (a == null) continue;
      final d = t.difference(DateTime.utc(a.year, a.month, a.day)).inDays;
      if (d >= 0 && d < 7) out[6 - d]++;
    }
    return out;
  }

  // ---------- job mail: more Gmail accounts, read on this device ----------
  List<Job> _feed = [];
  List<Json> _mailJobs = [], mailReplies = [];
  List<String> mailAccounts = [];
  final Map<String, String> mailErrors = {};
  bool mailBusy = false;
  int mailJobCount(String email) => _mailJobs.where((j) => j['account'] == email).length;

  void _loadMail() {
    mailAccounts = _p.getStringList('jr.mailAccounts') ?? [];
    _mailJobs = ((_get('mailJobs') as List?) ?? []).cast<Json>();
    mailReplies = ((_get('mailReplies') as List?) ?? []).cast<Json>();
  }

  /// The daily list first, then jobs that only your mail has. Mail jobs go after 30 days, like other one-off posts.
  void _merge() {
    final limit = DateTime.now().subtract(const Duration(days: 30)).toIso8601String();
    _mailJobs = [for (final j in _mailJobs) if ('${j['first_seen']}'.compareTo(limit) > 0) j];
    final known = {for (final j in _feed) j.key};
    jobs = [..._feed, for (final j in mergeJobs(_mailJobs)) if (!known.contains(j.key)) j];
  }

  void _saveMail() {
    unawaited(_p.setStringList('jr.mailAccounts', mailAccounts));
    _set('mailJobs', _mailJobs);
    _set('mailReplies', mailReplies);
    _merge();
    notifyListeners();
  }

  /// Asks Google for permission, then reads the mailbox. The account is kept only if that works. Returns the jobs found.
  Future<int> addMail(String email) async {
    mailBusy = true;
    notifyListeners();
    try {
      final r = await readMailbox(email, ask: true);
      if (!mailAccounts.contains(email)) mailAccounts = [...mailAccounts, email];
      _takeMail(email, r);
      return r.jobs.length;
    } finally {
      mailBusy = false;
      _saveMail();
    }
  }

  void _takeMail(String email, MailResult r) {
    _mailJobs = {for (final j in _mailJobs) '${j['account']} ${j['apply_url']}': j, for (final j in r.jobs) '$email ${j['apply_url']}': j}.values.toList();
    mailReplies = [for (final x in mailReplies) if (x['account'] != email) x, ...r.replies]..sort((a, b) => '${b['date']}'.compareTo('${a['date']}'));
    mailErrors.remove(email);
  }

  Future<void> removeMail(String email) async {
    mailAccounts = [for (final e in mailAccounts) if (e != email) e];
    mailErrors.remove(email);
    _mailJobs = [for (final j in _mailJobs) if (j['account'] != email) j];
    mailReplies = [for (final r in mailReplies) if (r['account'] != email) r];
    _saveMail();
  }

  Future<void> checkMail() async {
    if (mailBusy || mailAccounts.isEmpty || kIsWeb) return;
    mailBusy = true;
    notifyListeners();
    for (final email in [...mailAccounts]) {
      try {
        final r = await readMailbox(email);
        if (mailAccounts.contains(email)) _takeMail(email, r); // it may have been removed meanwhile
      } catch (e) {
        mailErrors[email] = e is MailError ? e.message : 'Couldn’t read this mailbox: $e';
      }
    }
    mailBusy = false;
    unawaited(_p.setString('jr.mailAt', DateTime.now().toIso8601String()));
    _saveMail();
  }

  // ---------- small settings ----------
  /// Cities to put first, in order.
  List<String> get cities {
    final l = _p.getStringList('jr.cities');
    return l == null ? const ['kochi'] : [for (final c in l) if (cityChoices.any((x) => x.id == c)) c];
  }

  set cities(List<String> v) => _pref(() {
        _p.setStringList('jr.cities', v);
        unawaited(scheduleAlerts(this));
      });

  /// The website's tabs, with the user's cities moved to the front in their order.
  List<TabInfo> get orderedTabs {
    final front = [for (final c in cities) ...tabs.where((t) => t.id == c)];
    return [...front, ...tabs.where((t) => !front.contains(t))];
  }

  /// Open walk-in drives in Kochi, the soonest first.
  List<Job> get kochiWalkins => sorted(allOpen.where((j) => j.isKochiWalkin), 'deadline');

  /// Walk-ins you were already notified about.
  Set<String> get toldWalkins => {...?_p.getStringList('jr.toldWalkins')};
  set toldWalkins(Set<String> v) => unawaited(_p.setStringList('jr.toldWalkins', v.toList()));

  List<Job> sorted(Iterable<Job> jobs, String sort) => sortJobs(jobs, sort, cities);

  /// Job alerts a day; 0 is off.
  int get alertsPerDay => _p.getInt('jr.alerts') ?? 5;
  set alertsPerDay(int v) => _pref(() {
        _p.setInt('jr.alerts', v);
        unawaited(scheduleAlerts(this));
      });
  int get goal => _p.getInt('jr.goal') ?? 5;
  set goal(int v) => _pref(() => _p.setInt('jr.goal', v));
  String get sort => _p.getString('jr.app.sort') ?? 'salary-desc';
  set sort(String v) => _pref(() => _p.setString('jr.app.sort', v));
  String get cat => tech.contains(_p.getString('jr.app.cat')) ? _p.getString('jr.app.cat')! : 'all';
  set cat(String v) => _pref(() => _p.setString('jr.app.cat', v));
  String get note => _p.getString('jr.note') ?? defaultNote;
  set note(String v) => _pref(() => _p.setString('jr.note', v));
  String? get cvPath => _p.getString('jr.cv');
  set cvPath(String? v) => _pref(() => v == null ? _p.remove('jr.cv') : _p.setString('jr.cv', v));
  /// Which assistants the Ask buttons offer: 'claude', 'gemini' or 'both'.
  String get assistant => const ['claude', 'gemini'].contains(_p.getString('jr.assistant')) ? _p.getString('jr.assistant')! : 'both';
  set assistant(String v) => _pref(() => _p.setString('jr.assistant', v));
  String get claudeChat => _p.getString('jr.claudeChat') ?? '';
  set claudeChat(String v) => _pref(() => _p.setString('jr.claudeChat', v));
  String get resumeText => _p.getString('jr.resume') ?? '';
  set resumeText(String v) => _pref(() => _p.setString('jr.resume', v));

  /// Your application style, resumes and wording. Imported from a file.
  Kit? kit;
  void setKit(Json? j) {
    kit = j == null ? null : Kit(j);
    j == null ? _p.remove('jr.kit') : _set('kit', j);
    if (j != null) {
      for (final e in (j['profile'] as Map? ?? const {}).entries) {
        if (pf('${e.key}').isEmpty) profile['${e.key}'] = '${e.value}';
      }
      _set('profile', profile);
      filled++;
    }
    _stampSettings();
    notifyListeners();
  }

  /// Job descriptions read in this session.
  final Map<String, String> descriptions = {};
  int get skippedBuild => _p.getInt('jr.skipBuild') ?? 0;
  set skippedBuild(int v) => _pref(() => _p.setInt('jr.skipBuild', v));
  void _pref(void Function() f) {
    f();
    _stampSettings();
    notifyListeners();
  }

  void setProfile(String k, String v) {
    profile[k] = v.trim();
    _set('profile', profile);
    _stampSettings();
    notifyListeners();
  }

  /// Fills empty details from a CV. What you typed yourself stays. Returns how many were added.
  int fillFromCv(Map<String, String> found, String text) {
    var n = 0;
    for (final (k, _) in profileFields) {
      final v = found[k] ?? '';
      if (v.isEmpty || pf(k).isNotEmpty) continue;
      profile[k] = v;
      n++;
    }
    if (resumeText.isEmpty && text.trim().isNotEmpty) _p.setString('jr.resume', text.trim());
    _set('profile', profile);
    filled++;
    _stampSettings();
    notifyListeners();
    return n;
  }

  /// Changes when details were filled in for you, so open text fields show them.
  int filled = 0;

  String pf(String k) => '${profile[k] ?? ''}';
  bool get profileReady => pf('name').isNotEmpty && pf('email').isNotEmpty && pf('phone').isNotEmpty;

  String noteFor(Job j) => note
      .replaceAll('{role}', j.title)
      .replaceAll('{company}', j.company)
      .replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => pf(m[1]!))
      .trim();

  // ---------- referrals ----------
  void _snapRefs() => _refSnap = {for (final r in _refs) Job(r).key: _strip(r)};

  void _saveRefs(List<Json> next) {
    final now = DateTime.now().toUtc().toIso8601String();
    next = [for (final r in next) _refSnap[Job(r).key] == _strip(r) ? r : {...r, 'at': now}];
    final keys = {for (final r in next) Job(r).key};
    for (final k in _refSnap.keys) {
      if (!keys.contains(k)) _refsGone[k] = now;
    }
    keys.forEach(_refsGone.remove);
    _refs = next;
    _snapRefs();
    _set('refs', _refs);
    _set('refsGone', _refsGone);
    _scheduleSync();
    notifyListeners();
  }

  /// Posts past their deadline, or older than 30 days without one. They are not listed.
  int get closedReferrals => _refs.where((r) => Job(r).referralExpired).length;
  int get referralCount => _refs.length;

  /// Removes closed posts, or all of them. Returns an undo.
  VoidCallback removeReferrals({bool closedOnly = false}) {
    final before = [..._refs];
    _saveRefs([if (closedOnly) for (final r in _refs) if (!Job(r).referralExpired) r]);
    return () => _saveRefs(before);
  }

  /// Returns how many new posts were added, or null when the text has none.
  int? addReferrals(String text) {
    final d = DateTime.now().toIso8601String().substring(0, 10);
    final found = parseReferrals(text, d);
    if (found.isEmpty) return null;
    final map = {for (final r in _refs) Job(r).key: r};
    var fresh = 0;
    for (final r in found) {
      final k = Job(r).key, old = map[k];
      if (old == null) fresh++;
      if (old != null && '${old['first_seen']}'.compareTo('${r['first_seen']}') < 0) r['first_seen'] = old['first_seen'];
      map[k] = r;
    }
    _saveRefs(map.values.toList());
    return fresh;
  }

  // ---------- import: the website's backup, referral posts or a style kit ----------
  /// Reads any file this app or the website can save. Returns what happened, in words.
  /// Throws a [FormatException] with a readable reason when the file is something else.
  String importData(String text) {
    Object? j;
    try {
      j = jsonDecode(text);
    } on FormatException {
      j = null; // plain text: referral posts
    }
    if (j is Json && j['kind'] == 'job-radar-kit') {
      setKit(Kit.check(j));
      return 'Your application style is ready.';
    }
    final from = j is Json ? (j['marks'] is Json ? j['marks'] as Json : j) : null;
    final found = {
      for (final e in (from ?? const {}).entries)
        if (e.value case final Json m when RegExp(r'^m[0-9a-z]+$').hasMatch(e.key) && (m['applied'] == true || m['deleted'] == true || m['saved'] == true)) e.key: m,
    };
    if (found.isNotEmpty) return _importMarks(found);
    final n = addReferrals(text);
    if (n == null) throw const FormatException('Nothing to import here. Choose job-radar-marks.json or your referral posts.');
    return n == 0 ? 'You already have these referral posts.' : 'Added $n referral ${n == 1 ? 'post' : 'posts'}.';
  }

  /// Takes over what the earlier website saved in this browser. What is here already stays, unless the old change is newer.
  @visibleForTesting
  void importOldSite(String? marksJson, String? refsJson) {
    Object? read(String? s) {
      try {
        return s == null ? null : jsonDecode(s);
      } on FormatException {
        return null;
      }
    }

    if (read(marksJson) case final Json m when m.isNotEmpty) _importMarks({for (final e in m.entries) if (e.value is Json) e.key: e.value as Json});
    if (read(refsJson) case final List l when l.isNotEmpty) {
      final have = {for (final r in _refs) Job(r).key};
      final add = [for (final r in l.whereType<Json>()) if (!have.contains(Job(r).key) && !_refsGone.containsKey(Job(r).key)) r];
      if (add.isNotEmpty) _saveRefs([..._refs, ...add]);
    }
  }

  /// Every applied, deleted and queued job, in the website's backup format.
  (String, int) backup() {
    final out = {for (final e in marks.entries) if (e.value case final Json m when m['applied'] == true || m['deleted'] == true || m['saved'] == true) e.key: m};
    return (const JsonEncoder.withIndent(' ').convert(out), out.length);
  }

  /// The newest change to each job wins, as in sync. Entries without a date only fill gaps.
  String _importMarks(Json found) {
    var applied = 0, deleted = 0, saved = 0;
    for (final e in found.entries) {
      final m = e.value as Json, old = marks[e.key] as Json?, at = '${m['at'] ?? ''}';
      if (old != null && at.compareTo('${old['at'] ?? ''}') <= 0) continue;
      // Keeps an old application from counting as sent today.
      final next = <String, dynamic>{...?old, ...m, 'at': at, if (m['applied'] == true) 'applied_at': m['applied_at'] ?? old?['applied_at'] ?? at};
      marks[e.key] = next;
      _markSnap[e.key] = _strip(next);
      m['deleted'] == true ? deleted++ : m['applied'] == true ? applied++ : saved++;
    }
    final n = applied + deleted + saved;
    if (n == 0) return 'You already have everything in this backup.';
    _set('marks', marks);
    _scheduleSync();
    unawaited(scheduleAlerts(this));
    notifyListeners();
    return 'Imported ${[if (applied > 0) '$applied applied', if (deleted > 0) '$deleted deleted', if (saved > 0) '$saved saved'].join(', ')}.';
  }

  // ---------- sync: the newest change to each item wins, as on the website ----------
  bool syncReady = false, syncing = false;
  bool _again = false;
  String? syncError;
  DateTime? lastSync;
  Timer? _timer;
  User? get user => syncReady ? Supabase.instance.client.auth.currentUser : null;

  Future<void> _initSync() async {
    if (_supabaseUrl.isEmpty || _supabaseKey.isEmpty) return;
    try {
      await Supabase.initialize(url: _supabaseUrl, publishableKey: _supabaseKey);
      syncReady = true;
      Supabase.instance.client.auth.onAuthStateChange.listen((s) {
        notifyListeners();
        if (s.event == AuthChangeEvent.signedIn || s.event == AuthChangeEvent.initialSession) syncNow();
      }, onError: (Object e) {
        syncError = '$e';
        notifyListeners();
      });
      Timer.periodic(const Duration(minutes: 2), (_) => syncNow());
    } catch (e) {
      syncError = '$e';
    }
    notifyListeners();
  }

  Future<void> signIn() => kIsWeb
      ? Supabase.instance.client.auth.signInWithOAuth(OAuthProvider.google, redirectTo: Uri.base.removeFragment().replace(query: '').toString().replaceAll('?', ''))
      : signInOnDevice();
  Future<void> signOut() async {
    await Supabase.instance.client.auth.signOut();
    notifyListeners();
  }

  void _scheduleSync() {
    if (user == null) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1200), syncNow);
  }

  Future<void> syncNow() async {
    if (user == null) return;
    if (syncing) {
      _again = true;
      return;
    }
    syncing = true;
    syncError = null;
    notifyListeners();
    try {
      final db = Supabase.instance.client.from(_table);
      final remote = <String, Json>{'mark': {}, 'referral': {}, 'setting': {}};
      for (var from = 0;; from += 1000) {
        final rows = await db.select('kind,id,data').range(from, from + 999);
        for (final r in rows) {
          remote[r['kind']]?[r['id'] as String] = r['data'] ?? <String, dynamic>{};
        }
        if (rows.length < 1000) break;
      }
      final up = mergeRemote(remote['mark']!, remote['referral']!);
      final now = DateTime.now().toUtc().toIso8601String(), uid = user!.id;
      for (var i = 0; i < up.length; i += 500) {
        await db.upsert([for (final r in up.skip(i).take(500)) {...r, 'user_id': uid, 'updated_at': now}], onConflict: 'user_id,kind,id');
      }
      // On their own, so a table without settings still syncs jobs.
      final set = mergeSettings(remote['setting']!);
      if (set.isNotEmpty) await db.upsert([for (final r in set) {...r, 'user_id': uid, 'updated_at': now}], onConflict: 'user_id,kind,id');
      lastSync = DateTime.now();
    } catch (e) {
      syncError = '$e';
    }
    syncing = false;
    notifyListeners();
    if (_again) {
      _again = false;
      _scheduleSync();
    }
  }

  // ---------- settings that follow you to every device ----------
  Json _setAt = {}; // when each one last changed here
  Map<String, String> _setSnap = {};

  /// Everything you typed or chose, as JSON text by id. The CV file, Gmail accounts and app updates stay per device.
  Map<String, String> _settings() => {
        for (final (k, _) in profileFields) if (pf(k).isNotEmpty) 'profile.$k': jsonEncode(pf(k)),
        if (_p.getString('jr.note') case final v?) 'note': jsonEncode(v),
        if (resumeText.isNotEmpty) 'resume': jsonEncode(resumeText),
        if (claudeChat.isNotEmpty) 'claudeChat': jsonEncode(claudeChat),
        if (_p.getString('jr.assistant') != null) 'assistant': jsonEncode(assistant),
        if (kit != null) 'kit': jsonEncode(kit!.data),
        if (_p.getStringList('jr.cities') != null) 'cities': jsonEncode(cities),
        if (_p.getInt('jr.goal') case final v?) 'goal': jsonEncode(v),
        if (_p.getInt('jr.alerts') case final v?) 'alerts': jsonEncode(v),
      };

  void _stampSettings() {
    final next = _settings(), now = DateTime.now().toUtc().toIso8601String();
    var changed = false;
    for (final k in {...next.keys, ..._setSnap.keys}) {
      if (next[k] == _setSnap[k]) continue;
      _setAt[k] = now;
      changed = true;
    }
    if (!changed) return;
    _setSnap = next;
    _set('setAt', _setAt);
    _scheduleSync();
  }

  void _applySetting(String id, Object? v) {
    void text(String key) => v is String && v.isNotEmpty ? _p.setString(key, v) : _p.remove(key);
    if (id.startsWith('profile.')) {
      profile[id.substring(8)] = v is String ? v : '';
      return _set('profile', profile);
    }
    switch (id) {
      case 'note':
        text('jr.note');
      case 'resume':
        text('jr.resume');
      case 'claudeChat':
        text('jr.claudeChat');
      case 'assistant':
        text('jr.assistant');
      case 'kit':
        kit = v is Json ? Kit(v) : null;
        v is Json ? _set('kit', v) : _p.remove('jr.kit');
      case 'cities' when v is List:
        _p.setStringList('jr.cities', [for (final c in v) '$c']);
      case 'goal' when v is int:
        _p.setInt('jr.goal', v);
      case 'alerts' when v is int:
        _p.setInt('jr.alerts', v);
    }
  }

  /// The newest change to each setting wins. Settings from before this was tracked only fill gaps in the account.
  @visibleForTesting
  List<Json> mergeSettings(Json remote) {
    var changed = false;
    for (final e in remote.entries) {
      final d = e.value as Json, at = '${d['at'] ?? ''}', mine = '${_setAt[e.key] ?? ''}';
      if (at.compareTo(mine) <= 0) continue;
      if (jsonEncode(d['value']) != (_setSnap[e.key] ?? 'null')) {
        _applySetting(e.key, d['value']);
        changed = true;
      }
      _setAt[e.key] = at;
    }
    final now = _settings();
    if (changed) {
      filled++;
      unawaited(scheduleAlerts(this));
    }
    _setSnap = now;
    final up = <Json>[];
    for (final k in {...now.keys, ..._setAt.keys}) {
      final d = remote[k] as Json?, at = '${_setAt[k] ?? ''}';
      if (d != null && at.compareTo('${d['at'] ?? ''}') <= 0) continue;
      // An unstamped setting is given an old date, so any later change replaces it.
      if (at.isEmpty) _setAt[k] = '2000-01-01T00:00:00.000Z';
      up.add({'kind': 'setting', 'id': k, 'data': {'value': now[k] == null ? null : jsonDecode(now[k]!), 'at': _setAt[k]}});
    }
    _set('setAt', _setAt);
    return up;
  }

  /// Merges the account's rows into this device and returns the rows to upload.
  @visibleForTesting
  List<Json> mergeRemote(Json rMarks, Json rRefs) {
    bool newer(Object? a, Object? b) => '${a ?? ''}'.compareTo('${b ?? ''}') > 0;
    final up = <Json>[];
    for (final e in rMarks.entries) {
      final l = marks[e.key] as Json?, d = e.value as Json;
      if (l == null || newer(d['at'], l['at'])) {
        marks[e.key] = d;
        _markSnap[e.key] = _strip(d);
      }
    }
    for (final e in marks.entries) {
      final d = rMarks[e.key] as Json?;
      if (d == null || newer((e.value as Json)['at'], d['at'])) up.add({'kind': 'mark', 'id': e.key, 'data': e.value});
    }
    final live = {for (final r in _refs) Job(r).key: r};
    for (final e in rRefs.entries) {
      final l = live[e.key], gone = _refsGone[e.key], d = e.value as Json;
      if ((l == null && gone == null) || newer(d['at'], l != null ? l['at'] : gone)) {
        if (d['removed'] == true) {
          live.remove(e.key);
          _refsGone[e.key] = d['at'] ?? '';
        } else {
          live[e.key] = d;
          _refsGone.remove(e.key);
        }
      }
    }
    for (final e in live.entries) {
      final d = rRefs[e.key] as Json?;
      if (d == null || newer(e.value['at'], d['at'])) up.add({'kind': 'referral', 'id': e.key, 'data': e.value});
    }
    for (final e in _refsGone.entries) {
      final d = rRefs[e.key] as Json?;
      if (d != null && d['removed'] != true && newer(e.value, d['at'])) up.add({'kind': 'referral', 'id': e.key, 'data': {'removed': true, 'at': e.value}});
    }
    _refs = live.values.toList();
    _snapRefs();
    _set('marks', marks);
    _set('refs', _refs);
    _set('refsGone', _refsGone);
    return up;
  }
}
