import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../services/native_bridge.dart';
import '../services/room_service.dart';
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
  String? _pendingPhotoBase64;
  String _selectedMood = '想你';

  static const _moods = ['开心', '想你', '犯困', '忙碌', '委屈', '元气满满'];

  @override
  void dispose() {
    _noteCtrl.dispose();
    _pokeMsgCtrl.dispose();
    _moodNoteCtrl.dispose();
    super.dispose();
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
          SnackBar(content: Text('选择图片失败: $e')),
        );
      }
    }
  }

  void _sendNoteAndPhoto() {
    final text = _noteCtrl.text.trim();
    if (text.isEmpty && _pendingPhotoBase64 == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('写一句话或选一张照片再发送吧')),
      );
      return;
    }
    widget.service.sendWidgetNote(
      text.isEmpty ? '给你发了一张照片 📸' : text,
      photoBase64: _pendingPhotoBase64,
    );
    _noteCtrl.clear();
    setState(() => _pendingPhotoBase64 = null);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已发送到对方桌面小组件和主页 💌')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    final partner = s.partner;
    final partnerStatus = s.partnerPhoneStatus;
    final widgetData = s.widgetNote;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // 顶部状态栏
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: s.isConnected ? Colors.pink.shade50 : Colors.grey.shade200,
                  child: Icon(
                    Icons.favorite,
                    color: s.isConnected ? const Color(0xFFFF4D6D) : Colors.grey,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '房间 ${s.roomCode}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: s.roomCode));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('房间号已复制，快发给 Ta 吧')),
                              );
                            },
                            child: const Icon(Icons.copy, size: 15, color: Colors.grey),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.isConnected
                            ? (partner == null
                                ? '已连接，等待对方加入房间...'
                                : '${partner.name} (${partner.device}) · ${partner.online ? "在线" : "离线"}')
                            : (s.isConnecting ? '正在连接服务器...' : '未连接（点击右侧重连）'),
                        style: TextStyle(
                          fontSize: 12,
                          color: partner?.online == true ? Colors.green.shade700 : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: '切换房间/服务器',
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => PairingScreen(service: s)),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 1. 桌面传纸条 / 传照片
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.sticky_note_2_outlined, color: Color(0xFFFF4D6D)),
                    SizedBox(width: 8),
                    Text('桌面小组件 · 传纸条 / 照片', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 10),
                if (widgetData != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF0F3),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widgetData.senderName} 的最新留言：',
                          style: TextStyle(fontSize: 12, color: Colors.pink.shade700),
                        ),
                        const SizedBox(height: 4),
                        Text(widgetData.note, style: const TextStyle(fontSize: 15)),
                        if (widgetData.photoBase64 != null && widgetData.photoBase64!.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.memory(
                              base64Decode(widgetData.photoBase64!),
                              height: 160,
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
                  decoration: const InputDecoration(
                    hintText: '写一句想显示在对方桌面小组件上的话...',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_pendingPhotoBase64 != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.image, size: 16, color: Colors.green),
                      const SizedBox(width: 4),
                      const Text('已选择 1 张照片', style: TextStyle(fontSize: 12, color: Colors.green)),
                      const Spacer(),
                      TextButton(
                        onPressed: () => setState(() => _pendingPhotoBase64 = null),
                        child: const Text('移除'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _pickPhoto,
                      icon: const Icon(Icons.photo_outlined),
                      label: const Text('选照片'),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _sendNoteAndPhoto,
                        icon: const Icon(Icons.send),
                        label: const Text('同步到对方桌面'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. 远程“想你了”自定义震动
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.vibration, color: Color(0xFFFF4D6D)),
                    SizedBox(width: 8),
                    Text('想你了 · 远程心跳震动', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _pokeMsgCtrl,
                  decoration: const InputDecoration(
                    hintText: '附带一句悄悄话（可选），如：快看手机~',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _pokeButton('💓 心跳震动', 'heartbeat'),
                    _pokeButton('💋 亲亲连震', 'kiss'),
                    _pokeButton('🫂 抱抱长震', 'hug'),
                    _pokeButton('🆘 紧急呼唤', 'sos'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 3. 心情同步
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.mood, color: Color(0xFFFF4D6D)),
                    SizedBox(width: 8),
                    Text('今日心情同步', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 10),
                if (s.moods.isNotEmpty)
                  ...s.moods.values.map(
                    (m) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '• ${m.name}：${m.mood}${m.note?.isNotEmpty == true ? "（${m.note}）" : ""}',
                        style: const TextStyle(fontSize: 14),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: _moods
                      .map(
                        (m) => ChoiceChip(
                          label: Text(m),
                          selected: _selectedMood == m,
                          onSelected: (_) => setState(() => _selectedMood = m),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _moodNoteCtrl,
                        decoration: const InputDecoration(
                          hintText: '补充一句状态...',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () {
                        s.updateMood(_selectedMood, note: _moodNoteCtrl.text.trim());
                        _moodNoteCtrl.clear();
                      },
                      child: const Text('更新'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 4. 授权查看对方手机状态
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.phonelink_lock, color: Color(0xFFFF4D6D)),
                    SizedBox(width: 8),
                    Text('申请查看对方手机状态', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '需对方在弹窗中点“同意”后才可查看电量、充电和网络状态，对方可随时撤回。',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 12),
                if (partnerStatus != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _statusBadge(Icons.battery_charging_full, '${partnerStatus.batteryLevel}%',
                            partnerStatus.isCharging ? '充电中' : '未充电'),
                        _statusBadge(Icons.wifi, partnerStatus.networkType, '网络状态'),
                        _statusBadge(Icons.screen_lock_portrait, partnerStatus.isScreenOn ? '活跃' : '熄屏', '使用中'),
                      ],
                    ),
                  )
                else
                  const Text('当前未获得查看权限，点击下方按钮向对方发起申请。', style: TextStyle(fontSize: 13)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          s.requestPartnerStatus();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已发送查看申请，等待对方确认...')),
                          );
                        },
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('申请查看对方状态'),
                      ),
                    ),
                    if (partner != null) ...[
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () {
                          s.revokePartnerStatus(partner.userId);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('已撤回对方对我的查看权限')),
                          );
                        },
                        child: const Text('撤回授权'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 5. 申请同步看对方屏幕
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.screen_share_outlined, color: Color(0xFFFF4D6D)),
                    SizedBox(width: 8),
                    Text('申请同步看对方屏幕', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '需对方点“同意共享”并确认系统录屏弹窗后才会传输画面，随时可一键停止。',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 12),
                if (s.isSharingMyScreen) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.pink.shade50,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.cast_connected, color: Color(0xFFFF4D6D)),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text('正在向对方共享你的手机屏幕...', style: TextStyle(fontWeight: FontWeight.w500)),
                        ),
                        FilledButton.tonal(
                          onPressed: s.stopScreenShare,
                          child: const Text('停止共享'),
                        ),
                      ],
                    ),
                  ),
                ] else if (s.screenShareSession?.active == true &&
                    s.screenShareSession?.viewerId == s.userId) ...[
                  if (s.latestScreenFrameBytes != null) ...[
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => ScreenViewerScreen(service: s)),
                        );
                      },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          color: Colors.black,
                          height: 220,
                          width: double.infinity,
                          child: Image.memory(
                            s.latestScreenFrameBytes!,
                            gaplessPlayback: true,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ] else
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: Text('对方已同意共享，正在等待第一帧画面...', style: TextStyle(fontSize: 13)),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => ScreenViewerScreen(service: s)),
                            );
                          },
                          icon: const Icon(Icons.fullscreen),
                          label: const Text('全屏观看 (支持缩放)'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: s.stopScreenShare,
                        child: const Text('结束'),
                      ),
                    ],
                  ),
                ] else ...[
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        s.requestPartnerScreen();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('已发送看屏幕申请，等待对方同意...')),
                        );
                      },
                      icon: const Icon(Icons.live_tv_outlined),
                      label: const Text('申请同步看对方屏幕'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _pokeButton(String label, String pattern) {
    return FilledButton.tonal(
      onPressed: () {
        NativeBridge.vibratePattern(pattern);
        widget.service.sendPoke(pattern, message: _pokeMsgCtrl.text.trim());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已发送「$label」给对方 💓')),
        );
      },
      child: Text(label),
    );
  }

  Widget _statusBadge(IconData icon, String value, String label) {
    return Column(
      children: [
        Icon(icon, color: Colors.green.shade700),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
      ],
    );
  }
}
