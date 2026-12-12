import 'package:flutter/material.dart';
import '../services/room_service.dart';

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

  @override
  void initState() {
    super.initState();
    _serverCtrl.text = widget.service.serverUrl;
    _roomCtrl.text = widget.service.roomCode;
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
      setState(() => _error = '请先填写后端服务器地址（部署 Cloudflare 后获得）');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              const Icon(Icons.favorite_rounded, size: 64, color: Color(0xFFFF4D6D)),
              const SizedBox(height: 12),
              const Text(
                'LuvSync 情侣专属空间',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                '一人创建房间，另一人输入 6 位邀请码即可随时远程互动',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
              ),
              const SizedBox(height: 28),
              TextField(
                controller: _serverCtrl,
                decoration: const InputDecoration(
                  labelText: '后端服务器地址',
                  hintText: '例如 https://luvsync-backend.你的名字.workers.dev',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.cloud_outlined),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: '你的昵称',
                  hintText: '例如：宝宝 / 小夏',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _deviceCtrl,
                decoration: const InputDecoration(
                  labelText: '设备备注（方便对方识别）',
                  hintText: '例如：鸿蒙 / iQOO / iPhone',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.smartphone_outlined),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _roomCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: '情侣房间号（加入已有房间时填写）',
                  hintText: '6 位字母数字，如 LUV888',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.key_outlined),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _loading ? null : _createAndJoin,
                icon: const Icon(Icons.add_circle_outline),
                label: Text(_loading ? '正在连接...' : '我是第一位：创建新情侣房间'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _loading ? null : _joinRoom,
                icon: const Icon(Icons.login),
                label: const Text('我有房间号：直接加入'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
