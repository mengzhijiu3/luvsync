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
    '画出今天最想一起吃的夜宵',
    '给对方画一颗专属的爱心',
    '一起接龙画一幅小猫简笔画',
  ];

  static const _palette = [
    LuvColors.obsidian,
    LuvColors.velvetRose,
    Color(0xFF3A5A40),
    Color(0xFF2B4C7E),
    Color(0xFFD4A373),
    Color(0xFF6D597A),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 110),
      children: [
        // 顶部标题与操作
        Row(
          children: [
            const VectorIcon('palette', size: 22, color: Colors.black, fallback: Icons.brush),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('双人同步画板', style: LuvText.sectionTitle),
                  Text('每一笔都会实时落在对方的画布上', style: LuvText.editorialLight),
                ],
              ),
            ),
            GestureDetector(
              onTap: widget.service.undoStroke,
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: VectorIcon('undo-2', size: 20, color: Colors.black, fallback: Icons.undo),
              ),
            ),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: widget.service.clearStrokes,
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: VectorIcon('trash-2', size: 20, color: Colors.black, fallback: Icons.delete_outline),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 今日灵感提示条
        GestureDetector(
          onTap: () => setState(() => _promptIndex = (_promptIndex + 1) % _prompts.length),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: LuvColors.champagneBlush,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const VectorIcon('sparkles', size: 16, color: Colors.black, fallback: Icons.auto_awesome),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '今日画题：${_prompts[_promptIndex]}',
                    style: LuvText.labelBold,
                  ),
                ),
                const Text('换一题', style: LuvText.editorialLight),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 颜色与笔触工具栏
        AtelierCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              ..._palette.map((c) {
                final selected = _selectedColor == c;
                return GestureDetector(
                  onTap: () => setState(() => _selectedColor = c),
                  child: Container(
                    margin: const EdgeInsets.only(right: 10),
                    width: selected ? 28 : 22,
                    height: selected ? 28 : 22,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(color: LuvColors.champagneBlush, width: 3)
                          : null,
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
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: selected ? LuvColors.obsidian : LuvColors.silkCream,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      w.$2,
                      style: selected ? LuvText.labelBoldWhite : LuvText.labelBold,
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 画布主体
        AtelierCard(
          padding: EdgeInsets.zero,
          color: Colors.white,
          child: SizedBox(
            height: 430,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return GestureDetector(
                    onPanStart: (details) {
                      final p = DrawPoint(
                        (details.localPosition.dx / constraints.maxWidth).clamp(0.0, 1.0),
                        (details.localPosition.dy / constraints.maxHeight).clamp(0.0, 1.0),
                      );
                      setState(() => _currentPoints = [p]);
                    },
                    onPanUpdate: (details) {
                      final p = DrawPoint(
                        (details.localPosition.dx / constraints.maxWidth).clamp(0.0, 1.0),
                        (details.localPosition.dy / constraints.maxHeight).clamp(0.0, 1.0),
                      );
                      setState(() => _currentPoints = [..._currentPoints, p]);
                    },
                    onPanEnd: (_) {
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
                    },
                    child: CustomPaint(
                      size: Size(constraints.maxWidth, constraints.maxHeight),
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
      ],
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
  bool shouldRepaint(covariant _BoardPainter oldDelegate) => true;
}
