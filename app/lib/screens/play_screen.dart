import 'dart:math';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/room_service.dart';
import '../theme/luv_theme.dart';
import '../widgets/vector_icon.dart';

class PlayScreen extends StatefulWidget {
  final RoomService service;
  const PlayScreen({super.key, required this.service});

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  final _titleCtrl = TextEditingController(text: 'Sintel 浪漫短片');
  final _urlCtrl = TextEditingController(
    text: 'https://media.w3.org/2010/05/sintel/trailer.mp4',
  );

  VideoPlayerController? _videoCtrl;
  bool _videoLoading = false;
  String? _videoError;
  int _lastSyncedAt = 0;
  final _rng = Random();
  String _lastIntimateResult = '点击下方按钮，给另一半发起突击查岗或色色小惩罚~';

  static const _checkIns = [
    ('突击查岗 · 现拍自拍', '30 秒内拍一张现在的样子发给我，超时就接受惩罚！', 30),
    ('突击查岗 · 报备坐标', '立刻告诉我你在哪、旁边有谁，30 秒倒计时！', 30),
    ('突击查岗 · 语音撒娇', '发一条 10 秒撩人语音给我听，不准敷衍哦~', 45),
  ];

  static const _punishments = [
    '惩罚：发一张锁骨或腿部小特写照片给对方看',
    '惩罚：立刻打一通语音电话，用最酥的声音叫 3 声老公/老婆',
    '惩罚：下次见面时，乖乖站好被亲满 1 分钟不准躲',
    '惩罚：写一句羞耻又撩人的情话设为对方桌面小组件',
    '惩罚：晚上洗完澡发一张刚出浴的微湿自拍',
    '惩罚：解锁对方任意一个不过分的亲密小要求（有效期 24 小时）',
  ];

  static const _diceParts = ['嘴唇', '耳朵', '锁骨', '脖子', '腰间', '手腕'];
  static const _diceActions = ['轻吻', '轻咬', '舔舐', '吹气', '抱紧摩挲', '画圈轻抚'];
  static const _diceDurations = ['10 秒', '30 秒', '1 分钟', '直到对方求饶'];

  static const _presets = [
    (
      'Sintel 奇幻短片',
      'https://media.w3.org/2010/05/sintel/trailer.mp4',
    ),
    (
      'Big Buck 动画',
      'https://www.w3schools.com/html/mov_bbb.mp4',
    ),
    (
      '经典自然音频',
      'https://interactive-examples.mdn.mozilla.net/media/cc0-audio/t-rex-roar.mp3',
    ),
  ];

  @override
  void initState() {
    super.initState();
    widget.service.addListener(_onServiceChanged);
    _loadMedia(_urlCtrl.text, autoPlay: false);
  }

  @override
  void dispose() {
    widget.service.removeListener(_onServiceChanged);
    _videoCtrl?.dispose();
    _titleCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  void _onServiceChanged() {
    final remote = widget.service.mediaSync;
    if (remote == null || remote.updatedAt <= _lastSyncedAt) return;
    _lastSyncedAt = remote.updatedAt;

    if (remote.updatedBy != widget.service.userId) {
      if (remote.url.isNotEmpty && remote.url != _urlCtrl.text.trim()) {
        _titleCtrl.text = remote.title;
        _urlCtrl.text = remote.url;
        _loadMedia(remote.url, autoPlay: remote.action == 'play', seekSec: remote.positionSec);
      } else if (_videoCtrl != null && _videoCtrl!.value.isInitialized) {
        _videoCtrl!.seekTo(Duration(seconds: remote.positionSec));
        if (remote.action == 'play') {
          _videoCtrl!.play();
        } else {
          _videoCtrl!.pause();
        }
      }
    }
  }

  Future<void> _loadMedia(String url, {bool autoPlay = false, int seekSec = 0}) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;

    setState(() {
      _videoLoading = true;
      _videoError = null;
    });

    final old = _videoCtrl;
    _videoCtrl = null;
    await old?.dispose();

    try {
      final ctrl = VideoPlayerController.networkUrl(Uri.parse(trimmed));
      await ctrl.initialize().timeout(const Duration(seconds: 15));
      if (seekSec > 0) {
        await ctrl.seekTo(Duration(seconds: seekSec));
      }
      if (autoPlay) {
        await ctrl.play();
      }
      ctrl.addListener(() {
        if (mounted) setState(() {});
      });
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _videoCtrl = ctrl;
        _videoLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _videoLoading = false;
        _videoError = '音视频加载失败，请换一个直链（支持 .mp4 / .mp3）';
      });
    }
  }

  void _togglePlayAndSync() {
    final ctrl = _videoCtrl;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final willPlay = !ctrl.value.isPlaying;
    if (willPlay) {
      ctrl.play();
    } else {
      ctrl.pause();
    }
    widget.service.syncMedia(
      title: _titleCtrl.text.trim(),
      url: _urlCtrl.text.trim(),
      action: willPlay ? 'play' : 'pause',
      positionSec: ctrl.value.position.inSeconds,
    );
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.service.gomoku;
    final media = widget.service.mediaSync;

    String turnText;
    if (g.winner == 1) {
      turnText = '黑棋获胜！小窝 +15 心动值';
    } else if (g.winner == 2) {
      turnText = '白棋获胜！小窝 +15 心动值';
    } else if (g.winner == 3) {
      turnText = '平局！小窝 +8 心动值';
    } else {
      turnText = g.currentTurn == 1 ? '当前轮到：黑棋落子' : '当前轮到：白棋落子';
    }

    final ctrl = _videoCtrl;
    final initialized = ctrl != null && ctrl.value.isInitialized;
    final durationSec = initialized ? ctrl.value.duration.inSeconds.clamp(1, 999999) : 1;
    final posSec = initialized ? ctrl.value.position.inSeconds.clamp(0, durationSec) : 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 110),
      children: [
        // 1. 双人五子棋（支持在线联机 + 离线双人对弈 + 悔棋）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('grid', size: 20, color: Colors.black, fallback: Icons.grid_on),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('双人联机五子棋', style: LuvText.sectionTitle)),
                  GestureDetector(
                    onTap: widget.service.undoGomoku,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: LuvColors.silkCream,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text('悔棋', style: LuvText.labelBold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: widget.service.resetGomoku,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: LuvColors.obsidian,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text('重开', style: LuvText.labelBoldWhite),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(turnText, style: LuvText.editorialLight),
              const SizedBox(height: 14),
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFEBD9C5),
                    borderRadius: BorderRadius.circular(18),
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
        const SizedBox(height: 16),

        // 2. 同屏音视频播放器（真正可播放 + 进度同步）
        AtelierCard(
          color: LuvColors.obsidian,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  VectorIcon('film', size: 20, color: Colors.white, fallback: Icons.movie_outlined),
                  SizedBox(width: 8),
                  Text('同屏私人影院 · 音乐厅', style: LuvText.sectionTitleWhite),
                ],
              ),
              const SizedBox(height: 4),
              const Text('支持在线视频/音频直链，播放与进度条实时同步给对方', style: LuvText.editorialLightWhite),
              const SizedBox(height: 14),

              // 播放器视口
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  height: 195,
                  width: double.infinity,
                  color: Colors.black,
                  child: _videoLoading
                      ? const Center(child: CircularProgressIndicator(color: Colors.white))
                      : _videoError != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(_videoError!, style: LuvText.labelBoldWhite, textAlign: TextAlign.center),
                              ),
                            )
                          : initialized
                              ? (ctrl.value.size.width > 0
                                  ? Center(
                                      child: AspectRatio(
                                        aspectRatio: ctrl.value.aspectRatio,
                                        child: VideoPlayer(ctrl),
                                      ),
                                    )
                                  : const Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          VectorIcon('music', size: 36, color: Colors.white, fallback: Icons.music_note),
                                          SizedBox(height: 8),
                                          Text('音频正在同屏播放通道中', style: LuvText.labelBoldWhite),
                                        ],
                                      ),
                                    ))
                              : const Center(
                                  child: Text('点击下方预设或输入直链即可播放', style: LuvText.editorialLightWhite),
                                ),
                ),
              ),
              const SizedBox(height: 10),

              if (initialized) ...[
                SliderTheme(
                  data: SliderThemeData(
                    activeTrackColor: LuvColors.velvetRose,
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.25),
                    thumbColor: Colors.white,
                  ),
                  child: Slider(
                    value: posSec.toDouble(),
                    min: 0,
                    max: durationSec.toDouble(),
                    onChanged: (v) async {
                      final sec = v.round();
                      await ctrl.seekTo(Duration(seconds: sec));
                      widget.service.syncMedia(
                        title: _titleCtrl.text.trim(),
                        url: _urlCtrl.text.trim(),
                        action: ctrl.value.isPlaying ? 'play' : 'pause',
                        positionSec: sec,
                      );
                    },
                  ),
                ),
                Row(
                  children: [
                    Text(_formatDuration(ctrl.value.position), style: LuvText.editorialLightWhite),
                    const Spacer(),
                    Text(_formatDuration(ctrl.value.duration), style: LuvText.editorialLightWhite),
                  ],
                ),
                const SizedBox(height: 10),
              ],

              // 预设频道
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _presets.map((p) {
                  return GestureDetector(
                    onTap: () {
                      _titleCtrl.text = p.$1;
                      _urlCtrl.text = p.$2;
                      _loadMedia(p.$2, autoPlay: true);
                      widget.service.syncMedia(
                        title: p.$1,
                        url: p.$2,
                        action: 'play',
                        positionSec: 0,
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: LuvColors.charcoalCard,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(p.$1, style: LuvText.labelBoldWhite),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              TextField(
                controller: _urlCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: '粘贴任意 .mp4 / .mp3 直链...',
                  hintStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w300, fontSize: 13),
                  filled: true,
                  fillColor: LuvColors.charcoalCard,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        _loadMedia(_urlCtrl.text, autoPlay: true);
                        widget.service.syncMedia(
                          title: _titleCtrl.text.trim(),
                          url: _urlCtrl.text.trim(),
                          action: 'play',
                          positionSec: 0,
                        );
                      },
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: LuvColors.charcoalCard,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: const Text('加载并同步', style: LuvText.labelBoldWhite),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: _togglePlayAndSync,
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: LuvColors.velvetRose,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            VectorIcon(
                              initialized && ctrl.value.isPlaying ? 'pause' : 'play',
                              size: 16,
                              color: Colors.white,
                              fallback: initialized && ctrl.value.isPlaying ? Icons.pause : Icons.play_arrow,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              initialized && ctrl.value.isPlaying ? '同步暂停' : '同步播放',
                              style: LuvText.labelBoldWhite,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (media != null) ...[
                const SizedBox(height: 10),
                Text(
                  '当前同步状态：${media.title} · ${media.action == "play" ? "播放中" : "已暂停"} (${media.positionSec}s)',
                  style: LuvText.editorialLightWhite,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3. 深夜小情趣 · 突击查岗 / 惩罚转盘 / 微醺骰子
        AtelierCard(
          color: LuvColors.champagneBlush,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  VectorIcon('flame', size: 20, color: Colors.black, fallback: Icons.local_fire_department),
                  SizedBox(width: 8),
                  Text('深夜小情趣 · 查岗与惩罚', style: LuvText.sectionTitle),
                ],
              ),
              const SizedBox(height: 4),
              const Text('点击会同步在对方手机弹窗提醒并震动，超适合异地升温', style: LuvText.editorialLight),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(_lastIntimateResult, style: LuvText.bodyRegular),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        final pick = _checkIns[_rng.nextInt(_checkIns.length)];
                        setState(() => _lastIntimateResult = '已发起【${pick.$1}】：${pick.$2}');
                        widget.service.triggerIntimate(
                          kind: 'check_in',
                          title: pick.$1,
                          detail: pick.$2,
                          deadlineSec: pick.$3,
                        );
                      },
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: LuvColors.obsidian,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: Alignment.center,
                        child: const Text('突击查岗', style: LuvText.labelBoldWhite),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        final p = _punishments[_rng.nextInt(_punishments.length)];
                        setState(() => _lastIntimateResult = p);
                        widget.service.triggerIntimate(
                          kind: 'punishment',
                          title: '专属色色小惩罚',
                          detail: p,
                        );
                      },
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: LuvColors.velvetRose,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: Alignment.center,
                        child: const Text('惩罚转盘', style: LuvText.labelBoldWhite),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        final part = _diceParts[_rng.nextInt(_diceParts.length)];
                        final act = _diceActions[_rng.nextInt(_diceActions.length)];
                        final dur = _diceDurations[_rng.nextInt(_diceDurations.length)];
                        final res = '微醺骰子结果：$act对方的「$part」 · $dur';
                        setState(() => _lastIntimateResult = res);
                        widget.service.triggerIntimate(
                          kind: 'dice',
                          title: '微醺情趣骰子',
                          detail: res,
                        );
                      },
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: Alignment.center,
                        child: const Text('情趣骰子', style: LuvText.labelBold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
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
      ..color = Colors.black.withValues(alpha: 0.45)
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
        if (lastMove != null && lastMove!['row'] == r && lastMove!['col'] == c) {
          canvas.drawCircle(center, cell * 0.12, Paint()..color = LuvColors.velvetRose);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GomokuPainter oldDelegate) => true;
}
