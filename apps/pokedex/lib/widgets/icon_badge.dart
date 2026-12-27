import 'package:material_ui/material_ui.dart';

/// Colours that tell menu entries apart; never the only distinction.
abstract final class BadgeColors {
  static const red = Color(0xFFB3363B);
  static const orange = Color(0xFFA9561C);
  static const amber = Color(0xFF8A6A12);
  static const green = Color(0xFF2F7A4B);
  static const teal = Color(0xFF1F7478);
  static const blue = Color(0xFF2F68A8);
  static const violet = Color(0xFF6A54B0);
  static const pink = Color(0xFFA5447C);
  static const grey = Color(0xFF5B636B);
}

/// White icon on a coloured, rounded square.
class IconBadge extends StatelessWidget {
  const IconBadge(this.icon, {super.key, required this.color, this.size = 44});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.lerp(color, Colors.white, 0.12)!, color],
      ),
      borderRadius: BorderRadius.circular(size * 0.32),
    ),
    child: Icon(icon, size: size * 0.52, color: Colors.white),
  );
}
