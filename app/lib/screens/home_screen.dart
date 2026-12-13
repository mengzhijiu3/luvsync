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
  final _dailyAnswerCtrl = TextEditingController();
  String? _pendingPhotoBase64;
  String? _pendingDiaryPhotoBase64;
  String _selectedMood = '想你';
  String _diaryMood = '甜蜜';

  static const _moods = ['开心', '想你', '犯困', '忙碌', '委屈', '元气满满'];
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
    _dailyAnswerCtrl.dispose();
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
            content: Text('纪念日封面照片已更新并同步给对方', style: LuvText.labelBoldWhite),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: LuvColors.obsidian,
            content: Text('选择封面照片失败: $e', style: LuvText.labelBoldWhite),
          ),
        );
      }
    }
  }

  Future<void> _openCreateSurpriseDialog() async {
    String kind = 'scratch';
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    final questionCtrl = TextEditingController();
    final passcodeCtrl = TextEditingController();
    int capsuleHours = 24;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('藏一个惊喜盲盒', style: LuvText.sectionTitle),
                const SizedBox(height: 4),
                const Text('选一种玩法，发给对方慢慢拆开 (+3 心动值)', style: LuvText.editorialLight),
                const SizedBox(height: 14),
                Row(
                  children: [
                    for (final item in [
                      ('scratch', '刮刮卡'),
                      ('capsule', '时光胶囊'),
                      ('passcode', '暗号盒子'),
                    ])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setSheetState(() => kind = item.$1),
                          child: Container(
                            margin: EdgeInsets.only(right: item.$1 == 'passcode' ? 0 : 8),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: kind == item.$1 ? LuvColors.obsidian : LuvColors.silkCream,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              item.$2,
                              style: kind == item.$1 ? LuvText.labelBoldWhite : LuvText.labelBold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  style: LuvText.bodyRegular,
                  decoration: InputDecoration(
                    hintText: '惊喜标题（例如：今晚的小秘密）',
                    hintStyle: LuvText.editorialLight,
                    filled: true,
                    fillColor: LuvColors.silkCream,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: contentCtrl,
                  maxLines: 3,
                  style: LuvText.bodyRegular,
                  decoration: InputDecoration(
                    hintText: '写下藏在里面的情话、约定或小礼物...',
                    hintStyle: LuvText.editorialLight,
                    filled: true,
                    fillColor: LuvColors.silkCream,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                if (kind == 'capsule') ...[
                  const SizedBox(height: 12),
                  const Text('解锁时间', style: LuvText.labelBold),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final opt in [
                        (1, '1小时后'),
                        (24, '明天此时'),
                        (168, '7天后'),
                        (720, '30天后'),
                      ])
                        GestureDetector(
                          onTap: () => setSheetState(() => capsuleHours = opt.$1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: capsuleHours == opt.$1 ? LuvColors.obsidian : LuvColors.silkCream,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              opt.$2,
                              style: capsuleHours == opt.$1 ? LuvText.labelBoldWhite : LuvText.labelBold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                if (kind == 'passcode') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: questionCtrl,
                    style: LuvText.bodyRegular,
                    decoration: InputDecoration(
                      hintText: '暗号问题（如：我们第一次约会吃的啥？）',
                      hintStyle: LuvText.editorialLight,
                      filled: true,
                      fillColor: LuvColors.silkCream,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passcodeCtrl,
                    style: LuvText.bodyRegular,
                    decoration: InputDecoration(
                      hintText: '答案暗号（对方答对才能打开）',
                      hintStyle: LuvText.editorialLight,
                      filled: true,
                      fillColor: LuvColors.silkCream,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () {
                    if (contentCtrl.text.trim().isEmpty) return;
                    final unlockAt = kind == 'capsule'
                        ? DateTime.now().millisecondsSinceEpoch + capsuleHours * 3600 * 1000
                        : null;
                    widget.service.createSurpriseBox(
                      kind: kind,
                      title: titleCtrl.text,
                      content: contentCtrl.text,
                      unlockAt: unlockAt,
                      question: questionCtrl.text,
                      passcode: passcodeCtrl.text,
                    );
                    Navigator.pop(ctx);
                  },
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: LuvColors.obsidian,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    alignment: Alignment.center,
                    child: const Text('放入小窝盲盒', style: LuvText.labelBoldWhite),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openSurpriseBoxModal(dynamic box) {
    if (box.opened) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(box.title, style: LuvText.sectionTitle),
          content: Text('${box.content}\n\n—— 来自 ${box.senderName}', style: LuvText.bodyRegular),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: LuvColors.obsidian),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('收好', style: LuvText.labelBoldWhite),
            ),
          ],
        ),
      );
      return;
    }

    if (box.kind == 'scratch') {
      final scratchedPts = <Offset>[];
      bool revealed = false;
      showDialog(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
            backgroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Text('刮刮卡 · ${box.title}', style: LuvText.sectionTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('用手指在下面灰色区域来回涂抹刮开惊喜', style: LuvText.editorialLight),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    width: 250,
                    height: 140,
                    child: Stack(
                      children: [
                        Container(
                          width: double.infinity,
                          height: double.infinity,
                          padding: const EdgeInsets.all(16),
                          color: LuvColors.champagneBlush,
                          alignment: Alignment.center,
                          child: Text(
                            box.content,
                            style: LuvText.bodyRegular,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        if (!revealed)
                          GestureDetector(
                            onPanUpdate: (d) {
                              setDlgState(() {
                                scratchedPts.add(d.localPosition);
                                if (scratchedPts.length >= 28 && !revealed) {
                                  revealed = true;
                                  widget.service.openSurpriseBox(box.id);
                                }
                              });
                            },
                            child: CustomPaint(
                              size: const Size(250, 140),
                              painter: _ScratchPainter(scratchedPts),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(revealed ? '完成' : '先不刮了', style: LuvText.labelBold),
              ),
            ],
          ),
        ),
      );
    } else if (box.kind == 'capsule') {
      final now = DateTime.now().millisecondsSinceEpoch;
      final unlockAt = box.unlockAt ?? now;
      if (now < unlockAt) {
        final remain = Duration(milliseconds: unlockAt - now);
        final hrs = remain.inHours;
        final mins = remain.inMinutes.remainder(60);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: LuvColors.obsidian,
            content: Text('时光胶囊封印中，还差 $hrs 小时 $mins 分钟解锁', style: LuvText.labelBoldWhite),
          ),
        );
      } else {
        widget.service.openSurpriseBox(box.id);
      }
    } else if (box.kind == 'passcode') {
      final ansCtrl = TextEditingController();
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text('暗号盒子 · ${box.title}', style: LuvText.sectionTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('暗号提示：${box.question?.isNotEmpty == true ? box.question : "猜猜我设的暗号"}', style: LuvText.bodyRegular),
              const SizedBox(height: 12),
              TextField(
                controller: ansCtrl,
                style: LuvText.bodyRegular,
                decoration: InputDecoration(
                  hintText: '输入暗号解锁...',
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
                final ok = widget.service.openSurpriseBox(box.id, passcode: ansCtrl.text);
                if (ok) Navigator.pop(ctx);
              },
              child: const Text('解锁', style: LuvText.labelBoldWhite),
            ),
          ],
        ),
      );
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
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('写一篇双人日记', style: LuvText.sectionTitle),
                const SizedBox(height: 4),
                const Text('写完会同步保存给对方，并记录今天的日期与心情 (+5 心动值)', style: LuvText.editorialLight),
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
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: sel ? LuvColors.obsidian : LuvColors.silkCream,
                          borderRadius: BorderRadius.circular(14),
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
                    hintText: '日记标题（例如：今天一起去吃了火锅）',
                    hintStyle: LuvText.editorialLight,
                    filled: true,
                    fillColor: LuvColors.silkCream,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _diaryContentCtrl,
                  maxLines: 4,
                  style: LuvText.bodyRegular,
                  decoration: InputDecoration(
                    hintText: '记录今天发生的小事、想说的话或难忘瞬间...',
                    hintStyle: LuvText.editorialLight,
                    filled: true,
                    fillColor: LuvColors.silkCream,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    GestureDetector(
                      onTap: () async {
                        await _pickDiaryPhoto();
                        setSheetState(() {});
                      },
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: LuvColors.warmLinen,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const VectorIcon('image', size: 16, color: Colors.black, fallback: Icons.photo_outlined),
                            const SizedBox(width: 6),
                            Text(
                              _pendingDiaryPhotoBase64 != null ? '已选配图' : '附带照片',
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
                          height: 44,
                          decoration: BoxDecoration(
                            color: LuvColors.obsidian,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          alignment: Alignment.center,
                          child: const Text('保存日记', style: LuvText.labelBoldWhite),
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
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('微信兜底推送 (防漏消息)', style: LuvText.sectionTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '针对鸿蒙/卓易通切后台断连问题：当检测到你的手机已切后台断线时，服务器会自动通过 PushPlus 把对方发来的震动、纸条和日记推送到你的微信。\n\n获取方式：微信搜「PushPlus 推送加」公众号 → 复制你的 Token 粘贴到下面即可（完全免费）。',
              style: LuvText.editorialLight,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pushTokenCtrl,
              style: LuvText.bodyRegular,
              decoration: InputDecoration(
                hintText: '粘贴你的 PushPlus Token',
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
              widget.service.setPushToken(_pushTokenCtrl.text);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: LuvColors.obsidian,
                  content: Text('微信兜底推送已配置成功', style: LuvText.labelBoldWhite),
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
            content: Text('选择图片失败: $e', style: LuvText.labelBoldWhite),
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
          content: Text('写一句话或选一张照片再发送吧', style: LuvText.labelBoldWhite),
        ),
      );
      return;
    }
    widget.service.sendWidgetNote(
      text.isEmpty ? '给你发了一张照片' : text,
      photoBase64: _pendingPhotoBase64,
    );
    _noteCtrl.clear();
    setState(() => _pendingPhotoBase64 = null);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: LuvColors.obsidian,
        content: Text('已同步到对方桌面小组件与主页', style: LuvText.labelBoldWhite),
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 110),
      children: [
        // 1. 高定浪漫封面 + 在一起天数 + 连接胶囊
        ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: Stack(
            children: [
              SizedBox(
                height: 230,
                width: double.infinity,
                child: s.anniversaryPhotoBytes != null
                    ? Image.memory(
                        s.anniversaryPhotoBytes!,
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
                        Colors.black.withValues(alpha: 0.2),
                        Colors.black.withValues(alpha: 0.72),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 16,
                left: 16,
                right: 16,
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: s.roomCode));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            backgroundColor: LuvColors.obsidian,
                            content: Text('房间号已复制，快发给 Ta 吧', style: LuvText.labelBoldWhite),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const VectorIcon('copy', size: 13, color: Colors.white, fallback: Icons.copy),
                            const SizedBox(width: 6),
                            Text(
                              s.isLocalDemoMode
                                  ? '本地体验 · ${s.roomCode}'
                                  : '房间 ${s.roomCode} · ${s.isConnected ? (partner?.online == true ? "${partner!.name}在线" : "等待对方") : "连接中"}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: _pickAnniversaryPhoto,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            VectorIcon(
                              'camera',
                              size: 14,
                              color: Colors.white,
                              fallback: Icons.photo_camera_outlined,
                            ),
                            SizedBox(width: 4),
                            Text('换封面', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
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
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: const VectorIcon(
                          'settings',
                          size: 16,
                          color: Colors.white,
                          fallback: Icons.settings_outlined,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 20,
                right: 20,
                bottom: 20,
                child: GestureDetector(
                  onTap: _pickAnniversary,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('TOGETHER FOR', style: LuvText.editorialLightWhite),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('$days', style: LuvText.displayWhite),
                          const SizedBox(width: 6),
                          const Padding(
                            padding: EdgeInsets.only(bottom: 5),
                            child: Text('天 · 点击设置纪念日', style: LuvText.editorialLightWhite),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${s.userName.isEmpty ? "我" : s.userName} & ${partner?.name ?? "亲爱的Ta"} · 心动值 ${s.nest.lovePoints}',
                        style: LuvText.labelBoldWhite,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. 桌面小组件传纸条 / 传照片
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  VectorIcon('mail', size: 20, color: Colors.black, fallback: Icons.mail_outline),
                  SizedBox(width: 8),
                  Text('桌面传纸条 · 照片', style: LuvText.sectionTitle),
                ],
              ),
              const SizedBox(height: 4),
              const Text('同步推送到对方手机桌面小组件', style: LuvText.editorialLight),
              const SizedBox(height: 14),
              if (widgetData != null) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: LuvColors.champagneBlush,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widgetData.senderName} 的最新留言',
                        style: LuvText.labelBold,
                      ),
                      const SizedBox(height: 4),
                      Text(widgetData.note, style: LuvText.bodyRegular),
                      if (s.widgetPhotoBytes != null) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.memory(
                            s.widgetPhotoBytes!,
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
                  hintText: '写一句此刻想对 Ta 说的话...',
                  hintStyle: LuvText.editorialLight,
                  filled: true,
                  fillColor: LuvColors.silkCream,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(18),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              if (_pendingPhotoBase64 != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const VectorIcon('image', size: 15, color: Colors.black, fallback: Icons.image),
                    const SizedBox(width: 6),
                    const Text('已附加 1 张照片', style: LuvText.labelBold),
                    const Spacer(),
                    GestureDetector(
                      onTap: () => setState(() => _pendingPhotoBase64 = null),
                      child: const Text('移除', style: LuvText.editorialLight),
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
                        color: LuvColors.warmLinen,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Row(
                        children: [
                          VectorIcon('camera', size: 17, color: Colors.black, fallback: Icons.photo_outlined),
                          SizedBox(width: 6),
                          Text('选照片', style: LuvText.labelBold),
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
                          color: LuvColors.obsidian,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            VectorIcon('send', size: 16, color: Colors.white, fallback: Icons.send),
                            SizedBox(width: 6),
                            Text('同步到对方桌面', style: LuvText.labelBoldWhite),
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

        // 3. 远程“想你了”震动
        AtelierCard(
          color: LuvColors.obsidian,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  VectorIcon('sparkles', size: 20, color: Colors.white, fallback: Icons.vibration),
                  SizedBox(width: 8),
                  Text('想你了 · 心跳震动', style: LuvText.sectionTitleWhite),
                ],
              ),
              const SizedBox(height: 4),
              const Text('点击立即让对方手机按特定节奏震动', style: LuvText.editorialLightWhite),
              const SizedBox(height: 12),
              TextField(
                controller: _pokeMsgCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: InputDecoration(
                  hintText: '附带一句悄悄话（可选）...',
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
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 2.9,
                children: [
                  _pokeTile('心跳震动', 'heartbeat', 'heart-pulse', Icons.favorite),
                  _pokeTile('亲亲连震', 'kiss', 'sparkles', Icons.auto_awesome),
                  _pokeTile('抱抱长震', 'hug', 'smile', Icons.mood),
                  _pokeTile('紧急呼唤', 'sos', 'bell-ring', Icons.notifications_active),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4. 心动趋势图表（开源 fl_chart）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('trending-up', size: 20, color: Colors.black, fallback: Icons.show_chart),
                  const SizedBox(width: 8),
                  const Text('心动指数趋势', style: LuvText.sectionTitle),
                  const Spacer(),
                  Text(
                    '总 ${s.nest.lovePoints} · 今日 ${s.nest.dailyLoveEarned}/${RoomService.dailyLoveCap}',
                    style: LuvText.labelBold,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text('每日心动值上限 60 点（总上限 9999），保持仪式感不膨胀', style: LuvText.editorialLight),
              const SizedBox(height: 16),
              SizedBox(
                height: 135,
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
                          color: LuvColors.roseSilk.withValues(alpha: 0.45),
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

        // 5. 今日心情同步 + 情侣心愿清单
        AtelierCard(
          color: LuvColors.champagneBlush,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  VectorIcon('smile', size: 20, color: Colors.black, fallback: Icons.mood),
                  SizedBox(width: 8),
                  Text('今日心情同步', style: LuvText.sectionTitle),
                ],
              ),
              const SizedBox(height: 10),
              if (s.moods.isNotEmpty)
                ...s.moods.values.map(
                  (m) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '${m.name}：${m.mood}${m.note?.isNotEmpty == true ? " · ${m.note}" : ""}',
                      style: LuvText.bodyRegular,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _moods.map((m) {
                  final selected = _selectedMood == m;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedMood = m),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected ? LuvColors.obsidian : Colors.white,
                        borderRadius: BorderRadius.circular(18),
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
                        hintText: '写一句此刻状态...',
                        hintStyle: LuvText.editorialLight,
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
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
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: BoxDecoration(
                        color: LuvColors.obsidian,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: const Text('更新', style: LuvText.labelBoldWhite),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 6. 情侣心愿清单
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  VectorIcon('check-square', size: 20, color: Colors.black, fallback: Icons.checklist),
                  SizedBox(width: 8),
                  Text('情侣心愿清单', style: LuvText.sectionTitle),
                ],
              ),
              const SizedBox(height: 4),
              const Text('每一起完成一个心愿，小窝 +10 心动值', style: LuvText.editorialLight),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _wishCtrl,
                      style: LuvText.bodyRegular,
                      decoration: InputDecoration(
                        hintText: '添加一个共同想做的事...',
                        hintStyle: LuvText.editorialLight,
                        filled: true,
                        fillColor: LuvColors.silkCream,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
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
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: LuvColors.obsidian,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      alignment: Alignment.center,
                      child: const Text('添加', style: LuvText.labelBoldWhite),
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
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          VectorIcon(
                            w.done ? 'check-circle-2' : 'circle',
                            size: 18,
                            color: Colors.black,
                            fallback: w.done ? Icons.check_circle : Icons.radio_button_unchecked,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              w.title,
                              style: TextStyle(
                                color: Colors.black,
                                fontSize: 14,
                                fontWeight: w.done ? FontWeight.w300 : FontWeight.w600,
                                decoration: w.done ? TextDecoration.lineThrough : null,
                              ),
                            ),
                          ),
                          GestureDetector(
                            onTap: () => s.deleteWish(w.id),
                            child: const VectorIcon('trash-2', size: 16, color: Colors.black, fallback: Icons.delete_outline),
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

        // 6.5 双人恋爱日记本（文字 + 照片 + 心情标签）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('book-heart', size: 20, color: Colors.black, fallback: Icons.menu_book_outlined),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('双人恋爱日记 · 回忆本', style: LuvText.sectionTitle)),
                  GestureDetector(
                    onTap: _openDiaryComposer,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: LuvColors.obsidian,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text('写日记', style: LuvText.labelBoldWhite),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text('记录每天的心情、合照与小事，双方永久同步留存', style: LuvText.editorialLight),
              const SizedBox(height: 12),
              if (s.diary.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: LuvColors.silkCream,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text('还没有日记，点右上角「写日记」记下今天吧~', style: LuvText.editorialLight),
                )
              else
                ...s.diary.map(
                  (d) => Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: LuvColors.silkCream,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                              decoration: BoxDecoration(
                                color: LuvColors.champagneBlush,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(d.mood, style: const TextStyle(color: Colors.black, fontSize: 11, fontWeight: FontWeight.w600)),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${d.date} · ${d.authorName}',
                                style: LuvText.editorialLight,
                              ),
                            ),
                            GestureDetector(
                              onTap: () => s.deleteDiaryEntry(d.id),
                              child: const VectorIcon('trash-2', size: 15, color: Colors.black, fallback: Icons.delete_outline),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(d.title, style: LuvText.labelBold),
                        if (d.content.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(d.content, style: LuvText.bodyRegular),
                        ],
                        if (s.diaryPhotoBytes(d.id, d.photoBase64) != null) ...[
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.memory(
                              s.diaryPhotoBytes(d.id, d.photoBase64)!,
                              height: 160,
                              width: double.infinity,
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 6.6 每日一问 · 同步揭晓
        AtelierCard(
          color: LuvColors.champagneBlush,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('help-circle', size: 20, color: Colors.black, fallback: Icons.quiz_outlined),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('每日一问 · 同步揭晓', style: LuvText.sectionTitle)),
                  GestureDetector(
                    onTap: () => s.nextDailyQuestion(),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text('换一题', style: LuvText.labelBold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(s.dailyQuestion.question, style: LuvText.bodyRegular),
              const SizedBox(height: 12),
              Builder(builder: (context) {
                final myAns = s.dailyQuestion.answers[s.userId];
                final partnerEntries = s.dailyQuestion.answers.entries
                    .where((e) => e.key != s.userId)
                    .toList();
                final partnerAns = partnerEntries.isNotEmpty ? partnerEntries.first.value : null;
                final bothAnswered = myAns != null && partnerAns != null;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (myAns == null)
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _dailyAnswerCtrl,
                              style: LuvText.bodyRegular,
                              decoration: InputDecoration(
                                hintText: '写下你的回答，双方都答完同步揭晓...',
                                hintStyle: LuvText.editorialLight,
                                filled: true,
                                fillColor: Colors.white,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  borderSide: BorderSide.none,
                                ),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () {
                              s.answerDailyQuestion(_dailyAnswerCtrl.text);
                              _dailyAnswerCtrl.clear();
                            },
                            child: Container(
                              height: 42,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              decoration: BoxDecoration(
                                color: LuvColors.obsidian,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              alignment: Alignment.center,
                              child: const Text('提交', style: LuvText.labelBoldWhite),
                            ),
                          ),
                        ],
                      )
                    else
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('我的回答：${myAns.answer}', style: LuvText.bodyRegular),
                            const SizedBox(height: 6),
                            if (bothAnswered)
                              Text('${partnerAns.name} 的回答：${partnerAns.answer}', style: LuvText.labelBold)
                            else
                              const Text('对方还未回答，答完后将在这里同步揭晓~', style: LuvText.editorialLight),
                          ],
                        ),
                      ),
                  ],
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 6.7 惊喜盲盒（刮刮卡 / 时光胶囊 / 暗号盒子）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('gift', size: 20, color: Colors.black, fallback: Icons.card_giftcard),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('惊喜盲盒 · 刮刮卡与胶囊', style: LuvText.sectionTitle)),
                  GestureDetector(
                    onTap: _openCreateSurpriseDialog,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: LuvColors.obsidian,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Text('藏惊喜', style: LuvText.labelBoldWhite),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text('支持手指刮刮卡、定时时光胶囊、暗号锁盒子', style: LuvText.editorialLight),
              const SizedBox(height: 12),
              if (s.surpriseBoxes.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: LuvColors.silkCream,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Text('还没有惊喜盲盒，点右上角「藏惊喜」给 Ta 埋一个彩蛋吧~', style: LuvText.editorialLight),
                )
              else
                ...s.surpriseBoxes.map((b) {
                  final kindLabel = b.kind == 'scratch'
                      ? '刮刮卡'
                      : (b.kind == 'capsule' ? '时光胶囊' : '暗号盒子');
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: b.opened ? LuvColors.softSage : LuvColors.champagneBlush,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('$kindLabel · ${b.title}', style: LuvText.labelBold),
                              Text(
                                b.opened ? '已拆开 · 点击回看' : '来自 ${b.senderName} · 点击拆开',
                                style: LuvText.editorialLight,
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () => _openSurpriseBoxModal(b),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: LuvColors.obsidian,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(b.opened ? '查看' : '拆开', style: LuvText.labelBoldWhite),
                          ),
                        ),
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => s.deleteSurpriseBox(b.id),
                          child: const VectorIcon('trash-2', size: 15, color: Colors.black, fallback: Icons.delete_outline),
                        ),
                      ],
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 7. 授权查看对方手机状态 & 同步看对方屏幕
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  VectorIcon('shield-check', size: 20, color: Colors.black, fallback: Icons.verified_user_outlined),
                  SizedBox(width: 8),
                  Text('隐私授权 · 状态与屏幕同步', style: LuvText.sectionTitle),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                '需对方明确点击同意后才可查看，随时可一键撤回或停止',
                style: LuvText.editorialLight,
              ),
              const SizedBox(height: 14),
              if (partnerStatus != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: LuvColors.softSage,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _statusItem('battery-charging', '${partnerStatus.batteryLevel}%',
                          partnerStatus.isCharging ? '充电中' : '未充电', Icons.battery_std),
                      _statusItem('wifi', partnerStatus.networkType, '网络状态', Icons.wifi),
                      _statusItem('smartphone', partnerStatus.isScreenOn ? '使用中' : '已锁屏/黑屏', '使用状态', Icons.smartphone),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              GestureDetector(
                onTap: _openPushTokenDialog,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: s.myPushToken.isNotEmpty ? LuvColors.softSage : LuvColors.champagneBlush,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const VectorIcon('bell-ring', size: 16, color: Colors.black, fallback: Icons.notifications_active_outlined),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.myPushToken.isNotEmpty
                              ? '微信兜底推送已开启（鸿蒙切后台防漏提醒）'
                              : '鸿蒙防漏消息：绑定微信兜底推送（免费）',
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
                        content: Text('请在系统设置中允许 LuvSync 无限制后台运行，锁屏也能稳连收震动', style: LuvText.labelBoldWhite),
                      ),
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: LuvColors.silkCream,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    children: [
                      VectorIcon('battery-charging', size: 16, color: Colors.black, fallback: Icons.battery_saver),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '开启后台防断连（忽略电池优化 · 锁屏收震动必点）',
                          style: LuvText.labelBold,
                        ),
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
                            content: Text('已发送状态查看申请，等待对方同意...', style: LuvText.labelBoldWhite),
                          ),
                        );
                      },
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: LuvColors.obsidian,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            VectorIcon('eye', size: 16, color: Colors.white, fallback: Icons.visibility),
                            SizedBox(width: 6),
                            Text('申请查看状态', style: LuvText.labelBoldWhite),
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
                            content: Text('已撤回对方查看权限', style: LuvText.labelBoldWhite),
                          ),
                        );
                      },
                      child: Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: LuvColors.warmLinen,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: Alignment.center,
                        child: const Text('撤回', style: LuvText.labelBold),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              if (s.isSharingMyScreen)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: LuvColors.champagneBlush,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const VectorIcon('cast', size: 18, color: Colors.black, fallback: Icons.cast_connected),
                      const SizedBox(width: 8),
                      const Expanded(child: Text('正在向对方共享你的屏幕', style: LuvText.labelBold)),
                      GestureDetector(
                        onTap: s.stopScreenShare,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: LuvColors.obsidian,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Text('停止共享', style: LuvText.labelBoldWhite),
                        ),
                      ),
                    ],
                  ),
                )
              else if (s.screenShareSession?.active == true &&
                  s.screenShareSession?.viewerId == s.userId) ...[
                if (s.latestScreenFrameBytes != null) ...[
                  GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => ScreenViewerScreen(service: s)),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        height: 200,
                        width: double.infinity,
                        color: Colors.black,
                        child: Image.memory(
                          s.latestScreenFrameBytes!,
                          gaplessPlayback: true,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => ScreenViewerScreen(service: s)),
                        ),
                        child: Container(
                          height: 46,
                          decoration: BoxDecoration(
                            color: LuvColors.velvetRose,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              VectorIcon('maximize-2', size: 16, color: Colors.white, fallback: Icons.fullscreen),
                              SizedBox(width: 6),
                              Text('全屏观看对方屏幕', style: LuvText.labelBoldWhite),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: s.stopScreenShare,
                      child: Container(
                        height: 46,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: LuvColors.warmLinen,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        alignment: Alignment.center,
                        child: const Text('结束', style: LuvText.labelBold),
                      ),
                    ),
                  ],
                ),
              ] else
                GestureDetector(
                  onTap: () {
                    s.requestPartnerScreen();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: LuvColors.obsidian,
                        content: Text('已发送同步看屏幕申请，等待对方确认...', style: LuvText.labelBoldWhite),
                      ),
                    );
                  },
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: LuvColors.champagneBlush,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        VectorIcon('monitor', size: 17, color: Colors.black, fallback: Icons.screen_share_outlined),
                        SizedBox(width: 8),
                        Text('申请同步看对方屏幕', style: LuvText.labelBold),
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

  Widget _pokeTile(String label, String pattern, String iconName, IconData fb) {
    return GestureDetector(
      onTap: () {
        NativeBridge.vibratePattern(pattern);
        widget.service.sendPoke(pattern, message: _pokeMsgCtrl.text.trim());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: LuvColors.obsidian,
            content: Text('已发送「$label」给对方', style: LuvText.labelBoldWhite),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: LuvColors.charcoalCard,
          borderRadius: BorderRadius.circular(16),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            VectorIcon(iconName, size: 17, color: Colors.white, fallback: fb),
            const SizedBox(width: 8),
            Text(label, style: LuvText.labelBoldWhite),
          ],
        ),
      ),
    );
  }

  Widget _statusItem(String iconName, String value, String label, IconData fb) {
    return Column(
      children: [
        VectorIcon(iconName, size: 20, color: Colors.black, fallback: fb),
        const SizedBox(height: 4),
        Text(value, style: LuvText.labelBold),
        Text(label, style: LuvText.editorialLight),
      ],
    );
  }
}

class _ScratchPainter extends CustomPainter {
  final List<Offset> points;
  _ScratchPainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xFFD6D3CD);
    canvas.drawRect(Offset.zero & size, bgPaint);

    final textPainter = TextPainter(
      text: const TextSpan(
        text: '用手指刮开惊喜',
        style: TextStyle(
          color: Color(0xFF555555),
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    textPainter.paint(
      canvas,
      Offset(
        (size.width - textPainter.width) / 2,
        (size.height - textPainter.height) / 2,
      ),
    );

    final clearPaint = Paint()
      ..color = LuvColors.champagneBlush.withValues(alpha: 0.92)
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.round;

    for (final p in points) {
      canvas.drawCircle(p, 12, clearPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScratchPainter oldDelegate) => true;
}
