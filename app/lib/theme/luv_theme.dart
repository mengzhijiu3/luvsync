import 'package:flutter/material.dart';

/// 高定级色彩心理学调色盘（低饱和暖丝绒、玫瑰釉、深曜石黑）
/// 注意：所有文字严格仅使用纯黑 (Colors.black) 或纯白 (Colors.white)
class LuvColors {
  static const Color silkCream = Color(0xFFFAF6F2);
  static const Color warmLinen = Color(0xFFF3ECE6);
  static const Color champagneBlush = Color(0xFFF6E7E3);
  static const Color roseSilk = Color(0xFFEBD1CA);
  static const Color velvetRose = Color(0xFFC84B6B);
  static const Color deepCrimson = Color(0xFF8F2944);
  static const Color obsidian = Color(0xFF121212);
  static const Color charcoalCard = Color(0xFF1C1B1C);
  static const Color softSage = Color(0xFFE7EFEA);
  static const Color pureWhite = Colors.white;
  static const Color pureBlack = Colors.black;
}

/// 隐藏所有桌面端滚动条，保留移动端回弹手势
class NoScrollbarBehavior extends ScrollBehavior {
  const NoScrollbarBehavior();

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }
}

/// 高定级字重对比排版（严格仅黑/白文字）
class LuvText {
  static const TextStyle displayHero = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
    height: 1.15,
    color: Colors.black,
  );

  static const TextStyle displayWhite = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    height: 1.15,
    color: Colors.white,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: Colors.black,
  );

  static const TextStyle sectionTitleWhite = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: Colors.white,
  );

  static const TextStyle editorialLight = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w300,
    letterSpacing: 0.4,
    color: Colors.black,
  );

  static const TextStyle editorialLightWhite = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w300,
    letterSpacing: 0.4,
    color: Colors.white,
  );

  static const TextStyle bodyRegular = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.45,
    color: Colors.black,
  );

  static const TextStyle labelBold = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
    color: Colors.black,
  );

  static const TextStyle labelBoldWhite = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
    color: Colors.white,
  );
}

/// 定制级磨砂/丝绒卡片容器
class AtelierCard extends StatelessWidget {
  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;

  const AtelierCard({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: borderRadius ?? BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }
}
