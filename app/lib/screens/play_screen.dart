import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../services/native_bridge.dart';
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

  // 指尖实时震动遥控器状态
  bool _touchingPad = false;
  double _touchIntensity = 0.65;
  int _touchDurationMs = 140;
  Timer? _touchLoopTimer;
  DateTime _lastTouchSend = DateTime.fromMillisecondsSinceEpoch(0);

  // 5: 指尖同屏光点 · 隔空牵手
  Offset? _myStarDot;
  DateTime _lastDotSend = DateTime.fromMillisecondsSinceEpoch(0);

  // 10: 小事决定转盘
  bool _isSpinningWheel = false;
  int _wheelHighlightIndex = 0;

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
    _touchLoopTimer?.cancel();
    widget.service.removeListener(_onServiceChanged);
    _videoCtrl?.dispose();
    _titleCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  void _triggerTouchPulse() {
    final now = DateTime.now();
    if (now.difference(_lastTouchSend).inMilliseconds < 150) return;
    _lastTouchSend = now;
    final dur = (_touchDurationMs * (0.5 + _touchIntensity * 0.8)).round().clamp(60, 450);
    NativeBridge.vibratePattern('custom', customPattern: [0, 35]);
    widget.service.sendTouchVibe(
      intensity: (_touchIntensity * 255).round().clamp(40, 255),
      durationMs: dur,
    );
  }

  void _startTouchHold() {
    setState(() => _touchingPad = true);
    _triggerTouchPulse();
    _touchLoopTimer?.cancel();
    _touchLoopTimer = Timer.periodic(const Duration(milliseconds: 220), (_) {
      if (_touchingPad) {
        _triggerTouchPulse();
      }
    });
  }

  void _updateStarDot(Offset localPos, Size size, bool active) {
    final nx = (localPos.dx / size.width).clamp(0.05, 0.95);
    final ny = (localPos.dy / size.height).clamp(0.08, 0.92);
    setState(() {
      _myStarDot = active ? Offset(nx, ny) : null;
    });
    final now = DateTime.now();
    if (!active || now.difference(_lastDotSend).inMilliseconds >= 60) {
      _lastDotSend = now;
      widget.service.sendTouchDot(nx, ny, active);
    }
    if (active && widget.service.partnerDotActive) {
      final dx = nx - widget.service.partnerDotX;
      final dy = ny - widget.service.partnerDotY;
      if (dx * dx + dy * dy < 0.015) {
        NativeBridge.vibratePattern('custom', customPattern: [0, 45]);
      }
    }
  }

  Future<void> _spinWheel() async {
    final wheel = widget.service.decisionWheel;
    if (_isSpinningWheel || wheel.options.isEmpty) return;
    setState(() => _isSpinningWheel = true);
    final rng = Random();
    final totalSteps = 14 + rng.nextInt(wheel.options.length);
    for (var i = 0; i < totalSteps; i++) {
      if (!mounted) return;
      setState(() {
        _wheelHighlightIndex = (_wheelHighlightIndex + 1) % wheel.options.length;
      });
      await Future.delayed(Duration(milliseconds: 55 + i * 12));
    }
    if (!mounted) return;
    final picked = wheel.options[_wheelHighlightIndex];
    setState(() => _isSpinningWheel = false);
    NativeBridge.vibratePattern('custom', customPattern: [0, 60]);
    widget.service.spinDecisionWheel(picked);
  }

  void _openEditWheelDialog() {
    final wheel = widget.service.decisionWheel;
    final titleCtrl = TextEditingController(text: wheel.title);
    final optsCtrl = TextEditingController(text: wheel.options.join('、'));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('自定义决定转盘', style: LuvText.sectionTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: titleCtrl,
              style: LuvText.bodyRegular,
              decoration: InputDecoration(
                hintText: '转盘标题（如：今天吃什么？）',
                hintStyle: LuvText.editorialLight,
                filled: true,
                fillColor: LuvColors.silkCream,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: optsCtrl,
              maxLines: 3,
              style: LuvText.bodyRegular,
              decoration: InputDecoration(
                hintText: '用顿号「、」或逗号隔开选项（至少 2 个）',
                hintStyle: LuvText.editorialLight,
                filled: true,
                fillColor: LuvColors.silkCream,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消', style: LuvText.labelBold),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: LuvColors.obsidian),
            onPressed: () {
              final list = optsCtrl.text
                  .split(RegExp(r'[、,，\n]+'))
                  .map((e) => e.trim())
                  .where((e) => e.isNotEmpty)
                  .toList();
              if (list.length >= 2) {
                widget.service.updateDecisionWheel(titleCtrl.text, list);
                Navigator.pop(ctx);
              }
            },
            child: const Text('保存', style: LuvText.labelBoldWhite),
          ),
        ],
      ),
    );
  }

  void _stopTouchHold() {
    _touchLoopTimer?.cancel();
    if (mounted) setState(() => _touchingPad = false);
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

        // 3. 指尖实时震动遥控器（按住/滑动即时把触感传到对方手机）
        AtelierCard(
          color: LuvColors.champagneBlush,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  VectorIcon('sparkles', size: 20, color: Colors.black, fallback: Icons.touch_app),
                  SizedBox(width: 8),
                  Text('指尖实时震动遥控器', style: LuvText.sectionTitle),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                '按住或轻滑下方感应区，把指尖的节奏实时传到对方手机上（像隔空牵手与轻拍）',
                style: LuvText.editorialLight,
              ),
              const SizedBox(height: 14),
              GestureDetector(
                onTapDown: (_) => _startTouchHold(),
                onTapUp: (_) => _stopTouchHold(),
                onTapCancel: _stopTouchHold,
                onPanStart: (_) => _startTouchHold(),
                onPanUpdate: (details) {
                  // 纵向滑动实时调节震动强度
                  final next = (1.0 - (details.localPosition.dy / 160)).clamp(0.15, 1.0);
                  setState(() => _touchIntensity = next);
                  _triggerTouchPulse();
                },
                onPanEnd: (_) => _stopTouchHold(),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 155,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: _touchingPad ? LuvColors.obsidian : Colors.white,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      VectorIcon(
                        'heart-pulse',
                        size: _touchingPad ? 42 : 34,
                        color: _touchingPad ? Colors.white : Colors.black,
                        fallback: Icons.favorite,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _touchingPad ? '正在隔空传震中... 滑动调强弱' : '长按或滑动这里 · 隔空传递心跳',
                        style: _touchingPad ? LuvText.labelBoldWhite : LuvText.labelBold,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '当前力度 ${(_touchIntensity * 100).round()}% · 单次时长 ${_touchDurationMs}ms',
                        style: _touchingPad ? LuvText.editorialLightWhite : LuvText.editorialLight,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _touchIntensity = 0.35;
                        _touchDurationMs = 90;
                      }),
                      child: Container(
                        height: 40,
                        decoration: BoxDecoration(
                          color: _touchDurationMs == 90 ? LuvColors.obsidian : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '轻柔轻点',
                          style: _touchDurationMs == 90 ? LuvText.labelBoldWhite : LuvText.labelBold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _touchIntensity = 0.65;
                        _touchDurationMs = 140;
                      }),
                      child: Container(
                        height: 40,
                        decoration: BoxDecoration(
                          color: _touchDurationMs == 140 ? LuvColors.obsidian : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '心跳节奏',
                          style: _touchDurationMs == 140 ? LuvText.labelBoldWhite : LuvText.labelBold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _touchIntensity = 1.0;
                        _touchDurationMs = 260;
                      }),
                      child: Container(
                        height: 40,
                        decoration: BoxDecoration(
                          color: _touchDurationMs == 260 ? LuvColors.obsidian : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '强烈抱抱',
                          style: _touchDurationMs == 260 ? LuvText.labelBoldWhite : LuvText.labelBold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4. 指尖同屏光点 · 隔空牵手星空板
        AtelierCard(
          color: LuvColors.obsidian,
          child: Builder(
            builder: (context) {
              final s = widget.service;
              final bothTouching = _myStarDot != null && s.partnerDotActive;
              final handHeld = bothTouching &&
                  ((pow(_myStarDot!.dx - s.partnerDotX, 2) +
                          pow(_myStarDot!.dy - s.partnerDotY, 2)) <
                      0.018);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const VectorIcon('sparkles', size: 20, color: Colors.white, fallback: Icons.auto_awesome),
                      const SizedBox(width: 8),
                      const Expanded(child: Text('星空隔空牵手 · 同屏光点', style: LuvText.sectionTitleWhite)),
                      if (handHeld)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: LuvColors.velvetRose,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text('指尖相碰了', style: LuvText.labelBoldWhite),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text('按住星空移动，双方指尖光点重合时会触发心动震动', style: LuvText.editorialLightWhite),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      const padH = 180.0;
                      final padSize = Size(constraints.maxWidth, padH);
                      return GestureDetector(
                        onPanStart: (d) => _updateStarDot(d.localPosition, padSize, true),
                        onPanUpdate: (d) => _updateStarDot(d.localPosition, padSize, true),
                        onPanEnd: (_) => _updateStarDot(Offset.zero, padSize, false),
                        onPanCancel: () => _updateStarDot(Offset.zero, padSize, false),
                        child: Container(
                          height: padH,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF141626), Color(0xFF28223E)],
                            ),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: handHeld
                                  ? LuvColors.velvetRose
                                  : Colors.white.withValues(alpha: 0.15),
                              width: handHeld ? 2 : 1,
                            ),
                          ),
                          child: CustomPaint(
                            size: padSize,
                            painter: _StarHandPainter(
                              myDot: _myStarDot,
                              partnerDot: s.partnerDotActive
                                  ? Offset(s.partnerDotX, s.partnerDotY)
                                  : null,
                              handHeld: handHeld,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),

        // 5. 今天吃什么 · 小事决定转盘
        AtelierCard(
          color: Colors.white,
          child: Builder(
            builder: (context) {
              final wheel = widget.service.decisionWheel;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const VectorIcon('disc', size: 20, color: Colors.black, fallback: Icons.casino_outlined),
                      const SizedBox(width: 8),
                      Expanded(child: Text(wheel.title, style: LuvText.sectionTitle)),
                      GestureDetector(
                        onTap: _openEditWheelDialog,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: LuvColors.silkCream,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Text('改选项', style: LuvText.labelBold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text('纠结吃什么或谁洗碗时，一起转一下同步出结果', style: LuvText.editorialLight),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: List.generate(wheel.options.length, (i) {
                      final opt = wheel.options[i];
                      final highlighted = _isSpinningWheel
                          ? i == _wheelHighlightIndex
                          : (wheel.lastResult == opt);
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                        decoration: BoxDecoration(
                          color: highlighted ? LuvColors.obsidian : LuvColors.champagneBlush,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          opt,
                          style: highlighted ? LuvText.labelBoldWhite : LuvText.labelBold,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          wheel.lastResult != null
                              ? '结果：${wheel.lastResult} (${wheel.spunBy ?? "Ta"} 转出)'
                              : '点击右侧按钮开始抽取',
                          style: LuvText.labelBold,
                        ),
                      ),
                      GestureDetector(
                        onTap: _spinWheel,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                          decoration: BoxDecoration(
                            color: LuvColors.obsidian,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _isSpinningWheel ? '抽取中...' : '帮我们决定',
                            style: LuvText.labelBoldWhite,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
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

class _StarHandPainter extends CustomPainter {
  final Offset? myDot;
  final Offset? partnerDot;
  final bool handHeld;

  _StarHandPainter({
    required this.myDot,
    required this.partnerDot,
    required this.handHeld,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 静态星尘背景
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.35);
    const stars = [
      Offset(0.12, 0.22),
      Offset(0.28, 0.72),
      Offset(0.45, 0.18),
      Offset(0.62, 0.65),
      Offset(0.78, 0.28),
      Offset(0.88, 0.78),
      Offset(0.35, 0.44),
      Offset(0.70, 0.48),
    ];
    for (final st in stars) {
      canvas.drawCircle(Offset(st.dx * size.width, st.dy * size.height), 1.6, starPaint);
    }

    if (myDot != null && partnerDot != null) {
      final p1 = Offset(myDot!.dx * size.width, myDot!.dy * size.height);
      final p2 = Offset(partnerDot!.dx * size.width, partnerDot!.dy * size.height);
      canvas.drawLine(
        p1,
        p2,
        Paint()
          ..color = (handHeld ? LuvColors.velvetRose : Colors.white).withValues(alpha: 0.55)
          ..strokeWidth = handHeld ? 3.0 : 1.5,
      );
    }

    if (partnerDot != null) {
      final p = Offset(partnerDot!.dx * size.width, partnerDot!.dy * size.height);
      canvas.drawCircle(p, 20, Paint()..color = LuvColors.champagneBlush.withValues(alpha: 0.28));
      canvas.drawCircle(p, 9, Paint()..color = LuvColors.champagneBlush);
    }

    if (myDot != null) {
      final p = Offset(myDot!.dx * size.width, myDot!.dy * size.height);
      canvas.drawCircle(p, 22, Paint()..color = LuvColors.velvetRose.withValues(alpha: 0.35));
      canvas.drawCircle(p, 10, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(covariant _StarHandPainter oldDelegate) =>
      oldDelegate.myDot != myDot ||
      oldDelegate.partnerDot != partnerDot ||
      oldDelegate.handHeld != handHeld;
}
