// The app must put the same jobs in the same tabs, in the same order, as the website's own code.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:job_radar/rules.dart';

void main() {
  const jobsFile = '../docs/data/jobs.json';
  late final Map<String, dynamic> want;
  late final List<Job> all;

  setUpAll(() {
    final r = Process.runSync('node', ['tool/site_logic.js', 'expect', jobsFile], stdoutEncoding: utf8);
    expect(r.exitCode, 0, reason: '${r.stderr}');
    want = jsonDecode(r.stdout as String) as Map<String, dynamic>;
    all = mergeJobs((jsonDecode(File(jobsFile).readAsStringSync())['jobs'] as List).cast());
  });

  test('generated rules are up to date with docs/app.js', () {
    final r = Process.runSync('node', ['tool/site_logic.js', 'rules'], stdoutEncoding: utf8);
    expect(File('lib/site_rules.g.dart').readAsStringSync(), r.stdout, reason: 'Run: node tool/site_logic.js rules > lib/site_rules.g.dart');
  });

  test('same jobs in every tab, in the same order for every sort', () {
    for (final t in tabs.where((t) => t.id != 'referrals')) {
      final got = all.where((j) => inTab(t.id, j)).toList();
      expect([for (final j in got) j.key], want['tabs'][t.id], reason: t.id);
      for (final s in sorts.keys) {
        expect([for (final j in sortJobs(got, s)) j.key], want['sorted'][t.id][s], reason: '${t.id} by $s');
      }
    }
  });

  test('marks use the same ids, so they sync with the website', () {
    final ids = want['ids'] as List;
    expect(ids, isNotEmpty);
    for (final p in ids) {
      expect(markIdOf(p[0] as String), p[1]);
    }
  });
}
