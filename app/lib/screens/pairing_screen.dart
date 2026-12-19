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
      setState(() => _error = '先填一下服务器地址，或者点下面「先本地体验」逛逛呀');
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
        name: _nameCtrl.text.trim().isEmpty ? '宝宝' : _nameCtrl.text.trim(),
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
      setState(() => _error = '先填一下服务器地址哦');
      return;
    }
    if (code.length < 4) {
      setState(() => _error = '请输入 6 位房间邀请码');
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
        name: _nameCtrl.text.trim().isEmpty ? '宝宝' : _nameCtrl.text.trim(),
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
      name: _nameCtrl.text.trim().isEmpty ? '宝宝' : _nameCtrl.text.trim(),
    );
  }

  InputDecoration _minimalField(String label, String hint, String iconName, IconData fb) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: Colors.black, fontWeight: FontWeight.w600, fontSize: 12.5),
      hintStyle: TextStyle(color: Colors.black.withValues(alpha: 0.45), fontSize: 13),
      filled: true,
      fillColor: LuvColors.silkCream,
      prefixIcon: Padding(
        padding: const EdgeInsets.all(14),
        child: VectorIcon(iconName, size: 18, color: LuvColors.velvetRose, fallback: fb),
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: LuvColors.softBorder, width: 1.1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: LuvColors.softBorder, width: 1.1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(20),
        borderSide: const BorderSide(color: LuvColors.velvetRose, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    final preset = findWallpaperPreset(s.wallpaperPreset);
    final wallBytes = s.wallpaperBytes;
    final isDarkWall = wallBytes == null && preset.id == 'cocoa';
    return Scaffold(
      backgroundColor: preset.colors.first,
      body: Stack(
        children: [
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
                        bloomA: preset.id == 'cocoa' ? const Color(0xFF7D5465) : Colors.white,
                        bloomB: preset.id == 'cocoa' ? const Color(0xFF534561) : preset.accent.withValues(alpha: 0.35),
                      ),
                    ),
                  ),
          ),
          if (wallBytes != null)
            Positioned.fill(
              child: Container(
                color: Colors.white.withValues(alpha: 0.28),
              ),
            ),
          ListenableBuilder(
            listenable: s,
            builder: (context, _) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 36),
              children: [
                if (isDarkWall)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      '猫猫狐狐的小窝 · 可爱小手机',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                // 可爱手账风欢迎拍立得头图（顶部带半透明和纸胶带）
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    PolaroidFrame(
                      angle: -0.012,
                      caption: '猫猫狐狐的小角落 · 传纸条 / 摸猫猫 / 一起画画',
                      child: Stack(
                        children: [
                          SizedBox(
                            height: 206,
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
                                    Colors.black.withValues(alpha: 0.04),
                                    Colors.black.withValues(alpha: 0.56),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 14,
                            top: 14,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.9),
                                borderRadius: BorderRadius.circular(99),
                                border: Border.all(color: Colors.white, width: 1),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  VectorIcon('heart', size: 12, color: LuvColors.velvetRose, fallback: Icons.favorite),
                                  SizedBox(width: 4),
                                  Text('欢迎回家', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.black)),
                                ],
                              ),
                            ),
                          ),
                          const Positioned(
                            left: 18,
                            right: 18,
                            bottom: 16,
                            child: Text('猫猫狐狐的小窝', style: LuvText.displayWhite),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: -10,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Transform.rotate(
                          angle: -0.04,
                          child: Container(
                            width: 78,
                            height: 20,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFD8DE).withValues(alpha: 0.78),
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.55),
                                width: 0.8,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
          const SizedBox(height: 22),

          AtelierCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Text('一起连上线吧', style: LuvText.sectionTitle),
                    const Spacer(),
                    const StickerTag(text: '专属钥匙', color: LuvColors.champagneBlush),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('填好地址就能跨手机实时同步，也可以先自己进去逛逛', style: LuvText.editorialLight),
                const SizedBox(height: 16),
                TextField(
                  controller: _serverCtrl,
                  style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w500),
                  decoration: _minimalField(
                    '小窝地址（服务器）',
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
                    '怎么称呼你',
                    '宝宝',
                    'smile',
                    Icons.sentiment_satisfied_outlined,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _deviceCtrl,
                  style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w500),
                  decoration: _minimalField(
                    '手机小备注',
                    '例如：我的手机',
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
                    '房间暗号（加入对方时填）',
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
                      color: LuvColors.champagneBlush,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(_error!, style: LuvText.labelBold),
                  ),
                ],
                const SizedBox(height: 20),
                GestureDetector(
                  onTap: _loading ? null : _createAndJoin,
                  child: Container(
                    height: 52,
                    decoration: BoxDecoration(
                      color: LuvColors.velvetRose,
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const VectorIcon('sparkles', size: 17, color: Colors.white, fallback: Icons.auto_awesome),
                        const SizedBox(width: 8),
                        Text(
                          _loading ? '正在开门...' : '新建我们的小窝',
                          style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: _loading ? null : _joinRoom,
                  child: Container(
                    height: 50,
                    decoration: BoxDecoration(
                      color: LuvColors.obsidian,
                      borderRadius: BorderRadius.circular(25),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        VectorIcon('log-in', size: 17, color: Colors.white, fallback: Icons.login),
                        SizedBox(width: 8),
                        Text('我有暗号 · 直接进屋', style: TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: _loading ? null : _enterDemo,
                  child: Container(
                    height: 44,
                    decoration: BoxDecoration(
                      color: LuvColors.warmLinen,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        VectorIcon('compass', size: 16, color: Colors.black, fallback: Icons.explore_outlined),
                        SizedBox(width: 6),
                        Text('先免连线体验一下', style: LuvText.labelBold),
                      ],
                    ),
                  ),
                ),
              ],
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
