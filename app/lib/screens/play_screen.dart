import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../services/native_bridge.dart';
import '../services/room_service.dart';
import '../theme/luv_theme.dart';
import '../widgets/vector_icon.dart';

class PlayScreen extends StatefulWidget {
  final RoomService service;
  final String section;
  const PlayScreen({super.key, required this.service, this.section = 'all'});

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

  static const _presets = [
    (
      'Sintel 短片',
      'https://media.w3.org/2010/05/sintel/trailer.mp4',
    ),
    (
      'Big Buck 动画',
      'https://www.w3schools.com/html/mov_bbb.mp4',
    ),
    (
      '趣味小音频',
      'https://interactive-examples.mdn.mozilla.net/media/cc0-audio/t-rex-roar.mp3',
    ),
  ];

  @override
  void initState() {
    super.initState();
    widget.service.addListener(_onServiceChanged);
    if (widget.section == 'all' || widget.section == 'cinema') {
      _loadMedia(_urlCtrl.text, autoPlay: false);
    }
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
        _videoError = '加载失败啦，换一个 .mp4 或 .mp3 直链试试';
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

  Future<void> _openFullscreen() async {
    final ctrl = _videoCtrl;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _FullscreenVideoPage(
          controller: ctrl,
          title: _titleCtrl.text.trim().isEmpty ? '一起看小影院' : _titleCtrl.text.trim(),
          onTogglePlay: _togglePlayAndSync,
          onSeek: (sec) async {
            await ctrl.seekTo(Duration(seconds: sec));
            widget.service.syncMedia(
              title: _titleCtrl.text.trim(),
              url: _urlCtrl.text.trim(),
              action: ctrl.value.isPlaying ? 'play' : 'pause',
              positionSec: sec,
            );
          },
          formatDuration: _formatDuration,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.service.gomoku;
    final media = widget.service.mediaSync;

    String turnText;
    Color turnColor = LuvColors.butterCream;
    if (g.winner == 1) {
      turnText = '黑棋赢啦！小窝 +15 心动';
      turnColor = LuvColors.softSage;
    } else if (g.winner == 2) {
      turnText = '白棋赢啦！小窝 +15 心动';
      turnColor = LuvColors.softSage;
    } else if (g.winner == 3) {
      turnText = '势均力敌平局！+8 心动';
      turnColor = LuvColors.champagneBlush;
    } else {
      turnText = g.currentTurn == 1 ? '轮到黑棋落子' : '轮到白棋落子';
    }

    final ctrl = _videoCtrl;
    final initialized = ctrl != null && ctrl.value.isInitialized;
    final durationSec = initialized ? ctrl.value.duration.inSeconds.clamp(1, 999999) : 1;
    final posSec = initialized ? ctrl.value.position.inSeconds.clamp(0, durationSec) : 0;

    final showGomoku = widget.section == 'all' || widget.section == 'gomoku';
    final showCinema = widget.section == 'all' || widget.section == 'cinema';
    final showHeartbeat = widget.section == 'all' || widget.section == 'heartbeat';

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 114),
      children: [
        // 顶部轻松问候条
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              const VectorIcon('sparkles', size: 22, color: LuvColors.velvetRose, fallback: Icons.auto_awesome),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.section == 'gomoku'
                          ? '来一盘五子棋'
                          : widget.section == 'cinema'
                              ? '一起看小影院'
                              : widget.section == 'heartbeat'
                                  ? '隔空传递心跳'
                                  : '一起玩会儿吧',
                      style: LuvText.sectionTitle,
                    ),
                    Text(
                      widget.section == 'gomoku'
                          ? '黑子白子轮流下，赢一盘小窝 +15 心动'
                          : widget.section == 'cinema'
                              ? '粘贴视频或音频直链，两人进度实时同步'
                              : widget.section == 'heartbeat'
                                  ? '按住或滑动小心心，对方手机跟着震动'
                                  : '下盘棋、看段小视频，或者隔空捏捏手',
                      style: LuvText.editorialLight,
                    ),
                  ],
                ),
              ),
              const StickerTag(text: '实时同屏', color: LuvColors.champagneBlush),
            ],
          ),
        ),
        const SizedBox(height: 16),

        if (showGomoku) ...[
        // 1. 双人五子棋（奶油木纹棋盘）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('grid', size: 19, color: LuvColors.velvetRose, fallback: Icons.grid_on),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('双人五子棋', style: LuvText.sectionTitle)),
                  GestureDetector(
                    onTap: widget.service.undoGomoku,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                      decoration: BoxDecoration(
                        color: LuvColors.silkCream,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: LuvColors.softBorder),
                      ),
                      child: const Text('悔一步', style: LuvText.labelBold),
                    ),
                  ),
                  const SizedBox(width: 7),
                  GestureDetector(
                    onTap: widget.service.resetGomoku,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
                      decoration: BoxDecoration(
                        color: LuvColors.obsidian,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Text('重开', style: LuvText.labelBoldWhite),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              StickerTag(text: turnText, color: turnColor),
              const SizedBox(height: 12),
              AspectRatio(
                aspectRatio: 1,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3E2D0),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFFE5CEB6), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF8E6D55).withValues(alpha: 0.1),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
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
        ],

        if (showCinema) ...[
        // 2. 暖可可复古小影院（同步播放音视频）
        AtelierCard(
          color: LuvColors.obsidian,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('film', size: 19, color: Colors.white, fallback: Icons.movie_outlined),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('两个人一起看', style: LuvText.sectionTitleWhite)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: LuvColors.charcoalCard,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text('进度同步', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.white)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text('粘贴视频或音频直链，点播放对方也会同步跟着看', style: LuvText.editorialLightWhite),
              const SizedBox(height: 14),

              // 复古圆角电视屏幕
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  height: 190,
                  width: double.infinity,
                  color: const Color(0xFF1A1514),
                  child: _videoLoading
                      ? const Center(child: CircularProgressIndicator(color: LuvColors.velvetRose))
                      : _videoError != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(_videoError!, style: LuvText.labelBoldWhite, textAlign: TextAlign.center),
                              ),
                            )
                          : initialized
                              ? (ctrl.value.size.width > 0
                                  ? Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        GestureDetector(
                                          onDoubleTap: _openFullscreen,
                                          child: Center(
                                            child: AspectRatio(
                                              aspectRatio: ctrl.value.aspectRatio,
                                              child: VideoPlayer(ctrl),
                                            ),
                                          ),
                                        ),
                                        Positioned(
                                          right: 10,
                                          bottom: 10,
                                          child: GestureDetector(
                                            onTap: _openFullscreen,
                                            child: Container(
                                              padding: const EdgeInsets.all(8),
                                              decoration: BoxDecoration(
                                                color: Colors.black.withValues(alpha: 0.58),
                                                shape: BoxShape.circle,
                                              ),
                                              child: const VectorIcon(
                                                'maximize-2',
                                                size: 16,
                                                color: Colors.white,
                                                fallback: Icons.fullscreen,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    )
                                  : const Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          VectorIcon('music', size: 36, color: Colors.white, fallback: Icons.music_note),
                                          SizedBox(height: 8),
                                          Text('正在一起听歌中...', style: LuvText.labelBoldWhite),
                                        ],
                                      ),
                                    ))
                              : const Center(
                                  child: Text('选下面一个预设，或贴上直链就能播', style: LuvText.editorialLightWhite),
                                ),
                ),
              ),
              const SizedBox(height: 8),

              if (initialized) ...[
                SliderTheme(
                  data: SliderThemeData(
                    activeTrackColor: LuvColors.velvetRose,
                    inactiveTrackColor: Colors.white.withValues(alpha: 0.22),
                    thumbColor: Colors.white,
                    trackHeight: 4,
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
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      Text(_formatDuration(ctrl.value.position), style: LuvText.editorialLightWhite),
                      const Spacer(),
                      Text(_formatDuration(ctrl.value.duration), style: LuvText.editorialLightWhite),
                      if (ctrl.value.size.width > 0) ...[
                        const SizedBox(width: 10),
                        GestureDetector(
                          onTap: _openFullscreen,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: LuvColors.charcoalCard,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                VectorIcon(
                                  'maximize-2',
                                  size: 12,
                                  color: Colors.white,
                                  fallback: Icons.fullscreen,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  '全屏',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // 预设频道小胶囊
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
                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                      decoration: BoxDecoration(
                        color: LuvColors.charcoalCard,
                        borderRadius: BorderRadius.circular(99),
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
                  hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 13),
                  filled: true,
                  fillColor: LuvColors.charcoalCard,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                          borderRadius: BorderRadius.circular(22),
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
                          borderRadius: BorderRadius.circular(22),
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
                              initialized && ctrl.value.isPlaying ? '一起暂停' : '一起播放',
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
                  '正在同步：${media.title} · ${media.action == "play" ? "播放中" : "暂停"} (${media.positionSec}s)',
                  style: LuvText.editorialLightWhite,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        ],

        if (showHeartbeat) ...[
        // 3. 指尖心跳遥控器（蜜桃牛奶暖卡）
        AtelierCard(
          color: LuvColors.champagneBlush,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('heart-pulse', size: 19, color: LuvColors.velvetRose, fallback: Icons.touch_app),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('隔空传递心跳', style: LuvText.sectionTitle)),
                  StickerTag(
                    text: '力度 ${(_touchIntensity * 100).round()}%',
                    color: Colors.white,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text('按住或上下轻轻滑，对方的手机就会跟着你的节奏震动', style: LuvText.editorialLight),
              const SizedBox(height: 14),
              GestureDetector(
                onTapDown: (_) => _startTouchHold(),
                onTapUp: (_) => _stopTouchHold(),
                onTapCancel: _stopTouchHold,
                onPanStart: (_) => _startTouchHold(),
                onPanUpdate: (details) {
                  final next = (1.0 - (details.localPosition.dy / 160)).clamp(0.15, 1.0);
                  setState(() => _touchIntensity = next);
                  _triggerTouchPulse();
                },
                onPanEnd: (_) => _stopTouchHold(),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  height: 160,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: _touchingPad ? LuvColors.obsidian : Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: (_touchingPad ? LuvColors.velvetRose : const Color(0xFF7A5A4E))
                            .withValues(alpha: _touchingPad ? 0.25 : 0.08),
                        blurRadius: _touchingPad ? 22 : 14,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedScale(
                        scale: _touchingPad ? 1.18 : 1.0,
                        duration: const Duration(milliseconds: 150),
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: _touchingPad ? LuvColors.velvetRose : LuvColors.champagneBlush,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: VectorIcon(
                            'heart-pulse',
                            size: 30,
                            color: _touchingPad ? Colors.white : LuvColors.velvetRose,
                            fallback: Icons.favorite,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _touchingPad ? '扑通扑通传递中... 上下滑动调轻重' : '按住这颗小心心 · 隔空拍拍 Ta',
                        style: _touchingPad ? LuvText.labelBoldWhite : LuvText.labelBold,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '单次时长 ${_touchDurationMs}ms',
                        style: _touchingPad ? LuvText.editorialLightWhite : LuvText.editorialLight,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _touchPreset('轻轻点', 0.35, 90),
                  const SizedBox(width: 8),
                  _touchPreset('心跳感', 0.65, 140),
                  const SizedBox(width: 8),
                  _touchPreset('用力抱', 1.0, 260),
                ],
              ),
            ],
          ),
        ),
        ],
      ],
    );
  }

  Widget _touchPreset(String label, double intensity, int durationMs) {
    final selected = _touchDurationMs == durationMs;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _touchIntensity = intensity;
          _touchDurationMs = durationMs;
        }),
        child: Container(
          height: 40,
          decoration: BoxDecoration(
            color: selected ? LuvColors.obsidian : Colors.white,
            borderRadius: BorderRadius.circular(99),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: selected ? LuvText.labelBoldWhite : LuvText.labelBold,
          ),
        ),
      ),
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
      ..color = const Color(0xFF9C7B63).withValues(alpha: 0.45)
      ..strokeWidth = 1.0;

    for (var i = 0; i < 15; i++) {
      final offset = cell * (i + 0.5);
      canvas.drawLine(Offset(cell * 0.5, offset), Offset(size.width - cell * 0.5, offset), linePaint);
      canvas.drawLine(Offset(offset, cell * 0.5), Offset(offset, size.height - cell * 0.5), linePaint);
    }

    // 温柔的五个小星位
    final dotPaint = Paint()..color = const Color(0xFF9C7B63).withValues(alpha: 0.65);
    for (final pt in const [(3, 3), (3, 11), (7, 7), (11, 3), (11, 11)]) {
      canvas.drawCircle(Offset((pt.$2 + 0.5) * cell, (pt.$1 + 0.5) * cell), 2.3, dotPaint);
    }

    final shadowPaint = Paint()..color = Colors.black.withValues(alpha: 0.14);
    for (var r = 0; r < 15; r++) {
      for (var c = 0; c < 15; c++) {
        final v = board[r][c];
        if (v == 0) continue;
        final center = Offset((c + 0.5) * cell, (r + 0.5) * cell);
        canvas.drawCircle(center.translate(0, 1.5), cell * 0.4, shadowPaint);
        final piecePaint = Paint()
          ..color = v == 1 ? LuvColors.obsidian : Colors.white;
        canvas.drawCircle(center, cell * 0.4, piecePaint);
        if (v == 2) {
          canvas.drawCircle(
            center,
            cell * 0.4,
            Paint()
              ..color = const Color(0xFFD9C7B8)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.8,
          );
        }
        if (lastMove != null && lastMove!['row'] == r && lastMove!['col'] == c) {
          canvas.drawCircle(center, cell * 0.13, Paint()..color = LuvColors.velvetRose);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GomokuPainter oldDelegate) =>
      oldDelegate.board != board || oldDelegate.lastMove != lastMove;
}

class _FullscreenVideoPage extends StatefulWidget {
  final VideoPlayerController controller;
  final String title;
  final VoidCallback onTogglePlay;
  final Future<void> Function(int sec) onSeek;
  final String Function(Duration) formatDuration;

  const _FullscreenVideoPage({
    required this.controller,
    required this.title,
    required this.onTogglePlay,
    required this.onSeek,
    required this.formatDuration,
  });

  @override
  State<_FullscreenVideoPage> createState() => _FullscreenVideoPageState();
}

class _FullscreenVideoPageState extends State<_FullscreenVideoPage> {
  bool _showControls = true;
  bool _isLandscape = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerUpdate);
    // 默认横屏全屏沉浸观看
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    final isWide = widget.controller.value.aspectRatio >= 1.0;
    _isLandscape = isWide;
    _applyOrientation(isWide);
    _scheduleAutoHide();
  }

  void _applyOrientation(bool landscape) {
    if (landscape) {
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
    }
  }

  void _toggleOrientation() {
    setState(() => _isLandscape = !_isLandscape);
    _applyOrientation(_isLandscape);
    _scheduleAutoHide();
  }

  void _onControllerUpdate() {
    if (mounted) setState(() {});
  }

  void _scheduleAutoHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && widget.controller.value.isPlaying) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _scheduleAutoHide();
    } else {
      _hideTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    widget.controller.removeListener(_onControllerUpdate);
    // 退出全屏后恢复默认屏幕方向与沉浸模式
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final initialized = ctrl.value.isInitialized;
    final durationSec = initialized ? ctrl.value.duration.inSeconds.clamp(1, 999999) : 1;
    final posSec = initialized ? ctrl.value.position.inSeconds.clamp(0, durationSec) : 0;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggleControls,
        onDoubleTap: () {
          widget.onTogglePlay();
          setState(() => _showControls = true);
          _scheduleAutoHide();
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 视频主体
            Center(
              child: initialized
                  ? AspectRatio(
                      aspectRatio: ctrl.value.aspectRatio,
                      child: VideoPlayer(ctrl),
                    )
                  : const CircularProgressIndicator(color: LuvColors.velvetRose),
            ),

            // 顶部 & 中间 & 底部控制层
            if (_showControls) ...[
              // 顶部渐隐控制栏
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.72),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      child: Row(
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.of(context).pop(),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: const VectorIcon(
                                'arrow-left',
                                size: 18,
                                color: Colors.white,
                                fallback: Icons.arrow_back,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: _toggleOrientation,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const VectorIcon(
                                    'rotate-cw',
                                    size: 14,
                                    color: Colors.white,
                                    fallback: Icons.screen_rotation,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    _isLandscape ? '竖屏' : '横屏',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 中央播放/暂停按钮
              Center(
                child: GestureDetector(
                  onTap: () {
                    widget.onTogglePlay();
                    _scheduleAutoHide();
                  },
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: LuvColors.velvetRose.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: VectorIcon(
                      initialized && ctrl.value.isPlaying ? 'pause' : 'play',
                      size: 28,
                      color: Colors.white,
                      fallback: initialized && ctrl.value.isPlaying ? Icons.pause : Icons.play_arrow,
                    ),
                  ),
                ),
              ),

              // 底部渐隐进度条 + 退出全屏
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.78),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 18, 14, 12),
                      child: Row(
                        children: [
                          Text(
                            initialized ? widget.formatDuration(ctrl.value.position) : '00:00',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Expanded(
                            child: SliderTheme(
                              data: SliderThemeData(
                                activeTrackColor: LuvColors.velvetRose,
                                inactiveTrackColor: Colors.white.withValues(alpha: 0.28),
                                thumbColor: Colors.white,
                                trackHeight: 4,
                              ),
                              child: Slider(
                                value: posSec.toDouble(),
                                min: 0,
                                max: durationSec.toDouble(),
                                onChanged: (v) async {
                                  await widget.onSeek(v.round());
                                  _scheduleAutoHide();
                                },
                              ),
                            ),
                          ),
                          Text(
                            initialized ? widget.formatDuration(ctrl.value.duration) : '00:00',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: () => Navigator.of(context).pop(),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                              ),
                              child: const VectorIcon(
                                'minimize-2',
                                size: 16,
                                color: Colors.white,
                                fallback: Icons.fullscreen_exit,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
