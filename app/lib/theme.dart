import 'package:material_ui/material_ui.dart';

/// Every colour and shape in the app. Change the look here.
abstract final class C {
  static const bg = Color(0xFF0A0B0F), card = Color(0xFF14161C), raised = Color(0xFF1E2129), line = Color(0xFF272B35);
  static const ink = Color(0xFFF4F5F8), dim = Color(0xFF979DAD);
  static const accent = Color(0xFFB4BEFF), onAccent = Color(0xFF10132A);
  static const mint = Color(0xFF8FE3B5), amber = Color(0xFFFFC56E), coral = Color(0xFFFF9A94);
}

const rCard = 28.0, rSmall = 16.0;

ThemeData appTheme() {
  const scheme = ColorScheme.dark(
      surface: C.bg, onSurface: C.ink, onSurfaceVariant: C.dim, primary: C.accent, onPrimary: C.onAccent, secondary: C.mint, error: C.coral,
      surfaceContainerHighest: C.raised, outline: C.line, outlineVariant: C.line);
  const pill = StadiumBorder();
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, fontFamily: 'Schibsted', scaffoldBackgroundColor: C.bg);
  OutlineInputBorder border(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(rSmall), borderSide: BorderSide(color: c));
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displayLarge: const TextStyle(fontFamily: 'Schibsted', fontSize: 64, height: 1, fontWeight: FontWeight.w600, letterSpacing: -2.5, color: C.ink),
      headlineMedium: const TextStyle(fontFamily: 'Schibsted', fontSize: 30, height: 1.1, fontWeight: FontWeight.w600, letterSpacing: -.8, color: C.ink),
      headlineSmall: const TextStyle(fontFamily: 'Schibsted', fontSize: 26, height: 1.1, fontWeight: FontWeight.w600, letterSpacing: -.6, color: C.ink),
      titleLarge: const TextStyle(fontFamily: 'Schibsted', fontSize: 19, height: 1.2, fontWeight: FontWeight.w600, letterSpacing: -.3, color: C.ink),
      titleMedium: const TextStyle(fontFamily: 'Schibsted', fontSize: 16, height: 1.25, fontWeight: FontWeight.w600, letterSpacing: -.1, color: C.ink),
      bodyMedium: const TextStyle(fontFamily: 'Schibsted', fontSize: 14, height: 1.4, letterSpacing: 0, color: C.ink),
      bodySmall: const TextStyle(fontFamily: 'Schibsted', fontSize: 13, height: 1.35, letterSpacing: 0, color: C.dim),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(shape: pill, minimumSize: const Size(48, 48), textStyle: const TextStyle(fontFamily: 'Schibsted', fontSize: 15, fontWeight: FontWeight.w600))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(shape: pill, minimumSize: const Size(48, 48), foregroundColor: C.ink, side: const BorderSide(color: C.line), textStyle: const TextStyle(fontFamily: 'Schibsted', fontSize: 15, fontWeight: FontWeight.w600))),
    chipTheme: base.chipTheme.copyWith(shape: const StadiumBorder(side: BorderSide(color: Colors.transparent)), backgroundColor: C.card, selectedColor: C.ink, showCheckmark: false, side: BorderSide.none,
        labelStyle: const TextStyle(fontFamily: 'Schibsted', fontSize: 14, fontWeight: FontWeight.w500, color: C.ink), secondaryLabelStyle: const TextStyle(fontFamily: 'Schibsted', fontSize: 14, fontWeight: FontWeight.w600, color: C.bg)),
    inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: C.card, border: border(Colors.transparent), enabledBorder: border(Colors.transparent), focusedBorder: border(C.accent), hintStyle: const TextStyle(letterSpacing: 0, color: C.dim), labelStyle: const TextStyle(color: C.dim)),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: C.card, showDragHandle: true, dragHandleColor: C.line, shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(rCard))), constraints: BoxConstraints(maxWidth: 640)),
    snackBarTheme: SnackBarThemeData(behavior: SnackBarBehavior.floating, backgroundColor: C.raised, contentTextStyle: const TextStyle(fontFamily: 'Schibsted', color: C.ink), actionTextColor: C.accent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(rSmall))),
    dividerTheme: const DividerThemeData(color: C.line, space: 1),
  );
}

extension Txt on BuildContext {
  TextTheme get t => Theme.of(this).textTheme;
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap, this.color = C.card, this.padding = const EdgeInsets.all(20)});
  final Widget child;
  final VoidCallback? onTap;
  final Color color;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => SizedBox(
      width: double.infinity,
      child: Material(
      color: color, borderRadius: BorderRadius.circular(rCard), clipBehavior: Clip.antiAlias, child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child))));
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color = C.dim});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color == C.dim ? C.raised : color.withValues(alpha: .14), borderRadius: BorderRadius.circular(99)),
      child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: color == C.dim ? const Color(0xFFC3C8D4) : color)));
}

/// A page's list, centred and capped in width on large screens.
/// Widths. Phones get one column and the bottom bar; wide windows get the side menu and card columns.
const wideNav = 900.0, listWidth = 1280.0;
int cardColumns(double width) => width < 720 ? 1 : width < 1080 ? 2 : 3;

/// Cards side by side, equally tall in each row.
class CardRow extends StatelessWidget {
  const CardRow({super.key, required this.columns, required this.children});
  final int columns;
  final List<Widget> children;

  /// Splits [items] into rows, so long lists still build only what is on screen.
  static List<List<T>> rows<T>(List<T> items, int columns) => [for (var i = 0; i < items.length; i += columns) items.sublist(i, i + columns > items.length ? items.length : i + columns)];

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: columns == 1
            ? children.single
            : IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 0; i < columns; i++) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: i < children.length ? children[i] : const SizedBox())],
                ]),
              ),
      );
}

class Page640 extends StatelessWidget {
  const Page640({super.key, required this.children, this.maxWidth = 720});
  final List<Widget> children;
  final double maxWidth;
  @override
  Widget build(BuildContext context) => Center(
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 130), children: children)));
}
