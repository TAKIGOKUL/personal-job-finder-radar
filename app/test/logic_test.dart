import 'package:flutter_test/flutter_test.dart';
import 'package:job_radar/job_text.dart';
import 'package:job_radar/referrals.dart';
import 'package:job_radar/rules.dart';
import 'package:job_radar/store.dart';
import 'package:job_radar/tailor_page.dart';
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
    expect(tailorPrompt(job('Dev'), 'Needs SQL', 'I know SQL'), allOf(contains('Role: Dev'), contains('Needs SQL'), contains('I know SQL'), contains('don’t invent')));
  });

  test('updater picks the highest build with a finished APK', () {
    final r = Release.newest([rel('app-v1.0.9', 1), rel('app-v1.0.12', 2), rel('v99', 3), rel('app-v1.0.40', 4, state: 'starter')]);
    expect([r!.build, r.size, r.sha256, r.name], [12, 2, 'ab', '1.0.12']);
    expect(Release.newest([]), isNull);
  });
}
