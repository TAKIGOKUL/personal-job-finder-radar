// Prints the open Kochi walk-in drives in jobs.json as JSON, using the app's own rules.
// dart tool/walkins.dart ../docs/data/jobs.json   (plain Dart, no packages: rules.dart has no imports)
import 'dart:convert';
import 'dart:io';

// Plain `dart` with no package setup, so the import is relative.
// ignore: avoid_relative_lib_imports
import '../lib/rules.dart';

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

void main(List<String> args) {
  final data = jsonDecode(File(args.first).readAsStringSync()) as Map<String, dynamic>;
  final jobs = [for (final r in data['jobs'] as List) Job(r as Map<String, dynamic>)].where((j) => j.isKochiWalkin).toList()
    ..sort((a, b) => (a.deadline ?? DateTime.utc(9999)).compareTo(b.deadline ?? DateTime.utc(9999)));
  final out = [
    for (final j in jobs)
      {
        'key': j.key,
        'title': 'Walk-in in Kochi: ${j.title}',
        'body': '${j.company}, ${j.location}${j.deadline == null ? '' : '. Last date ${j.deadline!.day} ${_mon[j.deadline!.month - 1]}'}',
      }
  ];
  stdout.writeln(jsonEncode(out));
}
