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
  String? _pendingPhotoBase64;
  String _selectedMood = '想你';

  static const _moods = ['开心', '想你', '犯困', '忙碌', '委屈', '元气满满'];
  static const _heroPhoto =
      'https://images.unsplash.com/photo-1516589178581-6cd7833ae3b2?w=900&q=80';

  @override
  void dispose() {
    _noteCtrl.dispose();
    _pokeMsgCtrl.dispose();
    _moodNoteCtrl.dispose();
    _wishCtrl.dispose();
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
                child: s.anniversaryPhotoBase64 != null &&
                        s.anniversaryPhotoBase64!.isNotEmpty
                    ? Image.memory(
                        base64Decode(s.anniversaryPhotoBase64!),
                        fit: BoxFit.cover,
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
                      if (widgetData.photoBase64 != null && widgetData.photoBase64!.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.memory(
                            base64Decode(widgetData.photoBase64!),
                            height: 165,
                            width: double.infinity,
                            fit: BoxFit.cover,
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
