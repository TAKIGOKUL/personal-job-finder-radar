import 'package:material_ui/material_ui.dart';

import 'job_card.dart';
import 'store.dart';
import 'theme.dart';

/// Days in a row with an application, and a heat map of the last months.
class StreakCard extends StatelessWidget {
  const StreakCard({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final days = store.perDay, t = DateTime.now(), today = DateTime.utc(t.year, t.month, t.day);
    final s = Store.streaks(days, today), total = days.values.fold(0, (a, b) => a + b);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.local_fire_department_rounded, size: 30, color: s.now > 0 ? C.amber : C.dim),
          const SizedBox(width: 10),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.now == 0 ? 'No streak yet' : '${s.now} day streak', style: context.t.titleLarge),
            Text(
                s.now == 0
                    ? 'Apply to one job today to start.'
                    : days.containsKey(today)
                        ? 'Best: ${plural(s.best, 'day')}'
                        : 'Apply today to keep it going.',
                style: context.t.bodySmall),
          ])),
        ]),
        const SizedBox(height: 18),
        Semantics(
          label: '${plural(total, 'application')} in all. Heat map by day.',
          child: LayoutBuilder(builder: (context, box) {
            const gap = 4.0;
            final weeks = ((box.maxWidth + gap) / (15 + gap)).floor().clamp(8, 30), cell = (box.maxWidth - gap * (weeks - 1)) / weeks;
            return SizedBox(width: box.maxWidth, height: 20 + 7 * (cell + gap) - gap, child: CustomPaint(painter: _Heat(days, today, weeks, cell, gap, store.goal, context.t.bodySmall!)));
          }),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(plural(total, 'application'), style: context.t.bodySmall)),
          Text('Less', style: context.t.bodySmall),
          for (var i = 0; i < 5; i++) Container(width: 12, height: 12, margin: EdgeInsets.only(left: i == 0 ? 8 : 4), decoration: BoxDecoration(color: heat(i), borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 8),
          Text('More', style: context.t.bodySmall),
        ]),
      ]),
    );
  }
}

Color heat(int level) => level == 0 ? C.raised : Color.lerp(C.raised, C.accent, const [0, .3, .52, .76, 1.0][level].toDouble())!;

/// 0 for none, up to 4 once the daily goal is reached.
int heatLevel(int n, int goal) => n == 0 ? 0 : n >= goal ? 4 : (1 + n * 3 ~/ goal).clamp(1, 3);

class _Heat extends CustomPainter {
  _Heat(this.days, this.today, this.weeks, this.cell, this.gap, this.goal, this.style);
  final Map<DateTime, int> days;
  final DateTime today;
  final int weeks, goal;
  final double cell, gap;
  final TextStyle style;

  @override
  void paint(Canvas canvas, Size size) {
    const names = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final first = today.subtract(Duration(days: today.weekday - 1 + 7 * (weeks - 1))); // a Monday
    var free = 0.0; // where the next month name may start
    for (var w = 0; w < weeks; w++) {
      final x = w * (cell + gap), mon = first.add(Duration(days: 7 * w));
      if (x >= free && (w == 0 || mon.day <= 7)) {
        final p = TextPainter(text: TextSpan(text: names[mon.month - 1], style: style.copyWith(fontSize: 11, height: 1)), textDirection: TextDirection.ltr)..layout();
        // Skip a first name that would push out the next month's.
        if ((w > 0 || mon.day <= 14) && x + p.width <= size.width) {
          p.paint(canvas, Offset(x, 0));
          free = x + p.width + 8;
        }
      }
      for (var d = 0; d < 7; d++) {
        final day = mon.add(Duration(days: d));
        if (day.isAfter(today)) break;
        final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, 20 + d * (cell + gap), cell, cell), const Radius.circular(4));
        canvas.drawRRect(r, Paint()..color = heat(heatLevel(days[day] ?? 0, goal)));
        if (day == today) {
          canvas.drawRRect(
              r.deflate(.75),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.5
                ..color = C.ink);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_Heat old) => true;
}
