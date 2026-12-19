import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/pairing_screen.dart';
import 'screens/phone_home_screen.dart';
import 'services/room_service.dart';
import 'theme/luv_theme.dart';
import 'widgets/vector_icon.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // 全屏沉浸式：隐藏系统状态栏，呈现完整可爱小手机界面
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(const LuvSyncApp());
}

class LuvSyncApp extends StatefulWidget {
  const LuvSyncApp({super.key});

  @override
  State<LuvSyncApp> createState() => _LuvSyncAppState();
}

class _LuvSyncAppState extends State<LuvSyncApp> {
  final RoomService _service = RoomService();
  final ValueNotifier<bool> _pairedNotifier = ValueNotifier<bool>(false);
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _service.addListener(_syncPairedState);
    _init();
  }

  void _syncPairedState() {
    final paired = _service.isPaired;
    if (_pairedNotifier.value != paired) {
      _pairedNotifier.value = paired;
    }
  }

  Future<void> _init() async {
    await _service.loadSavedConfig();
    _syncPairedState();
    if (_service.serverUrl.isNotEmpty &&
        _service.roomCode.isNotEmpty &&
        !_service.isLocalDemoMode) {
      _service.connect();
    }
    if (mounted) {
      setState(() {
        _initialized = true;
      });
    }
  }

  @override
  void dispose() {
    _service.removeListener(_syncPairedState);
    _pairedNotifier.dispose();
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '猫猫狐狐的小窝',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const NoScrollbarBehavior(),
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: LuvColors.silkCream,
        colorScheme: const ColorScheme.light(
          primary: LuvColors.obsidian,
          onPrimary: Colors.white,
          secondary: LuvColors.velvetRose,
          onSecondary: Colors.white,
          surface: Colors.white,
          onSurface: Colors.black,
        ),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(color: Colors.black),
          bodyMedium: TextStyle(color: Colors.black),
          bodySmall: TextStyle(color: Colors.black),
          titleLarge: TextStyle(color: Colors.black),
          titleMedium: TextStyle(color: Colors.black),
          labelLarge: TextStyle(color: Colors.black),
        ),
      ),
      home: !_initialized
          ? const Scaffold(
              backgroundColor: LuvColors.silkCream,
              body: Center(
                child: CircularProgressIndicator(color: LuvColors.velvetRose),
              ),
            )
          : ValueListenableBuilder<bool>(
              valueListenable: _pairedNotifier,
              builder: (context, paired, _) {
                if (!paired) {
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

class _MainShellState extends State<MainShell> with WidgetsBindingObserver {
  bool _showingDialog = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.service.addListener(_handleEvents);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.service.removeListener(_handleEvents);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    widget.service.onAppLifecycleChanged(state == AppLifecycleState.resumed);
  }

  String _pokeTitle(String pattern) {
    switch (pattern) {
      case 'heartbeat':
        return '发来了「心跳震震」';
      case 'kiss':
        return '发来了「亲亲连震」';
      case 'hug':
        return '发来了「抱抱长震」';
      case 'sos':
        return '呼唤你「快看手机」';
      default:
        return '发来了「心动震动」';
    }
  }

  void _handleEvents() {
    if (!mounted) return;

    final req = widget.service.pendingStatusRequest;
    if (req != null && !_showingDialog) {
      _showingDialog = true;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: LuvColors.silkCream,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          title: const Text('对方想看看你的电量', style: LuvText.sectionTitle),
          content: Text(
            '${req.requesterName} 申请查看你当前的手机状态（电量、充电、网络、亮屏），要同意吗？\n\n本次 60 分钟，随时可关闭。',
            style: LuvText.bodyRegular,
          ),
          actions: [
            TextButton(
              onPressed: () {
                widget.service.respondToStatusRequest(granted: false);
                Navigator.pop(ctx);
              },
              child: const Text('暂不同意', style: LuvText.labelBold),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: LuvColors.obsidian,
                shape: const StadiumBorder(),
              ),
              onPressed: () {
                widget.service
                    .respondToStatusRequest(granted: true, durationMinutes: 60);
                Navigator.pop(ctx);
              },
              child: const Text('同意 (1小时)', style: LuvText.labelBoldWhite),
            ),
          ],
        ),
      ).whenComplete(() => _showingDialog = false);
    }

    final screenReq = widget.service.pendingScreenRequest;
    if (screenReq != null && !_showingDialog) {
      _showingDialog = true;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          backgroundColor: LuvColors.silkCream,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          title: const Text('屏幕共享申请', style: LuvText.sectionTitle),
          content: Text(
            '${screenReq.requesterName} 想一起看看你的屏幕，同意吗？\n\n点同意后系统会弹出确认框，最长 15 分钟，随时可以停止。',
            style: LuvText.bodyRegular,
          ),
          actions: [
            TextButton(
              onPressed: () {
                widget.service.respondToScreenRequest(granted: false);
                Navigator.pop(ctx);
              },
              child: const Text('暂不同意', style: LuvText.labelBold),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: LuvColors.velvetRose,
                shape: const StadiumBorder(),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                widget.service
                    .respondToScreenRequest(granted: true, durationMinutes: 15);
              },
              child: const Text('同意共享', style: LuvText.labelBoldWhite),
            ),
          ],
        ),
      ).whenComplete(() => _showingDialog = false);
    }

    final poke = widget.service.latestIncomingPoke;
    if (poke != null && !_showingDialog) {
      _showingDialog = true;
      widget.service.clearLatestPoke();
      final msg =
          poke.message?.isNotEmpty == true ? '\n\n悄悄话：「${poke.message}」' : '';
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: LuvColors.silkCream,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
          title: Row(
            children: [
              const VectorIcon('heart-pulse',
                  size: 22,
                  color: LuvColors.velvetRose,
                  fallback: Icons.favorite),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${poke.senderName} ${_pokeTitle(poke.pattern)}',
                  style: LuvText.sectionTitle,
                ),
              ),
            ],
          ),
          content: Text(
            '你的小手机刚刚收到专属震动提醒$msg',
            style: LuvText.bodyRegular,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('知道啦', style: LuvText.labelBold),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: LuvColors.velvetRose,
                shape: const StadiumBorder(),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                widget.service.sendPoke('kiss', message: '回亲一口~');
              },
              child: const Text('回亲一口', style: LuvText.labelBoldWhite),
            ),
          ],
        ),
      ).whenComplete(() => _showingDialog = false);
    }

    final err = widget.service.lastError;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: LuvColors.obsidian,
          behavior: SnackBarBehavior.floating,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          content: Text(err, style: LuvText.labelBoldWhite),
          duration: const Duration(seconds: 3),
        ),
      );
      widget.service.clearError();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LuvColors.silkCream,
      body: ListenableBuilder(
        listenable: widget.service,
        builder: (context, _) => PhoneHomeScreen(service: widget.service),
      ),
    );
  }
}
