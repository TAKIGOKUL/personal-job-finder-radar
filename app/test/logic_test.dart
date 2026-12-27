import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:job_radar/alerts.dart';
import 'package:job_radar/ask_ai.dart';
import 'package:job_radar/compose.dart';
import 'package:job_radar/cv_parse.dart';
import 'package:job_radar/home_widgets.dart';
import 'package:job_radar/job_text.dart';
import 'package:job_radar/kit.dart';
import 'package:job_radar/kit_pdf.dart';
import 'package:job_radar/mail.dart';
import 'package:job_radar/mail_parse.dart';
import 'package:job_radar/referrals.dart';
import 'package:job_radar/rules.dart';
import 'package:job_radar/store.dart';
import 'package:job_radar/tailor_page.dart';
import 'package:job_radar/signin.dart';
import 'package:job_radar/updater.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Made-up posts. Never commit real posts from a private group.
const paste = '''🚨 Referral Alert 🚨

Company - Example Labs
Role - Backend Developer Intern
Batch - 2026/2027
Stipend - 30,000 - 35,000/month
Location - Bengaluru

Requirements:
• Python and SQL

How to Apply:
https://forms.example.com/abc?ref=x1
Example Forms
Preview text that repeats the post
🚨 Referral Alert 🚨

Company - Sample Corp
Role - Product Analyst
Batch - 2022/2025
CTC - 12-25 LPA
Location - Pune

• 1–3 years in an analytics role.

How to Apply:
Email jobs@sample.example with the subject "Product Analyst": attach your CV.
🚨 Referral Alert 🚨

Company - Demo Soft
Role - QA Intern
Batch - 2026
Location - Remote

• 6 months – 1 year of experience in testing.

How to Apply:
Send your CV to: hr@demo.example''';

Job job(String title, [Map<String, dynamic> more = const {}]) => Job({'title': title, 'company': 'X', 'apply_url': 'https://x.example', ...more});

Map<String, dynamic> rel(String tag, int size, {String state = 'uploaded'}) => {
      'tag_name': tag,
      'assets': [
        {'name': 'job-radar.apk', 'state': state, 'size': size, 'digest': 'sha256:ab', 'browser_download_url': 'https://x.example/$tag'}
      ]
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('referral posts read as on the website', () {
    final r = parseReferrals(paste, '2026-12-03');
    expect(r, hasLength(3));
    expect([r[0]['company'], r[0]['title'], r[0]['category'], r[0]['job_type'], r[0]['salary_min_monthly_inr'], r[0]['needs_exp']],
        ['Example Labs', 'Backend Developer Intern', 'Software Dev', 'Internship', 30000, false]);
    expect(r[0]['apply_url'], 'https://forms.example.com/abc?ref=x1');
    expect(r[0]['details'], allOf(contains('Python and SQL'), isNot(contains('Preview text'))));
    expect([r[1]['apply_email'], r[1]['apply_subject'], r[1]['needs_exp'], r[1]['salary_min_monthly_inr'], r[1]['salary_text']], ['jobs@sample.example', 'Product Analyst', true, 100000, '₹12-25 LPA']);
    expect(r[1]['details'], endsWith('attach your CV.'));
    expect([r[2]['apply_email'], r[2]['salary_min_monthly_inr'], r[2]['needs_exp']], ['hr@demo.example', null, false]);
    expect(parseReferrals('hello', '2026-12-03'), isEmpty);
  });

  test('deadlines', () {
    const want = {'10th December 2026': '2026-12-10', '10 Dec': '2026-12-10', 'Dec 10th': '2026-12-10', '10/12/2026': '2026-12-10', '5 Jan': '2027-01-05', '12th Dec, 10 AM': '2026-12-12', '10-Dec-26': '2026-12-10', '2 Dec': '2026-12-02', '31 Feb': null, 'ASAP': null};
    for (final e in want.entries) {
      expect(toDate(e.key, '2026-12-07'), e.value, reason: e.key);
    }
  });

  group('store', () {
    late Store s;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      s = Store();
      await s.init();
    });

    test('queue → applied → undo', () {
      final j = job('Dev');
      s.jobs = [j];
      s.mark(j, {'saved': true});
      expect(s.queue, [j]);
      final undo = s.mark(j, {'applied': true});
      expect([s.queue.length, s.applications.length, s.week.last, s.viewOf(j)], [0, 1, 1, 'applied']);
      expect((s.applications.single.value['job'] as Map)['apply_url'], 'https://x.example');
      undo();
      expect([s.queue.length, s.applications.length], [1, 0]);
    });

    test('follow up after a week of silence only', () {
      final old = DateTime.now().subtract(const Duration(days: 8)).toIso8601String();
      expect(Store.needsFollowUp({'applied_at': old}), isTrue);
      expect(Store.needsFollowUp({'applied_at': old, 'stage': 'interview'}), isFalse);
      expect(Store.needsFollowUp({'applied_at': DateTime.now().toIso8601String()}), isFalse);
    });

    test('sync: the newest change wins, and only newer items are uploaded', () {
      final a = job('A'), b = job('B');
      s.mark(a, {'applied': true});
      s.mark(b, {'applied': true});
      final up = s.mergeRemote({
        a.markId: {'deleted': true, 'at': '2999-01-01'},
        b.markId: {'deleted': true, 'at': '2000-01-01'},
      }, {});
      expect([s.viewOf(a), s.viewOf(b)], ['deleted', 'applied']);
      expect([for (final r in up) r['id']], [b.markId]);
    });

    test('cover note takes in the job and profile', () {
      s.setProfile('name', 'Asha');
      s.note = '{role} at {company}, {name}{phone}';
      expect(s.noteFor(job('Dev')), 'Dev at X, Asha');
    });
  });

  test('job description comes from the page data, or its main text', () {
    final long = 'Build Flutter apps with Dart. ' * 12;
    final data = descriptionFrom('<script type="application/ld+json">{"@graph":[{"@type":"JobPosting","description":"&lt;p&gt;$long&lt;/p&gt;&lt;ul&gt;&lt;li&gt;SQL&lt;/li&gt;&lt;/ul&gt;","skills":"Git"}]}</script><body>menu</body>');
    expect(data, allOf(contains('Build Flutter apps'), contains('• SQL'), contains('Skills: Git'), isNot(contains('<')), isNot(contains('menu'))));
    expect(descriptionFrom('<nav>Home</nav><main><h1>Dev</h1><p>$long</p></main><footer>Legal</footer>'), allOf(startsWith('Dev\nBuild'), isNot(contains('Legal')), isNot(contains('Home'))));
    expect(descriptionFrom('<body>Please log in</body>'), '');
  });

  test('Claude links and message', () {
    expect(claudeLink('https://claude.ai/chat/ab-12?x=1'), 'https://claude.ai/chat/ab-12');
    expect(claudeLink('https://claude.ai/project/ab-12'), 'https://claude.ai/project/ab-12');
    expect([claudeLink('https://evil.example/chat/ab'), claudeLink('hello')], [null, null]);
    final j = Job({'title': 'Dev', 'company': 'Example Labs', 'location': 'Kochi', 'apply_url': 'https://example.com/jobs/1'});
    final p = applyPrompt(j, 'Needs SQL', resume: 'I know SQL');
    expect(p, allOf(contains('Role: Dev'), contains('Job link: https://example.com/jobs/1'), contains('Needs SQL'), contains('I know SQL'), contains('Don’t invent'), contains('single column')));
    expect(applyPrompt(j, '', resume: ''), isNot(contains('"""')));
    // Its markers are the ones the app reads back.
    const old = (subject: 'a', email: 'b', letter: 'c', resume: 'd', resumeName: 'e');
    expect(readReply('Missing: none\n=== SUBJECT ===\nHi\n=== EMAIL ===\nDear team\n=== RESUME ===\n# Asha R\n=== END ===', old), (subject: 'Hi', email: 'Dear team', letter: 'c', resume: '# Asha R', resumeName: 'e'));
  });

  test('generated title rules are up to date with scraper/radar.py', () {
    final r = Process.runSync('python3', ['tool/scraper_rules.py']);
    expect(File('lib/scraper_rules.g.dart').readAsStringSync(), r.stdout, reason: 'Run: python3 tool/scraper_rules.py > lib/scraper_rules.g.dart ${r.stderr}');
  });

  // Made-up emails in the layout each site uses.
  test('jobs in alert emails', () {
    final d = DateTime.utc(2026, 12, 27);
    const indeed = '''Indeed Job Alert
New jobs in Kochi

Jobs 1-3 of 3 new jobs
See matching results on Indeed: https://in.indeed.com/jobs?q=dev&tmtk=1

Flutter Developer Trainee
Sample-Soft - Labs - Kochi, Kerala
₹30,000 - ₹35,000 a month
Easily apply
Build apps with a small team…
4 days ago
https://in.indeed.com/rc/clk/dl?jk=8a0e019effa1bed1&from=ja&bb=PERSONAL

Senior Data Engineer
Example Corp - India
Easily apply
Pipelines…
https://in.indeed.com/rc/clk/dl?jk=5fd7fcf4686c14e2&bb=PERSONAL

Web Developer
Demo Ltd - Kochi, Kerala
Needs 3+ years in PHP…
https://in.indeed.com/rc/clk/dl?jk=5fd7fcf4686c14e3&bb=PERSONAL

Privacy Policy: https://in.indeed.com/legal?hl=en''';
    final a = jobsInEmail(indeed, d);
    expect(a, hasLength(3));
    expect([a[0]['title'], a[0]['company'], a[0]['location'], a[0]['salary_min_monthly_inr'], a[0]['is_fresher'], a[0]['category'], a[0]['apply_url']],
        ['Flutter Developer Trainee', 'Sample-Soft - Labs', 'Kochi, Kerala', 30000, true, 'Mobile', 'https://in.indeed.com/viewjob?jk=8a0e019effa1bed1']);
    expect([a[1]['is_fresher'], a[2]['is_fresher']], [false, false]);
    expect('$a', isNot(contains('PERSONAL')));
    expect(Job(a[0]).city, 'kochi');

    const wellfound = '''Hi! I've found 2 new jobs

 Ready to Interview Open to offers

AI Developer

Example / 11-50 Employees

 \$20–25k | Remote only, Everywhere | 0 years of exp | Full-time

Actively Hiring

Learn More
<https://wellfound.com/jobs?from=email&job_listing_slug=11-ai-developer>

Python Engineer

Demo AI (backed by X) / 11-50 Employees

 ₹20L–₹50L | Onsite or remote, Mumbai, Remote (India) | 2 years of exp |
Full-time

Learn More
<https://wellfound.com/jobs?from=email&job_listing_slug=12-python>''';
    final w = jobsInEmail(wellfound, d);
    expect([for (final j in w) [j['title'], j['company'], j['location'], j['is_fresher']]], [
      ['AI Developer', 'Example', 'Remote only, Everywhere', true],
      ['Python Engineer', 'Demo AI (backed by X)', 'Onsite or remote, Mumbai, Remote (India)', false],
    ]);
    expect(w[1]['salary_min_monthly_inr'], 166666);

    const linkedin = '''Your job alert for developer in Kochi

Junior Developer
Sample Labs
Kochi, Kerala, India

View job: https://www.linkedin.com/comm/jobs/view/4312345678/?trackingId=PERSONAL

---------------------------------------------------------
''';
    final l = jobsInEmail(linkedin, d);
    expect([l.single['title'], l.single['company'], l.single['location'], l.single['apply_url']], ['Junior Developer', 'Sample Labs', 'Kochi, Kerala, India', 'https://www.linkedin.com/jobs/view/4312345678']);
    expect(jobsInEmail('Hello https://example.com/x', d), isEmpty);
    expect([isReply('Interview invitation: Dev at X'), isReply('Your application was received'), isReply('Top interview questions'), isReply('Sale today')], [true, true, false, false]);
  });

  test('city priority orders jobs, and ties keep the sort', () {
    final l = [job('a', {'location': 'Pune'}), job('b', {'location': 'Chennai'}), job('c', {'location': 'Kochi / Bangalore'}), job('d', {'location': 'Bangalore'})];
    String order(List<String> p) => [for (final j in sortJobs(l, 'newest', p)) j.title].join();
    expect([order(['kochi']), order(['bangalore', 'chennai']), order([])], ['cabd', 'cdba', 'abcd']);
  });

  test('alerts: five a day for the first city, closing jobs first, never a closed one', () {
    final now = DateTime.now(), at8 = DateTime(now.year, now.month, now.day, 8);
    String day(int d) => DateTime(now.year, now.month, now.day + d).toIso8601String().substring(0, 10);
    final jobs = [job('Old', {'location': 'Kochi'}), job('Today', {'location': 'Kochi', 'deadline': day(0)}), job('Pune', {'location': 'Pune'})];
    final p = planAlerts(jobs, ['kochi'], 5, at8, days: 2);
    expect(p, hasLength(10));
    expect([p.first.at.hour, p[4].at.hour, p.first.title, p.first.body], [9, 21, 'Today at X', 'Last day to apply · 2 open in Kochi']);
    expect(p.any((a) => a.title.startsWith('Pune')), isFalse);
    expect(p.skip(5).every((a) => a.title.startsWith('Old')), isTrue);
    expect([planAlerts(jobs, ['kochi'], 0, at8), planAlerts([], ['kochi'], 5, at8)], [isEmpty, isEmpty]);
  });

  test('whole messages from Gmail: jobs, answers and encodings', () {
    String raw(String subject, String body) => base64Url.encode(utf8.encode('From: Example Labs <hr@example.com>\r\nSubject: $subject\r\nDate: Sun, 27 Dec 2026 10:00:00 +0530\r\nMessage-ID: <a1@example.com>\r\nMIME-Version: 1.0\r\nContent-Type: text/plain; charset=utf-8\r\nContent-Transfer-Encoding: quoted-printable\r\n\r\n$body')).replaceAll('=', '');
    final r = readMessages('me@example.com', [
      raw('Job alert', 'Junior Developer\r\nSample Labs - Kochi, Kerala\r\n=E2=82=B930,000 a month\r\nhttps://in.indeed.com/rc/clk/dl?jk=3D8a0e019effa1bed1&x=3D1\r\n'),
      raw('Interview invitation', 'Hello'),
      raw('Big sale', 'Hello'),
    ]);
    expect([r.jobs.single['title'], r.jobs.single['salary_min_monthly_inr'], r.jobs.single['account']], ['Junior Developer', 30000, 'me@example.com']);
    expect([r.replies.single['subject'], r.replies.single['from'], r.replies.single['id']], ['Interview invitation', 'Example Labs', 'a1@example.com']);
  });

  Map<String, dynamic> kit() => {
        'kind': 'job-radar-kit', 'name': 'Asha R', 'subject': 'Application for {role} - {name}',
        'email': 'Dear {company} Hiring Team,\n\nI want to be {a role}. {focus}\n\n{highlights}\n\n{name}',
        'letter': 'Dear Hiring Team,\n\n{highlight1}\n\nSincerely,\n{name}',
        'focus': [{'tags': ['ai'], 'text': 'I build AI.'}, {'tags': ['flutter', 'android'], 'text': 'I build apps.'}],
        'highlights': [{'title': 'Shop', 'text': 'Built a shop.', 'tags': ['react']}, {'title': 'Maps', 'text': 'Built maps.', 'tags': ['flutter']}],
        'resumes': [
          {'name': 'Web', 'tags': ['react'], 'text': '# Asha R\nweb'},
          {'name': 'Mobile', 'tags': ['flutter', 'android'], 'text': '# Asha R\nKochi | asha@example.com\n\n## Summary\nSeeking {a role} role.\n\n## Work\n### **Dev**, *Example* >> 2024 – Present\n- Built ₹ apps\n**Skills:** Dart'},
        ],
      };

  test('kit writes for the job, and reads Claude’s reply', () async {
    final k = Kit(Kit.check(kit())), j = job('Android Developer (0-1 yrs) - Kochi', {'company': 'Example Ltd'});
    final d = k.write(j, 'Needs Flutter');
    expect([d.subject, d.resumeName], ['Application for Android Developer - Asha R', 'Mobile']);
    expect(d.email, allOf(contains('Dear Example Ltd Hiring Team'), contains('an Android Developer. I build apps.'), contains('- Maps: Built maps.\n- Shop')));
    expect(d.resume, contains('Seeking an Android Developer role.'));
    expect('${d.email}${d.letter}${d.resume}', isNot(contains('{')));
    expect(kitFileName(k, 'Android Developer', 'Resume'), 'Asha_R_Android_Developer_Resume.pdf');
    final r = readReply('You lack Kotlin.\n\n=== EMAIL ===\nNew mail\n**=== RESUME ===**\n```\n# Asha R\n```\n=== END ===\nbye', d)!;
    expect([r.subject, r.email, r.letter, r.resume], [d.subject, 'New mail', d.letter, '# Asha R']);
    expect(readReply('no markers', d), isNull);
    expect(() => Kit.check({'a': 1}), throwsFormatException);
    expect(() => Kit.check({...kit(), 'resumes': 'x'}), throwsA(anything));
    final pdf = await resumePdf(d.resume);
    expect([pdf.pages, latin1.decode(pdf.bytes.sublist(0, 5))], [1, '%PDF-']);
  });

  test('address to apply to, and clean role names', () {
    expect(applyEmail('Ask support@example.org or careers@sample.in. No-reply: noreply@x.com'), 'careers@sample.in');
    expect(applyEmail('nothing here'), '');
    expect([cleanRole('React Developer | Remote'), cleanRole('Full-Stack Engineer'), cleanRole('SDE [2026 batch]'), cleanRole('Associate - System Engineer')], ['React Developer', 'Full-Stack Engineer', 'SDE', 'System Engineer']);
  });

  test('sign-in comes back to the phone with its code', () => HttpOverrides.runZoned(() async {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        final code = waitForCode(server), c = HttpClient();
        Future<int> get(String p) async {
          final r = await (await c.getUrl(Uri.parse('http://127.0.0.1:${server.port}$p'))).close();
          await r.drain<void>();
          return r.statusCode;
        }

        expect([await get('/favicon.ico'), await get('/signin?code=abc')], [404, 200]);
        expect(await code, 'abc');
        await server.close(force: true);
      }, createHttpClient: (c) => _RealHttp().createHttpClient(c)));

  test('Kochi walk-ins are found in the title, type or description, and lead the alerts', () {
    String day(int d) => DateTime.now().add(Duration(days: d)).toIso8601String().substring(0, 10);
    bool w(Map<String, dynamic> m) => job(m['title'] as String? ?? 'Developer', {'location': 'Infopark, Kochi', ...m}).isKochiWalkin;
    expect([w({'title': 'Mega Walk-in Drive - Java'}), w({'job_type': 'Walk-in'}), w({'details': 'Walkin interview on Saturday'})], [true, true, true]);
    expect([w({}), w({'title': 'Walk-in Drive', 'location': 'Chennai'}), w({'title': 'Walk-in Drive', 'deadline': day(-2)}), w({'details': 'Please apply online, no walk-ins.'})], [false, false, false, false]);
    final now = DateTime.now(), l = [job('Closing', {'location': 'Kochi', 'deadline': day(1)}), job('Walk-in Drive', {'location': 'Kochi'})];
    expect(planAlerts(l, ['kochi'], 5, DateTime(now.year, now.month, now.day, 8)).first.title, startsWith('Walk-in Drive'));
  });

  test('importing a website backup: newest change wins, dates stay, a second import adds nothing', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.init(background: true);
    s.marks['mnew1'] = {'applied': true, 'stage': 'interview', 'at': '2026-12-20T00:00:00Z'};
    s.marks['mold2'] = {'deleted': true, 'at': '2026-11-01T00:00:00Z'};
    final file = jsonEncode({
      'mnew1': {'deleted': true, 'at': '2026-12-01T00:00:00Z'},
      'mold2': {'applied': true, 'deleted': false, 'at': '2026-12-02T00:00:00Z'},
      'mgap3': {'applied': true, 'title': 'Dev'},
      'mdel4': {'deleted': true, 'at': '2026-12-02T00:00:00Z'},
    });
    expect(s.importData(file), 'Imported 2 applied, 1 deleted.');
    expect((s.marks['mnew1'] as Map)['stage'], 'interview');
    expect([(s.marks['mold2'] as Map)['deleted'], (s.marks['mold2'] as Map)['applied_at']], [false, '2026-12-02T00:00:00Z']);
    expect([s.applications.length, s.week.last], [3, 0]);
    // Undated entries never replace what the account has, but reach it when it has nothing.
    final up = s.mergeRemote({'mgap3': {'deleted': true, 'at': '2026-10-01T00:00:00Z'}}, {});
    expect((s.marks['mgap3'] as Map)['deleted'], true);
    expect({for (final r in up) r['id']}, {'mnew1', 'mold2', 'mdel4'});
    expect(s.importData(file), 'You already have everything in this backup.');
    expect(() => s.importData('{"a": 1}'), throwsFormatException);
  });

  // A made-up CV, in the line order PDF readers give.
  test('details in a CV', () {
    const cv = '''Asha R Nair
Kochi, Kerala, India | asha@example.com | +91 98765-43210 | asha.dev | linkedin.com/in/asha-r | github.com/asha
PROFESSIONAL SUMMARY
Developer (B.Tech CSE, 2026) who shipped 3 apps in 2024 - 2025.
EDUCATION
B.Tech. Computer Science & Engineering, Example College of Engineering (ECE), Kerala Aug. 2022 – May 2026
CGPA: 8.4
TECHNICAL SKILLS
Mobile: Flutter, Dart, Firebase
Languages Java, JavaScript (ES6+, TypeScript), SQL
EXPERIENCE
Intern, Demo Ltd 2025 – Present''';
    expect(cvDetails(cv), {
      'email': 'asha@example.com', 'phone': '+91 9876543210', 'linkedin': 'https://linkedin.com/in/asha-r', 'github': 'https://github.com/asha', 'portfolio': 'https://asha.dev',
      'name': 'Asha R Nair', 'city': 'Kochi, Kerala, India', 'degree': 'B.Tech. Computer Science & Engineering', 'college': 'Example College of Engineering', 'gradYear': '2026', 'cgpa': '8.4',
      'skills': 'Flutter, Dart, Firebase, Java, JavaScript, SQL',
    });
    expect(cvDetails(''), isEmpty);
  });

  test('backup reads back; referrals can be removed and restored', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.init();
    const marks = '{"m1a":{"applied":true,"title":"Dev","at":"2026-12-01T00:00:00.000Z","applied_at":"2026-12-01T00:00:00.000Z"},"m2b":{"deleted":true,"at":"2026-12-01T00:00:00.000Z"}}';
    s.importData(marks);
    final (text, n) = s.backup();
    expect(n, 2);
    expect(jsonDecode(text), jsonDecode(marks));
    s.addReferrals('Company - Example Labs\nRole - Software Engineer\nHow to Apply: https://example.com/a');
    expect(s.referralCount, 1);
    final undo = s.removeReferrals(closedOnly: true);
    expect(s.referralCount, 1);
    undo();
    final undoAll = s.removeReferrals();
    expect(s.referralCount, 0);
    undoAll();
    expect(s.referralCount, 1);
  });

  test('settings move between devices, newest change wins', () async {
    Future<Store> device(Map<String, Object> saved) async {
      SharedPreferences.setMockInitialValues(saved);
      final s = Store();
      await s.init(background: true);
      return s;
    }

    final account = <String, dynamic>{};
    void sync(Store s) {
      for (final r in s.mergeSettings(jsonDecode(jsonEncode(account)) as Map<String, dynamic>)) {
        account[r['id'] as String] = jsonDecode(jsonEncode(r['data']));
      }
    }

    // Saved before settings synced, so it has no dates.
    final phone = await device({'jr.profile': '{"name":"Asha R","city":"Kochi"}', 'jr.goal': 7});
    final web = await device({});
    sync(phone);
    sync(web);
    expect((web.pf('name'), web.pf('city'), web.goal), ('Asha R', 'Kochi', 7));
    web.setProfile('city', 'Aluva');
    expect(Ai.chosen(web), Ai.values);
    web.assistant = 'gemini';
    web.cities = ['kochi', 'tvm'];
    web.setKit({'kind': 'job-radar-kit', 'subject': 'Hi', 'resumes': []});
    sync(web);
    sync(phone);
    expect((phone.pf('name'), phone.pf('city'), phone.cities.length, phone.kit!.s('subject')), ('Asha R', 'Aluva', 2, 'Hi'));
    expect(Ai.chosen(phone), [Ai.gemini]);
    // Clearing a detail clears it everywhere, and nothing is sent twice.
    phone.setProfile('city', '');
    sync(phone);
    sync(web);
    expect(web.pf('city'), '');
    expect(web.mergeSettings(account), isEmpty);
    expect(phone.mergeSettings(account), isEmpty);
  });

  test('Gmail link starts from the chosen account', () {
    final u = gmailLink(from: 'asha@example.com', to: 'hr@example.in', subject: 'Dev & QA + more', body: 'Line 1\nLine 2');
    expect(u.host, 'mail.google.com');
    expect(u.query, isNot(contains('+')));
    expect(u.queryParameters, {'authuser': 'asha@example.com', 'view': 'cm', 'fs': '1', 'tf': 'cm', 'to': 'hr@example.in', 'su': 'Dev & QA + more', 'body': 'Line 1\nLine 2'});
  });

  test('data from the earlier website moves over once', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.init(background: true);
    s.marks['m2'] = {'applied': true, 'at': '2026-12-20T00:00:00Z'};
    s.importOldSite('{"m1":{"applied":true,"at":"2026-12-01T00:00:00Z"},"m2":{"deleted":true,"at":"2026-12-02T00:00:00Z"}}', '[{"title":"Dev","company":"Example Labs","source":"Referral","first_seen":"2026-12-20"}]');
    expect((s.marks['m1'] as Map)['applied'], true);
    expect((s.marks['m2'] as Map)['applied'], true);
    expect(s.referralCount, 1);
    s.importOldSite('not json', null);
    expect(s.marks.length, 2);
  });

  test('finds the search that was just started', () {
    Map<String, dynamic> run(String event, String status, String at) => {'event': event, 'status': status, 'created_at': at};
    final from = DateTime.utc(2026, 12, 28, 10);
    find(List<Map<String, dynamic>> l) => Store.searchRun({'workflow_runs': l}, from)?['created_at'];
    expect(find([run('push', 'in_progress', '2026-12-28T10:05:00Z'), run('workflow_dispatch', 'queued', '2026-12-28T10:01:00Z')]), '2026-12-28T10:01:00Z');
    expect(find([run('schedule', 'completed', '2026-12-28T01:30:00Z')]), null);
  });

  test('home screen widget numbers', () async {
    SharedPreferences.setMockInitialValues({});
    final s = Store();
    await s.init(background: true);
    final day = DateTime.now().toIso8601String();
    Job j(String id, String city, {bool fresh = false}) => Job({'title': 'Software Engineer $id', 'company': 'Example $id', 'location': '$city, India', 'category': 'Software Dev', 'apply_url': 'https://example.com/$id', 'first_seen': fresh ? day.substring(0, 10) : '2026-01-01'});
    s.jobs = [j('1', 'Kochi', fresh: true), j('2', 'Kochi'), j('3', 'Bangalore')];
    s.mark(s.jobs[1], {'applied': true});
    final d = widgetData(s);
    expect([d['new'], d['total'], d['all'], d['kochi'], d['mnc'], d['goal']], [1, 2, 3, 1, 0, 5]);
    expect((d['days'] as Map).values, [1]);
  });

  test('links to Claude and Gemini', () {
    expect(aiLink(Ai.claude, 'Hi & "you"').queryParameters['q'], 'Hi & "you"');
    expect(aiLink(Ai.claude, 'x' * 13000).hasQuery, false); // too long for a link: pasted instead
    expect('${aiLink(Ai.gemini, 'Hi')}', 'https://gemini.google.com/app');
  });

  test('streaks', () {
    DateTime d(int n) => DateTime.utc(2026, 12, n);
    Map<DateTime, int> on(List<int> l) => {for (final n in l) d(n): 1};
    expect(Store.streaks(on([20, 21, 22, 23, 26, 27]), d(28)), (now: 2, best: 4));
    expect(Store.streaks(on([26, 27, 28]), d(28)), (now: 3, best: 3));
    expect(Store.streaks(on([25]), d(28)), (now: 0, best: 1));
    expect(Store.streaks({}, d(28)), (now: 0, best: 0));
  });

  test('updater picks the highest build with a finished APK', () {
    final r = Release.newest([rel('app-v1.0.9', 1), rel('app-v1.0.12', 2), rel('v99', 3), rel('app-v1.0.40', 4, state: 'starter')]);
    expect([r!.build, r.size, r.sha256, r.name], [12, 2, 'ab', '1.0.12']);
    expect(Release.newest([]), isNull);
  });
}

class _RealHttp extends HttpOverrides {}
