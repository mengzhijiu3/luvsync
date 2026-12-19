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
import 'pairing_screen.dart';
import 'screen_viewer_screen.dart';

class HomeScreen extends StatefulWidget {
  final RoomService service;
  const HomeScreen({super.key, required this.service});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _noteCtrl = TextEditingController();
  final _pokeMsgCtrl = TextEditingController();
  final _moodNoteCtrl = TextEditingController();
  final _wishCtrl = TextEditingController();
  final _diaryTitleCtrl = TextEditingController();
  final _diaryContentCtrl = TextEditingController();
  final _pushTokenCtrl = TextEditingController();
  String? _pendingPhotoBase64;
  String? _pendingDiaryPhotoBase64;
  String _selectedMood = '想你';
  String _diaryMood = '甜蜜';

  static const _moods = ['开心', '想你', '犯困', '忙碌', '委屈', '元气'];
  static const _diaryMoods = ['甜蜜', '日常', '心动', '小确幸', '思念', '纪念'];
  static const _heroPhoto =
      'https://images.unsplash.com/photo-1516589178581-6cd7833ae3b2?w=900&q=80';

  @override
  void initState() {
    super.initState();
    _pushTokenCtrl.text = widget.service.myPushToken;
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _pokeMsgCtrl.dispose();
    _moodNoteCtrl.dispose();
    _wishCtrl.dispose();
    _diaryTitleCtrl.dispose();
    _diaryContentCtrl.dispose();
    _pushTokenCtrl.dispose();
    super.dispose();
  }

  int _daysTogether(String dateStr) {
    final parsed = DateTime.tryParse(dateStr);
    if (parsed == null) return 1;
    final diff = DateTime.now().difference(parsed).inDays;
    return diff < 1 ? 1 : diff + 1;
  }

  Future<void> _pickAnniversary() async {
    final initial = DateTime.tryParse(widget.service.anniversaryDate) ?? DateTime.now();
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
      setState(() {
        _pendingDiaryPhotoBase64 = base64Encode(bytes);
      });
    } catch (_) {}
  }

  void _openDiaryComposer() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: LuvColors.silkCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            22,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: LuvColors.softBorder,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const Text('记一篇今天的小日记', style: LuvText.sectionTitle),
                const SizedBox(height: 4),
                const Text('写好会同步给对方，顺便 +5 心动值', style: LuvText.editorialLight),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _diaryMoods.map((m) {
                    final sel = _diaryMood == m;
                    return GestureDetector(
                      onTap: () {
                        setState(() => _diaryMood = m);
                        setSheetState(() {});
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                        decoration: BoxDecoration(
                          color: sel ? LuvColors.velvetRose : Colors.white,
                          borderRadius: BorderRadius.circular(99),
                          border: sel ? null : Border.all(color: LuvColors.softBorder),
                        ),
                        child: Text(m, style: sel ? LuvText.labelBoldWhite : LuvText.labelBold),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _diaryTitleCtrl,
                  style: LuvText.bodyRegular,
                  decoration: InputDecoration(
                    hintText: '起个小标题，比如：晚风和热奶茶',
                    hintStyle: LuvText.editorialLight,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: LuvColors.softBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: LuvColors.softBorder),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _diaryContentCtrl,
                  maxLines: 4,
                  style: LuvText.bodyRegular,
                  decoration: InputDecoration(
                    hintText: '把今天开心的小事写下来吧...',
                    hintStyle: LuvText.editorialLight,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: LuvColors.softBorder),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(18),
                      borderSide: const BorderSide(color: LuvColors.softBorder),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () async {
                        await _pickDiaryPhoto();
                        setSheetState(() {});
                      },
                      child: Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: LuvColors.butterCream,
                          borderRadius: BorderRadius.circular(23),
                        ),
                        child: Row(
                          children: [
                            const VectorIcon('image', size: 16, color: Colors.black, fallback: Icons.photo_outlined),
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
                          final today = DateTime.now().toIso8601String().substring(0, 10);
                          widget.service.addDiaryEntry(
                            date: today,
                            mood: _diaryMood,
                            title: title,
                            content: content,
                            photoBase64: _pendingDiaryPhotoBase64,
                          );
                          _diaryTitleCtrl.clear();
                          _diaryContentCtrl.clear();
                          setState(() => _pendingDiaryPhotoBase64 = null);
                          Navigator.pop(ctx);
                        },
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: LuvColors.velvetRose,
                            borderRadius: BorderRadius.circular(23),
                          ),
                          alignment: Alignment.center,
                          child: const Text('夹进回忆本', style: LuvText.labelBoldWhite),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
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
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: LuvColors.obsidian,
                  content: Text('微信提醒绑好啦', style: LuvText.labelBoldWhite),
                ),
              );
            },
            child: const Text('保存', style: LuvText.labelBoldWhite),
          ),
        ],
      ),
    );
  }

  Future<void> _pickPhoto() async {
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
      setState(() {
        _pendingPhotoBase64 = base64Encode(bytes);
      });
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

  void _sendNoteAndPhoto() {
    final text = _noteCtrl.text.trim();
    if (text.isEmpty && _pendingPhotoBase64 == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: LuvColors.obsidian,
          content: Text('先写一句话或挑一张照片吧', style: LuvText.labelBoldWhite),
        ),
      );
      return;
    }
    widget.service.sendWidgetNote(
      text.isEmpty ? '给你递了一张小照片' : text,
      photoBase64: _pendingPhotoBase64,
    );
    _noteCtrl.clear();
    setState(() => _pendingPhotoBase64 = null);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: LuvColors.obsidian,
        content: Text('小纸条飞去对方桌面啦', style: LuvText.labelBoldWhite),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    final partner = s.partner;
    final partnerStatus = s.partnerPhoneStatus;
    final widgetData = s.widgetNote;
    final days = _daysTogether(s.anniversaryDate);
    final annivBytes = s.anniversaryPhotoBytes;
    final widgetBytes = s.widgetPhotoBytes;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 114),
      children: [
        // 顶部温柔问候栏（像 SumOne / Widgetable 一样亲切自然）
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: s.roomCode));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: LuvColors.obsidian,
                      content: Text('房间暗号已复制，快发给 Ta 吧', style: LuvText.labelBoldWhite),
                    ),
                  );
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ClipOval(
                      child: Image.asset(
                        'assets/images/cat_avatar.jpg',
                        width: 36,
                        height: 36,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${s.userName.isEmpty ? "宝宝" : s.userName} & ${partner?.name ?? "Ta"}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Colors.black,
                          ),
                        ),
                        Row(
                          children: [
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: s.isLocalDemoMode
                                    ? const Color(0xFFE9A825)
                                    : (s.isConnected && partner?.online == true
                                        ? const Color(0xFF4CAF7D)
                                        : LuvColors.velvetRose),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 5),
                            Text(
                              s.isLocalDemoMode
                                  ? '本地逛逛 · ${s.roomCode}'
                                  : (s.isConnected
                                      ? (partner?.online == true ? '对方在屋里' : '等 Ta 推门 · ${s.roomCode}')
                                      : '连线中 · ${s.roomCode}'),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: _pickAnniversaryPhoto,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: LuvColors.softBorder),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      VectorIcon('camera', size: 13, color: Colors.black, fallback: Icons.photo_camera_outlined),
                      SizedBox(width: 4),
                      Text('换合照', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Colors.black)),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => PairingScreen(service: s)),
                  );
                },
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: LuvColors.softBorder),
                  ),
                  alignment: Alignment.center,
                  child: const VectorIcon(
                    'settings',
                    size: 16,
                    color: Colors.black,
                    fallback: Icons.settings_outlined,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 1. 拍立得纪念日合照封面（像 Locket / SumOne 首页一样温暖软萌）
        GestureDetector(
          onTap: _pickAnniversary,
          child: PolaroidFrame(
            angle: -0.008,
            child: Stack(
              children: [
                SizedBox(
                  height: 225,
                  width: double.infinity,
                  child: annivBytes != null
                      ? Image.memory(
                          annivBytes,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                        )
                      : CachedNetworkImage(
                          imageUrl: _heroPhoto,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(color: LuvColors.champagneBlush),
                          errorWidget: (_, __, ___) => Container(color: LuvColors.champagneBlush),
                        ),
                ),
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.05),
                          Colors.black.withValues(alpha: 0.58),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: LuvColors.butterCream,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const VectorIcon('heart', size: 12, color: LuvColors.velvetRose, fallback: Icons.favorite),
                        const SizedBox(width: 4),
                        Text(
                          '心动 ${s.nest.lovePoints}',
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.black),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('在一起的第', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w500)),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Text('$days', style: LuvText.displayWhite),
                              const SizedBox(width: 5),
                              const Text('天', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ],
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          '${s.anniversaryDate} · 改日期',
                          style: const TextStyle(color: Colors.black, fontSize: 10.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),

        // 2. 贴在对方桌面的小纸条（奶油便利贴风格）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('mail', size: 19, color: LuvColors.velvetRose, fallback: Icons.mail_outline),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('传一张小纸条', style: LuvText.sectionTitle)),
                  const StickerTag(text: '直达桌面', color: LuvColors.butterCream),
                ],
              ),
              const SizedBox(height: 4),
              const Text('写一句话或拍张照，直接贴到 Ta 手机桌面', style: LuvText.editorialLight),
              const SizedBox(height: 14),
              if (widgetData != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: LuvColors.butterCream,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          StickerTag(
                            text: '${widgetData.senderName} 贴的',
                            color: Colors.white,
                          ),
                          const Spacer(),
                          const VectorIcon('pin', size: 14, color: LuvColors.velvetRose, fallback: Icons.push_pin_outlined),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(widgetData.note, style: LuvText.bodyRegular),
                      if (widgetBytes != null) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.memory(
                            widgetBytes,
                            height: 165,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            gaplessPlayback: true,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _noteCtrl,
                maxLines: 2,
                style: LuvText.bodyRegular,
                decoration: InputDecoration(
                  hintText: '刚想到你，想说点什么呢...',
                  hintStyle: TextStyle(color: Colors.black.withValues(alpha: 0.45), fontSize: 13),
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
                    const VectorIcon('image', size: 15, color: LuvColors.velvetRose, fallback: Icons.image),
                    const SizedBox(width: 6),
                    const Text('已挑好 1 张照片', style: LuvText.labelBold),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => setState(() => _pendingPhotoBase64 = null),
                      child: const StickerTag(text: '拿掉', color: LuvColors.warmLinen),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  GestureDetector(
                    onTap: _pickPhoto,
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: LuvColors.champagneBlush,
                        borderRadius: BorderRadius.circular(23),
                      ),
                      child: const Row(
                        children: [
                          VectorIcon('camera', size: 16, color: LuvColors.velvetRose, fallback: Icons.photo_outlined),
                          SizedBox(width: 6),
                          Text('挑照片', style: LuvText.labelBold),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: GestureDetector(
                      onTap: _sendNoteAndPhoto,
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: LuvColors.velvetRose,
                          borderRadius: BorderRadius.circular(23),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            VectorIcon('send', size: 15, color: Colors.white, fallback: Icons.send),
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
        const SizedBox(height: 16),

        // 3. 轻轻震一下 Ta（蜜桃牛奶暖卡）
        AtelierCard(
          color: LuvColors.champagneBlush,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('heart-pulse', size: 19, color: LuvColors.velvetRose, fallback: Icons.favorite),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('想你了 · 戳一下 Ta', style: LuvText.sectionTitle)),
                  const StickerTag(text: '秒震提醒', color: Colors.white),
                ],
              ),
              const SizedBox(height: 4),
              const Text('点一下，对方手机就会按可爱的节奏震动', style: LuvText.editorialLight),
              const SizedBox(height: 12),
              TextField(
                controller: _pokeMsgCtrl,
                style: LuvText.bodyRegular,
                decoration: InputDecoration(
                  hintText: '顺便带一句悄悄话（可以不填）...',
                  hintStyle: TextStyle(color: Colors.black.withValues(alpha: 0.45), fontSize: 13),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(99),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.85,
                children: [
                  _pokeTile('心跳震震', 'heartbeat', 'heart-pulse', Icons.favorite, Colors.white, LuvColors.velvetRose),
                  _pokeTile('亲亲连震', 'kiss', 'sparkles', Icons.auto_awesome, LuvColors.butterCream, Colors.black),
                  _pokeTile('抱抱长震', 'hug', 'smile', Icons.mood, LuvColors.softSage, Colors.black),
                  _pokeTile('快看手机', 'sos', 'bell-ring', Icons.notifications_active, LuvColors.obsidian, Colors.white),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4. 今日心情泡泡（像 Widgetable Mood Jar 一样可爱）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('smile', size: 19, color: LuvColors.velvetRose, fallback: Icons.mood),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('今天的心情罐子', style: LuvText.sectionTitle)),
                  const StickerTag(text: '实时同步', color: LuvColors.softSage),
                ],
              ),
              const SizedBox(height: 10),
              if (s.moods.isNotEmpty) ...[
                ...s.moods.values.map(
                  (m) => Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 7),
                    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                    decoration: BoxDecoration(
                      color: LuvColors.silkCream,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        StickerTag(text: m.mood, color: LuvColors.champagneBlush),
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
                    onTap: () => setState(() => _selectedMood = m),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: selected ? LuvColors.obsidian : LuvColors.silkCream,
                        borderRadius: BorderRadius.circular(99),
                        border: selected ? null : Border.all(color: LuvColors.softBorder),
                      ),
                      child: Text(
                        m,
                        style: selected ? LuvText.labelBoldWhite : LuvText.labelBold,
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
                        hintStyle: TextStyle(color: Colors.black.withValues(alpha: 0.45), fontSize: 13),
                        filled: true,
                        fillColor: LuvColors.silkCream,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      s.updateMood(_selectedMood, note: _moodNoteCtrl.text.trim());
                      _moodNoteCtrl.clear();
                    },
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        color: LuvColors.obsidian,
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
        const SizedBox(height: 16),

        // 5. 心动曲线小卡（fl_chart 零动画防闪烁）
        AtelierCard(
          color: LuvColors.butterCream,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('trending-up', size: 19, color: Colors.black, fallback: Icons.show_chart),
                  const SizedBox(width: 8),
                  const Text('心动小曲线', style: LuvText.sectionTitle),
                  const Spacer(),
                  StickerTag(
                    text: '今日 ${s.nest.dailyLoveEarned}/${RoomService.dailyLoveCap}',
                    color: Colors.white,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text('攒着的心动值：${s.nest.lovePoints} · 每天最多攒 60 点慢慢来', style: LuvText.editorialLight),
              const SizedBox(height: 14),
              SizedBox(
                height: 120,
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
                        dotData: FlDotData(
                          show: true,
                          getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                            radius: 3.5,
                            color: Colors.white,
                            strokeWidth: 2,
                            strokeColor: LuvColors.velvetRose,
                          ),
                        ),
                        belowBarData: BarAreaData(
                          show: true,
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
                        spots: List.generate(
                          s.loveHistory.length,
                          (i) => FlSpot(i.toDouble(), s.loveHistory[i].toDouble()),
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

        // 6. 一起想做的事（心愿清单）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('check-square', size: 19, color: LuvColors.velvetRose, fallback: Icons.checklist),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('一起想做的小事', style: LuvText.sectionTitle)),
                  const StickerTag(text: '完成 +10', color: LuvColors.champagneBlush),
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
                        hintStyle: TextStyle(color: Colors.black.withValues(alpha: 0.45), fontSize: 13),
                        filled: true,
                        fillColor: LuvColors.silkCream,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(99),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                        isDense: true,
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
                      height: 42,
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
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: w.done ? LuvColors.softSage : LuvColors.silkCream,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        children: [
                          VectorIcon(
                            w.done ? 'check-circle-2' : 'circle',
                            size: 18,
                            color: w.done ? const Color(0xFF3F8F64) : LuvColors.velvetRose,
                            fallback: w.done ? Icons.check_circle : Icons.radio_button_unchecked,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              w.title,
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: 13.5,
                                fontWeight: w.done ? FontWeight.w400 : FontWeight.w600,
                                decoration: w.done ? TextDecoration.lineThrough : null,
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
        const SizedBox(height: 16),

        // 7. 两个人的回忆本（手账式日记）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('book-heart', size: 19, color: LuvColors.velvetRose, fallback: Icons.menu_book_outlined),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('我们的回忆本', style: LuvText.sectionTitle)),
                  GestureDetector(
                    onTap: _openDiaryComposer,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: LuvColors.obsidian,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: const Text('写一篇', style: LuvText.labelBoldWhite),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text('存下每天的小照片和碎碎念', style: LuvText.editorialLight),
              const SizedBox(height: 12),
              if (s.diary.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: LuvColors.silkCream,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Text('回忆本还空空的，点右上角「写一篇」记下今天吧', style: LuvText.editorialLight),
                )
              else
                ...s.diary.map((d) {
                  final photoBytes = s.diaryPhotoBytes(d.id, d.photoBase64);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: LuvColors.silkCream,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: LuvColors.softBorder),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            StickerTag(text: d.mood, color: LuvColors.champagneBlush),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${d.date} · ${d.authorName}',
                                style: LuvText.editorialLight,
                              ),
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
                        Text(d.title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: Colors.black)),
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
                              height: 165,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 8. 悄悄关心与设置（电量/屏幕/防漏提醒）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  VectorIcon('shield-check', size: 19, color: LuvColors.velvetRose, fallback: Icons.verified_user_outlined),
                  SizedBox(width: 8),
                  Text('贴心小助手', style: LuvText.sectionTitle),
                ],
              ),
              const SizedBox(height: 4),
              const Text('对方点同意后才会显示状态，随时可以关掉', style: LuvText.editorialLight),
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
                      _statusItem('battery-charging', '${partnerStatus.batteryLevel}%',
                          partnerStatus.isCharging ? '充电中' : '未充电', Icons.battery_std),
                      _statusItem('wifi', partnerStatus.networkType, '网络', Icons.wifi),
                      _statusItem('smartphone', partnerStatus.isScreenOn ? '亮屏中' : '已锁屏', '状态', Icons.smartphone),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              GestureDetector(
                onTap: _openPushTokenDialog,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  margin: const EdgeInsets.only(bottom: 9),
                  decoration: BoxDecoration(
                    color: s.myPushToken.isNotEmpty ? LuvColors.softSage : LuvColors.butterCream,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const VectorIcon('bell-ring', size: 16, color: Colors.black, fallback: Icons.notifications_active_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.myPushToken.isNotEmpty ? '微信提醒已开启（防漏消息）' : '绑定微信提醒（后台不漏消息）',
                          style: LuvText.labelBold,
                        ),
                      ),
                      const VectorIcon('chevron-right', size: 16, color: Colors.black, fallback: Icons.chevron_right),
                    ],
                  ),
                ),
              ),
              GestureDetector(
                onTap: () async {
                  await NativeBridge.requestIgnoreBatteryOptimizations();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: LuvColors.obsidian,
                        content: Text('请在系统设置里允许无限制后台运行，锁屏也能收到震动', style: LuvText.labelBoldWhite),
                      ),
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: LuvColors.silkCream,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Row(
                    children: [
                      VectorIcon('battery-charging', size: 16, color: Colors.black, fallback: Icons.battery_saver),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text('允许后台常驻（锁屏收震动必点）', style: LuvText.labelBold),
                      ),
                      VectorIcon('chevron-right', size: 16, color: Colors.black, fallback: Icons.chevron_right),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () {
                        s.requestPartnerStatus();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: LuvColors.obsidian,
                            content: Text('已申请查看 Ta 的电量状态，等对方点同意', style: LuvText.labelBoldWhite),
                          ),
                        );
                      },
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: LuvColors.obsidian,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            VectorIcon('eye', size: 15, color: Colors.white, fallback: Icons.visibility),
                            SizedBox(width: 6),
                            Text('看看 Ta 电量', style: LuvText.labelBoldWhite),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (partner != null) ...[
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: () {
                        s.revokePartnerStatus(partner.userId);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: LuvColors.obsidian,
                            content: Text('已关闭对方的查看权限', style: LuvText.labelBoldWhite),
                          ),
                        );
                      },
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: LuvColors.warmLinen,
                          borderRadius: BorderRadius.circular(22),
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
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const VectorIcon('cast', size: 17, color: LuvColors.velvetRose, fallback: Icons.cast_connected),
                      const SizedBox(width: 8),
                      const Expanded(child: Text('正在共享你的屏幕', style: LuvText.labelBold)),
                      GestureDetector(
                        onTap: s.stopScreenShare,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                          decoration: BoxDecoration(
                            color: LuvColors.obsidian,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: const Text('停止', style: LuvText.labelBoldWhite),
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
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ScreenViewerScreen(service: s),
                            ),
                          );
                        },
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(
                            color: LuvColors.velvetRose,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          alignment: Alignment.center,
                          child: const Text('进入同步看屏幕', style: LuvText.labelBoldWhite),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: s.stopScreenShare,
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: LuvColors.warmLinen,
                          borderRadius: BorderRadius.circular(22),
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
                        content: Text('已发送屏幕共享申请，等对方确认', style: LuvText.labelBoldWhite),
                      ),
                    );
                  },
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: LuvColors.champagneBlush,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        VectorIcon('monitor', size: 16, color: LuvColors.velvetRose, fallback: Icons.screen_share_outlined),
                        SizedBox(width: 8),
                        Text('一起看看对方屏幕', style: LuvText.labelBold),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pokeTile(
    String label,
    String pattern,
    String iconName,
    IconData fb,
    Color bg,
    Color fg,
  ) {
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
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            VectorIcon(iconName, size: 16, color: fg, fallback: fb),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: fg == LuvColors.velvetRose ? Colors.black : fg,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusItem(String iconName, String value, String label, IconData fb) {
    return Column(
      children: [
        VectorIcon(iconName, size: 19, color: Colors.black, fallback: fb),
        const SizedBox(height: 4),
        Text(value, style: LuvText.labelBold),
        Text(label, style: const TextStyle(fontSize: 11, color: Colors.black)),
      ],
    );
  }
}
