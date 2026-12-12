import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// 在线矢量图标组件（直接引用 Iconify Lucide 在线矢量库）
/// 严格保证：无任何背景色块、底板或外框，仅渲染纯净线条图标
class VectorIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color color;
  final IconData fallback;

  const VectorIcon(
    this.name, {
    super.key,
    this.size = 22,
    this.color = Colors.black,
    this.fallback = Icons.favorite_border,
  });

  @override
  Widget build(BuildContext context) {
    final url = 'https://api.iconify.design/lucide/$name.svg';
    return SizedBox(
      width: size,
      height: size,
      child: SvgPicture.network(
        url,
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
        placeholderBuilder: (_) => Icon(fallback, size: size, color: color),
      ),
    );
  }
}
