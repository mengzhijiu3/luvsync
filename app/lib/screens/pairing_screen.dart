import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/room_service.dart';
import '../theme/luv_theme.dart';
import '../widgets/vector_icon.dart';

class PairingScreen extends StatefulWidget {
  final RoomService service;
  const PairingScreen({super.key, required this.service});

  @override
  State<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends State<PairingScreen> {
  final _serverCtrl = TextEditingController();
  final _roomCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _deviceCtrl = TextEditingController(text: '我的手机');
  bool _loading = false;
  String? _error;

  static const _heroPhoto =
      'https://images.unsplash.com/photo-1518199266791-5375a83190b7?w=900&q=80';

  @override
  void initState() {
    super.initState();
    _serverCtrl.text =
        widget.service.serverUrl == 'local://demo' ? '' : widget.service.serverUrl;
    _roomCtrl.text =
        widget.service.roomCode == 'DEMO88' ? '' : widget.service.roomCode;
    _nameCtrl.text = widget.service.userName;
  }

  @override
  void dispose() {
    _serverCtrl.dispose();
    _roomCtrl.dispose();
    _nameCtrl.dispose();
    _deviceCtrl.dispose();
    super.dispose();
  }

  Future<void> _createAndJoin() async {
    final server = _serverCtrl.text.trim();
    if (server.isEmpty) {
      setState(() => _error = '请先填写后端服务器地址，或点下方「先本地体验」');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final code = await widget.service.createRoom(server);
      _roomCtrl.text = code;
      await widget.service.saveConfig(
        server: server,
        code: code,
        name: _nameCtrl.text.trim().isEmpty ? '小夏' : _nameCtrl.text.trim(),
        device: _deviceCtrl.text.trim(),
      );
      await widget.service.connect();
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _joinRoom() async {
    final server = _serverCtrl.text.trim();
    final code = _roomCtrl.text.trim().toUpperCase();
    if (server.isEmpty) {
      setState(() => _error = '请先填写后端服务器地址');
      return;
    }
    if (code.length < 4) {
      setState(() => _error = '请输入正确的 6 位情侣房间号');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.service.saveConfig(
        server: server,
        code: code,
        name: _nameCtrl.text.trim().isEmpty ? 'Ta' : _nameCtrl.text.trim(),
        device: _deviceCtrl.text.trim(),
      );
      await widget.service.connect();
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _enterDemo() async {
    await widget.service.enterLocalDemoMode(
      name: _nameCtrl.text.trim().isEmpty ? '小夏' : _nameCtrl.text.trim(),
    );
  }

  InputDecoration _minimalField(String label, String hint, String iconName, IconData fb) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.w600, fontSize: 13),
      hintStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.w300, fontSize: 13),
      filled: true,
      fillColor: LuvColors.silkCream,
      prefixIcon: Padding(
        padding: const EdgeInsets.all(14),
        child: VectorIcon(iconName, size: 18, color: Colors.black, fallback: fb),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LuvColors.silkCream,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 28, 20, 36),
        children: [
          // 顶部浪漫视觉封面
          ClipRRect(
            borderRadius: BorderRadius.circular(32),
            child: Stack(
              children: [
                SizedBox(
                  height: 220,
                  width: double.infinity,
                  child: CachedNetworkImage(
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
                          Colors.black.withValues(alpha: 0.12),
                          Colors.black.withValues(alpha: 0.65),
                        ],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 22,
                  right: 22,
                  bottom: 22,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          VectorIcon('heart', size: 22, color: Colors.white, fallback: Icons.favorite),
                          SizedBox(width: 8),
                          Text('LUVSYNC ATELIER', style: LuvText.labelBoldWhite),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text('只属于你们两人的\n私密互动空间', style: LuvText.displayWhite),
                      const SizedBox(height: 6),
                      const Text(
                        '桌面传纸条 · 心动震动 · 双人画板 · 小窝养成 · 同屏影院',
                        style: LuvText.editorialLightWhite,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          AtelierCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('开启双人连线', style: LuvText.sectionTitle),
                const SizedBox(height: 4),
                const Text(
                  '填写云端地址即可跨手机实时同步，也可先本地体验全部功能',
                  style: LuvText.editorialLight,
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _serverCtrl,
                  style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w500),
                  decoration: _minimalField(
                    '后端服务器地址',
                    '例如 https://xxx.hzh.sealos.run',
                    'cloud',
                    Icons.cloud_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w500),
                  decoration: _minimalField(
                    '你的昵称',
                    '例如：小夏 / 宝宝',
                    'user',
                    Icons.person_outline,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _deviceCtrl,
                  style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w500),
                  decoration: _minimalField(
                    '设备备注',
                    '例如：鸿蒙 / iQOO / iPhone',
                    'smartphone',
                    Icons.smartphone_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _roomCtrl,
                  textCapitalization: TextCapitalization.characters,
                  style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700),
                  decoration: _minimalField(
                    '情侣房间号（加入已有房间时填写）',
                    '6 位邀请码，如 LUV888',
                    'key-round',
                    Icons.key_outlined,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: LuvColors.obsidian,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(_error!, style: LuvText.labelBoldWhite),
                  ),
                ],
                const SizedBox(height: 20),
                GestureDetector(
                  onTap: _loading ? null : _createAndJoin,
                  child: Container(
                    height: 54,
                    decoration: BoxDecoration(
                      color: LuvColors.obsidian,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const VectorIcon('sparkles', size: 18, color: Colors.white, fallback: Icons.auto_awesome),
                        const SizedBox(width: 8),
                        Text(
                          _loading ? '正在连接...' : '我是第一位：创建新情侣房间',
                          style: LuvText.labelBoldWhite,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: _loading ? null : _joinRoom,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: LuvColors.champagneBlush,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        VectorIcon('log-in', size: 18, color: Colors.black, fallback: Icons.login),
                        SizedBox(width: 8),
                        Text('我有房间号：直接加入', style: LuvText.labelBold),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: _loading ? null : _enterDemo,
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      color: LuvColors.warmLinen,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        VectorIcon('compass', size: 17, color: Colors.black, fallback: Icons.explore_outlined),
                        SizedBox(width: 8),
                        Text('先免服务器体验全部功能', style: LuvText.labelBold),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
