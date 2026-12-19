import 'dart:async';
import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../services/native_bridge.dart';
import '../services/room_service.dart';
import '../theme/luv_theme.dart';
import '../widgets/vector_icon.dart';
import 'draw_screen.dart';
import 'nest_screen.dart';
import 'pairing_screen.dart';
import 'play_screen.dart';
import 'screen_viewer_screen.dart';

/// 可爱小手机桌面：
/// - 顶栏：小时间 + 灵动岛式配对胶囊（点一下复制暗号）
/// - 主桌面：可换壁纸、拍立得纪念日小组件、最新纸条小组件、12 个圆角糖果 App 图标
/// - 底部 Dock：4 个常用图标（纸条 / 画板 / 猫猫 / 壁纸）
/// - 点任意图标滑入对应的可爱子应用页面（顶部有「回桌面」按钮）
class PhoneHomeScreen extends StatefulWidget {
  final RoomService service;
  const PhoneHomeScreen({super.key, required this.service});

  @override
  State<PhoneHomeScreen> createState() => _PhoneHomeScreenState();
}

class _PhoneHomeScreenState extends State<PhoneHomeScreen> {
  final _noteCtrl = TextEditingController();
  final _pokeMsgCtrl = TextEditingController();
  final _moodNoteCtrl = TextEditingController();
  final _wishCtrl = TextEditingController();
  final _diaryTitleCtrl = TextEditingController();
  final _diaryContentCtrl = TextEditingController();
  final _pushTokenCtrl = TextEditingController();
  final _localUi = ValueNotifier<int>(0);

  String? _pendingPhotoBase64;
  String? _pendingDiaryPhotoBase64;
  String _selectedMood = '想你';
  String _diaryMood = '甜蜜';
  String _clockText = '';
  String _dateText = '';
  Timer? _clockTimer;

  void _refreshSubPage(VoidCallback fn) {
    fn();
    _localUi.value++;
    if (mounted) setState(() {});
  }

  static const _moods = ['开心', '想你', '犯困', '忙碌', '委屈', '元气'];
  static const _diaryMoods = ['甜蜜', '日常', '心动', '小确幸', '思念', '纪念'];
  static const _heroPhoto =
      'https://images.unsplash.com/photo-1516589178581-6cd7833ae3b2?w=900&q=80';

  @override
  void initState() {
    super.initState();
    _pushTokenCtrl.text = widget.service.myPushToken;
    _updateClock();
    _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) _updateClock();
    });
  }

  void _updateClock() {
    final now = DateTime.now();
    final nextClock =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    const week = ['一', '二', '三', '四', '五', '六', '日'];
    final nextDate = '${now.month}月${now.day}日 · 周${week[now.weekday - 1]}';
    if (nextClock != _clockText || nextDate != _dateText) {
      setState(() {
        _clockText = nextClock;
        _dateText = nextDate;
      });
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _noteCtrl.dispose();
    _pokeMsgCtrl.dispose();
    _moodNoteCtrl.dispose();
    _wishCtrl.dispose();
    _diaryTitleCtrl.dispose();
    _diaryContentCtrl.dispose();
    _pushTokenCtrl.dispose();
    _localUi.dispose();
    super.dispose();
  }

  int _daysTogether(String dateStr) {
    final parsed = DateTime.tryParse(dateStr);
    if (parsed == null) return 1;
    final diff = DateTime.now().difference(parsed).inDays;
    return diff < 1 ? 1 : diff + 1;
  }

  Future<void> _pickAnniversary() async {
    final initial =
        DateTime.tryParse(widget.service.anniversaryDate) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2005),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      final formatted =
          '${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
      widget.service.setAnniversaryDate(formatted);
    }
  }

  Future<void> _pickAnniversaryPhoto() async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 960,
        maxHeight: 960,
        imageQuality: 70,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      await widget.service.setAnniversaryPhoto(base64Encode(bytes));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: LuvColors.obsidian,
            content: Text('合照封面换好啦，已同步给对方', style: LuvText.labelBoldWhite),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: LuvColors.obsidian,
            content: Text('选照片失败: $e', style: LuvText.labelBoldWhite),
          ),
        );
      }
    }
  }

  Future<void> _pickWallpaperPhoto() async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1080,
        maxHeight: 1920,
        imageQuality: 72,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      await widget.service.setWallpaperPhoto(base64Encode(bytes));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: LuvColors.obsidian,
            content: Text('小手机壁纸换好啦', style: LuvText.labelBoldWhite),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: LuvColors.obsidian,
            content: Text('换壁纸失败: $e', style: LuvText.labelBoldWhite),
          ),
        );
      }
    }
  }

  Future<void> _pickNotePhoto() async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 640,
        maxHeight: 640,
        imageQuality: 65,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      _refreshSubPage(() => _pendingPhotoBase64 = base64Encode(bytes));
    } catch (_) {}
  }

  Future<void> _pickDiaryPhoto() async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 65,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      _refreshSubPage(() => _pendingDiaryPhotoBase64 = base64Encode(bytes));
    } catch (_) {}
  }

  void _openMiniApp(String title, Widget Function(BuildContext ctx) builder,
      {Color bgColor = LuvColors.silkCream}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (routeCtx) => ListenableBuilder(
          listenable: Listenable.merge([widget.service, _localUi]),
          builder: (ctx, _) => Scaffold(
            backgroundColor: bgColor,
            body: Column(
              children: [
                // 统一的可爱小手机顶部导航条
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
                  color: bgColor,
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(routeCtx),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: LuvColors.softBorder),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF7A5A4E)
                                    .withValues(alpha: 0.06),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              VectorIcon('chevron-left',
                                  size: 15,
                                  color: Colors.black,
                                  fallback: Icons.chevron_left),
                              SizedBox(width: 2),
                              Text('回桌面',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.black)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Colors.black,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: _openWallpaperSheet,
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: LuvColors.softBorder),
                          ),
                          alignment: Alignment.center,
                          child: const VectorIcon('sparkles',
                              size: 15,
                              color: LuvColors.velvetRose,
                              fallback: Icons.auto_awesome),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(child: builder(ctx)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openWallpaperSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: LuvColors.silkCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) => ListenableBuilder(
        listenable: widget.service,
        builder: (ctx, _) {
          final s = widget.service;
          final hasPhoto =
              s.wallpaperBase64 != null && s.wallpaperBase64!.isNotEmpty;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: LuvColors.softBorder,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const Row(
                  children: [
                    VectorIcon('image',
                        size: 19,
                        color: LuvColors.velvetRose,
                        fallback: Icons.wallpaper),
                    SizedBox(width: 8),
                    Text('换一张小手机壁纸', style: LuvText.sectionTitle),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('挑一款喜欢的奶油底纹，或者直接从相册选合照',
                    style: LuvText.editorialLight),
                const SizedBox(height: 16),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.95,
                  children: kWallpaperPresets.map((p) {
                    final selected = !hasPhoto && s.wallpaperPreset == p.id;
                    return GestureDetector(
                      onTap: () {
                        s.setWallpaperPreset(p.id);
                      },
                      child: Column(
                        children: [
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: p.colors,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: selected
                                      ? LuvColors.velvetRose
                                      : LuvColors.softBorder,
                                  width: selected ? 2.5 : 1.2,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(18),
                                child: CustomPaint(
                                  painter: PolkaDotPainter(
                                    p.dotColor,
                                    bloomA: p.id == 'cocoa'
                                        ? const Color(0xFF7D5465)
                                        : Colors.white,
                                    bloomB: p.id == 'cocoa'
                                        ? const Color(0xFF534561)
                                        : p.accent.withValues(alpha: 0.35),
                                  ),
                                  child: Center(
                                    child: selected
                                        ? Container(
                                            width: 26,
                                            height: 26,
                                            decoration: const BoxDecoration(
                                              color: Colors.white,
                                              shape: BoxShape.circle,
                                            ),
                                            alignment: Alignment.center,
                                            child: const VectorIcon('check',
                                                size: 14,
                                                color: LuvColors.velvetRose,
                                                fallback: Icons.check),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            p.name,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w500,
                              color: Colors.black,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () async {
                          await _pickWallpaperPhoto();
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: LuvColors.velvetRose,
                            borderRadius: BorderRadius.circular(23),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              VectorIcon('camera',
                                  size: 16,
                                  color: Colors.white,
                                  fallback: Icons.photo_library_outlined),
                              SizedBox(width: 6),
                              Text('从相册选背景图', style: LuvText.labelBoldWhite),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () async {
                        await _pickAnniversaryPhoto();
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(23),
                          border: Border.all(color: LuvColors.softBorder),
                        ),
                        alignment: Alignment.center,
                        child: const Text('换合照封面', style: LuvText.labelBold),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------------- 桌面主界面 ----------------
  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    final partner = s.partner;
    final preset = findWallpaperPreset(s.wallpaperPreset);
    final wallBytes = s.wallpaperBytes;
    final isDarkWall = wallBytes == null && preset.id == 'cocoa';
    final annivBytes = s.anniversaryPhotoBytes;
    final widgetData = s.widgetNote;
    final widgetBytes = s.widgetPhotoBytes;
    final days = _daysTogether(s.anniversaryDate);
    final headerTextColor = isDarkWall ? Colors.white : Colors.black;

    return Stack(
      children: [
        // 1. 可换小手机壁纸层（预设波点渐变 或 用户相册照片）
        Positioned.fill(
          child: wallBytes != null
              ? Image.memory(
                  wallBytes,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                )
              : Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: preset.colors,
                    ),
                  ),
                  child: CustomPaint(
                    painter: PolkaDotPainter(
                      preset.dotColor,
                      bloomA: isDarkWall
                          ? const Color(0xFF7D5465)
                          : Colors.white,
                      bloomB: isDarkWall
                          ? const Color(0xFF534561)
                          : preset.accent.withValues(alpha: 0.35),
                    ),
                  ),
                ),
        ),
        // 自定义照片时加一层温柔雾面，确保图标文字永远清晰
        if (wallBytes != null)
          Positioned.fill(
            child: Container(
              color: Colors.white.withValues(alpha: 0.24),
            ),
          ),

        // 2. 小手机桌面主体
        Column(
          children: [
            if (s.isSharingMyScreen)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: LuvColors.obsidian,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: LuvColors.velvetRose.withValues(alpha: 0.28),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    const VectorIcon('cast',
                        size: 16,
                        color: LuvColors.velvetRose,
                        fallback: Icons.cast_connected),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '正在共享你的屏幕',
                        style: LuvText.labelBoldWhite,
                      ),
                    ),
                    GestureDetector(
                      onTap: s.stopScreenShare,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: LuvColors.velvetRose,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Text(
                          '结束共享',
                          style: LuvText.labelBoldWhite,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                children: [
                  // 顶部：圆润时间 + 灵动岛配对状态胶囊 + 换壁纸按钮
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _clockText,
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              height: 1.0,
                              color: headerTextColor,
                              letterSpacing: -0.5,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _dateText,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: headerTextColor,
                            ),
                          ),
                        ],
                      ),
                      const Spacer(),
                      // 灵动岛配对状态胶囊（点一下复制房间号）
                      GestureDetector(
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: s.roomCode));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: LuvColors.obsidian,
                              content: Text('房间暗号已复制，快发给 Ta 吧',
                                  style: LuvText.labelBoldWhite),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 11, vertical: 7),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: LuvColors.softBorder),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF7A5A4E)
                                    .withValues(alpha: 0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ClipOval(
                                child: Image.asset(
                                  'assets/images/cat_avatar.jpg',
                                  width: 22,
                                  height: 22,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Container(
                                width: 6.5,
                                height: 6.5,
                                decoration: BoxDecoration(
                                  color: s.isLocalDemoMode
                                      ? const Color(0xFFE9A825)
                                      : (s.isConnected &&
                                              partner?.online == true
                                          ? const Color(0xFF4CAF7D)
                                          : LuvColors.velvetRose),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                s.isLocalDemoMode
                                    ? '体验中'
                                    : (partner?.online == true
                                        ? '${partner!.name}在线'
                                        : s.roomCode),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // 小手机双栏桌面小组件（左：纪念日合照，右：最新小纸条 & 心动值）
                  Row(
                    children: [
                      // 左：拍立得纪念日合照小组件（顶部带半透明和纸胶带）
                      Expanded(
                        flex: 11,
                        child: GestureDetector(
                          onTap: _pickAnniversary,
                          onLongPress: _pickAnniversaryPhoto,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Container(
                                height: 156,
                                padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.96),
                                  borderRadius: BorderRadius.circular(22),
                                  border: Border.all(
                                      color: LuvColors.softBorder, width: 1.1),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF7A5A4E)
                                          .withValues(alpha: 0.10),
                                      blurRadius: 16,
                                      offset: const Offset(0, 7),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(17),
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      annivBytes != null
                                          ? Image.memory(
                                              annivBytes,
                                              fit: BoxFit.cover,
                                              gaplessPlayback: true,
                                            )
                                          : CachedNetworkImage(
                                              imageUrl: _heroPhoto,
                                              fit: BoxFit.cover,
                                              placeholder: (_, __) => Container(
                                                  color:
                                                      LuvColors.champagneBlush),
                                              errorWidget: (_, __, ___) =>
                                                  Container(
                                                      color: LuvColors
                                                          .champagneBlush),
                                            ),
                                      Container(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.black
                                                  .withValues(alpha: 0.04),
                                              Colors.black
                                                  .withValues(alpha: 0.58),
                                            ],
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        top: 8,
                                        left: 8,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: Colors.white
                                                .withValues(alpha: 0.9),
                                            borderRadius:
                                                BorderRadius.circular(99),
                                          ),
                                          child: const Text(
                                            '在一起',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: Colors.black,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Positioned(
                                        left: 10,
                                        right: 10,
                                        bottom: 9,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.baseline,
                                              textBaseline:
                                                  TextBaseline.alphabetic,
                                              children: [
                                                Text(
                                                  '$days',
                                                  style: const TextStyle(
                                                    fontSize: 29,
                                                    fontWeight: FontWeight.w800,
                                                    color: Colors.white,
                                                    height: 1.0,
                                                    letterSpacing: -0.5,
                                                  ),
                                                ),
                                                const SizedBox(width: 3),
                                                const Text(
                                                  '天',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              s.anniversaryDate,
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              // 半透明和纸胶带装饰
                              Positioned(
                                top: -8,
                                left: 0,
                                right: 0,
                                child: Center(
                                  child: Transform.rotate(
                                    angle: -0.04,
                                    child: Container(
                                      width: 56,
                                      height: 16,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFD8DE)
                                            .withValues(alpha: 0.80),
                                        borderRadius: BorderRadius.circular(3),
                                        border: Border.all(
                                          color: Colors.white
                                              .withValues(alpha: 0.55),
                                          width: 0.7,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // 右：手账横线便签小组件（点开进入传纸条）
                      Expanded(
                        flex: 10,
                        child: GestureDetector(
                          onTap: () =>
                              _openMiniApp('桌面小纸条', (_) => _buildNoteApp()),
                          child: Container(
                            height: 156,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFCF7),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                  color: LuvColors.softBorder, width: 1.1),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF7A5A4E)
                                      .withValues(alpha: 0.10),
                                  blurRadius: 16,
                                  offset: const Offset(0, 7),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(21),
                              child: CustomPaint(
                                painter: const MemoLinesPainter(
                                  lineColor: Color(0xFFF3E7DC),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          StickerTag(
                                            text: '心动 ${s.nest.lovePoints}',
                                            color: LuvColors.champagneBlush,
                                          ),
                                          const Spacer(),
                                          const VectorIcon('pin',
                                              size: 13,
                                              color: LuvColors.velvetRose,
                                              fallback: Icons.push_pin_outlined),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      if (widgetBytes != null)
                                        Expanded(
                                          child: ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: Image.memory(
                                              widgetBytes,
                                              width: double.infinity,
                                              fit: BoxFit.cover,
                                              gaplessPlayback: true,
                                            ),
                                          ),
                                        )
                                      else
                                        Expanded(
                                          child: Text(
                                            widgetData?.note ??
                                                '还没有新纸条\n点这里给 Ta 贴一张~',
                                            maxLines: 4,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12.2,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.black,
                                              height: 1.52,
                                            ),
                                          ),
                                        ),
                                      const SizedBox(height: 4),
                                      Text(
                                        widgetData != null
                                            ? '来自 ${widgetData.senderName}'
                                            : '贴纸条 · 传照片',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // 软萌圆角 App 图标 4x3 桌面网格
                  GridView.count(
                    crossAxisCount: 4,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.84,
                    children: [
                      _appIcon(
                        label: '小纸条',
                        icon: 'mail',
                        fb: Icons.mail_outline,
                        bg: const Color(0xFFFFE1E8),
                        iconColor: const Color(0xFFD64F72),
                        labelColor: headerTextColor,
                        onTap: () =>
                            _openMiniApp('桌面小纸条', (_) => _buildNoteApp()),
                      ),
                      _appIcon(
                        label: '戳一下',
                        icon: 'heart-pulse',
                        fb: Icons.favorite,
                        bg: const Color(0xFFFFD8CC),
                        iconColor: const Color(0xFFD95A43),
                        labelColor: headerTextColor,
                        onTap: () =>
                            _openMiniApp('想你了 · 戳一下', (_) => _buildPokeApp()),
                      ),
                      _appIcon(
                        label: '心情罐',
                        icon: 'smile',
                        fb: Icons.mood,
                        bg: const Color(0xFFFFF0C7),
                        iconColor: const Color(0xFFC4821E),
                        labelColor: headerTextColor,
                        onTap: () =>
                            _openMiniApp('今天的心情罐子', (_) => _buildMoodApp()),
                      ),
                      _appIcon(
                        label: '心愿单',
                        icon: 'check-square',
                        fb: Icons.checklist,
                        bg: const Color(0xFFDFF4E5),
                        iconColor: const Color(0xFF3E8E5A),
                        labelColor: headerTextColor,
                        onTap: () =>
                            _openMiniApp('一起想做的小事', (_) => _buildWishApp()),
                      ),
                      _appIcon(
                        label: '回忆本',
                        icon: 'book-heart',
                        fb: Icons.menu_book_outlined,
                        bg: const Color(0xFFEEE3FC),
                        iconColor: const Color(0xFF7A56B8),
                        labelColor: headerTextColor,
                        onTap: () =>
                            _openMiniApp('我们的回忆本', (_) => _buildDiaryApp()),
                      ),
                      _appIcon(
                        label: '猫猫窝',
                        icon: 'home',
                        fb: Icons.home_outlined,
                        bg: const Color(0xFFDCF0FA),
                        iconColor: const Color(0xFF387CB5),
                        labelColor: headerTextColor,
                        onTap: () => _openMiniApp(
                            '猫猫小窝', (_) => NestScreen(service: s)),
                      ),
                      _appIcon(
                        label: '涂鸦板',
                        icon: 'palette',
                        fb: Icons.brush_outlined,
                        bg: const Color(0xFFFFE6F2),
                        iconColor: const Color(0xFFCC4A8A),
                        labelColor: headerTextColor,
                        onTap: () => _openMiniApp(
                            '双人涂鸦画板', (_) => DrawScreen(service: s)),
                      ),
                      _appIcon(
                        label: '五子棋',
                        icon: 'grid',
                        fb: Icons.grid_on,
                        bg: const Color(0xFFF3E4D2),
                        iconColor: const Color(0xFF8C5D32),
                        labelColor: headerTextColor,
                        onTap: () => _openMiniApp('双人五子棋',
                            (_) => PlayScreen(service: s, section: 'gomoku')),
                      ),
                      _appIcon(
                        label: '小影院',
                        icon: 'film',
                        fb: Icons.movie_outlined,
                        bg: const Color(0xFF3A3130),
                        iconColor: Colors.white,
                        labelColor: headerTextColor,
                        onTap: () => _openMiniApp('一起看小影院',
                            (_) => PlayScreen(service: s, section: 'cinema')),
                      ),
                      _appIcon(
                        label: '查岗',
                        icon: 'battery-charging',
                        fb: Icons.battery_std,
                        bg: const Color(0xFFE3F5EC),
                        iconColor: const Color(0xFF2E855F),
                        labelColor: headerTextColor,
                        onTap: () => _openMiniApp(
                            '查岗 · 电量与屏幕', (_) => _buildCareApp()),
                      ),
                      _appIcon(
                        label: '换壁纸',
                        icon: 'image',
                        fb: Icons.wallpaper,
                        bg: const Color(0xFFFFECDA),
                        iconColor: const Color(0xFFD06A37),
                        labelColor: headerTextColor,
                        onTap: _openWallpaperSheet,
                      ),
                      _appIcon(
                        label: '小设置',
                        icon: 'settings',
                        fb: Icons.settings_outlined,
                        bg: const Color(0xFFECEAE8),
                        iconColor: const Color(0xFF47403D),
                        labelColor: headerTextColor,
                        onTap: () => _openMiniApp(
                            '小窝设置与提醒', (_) => _buildSettingsApp()),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // 2.5 小手机分页指示小圆点（真实桌面细节）
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 14,
                    height: 5,
                    decoration: BoxDecoration(
                      color: isDarkWall
                          ? Colors.white.withValues(alpha: 0.85)
                          : const Color(0xFF8B6F65).withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: isDarkWall
                          ? Colors.white.withValues(alpha: 0.3)
                          : const Color(0xFF8B6F65).withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),

            // 3. 底部毛玻璃圆角 Dock 栏（小手机灵魂）
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
              child: Container(
                height: 76,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: isDarkWall
                      ? Colors.white.withValues(alpha: 0.20)
                      : Colors.white.withValues(alpha: 0.78),
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: isDarkWall ? 0.35 : 0.92),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF6B4F45).withValues(alpha: 0.14),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _dockIcon(
                      icon: 'mail',
                      fb: Icons.mail_outline,
                      bg: const Color(0xFFFFE1E8),
                      fg: const Color(0xFFD64F72),
                      onTap: () =>
                          _openMiniApp('桌面小纸条', (_) => _buildNoteApp()),
                    ),
                    _dockIcon(
                      icon: 'home',
                      fb: Icons.home_outlined,
                      bg: const Color(0xFFDCF0FA),
                      fg: const Color(0xFF387CB5),
                      onTap: () => _openMiniApp(
                          '猫猫小窝', (_) => NestScreen(service: s)),
                    ),
                    _dockIcon(
                      icon: 'palette',
                      fb: Icons.brush_outlined,
                      bg: const Color(0xFFFFE6F2),
                      fg: const Color(0xFFCC4A8A),
                      onTap: () => _openMiniApp(
                          '双人涂鸦画板', (_) => DrawScreen(service: s)),
                    ),
                    _dockIcon(
                      icon: 'sparkles',
                      fb: Icons.auto_awesome,
                      bg: const Color(0xFFFFF0C7),
                      fg: const Color(0xFFC4821E),
                      onTap: _openWallpaperSheet,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _appIcon({
    required String label,
    required String icon,
    required IconData fb,
    required Color bg,
    required Color iconColor,
    required Color labelColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(bg, Colors.white, 0.36)!,
                  bg,
                ],
              ),
              borderRadius: BorderRadius.circular(19),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.82), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: iconColor.withValues(alpha: 0.14),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
                BoxShadow(
                  color: const Color(0xFF6B4F45).withValues(alpha: 0.06),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: VectorIcon(icon, size: 24, color: iconColor, fallback: fb),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: labelColor,
              shadows: labelColor == Colors.white
                  ? [
                      Shadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 4,
                      )
                    ]
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dockIcon({
    required String icon,
    required IconData fb,
    required Color bg,
    required Color fg,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white, width: 1.2),
        ),
        alignment: Alignment.center,
        child: VectorIcon(icon, size: 23, color: fg, fallback: fb),
      ),
    );
  }

  // ---------------- 各个可爱子应用页面 ----------------

  Widget _buildNoteApp() {
    final s = widget.service;
    final widgetData = s.widgetNote;
    final widgetBytes = s.widgetPhotoBytes;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
      children: [
        if (widgetData != null) ...[
          AtelierCard(
            color: LuvColors.butterCream,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StickerTag(
                        text: '${widgetData.senderName} 贴的',
                        color: Colors.white),
                    const Spacer(),
                    const VectorIcon('pin',
                        size: 14,
                        color: LuvColors.velvetRose,
                        fallback: Icons.push_pin_outlined),
                  ],
                ),
                const SizedBox(height: 10),
                Text(widgetData.note, style: LuvText.bodyRegular),
                if (widgetBytes != null) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.memory(
                      widgetBytes,
                      height: 190,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('写一张新纸条贴给 Ta', style: LuvText.sectionTitle),
              const SizedBox(height: 4),
              const Text('会同步显示在对方小手机桌面和系统小组件里',
                  style: LuvText.editorialLight),
              const SizedBox(height: 14),
              TextField(
                controller: _noteCtrl,
                maxLines: 3,
                style: LuvText.bodyRegular,
                decoration: InputDecoration(
                  hintText: '刚想到你，想说点什么呢...',
                  hintStyle: TextStyle(
                      color: Colors.black.withValues(alpha: 0.45),
                      fontSize: 13),
                  filled: true,
                  fillColor: LuvColors.silkCream,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: LuvColors.softBorder),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: LuvColors.softBorder),
                  ),
                ),
              ),
              if (_pendingPhotoBase64 != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const VectorIcon('image',
                        size: 15,
                        color: LuvColors.velvetRose,
                        fallback: Icons.image),
                    const SizedBox(width: 6),
                    const Text('已挑好 1 张照片', style: LuvText.labelBold),
                    const Spacer(),
                    GestureDetector(
                      onTap: () =>
                          _refreshSubPage(() => _pendingPhotoBase64 = null),
                      child: const StickerTag(
                          text: '拿掉', color: LuvColors.warmLinen),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  GestureDetector(
                    onTap: _pickNotePhoto,
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: LuvColors.champagneBlush,
                        borderRadius: BorderRadius.circular(23),
                      ),
                      child: const Row(
                        children: [
                          VectorIcon('camera',
                              size: 16,
                              color: LuvColors.velvetRose,
                              fallback: Icons.photo_outlined),
                          SizedBox(width: 6),
                          Text('挑照片', style: LuvText.labelBold),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        final text = _noteCtrl.text.trim();
                        if (text.isEmpty && _pendingPhotoBase64 == null) return;
                        s.sendWidgetNote(
                          text.isEmpty ? '给你递了一张小照片' : text,
                          photoBase64: _pendingPhotoBase64,
                        );
                        _noteCtrl.clear();
                        _refreshSubPage(() => _pendingPhotoBase64 = null);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: LuvColors.obsidian,
                            content: Text('小纸条飞去对方桌面啦',
                                style: LuvText.labelBoldWhite),
                          ),
                        );
                      },
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: LuvColors.velvetRose,
                          borderRadius: BorderRadius.circular(23),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            VectorIcon('send',
                                size: 15,
                                color: Colors.white,
                                fallback: Icons.send),
                            SizedBox(width: 6),
                            Text('贴给 Ta 看', style: LuvText.labelBoldWhite),
                          ],
                        ),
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

  Widget _buildPokeApp() {
    final s = widget.service;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
      children: [
        AtelierCard(
          color: LuvColors.champagneBlush,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('点一下，对方手机就会震动', style: LuvText.sectionTitle),
              const SizedBox(height: 4),
              const Text('还可以顺便塞一句悄悄话', style: LuvText.editorialLight),
              const SizedBox(height: 12),
              TextField(
                controller: _pokeMsgCtrl,
                style: LuvText.bodyRegular,
                decoration: InputDecoration(
                  hintText: '比如：快来看看我呀...',
                  hintStyle: TextStyle(
                      color: Colors.black.withValues(alpha: 0.45),
                      fontSize: 13),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.55,
                children: [
                  _pokeBigTile('心跳震震', 'heartbeat', 'heart-pulse',
                      Icons.favorite, Colors.white, LuvColors.velvetRose),
                  _pokeBigTile('亲亲连震', 'kiss', 'sparkles', Icons.auto_awesome,
                      LuvColors.butterCream, Colors.black),
                  _pokeBigTile('抱抱长震', 'hug', 'smile', Icons.mood,
                      LuvColors.softSage, Colors.black),
                  _pokeBigTile('快看手机', 'sos', 'bell-ring',
                      Icons.notifications_active, LuvColors.obsidian, Colors.white),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        AtelierCard(
          color: LuvColors.butterCream,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('心动小曲线', style: LuvText.sectionTitle),
                  const Spacer(),
                  StickerTag(
                    text: '今日 ${s.nest.dailyLoveEarned}/${RoomService.dailyLoveCap}',
                    color: Colors.white,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text('累计心动值：${s.nest.lovePoints}', style: LuvText.editorialLight),
              const SizedBox(height: 14),
              SizedBox(
                height: 125,
                child: LineChart(
                  duration: Duration.zero,
                  LineChartData(
                    gridData: const FlGridData(show: false),
                    titlesData: const FlTitlesData(show: false),
                    borderData: FlBorderData(show: false),
                    lineBarsData: [
                      LineChartBarData(
                        isCurved: true,
                        color: LuvColors.velvetRose,
                        barWidth: 3.5,
                        dotData: const FlDotData(show: true),
                        belowBarData: BarAreaData(
                          show: true,
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                        spots: List.generate(
                          s.loveHistory.length,
                          (i) => FlSpot(
                              i.toDouble(), s.loveHistory[i].toDouble()),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GestureDetector(
          onTap: () => _openMiniApp(
            '隔空心跳遥控',
            (_) => PlayScreen(service: s, section: 'heartbeat'),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: LuvColors.softBorder, width: 1.2),
            ),
            child: const Row(
              children: [
                VectorIcon('touchpad',
                    size: 20,
                    color: LuvColors.velvetRose,
                    fallback: Icons.touch_app),
                SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('打开隔空心跳触控板', style: LuvText.labelBold),
                      Text('按住滑动，让对方手机跟着节奏震动',
                          style: TextStyle(fontSize: 11, color: Colors.black)),
                    ],
                  ),
                ),
                VectorIcon('chevron-right',
                    size: 16,
                    color: Colors.black,
                    fallback: Icons.chevron_right),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _pokeBigTile(String label, String pattern, String iconName,
      IconData fb, Color bg, Color fg) {
    return GestureDetector(
      onTap: () {
        NativeBridge.vibratePattern(pattern);
        widget.service.sendPoke(pattern, message: _pokeMsgCtrl.text.trim());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: LuvColors.obsidian,
            content: Text('已向对方发出「$label」', style: LuvText.labelBoldWhite),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            VectorIcon(iconName, size: 26, color: fg, fallback: fb),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: fg == LuvColors.velvetRose ? Colors.black : fg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMoodApp() {
    final s = widget.service;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
      children: [
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('今天的心情罐子', style: LuvText.sectionTitle),
              const SizedBox(height: 4),
              const Text('选一个小情绪放进去，对方马上就能看到', style: LuvText.editorialLight),
              const SizedBox(height: 12),
              if (s.moods.isNotEmpty) ...[
                ...s.moods.values.map(
                  (m) => Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 13, vertical: 10),
                    decoration: BoxDecoration(
                      color: LuvColors.butterCream,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        StickerTag(text: m.mood, color: Colors.white),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${m.name}${m.note?.isNotEmpty == true ? "：${m.note}" : ""}',
                            style: LuvText.bodyRegular,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _moods.map((m) {
                  final selected = _selectedMood == m;
                  return GestureDetector(
                    onTap: () => _refreshSubPage(() => _selectedMood = m),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 15, vertical: 8),
                      decoration: BoxDecoration(
                        color:
                            selected ? LuvColors.obsidian : LuvColors.silkCream,
                        borderRadius: BorderRadius.circular(99),
                        border: selected
                            ? null
                            : Border.all(color: LuvColors.softBorder),
                      ),
                      child: Text(
                        m,
                        style: selected
                            ? LuvText.labelBoldWhite
                            : LuvText.labelBold,
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _moodNoteCtrl,
                      style: LuvText.bodyRegular,
                      decoration: InputDecoration(
                        hintText: '补充一句此刻小状态...',
                        hintStyle: TextStyle(
                            color: Colors.black.withValues(alpha: 0.45),
                            fontSize: 13),
                        filled: true,
                        fillColor: LuvColors.silkCream,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 11),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      s.updateMood(_selectedMood,
                          note: _moodNoteCtrl.text.trim());
                      _moodNoteCtrl.clear();
                    },
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        color: LuvColors.velvetRose,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      alignment: Alignment.center,
                      child: const Text('放进去', style: LuvText.labelBoldWhite),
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

  Widget _buildWishApp() {
    final s = widget.service;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
      children: [
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                      child: Text('一起想做的小事', style: LuvText.sectionTitle)),
                  const StickerTag(
                      text: '完成 +10', color: LuvColors.champagneBlush),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _wishCtrl,
                      style: LuvText.bodyRegular,
                      decoration: InputDecoration(
                        hintText: '写一个想一起打卡的心愿...',
                        hintStyle: TextStyle(
                            color: Colors.black.withValues(alpha: 0.45),
                            fontSize: 13),
                        filled: true,
                        fillColor: LuvColors.silkCream,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 11),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      s.addWish(_wishCtrl.text);
                      _wishCtrl.clear();
                    },
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        color: LuvColors.velvetRose,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      alignment: Alignment.center,
                      child: const Text('记下', style: LuvText.labelBoldWhite),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...s.wishes.map(
                (w) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GestureDetector(
                    onTap: () => s.toggleWish(w.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color:
                            w.done ? LuvColors.softSage : LuvColors.silkCream,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          VectorIcon(
                            w.done ? 'check-circle-2' : 'circle',
                            size: 18,
                            color: w.done
                                ? const Color(0xFF3F8F64)
                                : LuvColors.velvetRose,
                            fallback: w.done
                                ? Icons.check_circle
                                : Icons.radio_button_unchecked,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              w.title,
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: 13.5,
                                fontWeight:
                                    w.done ? FontWeight.w400 : FontWeight.w600,
                                decoration:
                                    w.done ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => s.deleteWish(w.id),
                            child: VectorIcon(
                              'trash-2',
                              size: 15,
                              color: Colors.black.withValues(alpha: 0.45),
                              fallback: Icons.delete_outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDiaryApp() {
    final s = widget.service;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
      children: [
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('记一篇今天的小日记', style: LuvText.sectionTitle),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _diaryMoods.map((m) {
                  final sel = _diaryMood == m;
                  return GestureDetector(
                    onTap: () => _refreshSubPage(() => _diaryMood = m),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: sel ? LuvColors.velvetRose : LuvColors.silkCream,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(m,
                          style: sel
                              ? LuvText.labelBoldWhite
                              : LuvText.labelBold),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _diaryTitleCtrl,
                style: LuvText.bodyRegular,
                decoration: InputDecoration(
                  hintText: '小标题，比如：晚风和热奶茶',
                  hintStyle: LuvText.editorialLight,
                  filled: true,
                  fillColor: LuvColors.silkCream,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _diaryContentCtrl,
                maxLines: 3,
                style: LuvText.bodyRegular,
                decoration: InputDecoration(
                  hintText: '把今天开心的小事写下来吧...',
                  hintStyle: LuvText.editorialLight,
                  filled: true,
                  fillColor: LuvColors.silkCream,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  GestureDetector(
                    onTap: _pickDiaryPhoto,
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: LuvColors.butterCream,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        children: [
                          const VectorIcon('image',
                              size: 16,
                              color: Colors.black,
                              fallback: Icons.photo_outlined),
                          const SizedBox(width: 6),
                          Text(
                            _pendingDiaryPhotoBase64 != null ? '已选配图' : '加照片',
                            style: LuvText.labelBold,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        final title = _diaryTitleCtrl.text.trim();
                        final content = _diaryContentCtrl.text.trim();
                        if (title.isEmpty && content.isEmpty) return;
                        final today =
                            DateTime.now().toIso8601String().substring(0, 10);
                        s.addDiaryEntry(
                          date: today,
                          mood: _diaryMood,
                          title: title,
                          content: content,
                          photoBase64: _pendingDiaryPhotoBase64,
                        );
                        _diaryTitleCtrl.clear();
                        _diaryContentCtrl.clear();
                        _refreshSubPage(() => _pendingDiaryPhotoBase64 = null);
                      },
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: LuvColors.velvetRose,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        alignment: Alignment.center,
                        child: const Text('夹进回忆本',
                            style: LuvText.labelBoldWhite),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (s.diary.isEmpty)
          const AtelierCard(
            child: Text('回忆本还空空的，写下第一篇吧', style: LuvText.editorialLight),
          )
        else
          ...s.diary.map((d) {
            final photoBytes = s.diaryPhotoBytes(d.id, d.photoBase64);
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AtelierCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        StickerTag(text: d.mood, color: LuvColors.champagneBlush),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text('${d.date} · ${d.authorName}',
                              style: LuvText.editorialLight),
                        ),
                        GestureDetector(
                          onTap: () => s.deleteDiaryEntry(d.id),
                          child: VectorIcon(
                            'trash-2',
                            size: 15,
                            color: Colors.black.withValues(alpha: 0.45),
                            fallback: Icons.delete_outline,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(d.title,
                        style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.black)),
                    if (d.content.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(d.content, style: LuvText.bodyRegular),
                    ],
                    if (photoBytes != null) ...[
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.memory(
                          photoBytes,
                          height: 170,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildCareApp() {
    final s = widget.service;
    final partner = s.partner;
    final partnerStatus = s.partnerPhoneStatus;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
      children: [
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('查岗 · 电量与屏幕', style: LuvText.sectionTitle),
              const SizedBox(height: 4),
              const Text('需对方点同意后才会显示，随时可以关闭', style: LuvText.editorialLight),
              const SizedBox(height: 14),
              if (partnerStatus != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: LuvColors.softSage,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _statusCol('battery-charging',
                          '${partnerStatus.batteryLevel}%',
                          partnerStatus.isCharging ? '充电中' : '未充电',
                          Icons.battery_std),
                      _statusCol('wifi', partnerStatus.networkType, '网络',
                          Icons.wifi),
                      _statusCol('smartphone',
                          partnerStatus.isScreenOn ? '亮屏中' : '已锁屏', '状态',
                          Icons.smartphone),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        s.requestPartnerStatus();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: LuvColors.obsidian,
                            content: Text('已申请查看 Ta 的电量状态，等对方点同意',
                                style: LuvText.labelBoldWhite),
                          ),
                        );
                      },
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: LuvColors.obsidian,
                          borderRadius: BorderRadius.circular(23),
                        ),
                        alignment: Alignment.center,
                        child: const Text('查岗看电量',
                            style: LuvText.labelBoldWhite),
                      ),
                    ),
                  ),
                  if (partner != null) ...[
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () => s.revokePartnerStatus(partner.userId),
                      child: Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: LuvColors.warmLinen,
                          borderRadius: BorderRadius.circular(23),
                        ),
                        alignment: Alignment.center,
                        child: const Text('关闭', style: LuvText.labelBold),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              if (s.isSharingMyScreen)
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: LuvColors.champagneBlush,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: LuvColors.velvetRose.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const VectorIcon('cast',
                          size: 18,
                          color: LuvColors.velvetRose,
                          fallback: Icons.cast_connected),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          '正在共享你的屏幕',
                          style: LuvText.labelBold,
                        ),
                      ),
                      GestureDetector(
                        onTap: () async {
                          await s.stopScreenShare();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                backgroundColor: LuvColors.obsidian,
                                content: Text('已停止共享屏幕',
                                    style: LuvText.labelBoldWhite),
                              ),
                            );
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: LuvColors.obsidian,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text('结束被观看',
                              style: LuvText.labelBoldWhite),
                        ),
                      ),
                    ],
                  ),
                )
              else if (s.screenShareSession?.active == true &&
                  s.screenShareSession?.viewerId == s.userId)
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ScreenViewerScreen(service: s),
                          ),
                        ),
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: LuvColors.velvetRose,
                            borderRadius: BorderRadius.circular(23),
                          ),
                          alignment: Alignment.center,
                          child: const Text('进入同步看屏幕',
                              style: LuvText.labelBoldWhite),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: s.stopScreenShare,
                      child: Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        decoration: BoxDecoration(
                          color: LuvColors.warmLinen,
                          borderRadius: BorderRadius.circular(23),
                        ),
                        alignment: Alignment.center,
                        child: const Text('结束', style: LuvText.labelBold),
                      ),
                    ),
                  ],
                )
              else
                GestureDetector(
                  onTap: () {
                    s.requestPartnerScreen();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: LuvColors.obsidian,
                        content: Text('已发送屏幕共享申请，等对方确认',
                            style: LuvText.labelBoldWhite),
                      ),
                    );
                  },
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: LuvColors.champagneBlush,
                      borderRadius: BorderRadius.circular(23),
                    ),
                    alignment: Alignment.center,
                    child: const Text('一起看看对方屏幕', style: LuvText.labelBold),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statusCol(String iconName, String val, String label, IconData fb) {
    return Column(
      children: [
        VectorIcon(iconName, size: 20, color: Colors.black, fallback: fb),
        const SizedBox(height: 4),
        Text(val, style: LuvText.labelBold),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.black)),
      ],
    );
  }

  Widget _buildSettingsApp() {
    final s = widget.service;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 40),
      children: [
        AtelierCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('小手机与防漏提醒', style: LuvText.sectionTitle),
              const SizedBox(height: 12),
              _settingRow(
                icon: 'image',
                fb: Icons.wallpaper,
                bg: LuvColors.butterCream,
                title: '更换小手机壁纸',
                sub: '6 款奶油波点壁纸或自选相册照片',
                onTap: _openWallpaperSheet,
              ),
              const SizedBox(height: 10),
              _settingRow(
                icon: 'camera',
                fb: Icons.photo_camera_outlined,
                bg: LuvColors.champagneBlush,
                title: '更换纪念日合照',
                sub: '桌面左上方拍立得小组件照片',
                onTap: _pickAnniversaryPhoto,
              ),
              const SizedBox(height: 10),
              _settingRow(
                icon: 'bell-ring',
                fb: Icons.notifications_active_outlined,
                bg: s.myPushToken.isNotEmpty
                    ? LuvColors.softSage
                    : LuvColors.skyMilk,
                title:
                    s.myPushToken.isNotEmpty ? '微信提醒已开启' : '绑定微信提醒（防漏消息）',
                sub: '后台断线时通过虾推啥免费推到微信',
                onTap: _openPushTokenDialog,
              ),
              const SizedBox(height: 10),
              _settingRow(
                icon: 'battery-charging',
                fb: Icons.battery_saver,
                bg: LuvColors.warmLinen,
                title: '允许后台常驻（锁屏必点）',
                sub: '避免系统休眠漏掉对方震动',
                onTap: () => NativeBridge.requestIgnoreBatteryOptimizations(),
              ),
              const SizedBox(height: 10),
              _settingRow(
                icon: 'bell-ring',
                fb: Icons.notifications_outlined,
                bg: LuvColors.champagneBlush,
                title: '开启通知权限（安卓必点）',
                sub: '允许系统弹出后台震动提醒与保活通知',
                onTap: () => NativeBridge.requestNotificationPermission(),
              ),
              const SizedBox(height: 10),
              _settingRow(
                icon: 'settings',
                fb: Icons.tune,
                bg: LuvColors.skyMilk,
                title: '自启动与省电策略（打开应用设置）',
                sub: '请将耗电管理设为「无限制」或允许自启动',
                onTap: () => NativeBridge.openAppSettings(),
              ),
              const SizedBox(height: 10),
              _settingRow(
                icon: 'key-round',
                fb: Icons.key_outlined,
                bg: LuvColors.taroMilk,
                title: '房间与连接设置',
                sub: '当前暗号：${s.roomCode}',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => PairingScreen(service: s)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _settingRow({
    required String icon,
    required IconData fb,
    required Color bg,
    required String title,
    required String sub,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: VectorIcon(icon, size: 18, color: Colors.black, fallback: fb),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: LuvText.labelBold),
                  Text(sub, style: const TextStyle(fontSize: 11, color: Colors.black)),
                ],
              ),
            ),
            const VectorIcon('chevron-right',
                size: 16, color: Colors.black, fallback: Icons.chevron_right),
          ],
        ),
      ),
    );
  }

  void _openPushTokenDialog() {
    _pushTokenCtrl.text = widget.service.myPushToken;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: LuvColors.silkCream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('微信提醒（防漏消息）', style: LuvText.sectionTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '手机切后台断线时，服务器会免费通过「虾推啥」把对方发来的震动、纸条和日记转到微信提醒你（每天免费 300 条）。\n\n微信扫一扫或打开 xtuis.cn 关注「虾推啥」公众号，会自动收到一串 Token，复制贴在下面就搞定啦。',
              style: LuvText.editorialLight,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pushTokenCtrl,
              style: LuvText.bodyRegular,
              decoration: InputDecoration(
                hintText: '粘贴虾推啥 Token',
                hintStyle: LuvText.editorialLight,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: LuvColors.softBorder),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('先不设', style: LuvText.labelBold),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: LuvColors.velvetRose,
              shape: const StadiumBorder(),
            ),
            onPressed: () {
              widget.service.setPushToken(_pushTokenCtrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('保存', style: LuvText.labelBoldWhite),
          ),
        ],
      ),
    );
  }
}
