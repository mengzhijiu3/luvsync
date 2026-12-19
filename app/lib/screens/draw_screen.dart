import 'package:flutter/material.dart';

import '../models/room_models.dart';
import '../services/room_service.dart';
import '../theme/luv_theme.dart';
import '../widgets/vector_icon.dart';

class DrawScreen extends StatefulWidget {
  final RoomService service;
  const DrawScreen({super.key, required this.service});

  @override
  State<DrawScreen> createState() => _DrawScreenState();
}

class _DrawScreenState extends State<DrawScreen> {
  Color _selectedColor = LuvColors.obsidian;
  double _strokeWidth = 4.5;
  List<DrawPoint> _currentPoints = [];
  int _promptIndex = 0;

  static const _prompts = [
    '画一只对方在你眼里的样子',
    '画出今晚最想一起吃的小甜点',
    '给对方画一颗胖乎乎的爱心',
    '一起接龙画一只圆滚滚的小猫',
  ];

  static const _palette = [
    LuvColors.obsidian,
    LuvColors.velvetRose,
    Color(0xFF4A7C59),
    Color(0xFF3E6B94),
    Color(0xFFE09F5A),
    Color(0xFF8C6B94),
  ];

  static const _widths = [
    (2.5, '细'),
    (4.5, '中'),
    (8.5, '粗'),
  ];

  String _colorToHex(Color c) {
    // ignore: deprecated_member_use
    final v = c.value & 0xFFFFFF;
    return '#${v.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 顶部温柔标题栏
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                const VectorIcon('palette',
                    size: 22, color: LuvColors.velvetRose, fallback: Icons.brush),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('双人涂鸦画板', style: LuvText.sectionTitle),
                      Text('画下的每一笔都会同步给 Ta', style: LuvText.editorialLight),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: widget.service.undoStroke,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: LuvColors.softBorder),
                    ),
                    alignment: Alignment.center,
                    child: const VectorIcon('undo-2',
                        size: 17, color: Colors.black, fallback: Icons.undo),
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: widget.service.clearStrokes,
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: LuvColors.softBorder),
                    ),
                    alignment: Alignment.center,
                    child: const VectorIcon('trash-2',
                        size: 17,
                        color: Colors.black,
                        fallback: Icons.delete_outline),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 奶油芝士小纸条画题
          GestureDetector(
            onTap: () =>
                setState(() => _promptIndex = (_promptIndex + 1) % _prompts.length),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              decoration: BoxDecoration(
                color: LuvColors.butterCream,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  const VectorIcon('sparkles',
                      size: 16,
                      color: LuvColors.velvetRose,
                      fallback: Icons.auto_awesome),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '今天画什么：${_prompts[_promptIndex]}',
                      style: LuvText.labelBold,
                    ),
                  ),
                  const StickerTag(text: '换一个', color: Colors.white),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 蜡笔调色盘
          AtelierCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                ..._palette.map((c) {
                  final selected = _selectedColor == c;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedColor = c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      margin: const EdgeInsets.only(right: 9),
                      width: selected ? 29 : 23,
                      height: selected ? 29 : 23,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: selected
                            ? Border.all(
                                color: LuvColors.champagneBlush, width: 3.5)
                            : Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  );
                }),
                const Spacer(),
                ..._widths.map((w) {
                  final selected = _strokeWidth == w.$1;
                  return GestureDetector(
                    onTap: () => setState(() => _strokeWidth = w.$1),
                    child: Container(
                      margin: const EdgeInsets.only(left: 5),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color:
                            selected ? LuvColors.obsidian : LuvColors.silkCream,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        w.$2,
                        style: selected
                            ? LuvText.labelBoldWhite
                            : LuvText.labelBold,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 拍立得画纸：固定不可滚动 + Listener 直接接管触摸，上下左右都能丝滑画线
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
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
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        color: const Color(0xFFFFFDF9),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            DrawPoint toPoint(Offset pos) => DrawPoint(
                                  (pos.dx / constraints.maxWidth)
                                      .clamp(0.0, 1.0),
                                  (pos.dy / constraints.maxHeight)
                                      .clamp(0.0, 1.0),
                                );
                            void finishStroke() {
                              if (_currentPoints.isNotEmpty) {
                                final stroke = DrawStroke(
                                  id: '${DateTime.now().millisecondsSinceEpoch}_${widget.service.userId}',
                                  userId: widget.service.userId,
                                  color: _colorToHex(_selectedColor),
                                  width: _strokeWidth,
                                  points: _currentPoints,
                                );
                                widget.service.sendStroke(stroke);
                              }
                              setState(() => _currentPoints = []);
                            }

                            return Listener(
                              behavior: HitTestBehavior.opaque,
                              onPointerDown: (event) {
                                setState(() =>
                                    _currentPoints = [toPoint(event.localPosition)]);
                              },
                              onPointerMove: (event) {
                                final next = toPoint(event.localPosition);
                                if (_currentPoints.isNotEmpty) {
                                  final last = _currentPoints.last;
                                  final dx = next.x - last.x;
                                  final dy = next.y - last.y;
                                  if (dx * dx + dy * dy < 0.000004) return;
                                }
                                setState(() =>
                                    _currentPoints = [..._currentPoints, next]);
                              },
                              onPointerUp: (_) => finishStroke(),
                              onPointerCancel: (_) => finishStroke(),
                              child: CustomPaint(
                                size: Size(
                                    constraints.maxWidth, constraints.maxHeight),
                                painter: _BoardPainter(
                                  strokes: widget.service.strokes,
                                  activePoints: _currentPoints,
                                  activeColor: _selectedColor,
                                  activeWidth: _strokeWidth,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '轻轻滑动画纸，上下左右都能流畅画画',
                    textAlign: TextAlign.center,
                    style: LuvText.editorialLight,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  final List<DrawStroke> strokes;
  final List<DrawPoint> activePoints;
  final Color activeColor;
  final double activeWidth;

  _BoardPainter({
    required this.strokes,
    required this.activePoints,
    required this.activeColor,
    required this.activeWidth,
  });

  Color _parseHex(String hex) {
    final cleaned = hex.replaceFirst('#', '');
    if (cleaned.length == 6) {
      return Color(int.parse('FF$cleaned', radix: 16));
    }
    return LuvColors.obsidian;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 非常淡的手账点阵背景，让画纸更可爱精致
    final dotPaint = Paint()..color = const Color(0xFFEDE2D8);
    const gap = 24.0;
    for (double y = gap; y < size.height; y += gap) {
      for (double x = gap; x < size.width; x += gap) {
        canvas.drawCircle(Offset(x, y), 1.1, dotPaint);
      }
    }

    for (final s in strokes) {
      _drawPath(canvas, size, s.points, _parseHex(s.color), s.width);
    }
    if (activePoints.isNotEmpty) {
      _drawPath(canvas, size, activePoints, activeColor, activeWidth);
    }
  }

  void _drawPath(Canvas canvas, Size size, List<DrawPoint> pts, Color color, double width) {
    if (pts.isEmpty) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    if (pts.length == 1) {
      canvas.drawCircle(
        Offset(pts[0].x * size.width, pts[0].y * size.height),
        width / 2,
        paint..style = PaintingStyle.fill,
      );
      return;
    }

    final path = Path()..moveTo(pts[0].x * size.width, pts[0].y * size.height);
    for (var i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].x * size.width, pts[i].y * size.height);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) =>
      oldDelegate.strokes != strokes ||
      oldDelegate.activePoints != activePoints ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.activeWidth != activeWidth;
}
