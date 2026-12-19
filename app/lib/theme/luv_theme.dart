import 'package:flutter/material.dart';

/// 温暖可爱、像日系/韩系手账风情侣软件的奶油调色盘
/// 同时内置 6 款可一键切换的可爱小手机壁纸
class LuvColors {
  // 页面背景：温暖的杏仁奶纸张色
  static const Color silkCream = Color(0xFFFFF8F2);
  // 辅助浅底：淡燕麦奶
  static const Color warmLinen = Color(0xFFF6ECE3);
  // 主卡片粉：蜜桃草莓牛奶
  static const Color champagneBlush = Color(0xFFFDEAE6);
  // 柔和腮红
  static const Color roseSilk = Color(0xFFF6D2CB);
  // 重点按钮/点缀：莓果奶冻粉
  static const Color velvetRose = Color(0xFFE06D85);
  static const Color deepCrimson = Color(0xFFB84C66);
  // 主深色：暖可可炭黑
  static const Color obsidian = Color(0xFF2B2422);
  // 深色卡片内的次级块：暖焙咖啡
  static const Color charcoalCard = Color(0xFF3C3330);
  // 清新鼠尾草薄荷
  static const Color softSage = Color(0xFFE8F3EC);
  // 奶油芝士黄
  static const Color butterCream = Color(0xFFFFF2D6);
  // 云朵晴空蓝
  static const Color skyMilk = Color(0xFFE8F1FB);
  // 香芋牛奶紫
  static const Color taroMilk = Color(0xFFF1EAFB);
  // 柔粉描边/分隔线
  static const Color softBorder = Color(0xFFEEE2D8);

  static const Color pureWhite = Colors.white;
  static const Color pureBlack = Colors.black;
}

/// 可爱小手机壁纸预设
class PhoneWallpaperPreset {
  final String id;
  final String name;
  final List<Color> colors;
  final Color dotColor;
  final Color accent;

  const PhoneWallpaperPreset({
    required this.id,
    required this.name,
    required this.colors,
    required this.dotColor,
    required this.accent,
  });
}

const List<PhoneWallpaperPreset> kWallpaperPresets = [
  PhoneWallpaperPreset(
    id: 'peach',
    name: '蜜桃牛奶',
    colors: [Color(0xFFFFE5DF), Color(0xFFFFF5EC), Color(0xFFFDE6F0)],
    dotColor: Color(0xFFF5B8C2),
    accent: Color(0xFFE06D85),
  ),
  PhoneWallpaperPreset(
    id: 'matcha',
    name: '抹茶奶冻',
    colors: [Color(0xFFE3F4E7), Color(0xFFFFF9EC), Color(0xFFDCEEEB)],
    dotColor: Color(0xFFB3D9BE),
    accent: Color(0xFF4A9065),
  ),
  PhoneWallpaperPreset(
    id: 'sky',
    name: '奶油晴空',
    colors: [Color(0xFFDFEEFD), Color(0xFFF5F8FF), Color(0xFFFFF2E6)],
    dotColor: Color(0xFFB6D2F2),
    accent: Color(0xFF4E83C9),
  ),
  PhoneWallpaperPreset(
    id: 'taro',
    name: '香芋波波',
    colors: [Color(0xFFEDE4FA), Color(0xFFFFF4F8), Color(0xFFE6ECFF)],
    dotColor: Color(0xFFCBB6EB),
    accent: Color(0xFF8A67C2),
  ),
  PhoneWallpaperPreset(
    id: 'butter',
    name: '芝士小熊',
    colors: [Color(0xFFFFF1CE), Color(0xFFFFFAF0), Color(0xFFFCE6DA)],
    dotColor: Color(0xFFEBD096),
    accent: Color(0xFFC98734),
  ),
  PhoneWallpaperPreset(
    id: 'cocoa',
    name: '可可晚安',
    colors: [Color(0xFF3A3033), Color(0xFF282329), Color(0xFF3E3138)],
    dotColor: Color(0xFF5D4C52),
    accent: Color(0xFFF29DB0),
  ),
];

PhoneWallpaperPreset findWallpaperPreset(String id) {
  for (final p in kWallpaperPresets) {
    if (p.id == id) return p;
  }
  return kWallpaperPresets.first;
}

/// 隐藏滚动条，保留移动端软弹手势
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

/// 温柔圆润、像手账卡片一样的排版层级（严格纯黑/纯白）
class LuvText {
  static const TextStyle displayHero = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    height: 1.15,
    color: Colors.black,
  );

  static const TextStyle displayWhite = TextStyle(
    fontSize: 36,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    height: 1.1,
    color: Colors.white,
  );

  static const TextStyle sectionTitle = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: Colors.black,
  );

  static const TextStyle sectionTitleWhite = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: Colors.white,
  );

  static const TextStyle editorialLight = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.2,
    height: 1.4,
    color: Colors.black,
  );

  static const TextStyle editorialLightWhite = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.2,
    height: 1.4,
    color: Colors.white,
  );

  static const TextStyle bodyRegular = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.48,
    color: Colors.black,
  );

  static const TextStyle labelBold = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.2,
    color: Colors.black,
  );

  static const TextStyle labelBoldWhite = TextStyle(
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.2,
    color: Colors.white,
  );
}

/// 奶油手账卡片
class AtelierCard extends StatelessWidget {
  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final BorderRadius? borderRadius;
  final Color? borderColor;

  const AtelierCard({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(28);
    final showBorder = borderColor != null || color == Colors.white;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: radius,
        border: showBorder
            ? Border.all(
                color: borderColor ?? LuvColors.softBorder,
                width: 1.2,
              )
            : null,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7A5A4E).withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// 可爱手账小贴纸标签
class StickerTag extends StatelessWidget {
  final String text;
  final Color color;
  final Color textColor;

  const StickerTag({
    super.key,
    required this.text,
    this.color = LuvColors.butterCream,
    this.textColor = Colors.black,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }
}

/// 拍立得相框容器
class PolaroidFrame extends StatelessWidget {
  final Widget child;
  final String? caption;
  final double angle;

  const PolaroidFrame({
    super.key,
    required this.child,
    this.caption,
    this.angle = 0,
  });

  @override
  Widget build(BuildContext context) {
    final frame = Container(
      padding: EdgeInsets.fromLTRB(8, 8, 8, caption != null ? 14 : 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: LuvColors.softBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7A5A4E).withValues(alpha: 0.08),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: child,
          ),
          if (caption != null) ...[
            const SizedBox(height: 8),
            Text(
              caption!,
              textAlign: TextAlign.center,
              style: LuvText.editorialLight,
            ),
          ],
        ],
      ),
    );
    if (angle == 0) return frame;
    return Transform.rotate(angle: angle, child: frame);
  }
}

/// 轻柔波点与微光底纹（让纯色壁纸像真实日系/韩系手机桌面一样有通透层次）
class PolkaDotPainter extends CustomPainter {
  final Color dotColor;
  final Color? bloomA;
  final Color? bloomB;
  const PolkaDotPainter(this.dotColor, {this.bloomA, this.bloomB});

  @override
  void paint(Canvas canvas, Size size) {
    // 1. 顶部与角落的柔和光晕，消除平面死板感
    if (bloomA != null) {
      final p1 = Paint()
        ..shader = RadialGradient(
          colors: [bloomA!.withValues(alpha: 0.42), bloomA!.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(
          center: Offset(size.width * 0.16, size.height * 0.12),
          radius: size.width * 0.55,
        ));
      canvas.drawCircle(Offset(size.width * 0.16, size.height * 0.12), size.width * 0.55, p1);
    }
    if (bloomB != null) {
      final p2 = Paint()
        ..shader = RadialGradient(
          colors: [bloomB!.withValues(alpha: 0.36), bloomB!.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(
          center: Offset(size.width * 0.88, size.height * 0.34),
          radius: size.width * 0.52,
        ));
      canvas.drawCircle(Offset(size.width * 0.88, size.height * 0.34), size.width * 0.52, p2);
    }

    // 2. 极细手账波点肌理
    final paint = Paint()..color = dotColor.withValues(alpha: 0.30);
    const gap = 32.0;
    int row = 0;
    for (double y = 16; y < size.height; y += gap) {
      final offsetX = row.isEven ? 14.0 : 30.0;
      for (double x = offsetX; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1.65, paint);
      }
      row++;
    }
  }

  @override
  bool shouldRepaint(covariant PolkaDotPainter oldDelegate) =>
      oldDelegate.dotColor != dotColor ||
      oldDelegate.bloomA != bloomA ||
      oldDelegate.bloomB != bloomB;
}

/// 便签横线底纹（让桌面纸条小组件像真实日系手账便签纸）
class MemoLinesPainter extends CustomPainter {
  final Color lineColor;
  const MemoLinesPainter({this.lineColor = const Color(0xFFF3E6DC)});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 0.8;
    for (double y = 20; y < size.height - 6; y += 19) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant MemoLinesPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor;
}
