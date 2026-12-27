/// The website's rules in Dart. The data (regexes, tabs, companies) is generated from docs/app.js,
/// and test/parity_test.dart checks the results against the website's own code.
library;

import 'dart:convert';

import 'site_rules.g.dart';

final Map<String, dynamic> _r = jsonDecode(siteRulesJson) as Map<String, dynamic>;
RegExp _re(String name) => RegExp((_r['re'] as Map)[name] as String, caseSensitive: false);

final int minMonthly = _r['minMonthly'] as int;
final List<String> tech = (_r['tech'] as List).cast<String>();
final _walkin = _re('WALKIN_RE'), _region = _re('REGION_RE'), _india = _re('INDIA_RE'), _remote = _re('REMOTE_RE');
final _open = _re('OPEN_RE'), _foreign = _re('FOREIGN_RE'), _germany = _re('GERMANY_RE');

class TabInfo {
  const TabInfo(this.id, this.label, this.lede);
  final String id, label, lede;
}

final List<TabInfo> tabs = [
  for (final t in _r['tabs'] as List) TabInfo(t['id'] as String, t['label'] as String, t['lede'] as String),
];

class Company {
  Company(Map m)
      : name = m['name'] as String,
        re = RegExp(m['re'] as String, caseSensitive: false),
        group = m['grp'] as String,
        program = m['prog'] as String,
        status = m['st'] as String,
        statusText = m['stx'] as String,
        note = m['note'] as String,
        url = m['url'] as String;
  final String name, group, program, status, statusText, note, url;
  final RegExp re;
}

final List<Company> companies = [for (final m in _r['companies'] as List) Company(m as Map)];
final List<(String, String)> companyGroups = [for (final g in _r['companyGroups'] as List) (g[0] as String, g[1] as String)];
final List<(String, String)> statusFilters = [for (final g in _r['statusFilters'] as List) (g[0] as String, g[1] as String)];

RegExp _i(String s) => RegExp(s, caseSensitive: false);
final _tvmRe = _i(r'trivandrum|thiruvananthapuram|technopark|kazhakoottam|tvm');
final _blrRe = _i(r'bangalore|bengaluru|whitefield|electronic city|koramangala|hsr layout');
final _kochiRe = _i(r'kochi|cochin|ernakulam|kakkanad|infopark|kalamassery|aluva|edappally|palarivattom|vyttila|kadavanthra|kadavanthara|smart ?city');
final _notKochiRe = _i(r'koratty|thrissur');
final _kochiName = _i(r'kochi|cochin|ernakulam');
final _unstatedPay = _i(r'not|negotiable|best in|competitive|^\s*paid\s*$');
final _space = RegExp(r'\s+');

DateTime? parseDate(Object? s) {
  if (s == null || '$s'.length < 10) return null;
  final m = RegExp(r'^(\d{4})-(\d\d)-(\d\d)').firstMatch('$s');
  return m == null ? null : DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

DateTime today() {
  final n = DateTime.now();
  return DateTime.utc(n.year, n.month, n.day);
}

/// Math.imul: exact on the web too, where ints are doubles.
int _imul(int a, int b) => (((a >>> 16) * b % 0x10000) * 0x10000 + (a & 0xffff) * b) % 0x100000000;

String markIdOf(String k) {
  var h = 2166136261;
  for (var i = 0; i < k.length; i++) {
    h = _imul((h ^ k.codeUnitAt(i)) & 0xffffffff, 16777619);
  }
  return 'm${h.toRadixString(36)}${k.length.toRadixString(36)}';
}

typedef City = ({String id, String label, RegExp re});

/// Cities you can put first. Kochi, Trivandrum and Bangalore use the website's own patterns.
final List<City> cityChoices = [
  (id: 'kochi', label: 'Kochi', re: _kochiRe),
  (id: 'tvm', label: 'Trivandrum', re: _tvmRe),
  (id: 'bangalore', label: 'Bangalore', re: _blrRe),
  (id: 'kozhikode', label: 'Kozhikode', re: _i(r'kozhikode|calicut|cyberpark')),
  (id: 'thrissur', label: 'Thrissur', re: _i(r'thrissur|koratty')),
  (id: 'chennai', label: 'Chennai', re: _i(r'chennai|tidel')),
  (id: 'coimbatore', label: 'Coimbatore', re: _i('coimbatore')),
  (id: 'hyderabad', label: 'Hyderabad', re: _i(r'hyderabad|secunderabad')),
  (id: 'pune', label: 'Pune', re: _i(r'\bpune\b')),
  (id: 'mumbai', label: 'Mumbai', re: _i(r'mumbai|\bthane\b')),
  (id: 'delhi', label: 'Delhi NCR', re: _i(r'delhi|noida|gurgaon|gurugram')),
  (id: 'remote', label: 'Remote', re: _i(r'remote|work from home|\bwfh\b')),
];
String cityLabel(String id) => cityChoices.firstWhere((c) => c.id == id).label;

class Job {
  Job(this.raw);
  final Map<String, dynamic> raw;

  String _s(String k) => '${raw[k] ?? ''}';
  String get title => _s('title');
  String get company => _s('company');
  String get location => _s('location');
  String get category => _s('category');
  String get source => _s('source').replaceFirst(_i(r'\s*\((verify|visa)[^)]*\)'), '').replaceFirst(RegExp(r'^Telegram @'), 'Telegram: ');
  String get salaryText => _s('salary_text');
  String get applyEmail => _s('apply_email');
  String get details => _s('details').isNotEmpty ? _s('details') : _s('desc');
  bool get referral => raw['referral'] == true;
  bool get needsExp => raw['needs_exp'] == true;
  bool? get isFresher => raw['is_fresher'] as bool?;

  String get jobType {
    final t = _s('job_type').trim();
    if (t.isEmpty || _i(r'^(none|—|-)$').hasMatch(t)) return '';
    return t[0].toUpperCase() + t.substring(1);
  }

  String get experience {
    final t = _s('experience_text');
    return t.isNotEmpty && !_i(r'^LinkedIn:|^Google:|not stated').hasMatch(t) ? t : (isFresher == true ? 'Fresher' : '');
  }

  late final String key = '$title|$company'.toLowerCase().replaceAll(_space, ' ').trim();
  late final String markId = markIdOf(key);
  late final DateTime? deadline = parseDate(raw['deadline']);
  late final DateTime? posted = parseDate(raw['posted_or_email_date']);
  late final DateTime? firstSeen = DateTime.tryParse(_s('first_seen').length == 10 ? '${_s('first_seen')}T00:00:00Z' : _s('first_seen'));
  late final num? salary = () {
    final v = raw['salary_min_monthly_inr'];
    final n = v is num ? v : num.tryParse('$v');
    return n != null && n.isFinite && n > 0 ? n : null;
  }();
  String get pay {
    final d = _s('salary_display');
    return d.isNotEmpty ? d : salaryText;
  }

  /// Seen for the first time in the last 3 days.
  bool get isNew => firstSeen != null && DateTime.now().difference(firstSeen!).inMilliseconds < 3 * 864e5;

  Uri? get url {
    final u = Uri.tryParse(_s('apply_url').trim());
    return u != null && (u.scheme == 'http' || u.scheme == 'https') && u.host.isNotEmpty ? u : null;
  }

  int? get daysLeft => deadline?.difference(today()).inDays;
  bool get expired => deadline != null && deadline!.isBefore(today());
  bool get closingSoon => daysLeft != null && daysLeft! <= 3;

  late final String _place = '${_s('city')} $location';
  late final String _placeCountry = '$_place ${_s('country')}';
  bool get _techFresher => tech.contains(category) && isFresher != false;

  late final String city = () {
    if (_tvmRe.hasMatch(_place)) return 'tvm';
    if (_blrRe.hasMatch(_place)) return 'bangalore';
    if (raw['is_kochi'] == true || _kochiRe.hasMatch(_place)) return _notKochiRe.hasMatch(_place) ? 'elsewhere' : 'kochi';
    return 'elsewhere';
  }();
  late final bool isKochi = city == 'kochi' || _kochiName.hasMatch(_place);

  /// Which of [cityChoices] this job is in; a listing can name several.
  late final Set<String> places = {
    for (final c in cityChoices)
      if (c.id == 'kochi' ? isKochi : c.id == 'tvm' ? _tvmRe.hasMatch(_place) : c.id == 'bangalore' ? _blrRe.hasMatch(_place) : c.re.hasMatch(_place)) c.id,
  };

  /// Place in the user's city order; cities they didn't pick share the last place.
  int rank(List<String> priority) {
    final i = priority.indexWhere(places.contains);
    return i < 0 ? priority.length : i;
  }

  late final bool inIndia = () {
    final country = _s('country'), remote = _remote.hasMatch(_placeCountry);
    if (country.isNotEmpty && !_i('india').hasMatch(country) && !remote) return false;
    if (_india.hasMatch(_placeCountry)) return true;
    return remote && (_open.hasMatch(_placeCountry) || !_foreign.hasMatch(_placeCountry));
  }();

  /// Tech, open to freshers, in India, not expired, and ₹25k a month or more when pay is stated.
  bool get eligible {
    if (!_techFresher || !inIndia || expired) return false;
    if (salary != null) return salary! >= minMonthly;
    return salaryText.isEmpty || _unstatedPay.hasMatch(salaryText);
  }

  late final bool _walkinPlace = (_walkin.hasMatch(_s('job_type')) || _walkin.hasMatch(title)) && _region.hasMatch(_place);
  /// Any Kochi walk-in, also when only the description says so. "No walk-ins" doesn't count.
  late final bool isKochiWalkin = isKochi && !expired && (_walkin.hasMatch(_s('job_type')) || _walkin.hasMatch(title) || _walkin.hasMatch(details.replaceAll(_noWalkin, ' ')));
  static final _noWalkin = _i(r"\b(no|not|don'?t|avoid|without)\b[^.\n]{0,30}walk[\s-]?ins?");
  bool get isWalkin => _walkinPlace && _techFresher && !expired;
  late final Company? bigCompany = companies.where((c) => c.re.hasMatch(company)).firstOrNull;
  bool get isMnc => bigCompany != null && inIndia && _techFresher && !expired;
  late final bool _inGermany = raw['visa_sponsorship'] == true && _germany.hasMatch(_placeCountry);
  bool get isGermany => _inGermany && _techFresher && !expired;
  bool get recentlyElapsed => expired && daysLeft! >= -2 && _techFresher;

  /// A referral goes after its deadline, or 30 days after it was added.
  bool get referralExpired => deadline != null ? expired : firstSeen != null && today().difference(parseDate(raw['first_seen'])!).inDays > 30;

  bool matches(String q, String cat) {
    if (cat != 'all' && category != cat) return false;
    if (q.trim().isEmpty) return true;
    return q.trim().toLowerCase().split(_space).every(_hay.contains);
  }

  late final String _hay = '$title $company $location $category ${_s('experience_text')} ${_s('job_type')} ${_s('source')} ${_s('details')}'.toLowerCase();

  /// Works out the slow parts now, so lists can filter without running any pattern.
  void warm() => (key, markId, city, places, isKochi, inIndia, _walkinPlace, _inGermany, bigCompany, _hay);
}

/// One job per title and company; a later one replaces an earlier one.
List<Job> mergeJobs(Iterable<Map<String, dynamic>> raw) {
  final map = <String, Job>{};
  for (final r in raw) {
    if ('${r['title'] ?? ''}'.isEmpty) continue;
    final j = Job(r);
    map[j.key] = j;
  }
  return map.values.toList();
}

bool inTab(String tab, Job j) => switch (tab) {
      'walkin' => j.isWalkin,
      'mnc' => j.isMnc,
      'germany' => j.isGermany,
      'elapsed' => j.recentlyElapsed,
      _ => j.eligible && j.city == tab,
    };

const sorts = {'salary-desc': 'Highest pay first', 'newest': 'Newest first', 'deadline': 'Closing soonest', 'salary-asc': 'Lowest pay first'};

int _cmp(String sort, Job a, Job b) {
  int newest(Job j) => (j.firstSeen ?? j.posted)?.millisecondsSinceEpoch ?? 0;
  return switch (sort) {
    'salary-asc' => (a.salary ?? double.infinity).compareTo(b.salary ?? double.infinity),
    'deadline' => (a.deadline?.millisecondsSinceEpoch ?? 8640000000000000).compareTo(b.deadline?.millisecondsSinceEpoch ?? 8640000000000000),
    'newest' => newest(b).compareTo(newest(a)),
    _ => (b.salary ?? -1).compareTo(a.salary ?? -1),
  };
}

/// The user's cities first, in their order (Kochi, as on the website, unless they change it), then the chosen sort. Ties keep their order.
List<Job> sortJobs(Iterable<Job> jobs, String sort, [List<String> priority = const ['kochi']]) {
  final l = jobs.indexed.toList()
    ..sort((x, y) {
      final (i, a) = x;
      final (k, b) = y;
      final p = a.rank(priority) - b.rank(priority);
      if (p != 0) return p;
      final c = _cmp(sort, a, b);
      return c != 0 ? c : i - k;
    });
  return [for (final (_, j) in l) j];
}
