// Every screen must fit a small phone with enlarged text. SHOTS=<dir> also saves pictures.
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:job_radar/jobs_page.dart';
import 'package:job_radar/mail_page.dart';
import 'package:job_radar/main.dart';
import 'package:job_radar/rules.dart';
import 'package:job_radar/store.dart';
import 'package:job_radar/theme.dart';
import 'package:job_radar/tailor_page.dart';
import 'package:job_radar/updater.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final shots = Platform.environment['SHOTS'];
  setUpAll(() async {
    Future<ByteData> f(String p) async => ByteData.sublistView(File(p).readAsBytesSync());
    await (FontLoader('Schibsted')..addFont(f('assets/fonts/SchibstedGrotesk.ttf'))).load();
    final icons = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    if (File(icons).existsSync()) await (FontLoader('MaterialIcons')..addFont(f(icons))).load();
  });

  for (final (width, scale) in [(400.0, 1.0), (360.0, 1.3), (1200.0, 1.0)]) {
    testWidgets('screens fit at $width, text ×$scale', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = Size(width, 880);
      t.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(t.view.reset);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);

      final s = Store();
      await t.runAsync(s.init);
      s.jobs = mergeJobs((jsonDecode(File('../docs/data/jobs.json').readAsStringSync())['jobs'] as List).cast());
      s.builtAt = DateTime.now();
      s.loadError = null;
      final kochi = s.tab('kochi');
      expect(kochi.length, greaterThan(6));
      for (final j in kochi.take(3)) {
        s.mark(j, {'applied': true});
      }
      for (final j in kochi.skip(3).take(3)) {
        s.mark(j, {'saved': true});
      }
      s.setStage(kochi.first.markId, 'interview');
      s.cities = ['kochi', 'tvm', 'chennai'];
      s.mailAccounts = ['someone@example.com'];
      s.mailReplies = [{'subject': 'Interview invitation', 'from': 'Example Labs', 'date': '2026-12-20T10:00:00Z', 'id': 'x', 'account': 'someone@example.com'}];
      final u = Updater()
        ..version = '1.0.1'
        ..build = 1
        ..release = const Release(2, '1.0.2', 'https://x.example', 36000000, null)
        ..state = UpdateState.available;

      final key = GlobalKey();
      Future<void> snap(String name) async {
        await t.pump(const Duration(seconds: 1));
        await t.pump(const Duration(seconds: 1));
        expect(t.takeException(), isNull, reason: name);
        if (shots == null) return;
        await t.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
          File('$shots/${width.toInt()}_$name.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }

      await t.pumpWidget(RepaintBoundary(key: key, child: JobRadar(store: s, updater: u)));
      await snap('today');
      for (final (icon, name) in [(Icons.work_outline_rounded, 'jobs'), (Icons.bookmark_border_rounded, 'queue'), (Icons.check_circle_outline_rounded, 'applied'), (Icons.person_outline_rounded, 'me')]) {
        await t.tap(find.byIcon(icon).last);
        await snap(name);
      }
      await t.tap(find.byTooltip('Settings'));
      await snap('settings');

      for (final (page, name) in [(TailorPage(store: s, job: kochi[4], description: 'Build Flutter apps with Dart and SQL. ' * 12) as Widget, 'tailor'), (CompaniesPage(store: s) as Widget, 'companies'), (MailPage(store: s) as Widget, 'mail')]) {
        await t.pumpWidget(RepaintBoundary(key: key, child: MaterialApp(key: ValueKey(name), debugShowCheckedModeBanner: false, theme: appTheme(), home: page)));
        await snap(name);
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 4)); // the alert planner waits 3 s after a change
      await t.pump(const Duration(seconds: 1));
    });
  }
}
