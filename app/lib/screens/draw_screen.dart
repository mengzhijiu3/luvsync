import 'package:flutter/material.dart';

import '../models/room_models.dart';
import '../services/room_service.dart';

class DrawScreen extends StatefulWidget {
  final RoomService service;
  const DrawScreen({super.key, required this.service});

  @override
  State<DrawScreen> createState() => _DrawScreenState();
}

class _DrawScreenState extends State<DrawScreen> {
  Color _selectedColor = const Color(0xFFFF4D6D);
  double _strokeWidth = 4.0;
  List<DrawPoint> _currentPoints = [];

  static const _palette = [
    Color(0xFFFF4D6D),
    Color(0xFF2B2D42),
    Color(0xFF4EA8DE),
    Color(0xFF52B788),
    Color(0xFFFFB703),
    Color(0xFF9D4EDD),
  ];

  String _colorToHex(Color c) {
    // ignore: deprecated_member_use
    final v = c.value & 0xFFFFFF;
    return '#${v.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              const Icon(Icons.brush, color: Color(0xFFFF4D6D)),
              const SizedBox(width: 8),
              const Text('双人同步涂鸦板', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const Spacer(),
              IconButton(
                tooltip: '撤销我的上一笔',
                icon: const Icon(Icons.undo),
                onPressed: widget.service.undoStroke,
              ),
              IconButton(
                tooltip: '清空画板',
                icon: const Icon(Icons.delete_outline),
                onPressed: widget.service.clearStrokes,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              ..._palette.map(
                (c) => GestureDetector(
                  onTap: () => setState(() => _selectedColor = c),
                  child: Container(
                    margin: const EdgeInsets.only(right: 10),
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: c,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _selectedColor == c ? Colors.black : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              DropdownButton<double>(
                value: _strokeWidth,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 2.5, child: Text('细笔')),
                  DropdownMenuItem(value: 4.0, child: Text('标准')),
                  DropdownMenuItem(value: 8.0, child: Text('粗笔')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _strokeWidth = v);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.pink.shade100, width: 2),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return GestureDetector(
                    onPanStart: (details) {
                      final p = DrawPoint(
                        details.localPosition.dx / constraints.maxWidth,
                        details.localPosition.dy / constraints.maxHeight,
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
    return const Color(0xFFFF4D6D);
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
