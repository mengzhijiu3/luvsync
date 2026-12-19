import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'screens/draw_screen.dart';
import 'screens/home_screen.dart';
import 'screens/nest_screen.dart';
import 'screens/pairing_screen.dart';
import 'screens/play_screen.dart';
import 'services/room_service.dart';
import 'theme/luv_theme.dart';
import 'widgets/vector_icon.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // 全屏沉浸式：隐藏系统状态栏（时间、电量、信号等）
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
      title: 'LuvSync',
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
  int _tabIndex = 0;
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
        return '发来了「心跳震动」';
      case 'kiss':
        return '发来了「亲亲连震」';
      case 'hug':
        return '发来了「抱抱长震」';
      case 'sos':
        return '发来了「紧急呼唤」';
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
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('手机状态查看申请', style: LuvText.sectionTitle),
          content: Text(
            '${req.requesterName} 申请查看你当前的手机状态（电量、充电状态、网络类型、亮屏状态），是否同意？\n\n本次授权 60 分钟，随时可一键撤回。',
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
              style: FilledButton.styleFrom(backgroundColor: LuvColors.obsidian),
              onPressed: () {
                widget.service.respondToStatusRequest(granted: true, durationMinutes: 60);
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
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: const Text('屏幕同步共享申请', style: LuvText.sectionTitle),
          content: Text(
            '${screenReq.requesterName} 申请同步观看你当前的手机屏幕，是否同意？\n\n点“同意”后系统会弹出录屏确认框，最长 15 分钟，随时可一键停止。',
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
              style: FilledButton.styleFrom(backgroundColor: LuvColors.velvetRose),
              onPressed: () {
                Navigator.pop(ctx);
                widget.service.respondToScreenRequest(granted: true, durationMinutes: 15);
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
      final msg = poke.message?.isNotEmpty == true ? '\n\n悄悄话：「${poke.message}」' : '';
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
          title: Row(
            children: [
              const VectorIcon('heart-pulse', size: 22, color: Colors.black, fallback: Icons.favorite),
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
            '你的手机刚刚收到专属震动提醒$msg',
            style: LuvText.bodyRegular,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('知道啦', style: LuvText.labelBold),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: LuvColors.velvetRose),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          content: Text(err, style: LuvText.labelBoldWhite),
          duration: const Duration(seconds: 3),
        ),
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

    const navItems = [
      ('heart', '小家', Icons.favorite_border),
      ('palette', '画板', Icons.brush_outlined),
      ('home', '猫猫', Icons.home_outlined),
      ('play-circle', '一起玩', Icons.play_circle_outline),
    ];

    return Scaffold(
      backgroundColor: LuvColors.silkCream,
      extendBody: true,
      body: ListenableBuilder(
        listenable: widget.service,
        builder: (context, _) {
          return IndexedStack(
            index: _tabIndex,
            children: pages,
          );
        },
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: LuvColors.softBorder, width: 1.4),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF7A5A4E).withValues(alpha: 0.14),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(navItems.length, (i) {
              final item = navItems[i];
              final selected = _tabIndex == i;
              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _tabIndex = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
                    decoration: BoxDecoration(
                      color: selected ? LuvColors.champagneBlush : Colors.transparent,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        VectorIcon(
                          item.$1,
                          size: selected ? 21 : 19,
                          color: selected ? LuvColors.velvetRose : Colors.black.withValues(alpha: 0.55),
                          fallback: item.$3,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.$2,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                            color: Colors.black,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
