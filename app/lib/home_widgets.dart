import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apply.dart';
import 'store.dart';

const _ch = MethodChannel('job_radar/install');

/// The widgets you can add, with the id Android knows them by.
const homeWidgets = [('jobs', 'New, total, Kochi and MNC jobs'), ('heat', 'Heat map, this week and today')];

/// The numbers on the home screen widgets. JobWidgets.kt draws them.
Json widgetData(Store s) {
  final open = s.allOpen;
  bool isOpen(j) => s.viewOf(j) == 'open';
  return {
    'new': open.where((j) => j.isNew).length,
    'total': open.length,
    'all': open.length + s.marks.values.where((m) => m is Json && (m['applied'] == true || m['deleted'] == true)).length,
    'kochi': s.tab('kochi').where(isOpen).length,
    'mnc': s.tab('mnc').where(isOpen).length,
    'goal': s.goal,
    'days': {for (final e in s.perDay.entries) e.key.toIso8601String().substring(0, 10): e.value},
  };
}

/// Saves the numbers. Widgets pick them up by themselves within half an hour.
Future<void> saveWidgets(Store s) async {
  if (!canFill || s.jobs.isEmpty) return;
  await (await SharedPreferences.getInstance()).setString('jr.widgets', jsonEncode(widgetData(s)));
}

/// Saves the numbers and redraws the widgets now. Needs the app's window.
Future<void> updateWidgets(Store s) async {
  if (!canFill) return;
  try {
    await saveWidgets(s);
    await _ch.invokeMethod('widgets');
  } on MissingPluginException {
    // not on Android
  }
}

/// Asks Android to place a widget. False when the home screen can't do that.
Future<bool> addWidget(Store s, String id) async {
  await updateWidgets(s);
  return await _ch.invokeMethod<bool>('pinWidget', {'id': id}) ?? false;
}

/// What was tapped on a widget, once.
Future<String?> tappedWidget() async {
  if (!canFill) return null;
  try {
    return await _ch.invokeMethod<String>('tappedWidget');
  } on MissingPluginException {
    return null;
  }
}
