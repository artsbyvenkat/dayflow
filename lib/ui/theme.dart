import 'package:material_ui/material_ui.dart';

import '../core/schedule.dart';

class DF {
  static const bg = Color(0xFF141414);
  static const panel = Color(0xFF1C1C1C);
  static const panel2 = Color(0xFF242424);
  static const line = Color(0xFF2B2B2B);
  static const ink = Color(0xFFECEBE6);
  static const mute = Color(0xFF8E8C86);
  static const acc = Color(0xFF8FB0FF);
  static const warn = Color(0xFFEF7A5F);

  static Color mode(Mode m) => switch (m) {
        Mode.focus => acc,
        Mode.breakTime => const Color(0xFF55534F),
        Mode.rest => const Color(0xFF403F3C),
        Mode.routine => const Color(0xFF6B6964),
        Mode.activity => const Color(0xFF77756F),
        Mode.sleep => const Color(0xFF262626),
        Mode.free => Colors.transparent,
      };

  static ThemeData theme() {
    final base = ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(
        surface: bg, primary: acc, onPrimary: Color(0xFF0F1420), secondary: acc, error: warn, onSurface: ink,
        surfaceContainerHighest: panel2, outline: line,
      ),
      dividerColor: line,
      cardTheme: const CardThemeData(color: panel, elevation: 0, margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16)))),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true, fillColor: bg, isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10)), borderSide: BorderSide(color: line)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10)), borderSide: BorderSide(color: line)),
        labelStyle: TextStyle(color: mute),
      ),
    );
    return base.copyWith(textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink));
  }
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(20)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: padding, child: child));
}

class Stat extends StatelessWidget {
  const Stat(this.label, this.value, {super.key, this.warn = false});
  final String label, value;
  final bool warn;
  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: DF.mute, fontSize: 13)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w500, color: warn ? DF.warn : DF.ink)),
          ]),
        ),
      );
}

class H2 extends StatelessWidget {
  const H2(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w500))),
          ?trailing,
        ]),
      );
}

/// Grid of equal tiles that wraps on narrow screens.
class Tiles extends StatelessWidget {
  const Tiles({super.key, required this.children, this.min = 150});
  final List<Widget> children;
  final double min;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (c, box) {
        final n = (box.maxWidth / min).floor().clamp(1, children.length);
        final w = (box.maxWidth - (n - 1) * 12) / n;
        return Wrap(spacing: 12, runSpacing: 12, children: [for (final ch in children) SizedBox(width: w, child: ch)]);
      });
}

String fdate(String k) {
  final d = parseDay(k);
  const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const mo = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${wd[d.weekday - 1]}, ${d.day} ${mo[d.month - 1]}';
}

String inr(num n) {
  final s = n.round().abs().toString();
  if (s.length <= 3) return '${n < 0 ? '-' : ''}₹$s';
  final last3 = s.substring(s.length - 3);
  var rest = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${n < 0 ? '-' : ''}₹${parts.join(',')},$last3';
}
