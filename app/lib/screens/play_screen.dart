import 'package:flutter/material.dart';
import '../services/room_service.dart';

class PlayScreen extends StatefulWidget {
  final RoomService service;
  const PlayScreen({super.key, required this.service});

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  final _titleCtrl = TextEditingController(text: '一起看电影');
  final _urlCtrl = TextEditingController();
  final _posCtrl = TextEditingController(text: '0');

  @override
  void dispose() {
    _titleCtrl.dispose();
    _urlCtrl.dispose();
    _posCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.service.gomoku;
    final media = widget.service.mediaSync;

    String turnText;
    if (g.winner == 1) {
      turnText = '🎉 黑棋获胜！（双方小窝 +15 心动值）';
    } else if (g.winner == 2) {
      turnText = '🎉 白棋获胜！（双方小窝 +15 心动值）';
    } else if (g.winner == 3) {
      turnText = '🤝 平局！（双方小窝 +8 心动值）';
    } else {
      turnText = g.currentTurn == 1 ? '当前轮到：⚫ 黑棋落子' : '当前轮到：⚪ 白棋落子';
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 1. 双人五子棋
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.grid_on, color: Color(0xFFFF4D6D)),
                    const SizedBox(width: 8),
                    const Text('双人联机五子棋', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: widget.service.resetGomoku,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('重开'),
                    ),
                  ],
                ),
                Text(turnText, style: TextStyle(fontSize: 13, color: Colors.pink.shade700)),
                const SizedBox(height: 12),
                AspectRatio(
                  aspectRatio: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3D19E),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF9C6644), width: 2),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final cell = constraints.maxWidth / 15;
                        return GestureDetector(
                          onTapDown: (details) {
                            final col = (details.localPosition.dx / cell).floor().clamp(0, 14);
                            final row = (details.localPosition.dy / cell).floor().clamp(0, 14);
                            widget.service.makeGomokuMove(row, col);
                          },
                          child: CustomPaint(
                            size: Size(constraints.maxWidth, constraints.maxHeight),
                            painter: _GomokuPainter(
                              board: g.board,
                              lastMove: g.lastMove,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. 同步看片 / 听歌进度条
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.play_circle_outline, color: Color(0xFFFF4D6D)),
                    SizedBox(width: 8),
                    Text('同屏听歌 / 看视频进度同步', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 8),
                if (media != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: Colors.pink.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '正在同步：${media.title}\n状态：${media.action == "play" ? "▶ 播放中" : "⏸ 已暂停"} · 进度 ${media.positionSec} 秒\n${media.url.isNotEmpty ? "链接：${media.url}" : ""}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    labelText: '影片或歌曲名称',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _urlCtrl,
                  decoration: const InputDecoration(
                    labelText: '视频/音乐链接（可选）',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _posCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: '当前进度（秒）',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          widget.service.syncMedia(
                            title: _titleCtrl.text.trim(),
                            url: _urlCtrl.text.trim(),
                            action: 'play',
                            positionSec: int.tryParse(_posCtrl.text.trim()) ?? 0,
                          );
                        },
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('同步播放'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          widget.service.syncMedia(
                            title: _titleCtrl.text.trim(),
                            url: _urlCtrl.text.trim(),
                            action: 'pause',
                            positionSec: int.tryParse(_posCtrl.text.trim()) ?? 0,
                          );
                        },
                        icon: const Icon(Icons.pause),
                        label: const Text('同步暂停'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GomokuPainter extends CustomPainter {
  final List<List<int>> board;
  final Map<String, int>? lastMove;

  _GomokuPainter({required this.board, this.lastMove});

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 15;
    final linePaint = Paint()
      ..color = const Color(0xFF7F5539)
      ..strokeWidth = 1.0;

    for (var i = 0; i < 15; i++) {
      final offset = cell * (i + 0.5);
      canvas.drawLine(Offset(cell * 0.5, offset), Offset(size.width - cell * 0.5, offset), linePaint);
      canvas.drawLine(Offset(offset, cell * 0.5), Offset(offset, size.height - cell * 0.5), linePaint);
    }

    for (var r = 0; r < 15; r++) {
      for (var c = 0; c < 15; c++) {
        final v = board[r][c];
        if (v == 0) continue;
        final center = Offset((c + 0.5) * cell, (r + 0.5) * cell);
        final piecePaint = Paint()..color = v == 1 ? Colors.black : Colors.white;
        canvas.drawCircle(center, cell * 0.4, piecePaint);
        if (v == 2) {
          canvas.drawCircle(
            center,
            cell * 0.4,
            Paint()
              ..color = Colors.black26
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1,
          );
        }
        if (lastMove != null && lastMove!['row'] == r && lastMove!['col'] == c) {
          canvas.drawCircle(center, cell * 0.12, Paint()..color = const Color(0xFFFF4D6D));
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GomokuPainter oldDelegate) => true;
}
