import 'package:flutter/material.dart';

/// 温暖可爱、像日系/韩系手账风情侣软件的奶油调色盘
/// 灵感参考 Locket (#FFF7EC 奶油底)、SumOne (软萌纸张)、Widgetable (可爱糖果粉/鼠尾草绿)
/// 严格保证可读性：所有正文与标签文字均使用纯黑 (Colors.black) 或纯白 (Colors.white)
class LuvColors {
  // 页面背景：温暖的杏仁奶纸张色，不刺眼、有手工温度
  static const Color silkCream = Color(0xFFFFF8F2);
  // 辅助浅底：淡燕麦奶
  static const Color warmLinen = Color(0xFFF6ECE3);
  // 主卡片粉：蜜桃草莓牛奶
  static const Color champagneBlush = Color(0xFFFDEAE6);
  // 柔和腮红
  static const Color roseSilk = Color(0xFFF6D2CB);
  // 重点按钮/点缀：莓果奶冻粉（比之前的酒红更可爱温柔）
  static const Color velvetRose = Color(0xFFE06D85);
  static const Color deepCrimson = Color(0xFFB84C66);
  // 主深色：暖可可炭黑（去掉冰冷 AI 纯黑感，更像手账墨水）
  static const Color obsidian = Color(0xFF2B2422);
  // 深色卡片内的次级块：暖焙咖啡
  static const Color charcoalCard = Color(0xFF3C3330);
  // 清新鼠尾草薄荷（状态/完成态）
  static const Color softSage = Color(0xFFE8F3EC);
  // 奶油芝士黄（小贴士/便签/心情高亮）
  static const Color butterCream = Color(0xFFFFF2D6);
  // 云朵晴空蓝（天气/小装饰）
  static const Color skyMilk = Color(0xFFE8F1FB);
  // 柔粉描边/分隔线（给卡片一点手账贴纸的精致感）
  static const Color softBorder = Color(0xFFEEE2D8);

  static const Color pureWhite = Colors.white;
  static const Color pureBlack = Colors.black;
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

/// 奶油手账卡片：微微的暖棕投影 + 极细圆润描边，告别生硬纯白方块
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
    final radius = borderRadius ?? BorderRadius.circular(30);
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
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: child,
    );
  }
}

/// 可爱手账小贴纸标签（无硬边框，圆润温柔）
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

/// 软萌小爪印/圆点装饰背景（非常淡，增加手账纸张感）
class DottedPaperDivider extends StatelessWidget {
  const DottedPaperDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: List.generate(
          24,
          (i) => Expanded(
            child: Container(
              height: 1.4,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: i.isEven ? LuvColors.softBorder : Colors.transparent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 拍立得相框容器（像 Locket / SumOne 一样把合照和纸条照片装进温柔的白边里）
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
