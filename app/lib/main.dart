import 'package:flutter/material.dart';

import 'screens/draw_screen.dart';
import 'screens/home_screen.dart';
import 'screens/nest_screen.dart';
import 'screens/pairing_screen.dart';
import 'screens/play_screen.dart';
import 'services/room_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const LuvSyncApp());
}

class LuvSyncApp extends StatefulWidget {
  const LuvSyncApp({super.key});

  @override
  State<LuvSyncApp> createState() => _LuvSyncAppState();
}

class _LuvSyncAppState extends State<LuvSyncApp> {
  final RoomService _service = RoomService();
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _service.loadSavedConfig();
    if (_service.serverUrl.isNotEmpty && _service.roomCode.isNotEmpty) {
      _service.connect();
    }
    setState(() {
      _initialized = true;
    });
  }

  @override
  void dispose() {
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LuvSync 情侣空间',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFFFF5C8A),
        scaffoldBackgroundColor: const Color(0xFFFFF8FA),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: Colors.pink.shade50),
          ),
        ),
      ),
      home: !_initialized
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : ListenableBuilder(
              listenable: _service,
              builder: (context, _) {
                if (_service.serverUrl.isEmpty || _service.roomCode.isEmpty) {
                  return PairingScreen(service: _service);
                }
                return MainShell(service: _service);
              },
            ),
    );
  }
}

class MainShell extends StatefulWidget {
  final RoomService service;
  const MainShell({super.key, required this.service});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;
  bool _showingDialog = false;

  @override
  void initState() {
    super.initState();
    widget.service.addListener(_handleEvents);
  }

  @override
  void dispose() {
    widget.service.removeListener(_handleEvents);
    super.dispose();
  }

  void _handleEvents() {
    if (!mounted) return;

    // 1. 收到对方的“查看手机状态”申请
    final req = widget.service.pendingStatusRequest;
    if (req != null && !_showingDialog) {
      _showingDialog = true;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('手机状态查看申请'),
          content: Text(
            '${req.requesterName} 申请查看你当前的手机状态（电量、充电状态、网络类型），是否同意？\n\n你可以选择仅授权 60 分钟，且随时可以撤回。',
          ),
          actions: [
            TextButton(
              onPressed: () {
                widget.service.respondToStatusRequest(granted: false);
                Navigator.pop(ctx);
              },
              child: const Text('暂不同意'),
            ),
            FilledButton(
              onPressed: () {
                widget.service.respondToStatusRequest(granted: true, durationMinutes: 60);
                Navigator.pop(ctx);
              },
              child: const Text('同意 (1小时)'),
            ),
          ],
        ),
      ).whenComplete(() => _showingDialog = false);
    }

    // 1.5 收到对方的“同步看屏幕”申请
    final screenReq = widget.service.pendingScreenRequest;
    if (screenReq != null && !_showingDialog) {
      _showingDialog = true;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          title: const Text('屏幕同步共享申请'),
          content: Text(
            '${screenReq.requesterName} 申请同步观看你当前的手机屏幕，是否同意？\n\n点“同意”后系统会弹出录屏确认框，本次授权最长 15 分钟，你可随时在通知栏或 App 内一键停止。',
          ),
          actions: [
            TextButton(
              onPressed: () {
                widget.service.respondToScreenRequest(granted: false);
                Navigator.pop(ctx);
              },
              child: const Text('暂不同意'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                widget.service.respondToScreenRequest(granted: true, durationMinutes: 15);
              },
              child: const Text('同意共享 (15分钟)'),
            ),
          ],
        ),
      ).whenComplete(() => _showingDialog = false);
    }

    // 2. 收到对方的“想你了”震动提示
    final poke = widget.service.latestIncomingPoke;
    if (poke != null) {
      final msg = poke.message?.isNotEmpty == true ? '「${poke.message}」' : '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFFFF4D6D),
          behavior: SnackBarBehavior.floating,
          content: Text('💓 ${poke.senderName} 戳了戳你 $msg'),
          duration: const Duration(seconds: 3),
        ),
      );
      widget.service.clearLatestPoke();
    }

    // 3. 错误/状态提示
    final err = widget.service.lastError;
    if (err != null && widget.service.isConnected) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), duration: const Duration(seconds: 3)),
      );
      widget.service.clearError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(service: widget.service),
      DrawScreen(service: widget.service),
      NestScreen(service: widget.service),
      PlayScreen(service: widget.service),
    ];

    return Scaffold(
      body: SafeArea(child: pages[_tabIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: '心动'),
          NavigationDestination(icon: Icon(Icons.brush_outlined), selectedIcon: Icon(Icons.brush), label: '画板'),
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: '小窝'),
          NavigationDestination(icon: Icon(Icons.sports_esports_outlined), selectedIcon: Icon(Icons.sports_esports), label: '同屏'),
        ],
      ),
    );
  }
}
