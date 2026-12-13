import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../models/room_models.dart';
import 'native_bridge.dart';

class RoomService extends ChangeNotifier {
  static const int dailyLoveCap = 60;
  static const int maxLovePoints = 9999;

  String serverUrl = '';
  String roomCode = '';
  String userId = '';
  String userName = '';
  String deviceName = Platform.isIOS ? 'iPhone' : '我的手机';

  bool isConnected = false;
  bool isConnecting = false;
  bool isLocalDemoMode = false;
  bool isAppInForeground = true;
  String? lastError;

  Map<String, RoomMember> members = {};
  String anniversaryDate = DateTime.now().toIso8601String().substring(0, 10);
  String? anniversaryPhotoBase64;
  List<int> loveHistory = [18, 24, 31, 29, 38, 44, 50];
  List<WishItem> wishes = [
    WishItem(
      id: 'w1',
      title: '一起看一次日落海边',
      done: false,
      createdBy: '我们',
      createdAt: 0,
    ),
    WishItem(
      id: 'w2',
      title: '连麦看完一部浪漫电影',
      done: false,
      createdBy: '我们',
      createdAt: 0,
    ),
  ];
  WidgetNoteData? widgetNote;
  List<DrawStroke> strokes = [];
  Map<String, MoodData> moods = {};
  NestData nest = NestData.empty();
  GomokuData gomoku = GomokuData.empty();
  MediaSyncData? mediaSync;
  Map<String, PhoneStatusData> phoneStatuses = {};
  int? statusPermissionGrantedUntil;
  List<PokeItem> recentPokes = [];

  // 屏幕共享状态
  ScreenShareSession? screenShareSession;
  ScreenRequestEvent? pendingScreenRequest;
  Uint8List? latestScreenFrameBytes;
  int screenFrameWidth = 0;
  int screenFrameHeight = 0;
  bool isSharingMyScreen = false;

  // 待处理的“申请查看对方手机状态”弹窗事件
  StatusRequestEvent? pendingStatusRequest;
  // 最新收到的“想你了”弹窗提示
  PokeItem? latestIncomingPoke;
  // 情侣共享日记 & 微信兜底推送 Token
  List<DiaryEntry> diary = [];
  String myPushToken = '';
  int _lastHandledPokeTimestamp = 0;

  // 新增互动功能状态 (1,2,3,4,5,6,7,9,10)
  List<SurpriseBox> surpriseBoxes = [];
  Map<String, FurnitureEgg> furnitureEggs = {};
  FocusSession? focusSession;
  String nestWeather = 'sunny';
  bool nightLampOff = false;
  DailyQuestionState dailyQuestion = DailyQuestionState.empty();
  DecisionWheelState decisionWheel = DecisionWheelState.empty();
  double partnerDotX = 0.5;
  double partnerDotY = 0.5;
  bool partnerDotActive = false;

  // 防闪屏：图片解码缓存 & 状态去重
  Uint8List? _cachedAnniversaryPhotoBytes;
  String? _cachedAnniversaryPhotoSrc;
  Uint8List? _cachedWidgetPhotoBytes;
  String? _cachedWidgetPhotoSrc;
  final Map<String, Uint8List> _cachedDiaryPhotos = {};
  String _lastReportedStatusKey = '';
  int _lastReportedStatusAt = 0;

  bool get isPaired => serverUrl.isNotEmpty && roomCode.isNotEmpty;

  Uint8List? get anniversaryPhotoBytes {
    final src = anniversaryPhotoBase64;
    if (src == null || src.isEmpty) return null;
    if (_cachedAnniversaryPhotoSrc != src) {
      try {
        _cachedAnniversaryPhotoBytes = base64Decode(src);
        _cachedAnniversaryPhotoSrc = src;
      } catch (_) {
        return null;
      }
    }
    return _cachedAnniversaryPhotoBytes;
  }

  Uint8List? get widgetPhotoBytes {
    final src = widgetNote?.photoBase64;
    if (src == null || src.isEmpty) return null;
    if (_cachedWidgetPhotoSrc != src) {
      try {
        _cachedWidgetPhotoBytes = base64Decode(src);
        _cachedWidgetPhotoSrc = src;
      } catch (_) {
        return null;
      }
    }
    return _cachedWidgetPhotoBytes;
  }

  Uint8List? diaryPhotoBytes(String id, String? base64Str) {
    if (base64Str == null || base64Str.isEmpty) return null;
    final cached = _cachedDiaryPhotos[id];
    if (cached != null) return cached;
    try {
      final decoded = base64Decode(base64Str);
      _cachedDiaryPhotos[id] = decoded;
      return decoded;
    } catch (_) {
      return null;
    }
  }

  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  Timer? _statusReportTimer;
  bool _manualDisconnect = false;

  final Battery _battery = Battery();
  final Connectivity _connectivity = Connectivity();

  Future<void> enterLocalDemoMode({String name = '宝宝'}) async {
    isLocalDemoMode = true;
    isConnected = false;
    isConnecting = false;
    userName = name.trim().isEmpty ? '宝宝' : name.trim();
    roomCode = 'DEMO88';
    serverUrl = 'local://demo';
    notifyListeners();
  }

  Future<void> loadSavedConfig() async {
    final prefs = await SharedPreferences.getInstance();
    serverUrl = prefs.getString('serverUrl') ?? '';
    roomCode = prefs.getString('roomCode') ?? '';
    userId = prefs.getString('userId') ?? '';
    userName = prefs.getString('userName') ?? '';
    myPushToken = prefs.getString('myPushToken') ?? '';
    _lastHandledPokeTimestamp = prefs.getInt('lastHandledPokeTimestamp') ?? 0;
    anniversaryPhotoBase64 = prefs.getString('anniversaryPhotoBase64');
    if (serverUrl == 'local://demo') {
      isLocalDemoMode = true;
    }
    if (userId.isEmpty) {
      userId =
          'u_${DateTime.now().millisecondsSinceEpoch}_${(100 + DateTime.now().millisecond % 899)}';
      await prefs.setString('userId', userId);
    }
    notifyListeners();
  }

  Future<void> saveConfig({
    required String server,
    required String code,
    required String name,
    String? device,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    isLocalDemoMode = false;
    serverUrl = _normalizeHttpUrl(server);
    roomCode = code.trim().toUpperCase();
    userName = name.trim().isEmpty ? '宝宝' : name.trim();
    if (device != null && device.trim().isNotEmpty) {
      deviceName = device.trim();
    }
    await prefs.setString('serverUrl', serverUrl);
    await prefs.setString('roomCode', roomCode);
    await prefs.setString('userName', userName);
    notifyListeners();
  }

  String _normalizeHttpUrl(String raw) {
    var u = raw.trim();
    if (u.endsWith('/')) u = u.substring(0, u.length - 1);
    if (!u.startsWith('http://') && !u.startsWith('https://')) {
      u = 'https://$u';
    }
    return u;
  }

  String _toWsUrl(String httpUrl) {
    if (httpUrl.startsWith('https://')) {
      return 'wss://${httpUrl.substring(8)}';
    }
    if (httpUrl.startsWith('http://')) {
      return 'ws://${httpUrl.substring(7)}';
    }
    return 'wss://$httpUrl';
  }

  Future<String> createRoom(String server) async {
    final base = _normalizeHttpUrl(server);
    final resp = await http
        .post(Uri.parse('$base/api/rooms'))
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) {
      throw Exception('创建房间失败 (${resp.statusCode})');
    }
    final data = jsonDecode(resp.body) as Map<String, dynamic>;
    final code = data['roomCode'] as String?;
    if (code == null || code.isEmpty) {
      throw Exception('服务器未返回房间号');
    }
    return code;
  }

  void onAppLifecycleChanged(bool foreground) {
    isAppInForeground = foreground;
    if (foreground) {
      if (!isConnected &&
          !isConnecting &&
          !isLocalDemoMode &&
          serverUrl.isNotEmpty &&
          roomCode.isNotEmpty &&
          !_manualDisconnect) {
        connect();
      } else if (isConnected) {
        send({'type': 'ping'});
        _reportMyPhoneStatus(screenActiveOverride: true);
      }
    } else {
      if (isConnected) {
        _reportMyPhoneStatus();
      }
    }
  }

  Future<void> connect() async {
    if (serverUrl.isEmpty ||
        roomCode.isEmpty ||
        isLocalDemoMode ||
        serverUrl == 'local://demo') {
      return;
    }
    _manualDisconnect = false;
    _reconnectTimer?.cancel();
    isConnecting = true;
    lastError = null;
    notifyListeners();

    // 启动 Android 前台保活服务，降低切后台/锁屏断连概率
    NativeBridge.startKeepAlive();

    try {
      await _sub?.cancel();
      await _channel?.sink.close();
    } catch (_) {}

    final wsBase = _toWsUrl(serverUrl);
    final uri = Uri.parse(
      '$wsBase/api/rooms/$roomCode/ws?userId=${Uri.encodeComponent(userId)}&name=${Uri.encodeComponent(userName)}&device=${Uri.encodeComponent(deviceName)}',
    );

    try {
      final ch = WebSocketChannel.connect(uri);
      _channel = ch;
      await ch.ready.timeout(const Duration(seconds: 15));
      isConnected = true;
      isConnecting = false;
      notifyListeners();

      _sub = ch.stream.listen(
        _onMessage,
        onError: (err) {
          _handleDisconnect('连接出错: $err');
        },
        onDone: () {
          _handleDisconnect('连接已断开');
        },
      );

      _heartbeatTimer?.cancel();
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        send({'type': 'ping'});
      });

      if (myPushToken.isNotEmpty) {
        send({'type': 'push_token_set', 'token': myPushToken});
      }

      _statusReportTimer?.cancel();
      _reportMyPhoneStatus();
      _statusReportTimer = Timer.periodic(const Duration(seconds: 15), (_) {
        _reportMyPhoneStatus();
      });
    } catch (e) {
      _handleDisconnect('无法连接服务器: $e');
    }
  }

  void _handleDisconnect(String reason) {
    final wasConnected = isConnected || isConnecting;
    isConnected = false;
    isConnecting = false;
    // 后台自动重连期间不弹窗报错，避免周期性闪屏与 SnackBar 干扰
    _heartbeatTimer?.cancel();
    _statusReportTimer?.cancel();
    if (wasConnected) {
      notifyListeners();
    }

    if (!_manualDisconnect) {
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(const Duration(seconds: 3), () {
        if (!_manualDisconnect &&
            serverUrl.isNotEmpty &&
            roomCode.isNotEmpty &&
            !isLocalDemoMode) {
          connect();
        }
      });
    }
  }

  Future<void> disconnect() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _heartbeatTimer?.cancel();
    _statusReportTimer?.cancel();
    await NativeBridge.stopKeepAlive();
    if (isSharingMyScreen) {
      await NativeBridge.stopScreenShare();
      isSharingMyScreen = false;
    }
    await _sub?.cancel();
    await _channel?.sink.close();
    isConnected = false;
    isConnecting = false;
    notifyListeners();
  }

  void send(Map<String, dynamic> payload) {
    if (!isConnected || _channel == null) return;
    try {
      _channel!.sink.add(jsonEncode(payload));
    } catch (_) {}
  }

  void _onMessage(dynamic raw) {
    try {
      final msg = jsonDecode(raw.toString()) as Map<String, dynamic>;
      final type = msg['type'] as String? ?? '';

      switch (type) {
        case 'init':
          _applyInitState(msg['state'] as Map<String, dynamic>);
          break;
        case 'presence':
          _applyMembers(msg['members'] as Map<String, dynamic>? ?? {});
          break;
        case 'widget_updated':
          widgetNote =
              WidgetNoteData.fromJson(msg['widget'] as Map<String, dynamic>);
          if (msg['lovePoints'] != null) {
            _syncLovePointsFromServer((msg['lovePoints'] as num).toInt());
          }
          _syncNativeWidget();
          break;
        case 'poke_received':
          final poke = PokeItem.fromJson(msg['poke'] as Map<String, dynamic>);
          recentPokes = [...recentPokes, poke];
          if (recentPokes.length > 10) {
            recentPokes = recentPokes.sublist(recentPokes.length - 10);
          }
          if (msg['lovePoints'] != null) {
            _syncLovePointsFromServer((msg['lovePoints'] as num).toInt());
          }
          if (poke.senderId != userId) {
            latestIncomingPoke = poke;
            _markPokeHandled(poke.timestamp);
            NativeBridge.vibratePattern(poke.pattern,
                customPattern: poke.customPattern);
            if (!isAppInForeground) {
              NativeBridge.showPokePopup(
                senderName: poke.senderName,
                title: _pokeLabel(poke.pattern),
                message: poke.message ?? '',
              );
            }
          }
          break;
        case 'touch_vibe_received':
          final senderId = msg['senderId'] as String? ?? '';
          if (senderId != userId) {
            final dur = (msg['durationMs'] as num?)?.toInt() ?? 120;
            NativeBridge.vibratePattern('custom', customPattern: [0, dur]);
          }
          break;
        case 'diary_updated':
          diary = (msg['diary'] as List<dynamic>? ?? [])
              .map((e) => DiaryEntry.fromJson(e as Map<String, dynamic>))
              .toList();
          if (msg['lovePoints'] != null) {
            _syncLovePointsFromServer((msg['lovePoints'] as num).toInt());
          }
          break;
        case 'push_token_saved':
          myPushToken = msg['token'] as String? ?? myPushToken;
          break;
        case 'surprise_updated':
          surpriseBoxes = (msg['surpriseBoxes'] as List<dynamic>? ?? [])
              .map((e) => SurpriseBox.fromJson(e as Map<String, dynamic>))
              .toList();
          if (msg['lovePoints'] != null) {
            _syncLovePointsFromServer((msg['lovePoints'] as num).toInt());
          }
          break;
        case 'eggs_updated':
          final rawEggs = msg['furnitureEggs'] as Map<String, dynamic>? ?? {};
          furnitureEggs = rawEggs.map(
            (k, v) => MapEntry(k, FurnitureEgg.fromJson(v as Map<String, dynamic>)),
          );
          if (msg['lovePoints'] != null) {
            _syncLovePointsFromServer((msg['lovePoints'] as num).toInt());
          }
          break;
        case 'touch_dot_received':
          final uid = msg['userId'] as String? ?? '';
          if (uid != userId) {
            partnerDotX = (msg['x'] as num?)?.toDouble() ?? 0.5;
            partnerDotY = (msg['y'] as num?)?.toDouble() ?? 0.5;
            partnerDotActive = msg['active'] as bool? ?? false;
          }
          break;
        case 'focus_updated':
          if (msg['focusSession'] != null) {
            focusSession = FocusSession.fromJson(
                msg['focusSession'] as Map<String, dynamic>);
          } else {
            focusSession = null;
          }
          if (msg['lovePoints'] != null) {
            _syncLovePointsFromServer((msg['lovePoints'] as num).toInt());
          }
          break;
        case 'nest_env_updated':
          nestWeather = msg['nestWeather'] as String? ?? nestWeather;
          nightLampOff = msg['nightLampOff'] as bool? ?? nightLampOff;
          break;
        case 'daily_question_updated':
          if (msg['dailyQuestion'] != null) {
            dailyQuestion = DailyQuestionState.fromJson(
                msg['dailyQuestion'] as Map<String, dynamic>);
          }
          if (msg['lovePoints'] != null) {
            _syncLovePointsFromServer((msg['lovePoints'] as num).toInt());
          }
          break;
        case 'wheel_updated':
          if (msg['decisionWheel'] != null) {
            decisionWheel = DecisionWheelState.fromJson(
                msg['decisionWheel'] as Map<String, dynamic>);
          }
          break;
        case 'draw_stroke':
          final stroke =
              DrawStroke.fromJson(msg['stroke'] as Map<String, dynamic>);
          if (!strokes.any((s) => s.id == stroke.id)) {
            strokes = [...strokes, stroke];
          }
          break;
        case 'draw_undo':
          final strokeId = msg['strokeId'] as String?;
          if (strokeId != null) {
            strokes = strokes.where((s) => s.id != strokeId).toList();
          }
          break;
        case 'draw_clear':
          strokes = [];
          break;
        case 'mood_updated':
          final m = MoodData.fromJson(msg['mood'] as Map<String, dynamic>);
          moods = {...moods, m.userId: m};
          break;
        case 'nest_updated':
          nest = NestData.fromJson(msg['nest'] as Map<String, dynamic>);
          _syncNativeWidget();
          break;
        case 'gomoku_updated':
          gomoku = GomokuData.fromJson(msg['gomoku'] as Map<String, dynamic>);
          if (msg['lovePoints'] != null) {
            _syncLovePointsFromServer((msg['lovePoints'] as num).toInt());
          }
          break;
        case 'wishes_updated':
          wishes = (msg['wishes'] as List<dynamic>? ?? [])
              .map((e) => WishItem.fromJson(e as Map<String, dynamic>))
              .toList();
          if (msg['lovePoints'] != null) {
            _syncLovePointsFromServer((msg['lovePoints'] as num).toInt());
          }
          break;
        case 'anniversary_updated':
          anniversaryDate =
              msg['anniversaryDate'] as String? ?? anniversaryDate;
          break;
        case 'anniversary_photo_updated':
          final b64 = msg['anniversaryPhotoBase64'] as String?;
          if (b64 != null && b64.isNotEmpty) {
            anniversaryPhotoBase64 = b64;
            SharedPreferences.getInstance()
                .then((p) => p.setString('anniversaryPhotoBase64', b64));
          }
          break;
        case 'media_synced':
          mediaSync = MediaSyncData.fromJson(
              msg['mediaSync'] as Map<String, dynamic>);
          break;
        case 'status_requested':
          pendingStatusRequest = StatusRequestEvent(
            requestId: msg['requestId'] as String? ?? '',
            requesterId: msg['requesterId'] as String? ?? '',
            requesterName: msg['requesterName'] as String? ?? 'Ta',
            timestamp: (msg['timestamp'] as num?)?.toInt() ?? 0,
          );
          NativeBridge.vibratePattern('hug');
          break;
        case 'status_response_received':
          final granted = msg['granted'] as bool? ?? false;
          if (granted) {
            statusPermissionGrantedUntil =
                (msg['grantedUntil'] as num?)?.toInt();
            final st = msg['status'] as Map<String, dynamic>?;
            if (st != null) {
              final parsed = PhoneStatusData.fromJson(st);
              phoneStatuses = {...phoneStatuses, parsed.userId: parsed};
            }
            lastError = null;
          } else {
            statusPermissionGrantedUntil = null;
            lastError = '${msg['responderName'] ?? '对方'} 暂未同意本次状态查看申请';
          }
          break;
        case 'partner_status_updated':
          final parsed =
              PhoneStatusData.fromJson(msg['status'] as Map<String, dynamic>);
          final prev = phoneStatuses[parsed.userId];
          if (prev != null &&
              prev.batteryLevel == parsed.batteryLevel &&
              prev.isCharging == parsed.isCharging &&
              prev.networkType == parsed.networkType &&
              prev.isScreenOn == parsed.isScreenOn) {
            return; // 状态无变化时不触发 UI 重绘，彻底避免周期性闪屏
          }
          phoneStatuses = {...phoneStatuses, parsed.userId: parsed};
          break;
        case 'status_revoked':
          statusPermissionGrantedUntil = null;
          phoneStatuses.removeWhere((key, _) => key != userId);
          lastError = '对方已撤回手机状态查看权限';
          break;
        case 'screen_requested':
          pendingScreenRequest = ScreenRequestEvent(
            requestId: msg['requestId'] as String? ?? '',
            requesterId: msg['requesterId'] as String? ?? '',
            requesterName: msg['requesterName'] as String? ?? 'Ta',
            timestamp: (msg['timestamp'] as num?)?.toInt() ?? 0,
          );
          NativeBridge.vibratePattern('hug');
          break;
        case 'screen_response_received':
          final granted = msg['granted'] as bool? ?? false;
          if (granted) {
            screenShareSession = ScreenShareSession(
              active: true,
              sharerId: msg['responderId'] as String? ?? '',
              viewerId: userId,
              grantedUntil: (msg['grantedUntil'] as num?)?.toInt() ?? 0,
            );
            lastError = null;
          } else {
            screenShareSession = null;
            latestScreenFrameBytes = null;
            lastError = '${msg['responderName'] ?? '对方'} 暂未同意本次屏幕共享申请';
          }
          break;
        case 'screen_frame':
          final b64 = msg['frameBase64'] as String?;
          if (b64 != null && b64.isNotEmpty) {
            try {
              latestScreenFrameBytes = base64Decode(b64);
              screenFrameWidth = (msg['width'] as num?)?.toInt() ?? 0;
              screenFrameHeight = (msg['height'] as num?)?.toInt() ?? 0;
            } catch (_) {}
          }
          break;
        case 'screen_stopped':
          if (isSharingMyScreen) {
            NativeBridge.stopScreenShare();
            isSharingMyScreen = false;
          }
          screenShareSession = null;
          latestScreenFrameBytes = null;
          if (msg['stoppedBy'] != userId) {
            lastError = '${msg['stoppedByName'] ?? '对方'} 已结束屏幕共享';
          }
          break;
        case 'error':
          lastError = msg['message'] as String? ?? '操作失败';
          break;
      }
      notifyListeners();
    } catch (_) {}
  }

  String _pokeLabel(String pattern) {
    switch (pattern) {
      case 'heartbeat':
        return '心跳震动';
      case 'kiss':
        return '亲亲连震';
      case 'hug':
        return '抱抱长震';
      case 'sos':
        return '紧急呼唤';
      default:
        return '心动震动';
    }
  }

  void _syncLovePointsFromServer(int points, {int? dailyEarned}) {
    nest = NestData(
      petName: nest.petName,
      petType: nest.petType,
      petHappiness: nest.petHappiness,
      petHunger: nest.petHunger,
      lovePoints: points,
      dailyLoveEarned: dailyEarned ?? nest.dailyLoveEarned,
      dailyLoveDate: nest.dailyLoveDate,
      ownedItems: nest.ownedItems,
      placedItems: nest.placedItems,
    );
  }

  void _applyInitState(Map<String, dynamic> state) {
    _applyMembers(state['members'] as Map<String, dynamic>? ?? {});
    if (state['anniversaryDate'] is String) {
      anniversaryDate = state['anniversaryDate'] as String;
    }
    if (state['anniversaryPhotoBase64'] is String &&
        (state['anniversaryPhotoBase64'] as String).isNotEmpty) {
      anniversaryPhotoBase64 = state['anniversaryPhotoBase64'] as String;
    }
    if (state['loveHistory'] is List) {
      loveHistory = (state['loveHistory'] as List<dynamic>)
          .map((e) => (e as num).toInt())
          .toList();
    }
    if (state['wishes'] is List) {
      wishes = (state['wishes'] as List<dynamic>)
          .map((e) => WishItem.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (state['diary'] is List) {
      diary = (state['diary'] as List<dynamic>)
          .map((e) => DiaryEntry.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (state['surpriseBoxes'] is List) {
      surpriseBoxes = (state['surpriseBoxes'] as List<dynamic>)
          .map((e) => SurpriseBox.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    if (state['furnitureEggs'] is Map) {
      final rawEggs = state['furnitureEggs'] as Map<String, dynamic>;
      furnitureEggs = rawEggs.map(
        (k, v) => MapEntry(k, FurnitureEgg.fromJson(v as Map<String, dynamic>)),
      );
    }
    if (state['focusSession'] != null) {
      focusSession = FocusSession.fromJson(
          state['focusSession'] as Map<String, dynamic>);
    } else {
      focusSession = null;
    }
    nestWeather = state['nestWeather'] as String? ?? 'sunny';
    nightLampOff = state['nightLampOff'] as bool? ?? false;
    if (state['dailyQuestion'] != null) {
      dailyQuestion = DailyQuestionState.fromJson(
          state['dailyQuestion'] as Map<String, dynamic>);
    }
    if (state['decisionWheel'] != null) {
      decisionWheel = DecisionWheelState.fromJson(
          state['decisionWheel'] as Map<String, dynamic>);
    }
    if (state['myPushToken'] is String &&
        (state['myPushToken'] as String).isNotEmpty) {
      myPushToken = state['myPushToken'] as String;
    }
    if (state['widget'] != null) {
      widgetNote =
          WidgetNoteData.fromJson(state['widget'] as Map<String, dynamic>);
    } else {
      widgetNote = null;
    }
    strokes = (state['strokes'] as List<dynamic>? ?? [])
        .map((e) => DrawStroke.fromJson(e as Map<String, dynamic>))
        .toList();

    final rawMoods = state['moods'] as Map<String, dynamic>? ?? {};
    moods = rawMoods
        .map((k, v) => MapEntry(k, MoodData.fromJson(v as Map<String, dynamic>)));

    if (state['nest'] != null) {
      nest = NestData.fromJson(state['nest'] as Map<String, dynamic>);
    }
    if (state['gomoku'] != null) {
      gomoku = GomokuData.fromJson(state['gomoku'] as Map<String, dynamic>);
    }
    if (state['mediaSync'] != null) {
      mediaSync =
          MediaSyncData.fromJson(state['mediaSync'] as Map<String, dynamic>);
    }
    final rawStatuses = state['phoneStatuses'] as Map<String, dynamic>? ?? {};
    phoneStatuses = rawStatuses.map(
      (k, v) =>
          MapEntry(k, PhoneStatusData.fromJson(v as Map<String, dynamic>)),
    );
    statusPermissionGrantedUntil =
        (state['statusPermissionGrantedUntil'] as num?)?.toInt();
    if (state['screenShare'] != null) {
      screenShareSession = ScreenShareSession.fromJson(
          state['screenShare'] as Map<String, dynamic>);
    } else {
      screenShareSession = null;
    }
    recentPokes = (state['recentPokes'] as List<dynamic>? ?? [])
        .map((e) => PokeItem.fromJson(e as Map<String, dynamic>))
        .toList();
    // 上线/重连补弹：如果后台期间错过了对方的新震动，上线立刻补弹一次
    for (final p in recentPokes.reversed) {
      if (p.senderId != userId && p.timestamp > _lastHandledPokeTimestamp) {
        latestIncomingPoke = p;
        _markPokeHandled(p.timestamp);
        NativeBridge.vibratePattern(p.pattern, customPattern: p.customPattern);
        break;
      }
    }
    _syncNativeWidget();
  }

  void _markPokeHandled(int ts) {
    if (ts > _lastHandledPokeTimestamp) {
      _lastHandledPokeTimestamp = ts;
      SharedPreferences.getInstance()
          .then((p) => p.setInt('lastHandledPokeTimestamp', ts));
    }
  }

  void _applyMembers(Map<String, dynamic> raw) {
    members = raw.map(
        (k, v) => MapEntry(k, RoomMember.fromJson(v as Map<String, dynamic>)));
  }

  void _syncNativeWidget() {
    if (widgetNote == null) return;
    NativeBridge.updateDesktopWidget(
      note: widgetNote!.note,
      senderName: widgetNote!.senderName,
      photoBase64: widgetNote!.photoBase64,
      lovePoints: nest.lovePoints,
      petName: nest.petName,
    );
  }

  Future<void> _reportMyPhoneStatus({bool? screenActiveOverride}) async {
    if (!isConnected) return;
    try {
      final level = await _battery.batteryLevel;
      final state = await _battery.batteryState;
      final conn = await _connectivity.checkConnectivity();
      final screenOn = screenActiveOverride ?? await NativeBridge.isScreenOn();
      String netName = '离线';
      if (conn.contains(ConnectivityResult.wifi)) {
        netName = 'Wi-Fi';
      } else if (conn.contains(ConnectivityResult.mobile)) {
        netName = '移动网络';
      } else if (conn.contains(ConnectivityResult.ethernet)) {
        netName = '有线网络';
      }
      final charging =
          state == BatteryState.charging || state == BatteryState.full;
      final key = '$level|$charging|$netName|$screenOn';
      final now = DateTime.now().millisecondsSinceEpoch;
      if (key == _lastReportedStatusKey && (now - _lastReportedStatusAt) < 60000) {
        return;
      }
      _lastReportedStatusKey = key;
      _lastReportedStatusAt = now;
      send({
        'type': 'status_report',
        'batteryLevel': level,
        'isCharging': charging,
        'networkType': netName,
        'isScreenOn': screenOn,
        'stepsToday': 0,
      });
    } catch (_) {}
  }

  RoomMember? get partner {
    for (final m in members.values) {
      if (m.userId != userId) return m;
    }
    return null;
  }

  PhoneStatusData? get partnerPhoneStatus {
    for (final st in phoneStatuses.values) {
      if (st.userId != userId) return st;
    }
    return null;
  }

  void sendWidgetNote(String note, {String? photoBase64}) {
    widgetNote = WidgetNoteData(
      note: note,
      photoBase64: photoBase64,
      senderId: userId,
      senderName: userName.isEmpty ? '我' : userName,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    _bumpLovePoints(5);
    _syncNativeWidget();
    notifyListeners();
    send({
      'type': 'widget_update',
      'note': note,
      if (photoBase64 != null) 'photoBase64': photoBase64,
    });
  }

  void sendPoke(String pattern,
      {List<int>? customPattern, String? message}) {
    final poke = PokeItem(
      id: '${DateTime.now().millisecondsSinceEpoch}',
      senderId: userId,
      senderName: userName.isEmpty ? '我' : userName,
      pattern: pattern,
      customPattern: customPattern,
      message: message,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
    recentPokes = [...recentPokes, poke];
    if (recentPokes.length > 10) {
      recentPokes = recentPokes.sublist(recentPokes.length - 10);
    }
    _bumpLovePoints(2);
    notifyListeners();
    send({
      'type': 'poke',
      'pattern': pattern,
      if (customPattern != null) 'customPattern': customPattern,
      if (message != null && message.isNotEmpty) 'message': message,
    });
  }

  Future<void> setPushToken(String token) async {
    myPushToken = token.trim();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('myPushToken', myPushToken);
    send({'type': 'push_token_set', 'token': myPushToken});
  }

  void addDiaryEntry({
    required String date,
    required String mood,
    required String title,
    required String content,
    String? photoBase64,
  }) {
    final t = title.trim();
    final c = content.trim();
    if (t.isEmpty && c.isEmpty) return;
    final entry = DiaryEntry(
      id: 'd_${DateTime.now().millisecondsSinceEpoch}',
      authorId: userId,
      authorName: userName.isEmpty ? '宝宝' : userName,
      date: date,
      mood: mood,
      title: t.isEmpty ? '今天的记录' : t,
      content: c,
      photoBase64: photoBase64,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    diary = [entry, ...diary];
    _bumpLovePoints(5);
    notifyListeners();
    send({
      'type': 'diary_add',
      'date': date,
      'mood': mood,
      'title': entry.title,
      'content': c,
      if (photoBase64 != null) 'photoBase64': photoBase64,
    });
  }

  void deleteDiaryEntry(String id) {
    diary = diary.where((d) => d.id != id).toList();
    notifyListeners();
    send({'type': 'diary_delete', 'id': id});
  }

  void sendTouchVibe({int intensity = 180, int durationMs = 120}) {
    send({
      'type': 'touch_vibe',
      'intensity': intensity,
      'durationMs': durationMs,
    });
  }

  // 1, 3, 4: 惊喜盲盒（刮刮卡 / 时光胶囊 / 暗号锁盒子）
  void createSurpriseBox({
    required String kind,
    required String title,
    required String content,
    int? unlockAt,
    String? question,
    String? passcode,
  }) {
    final c = content.trim();
    if (c.isEmpty) return;
    final t = title.trim().isEmpty ? '一份小惊喜' : title.trim();
    final box = SurpriseBox(
      id: 'box_${DateTime.now().millisecondsSinceEpoch}',
      kind: kind,
      senderId: userId,
      senderName: userName.isEmpty ? '宝宝' : userName,
      title: t,
      content: c,
      unlockAt: unlockAt,
      question: question?.trim(),
      passcode: passcode?.trim(),
      opened: false,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    surpriseBoxes = [box, ...surpriseBoxes];
    _bumpLovePoints(3);
    notifyListeners();
    send({
      'type': 'surprise_create',
      'kind': kind,
      'title': t,
      'content': c,
      if (unlockAt != null) 'unlockAt': unlockAt,
      if (question != null && question.trim().isNotEmpty) 'question': question.trim(),
      if (passcode != null && passcode.trim().isNotEmpty) 'passcode': passcode.trim(),
    });
  }

  bool openSurpriseBox(String id, {String? passcode}) {
    final idx = surpriseBoxes.indexWhere((b) => b.id == id);
    if (idx < 0) return false;
    final box = surpriseBoxes[idx];
    if (box.kind == 'capsule' &&
        box.unlockAt != null &&
        DateTime.now().millisecondsSinceEpoch < box.unlockAt!) {
      lastError = '时光胶囊还没到解锁时间哦';
      notifyListeners();
      return false;
    }
    if (box.kind == 'passcode' &&
        box.passcode != null &&
        box.passcode!.isNotEmpty) {
      if ((passcode ?? '').trim().toLowerCase() !=
          box.passcode!.trim().toLowerCase()) {
        lastError = '暗号不对哦，再想想看~';
        notifyListeners();
        return false;
      }
    }
    final updated = [...surpriseBoxes];
    updated[idx] = SurpriseBox(
      id: box.id,
      kind: box.kind,
      senderId: box.senderId,
      senderName: box.senderName,
      title: box.title,
      content: box.content,
      unlockAt: box.unlockAt,
      question: box.question,
      passcode: box.passcode,
      opened: true,
      createdAt: box.createdAt,
    );
    surpriseBoxes = updated;
    _bumpLovePoints(3);
    notifyListeners();
    send({
      'type': 'surprise_open',
      'id': id,
      if (passcode != null) 'passcode': passcode,
    });
    return true;
  }

  void deleteSurpriseBox(String id) {
    surpriseBoxes = surpriseBoxes.where((b) => b.id != id).toList();
    notifyListeners();
    send({'type': 'surprise_delete', 'id': id});
  }

  // 2: 小窝偷埋彩蛋
  void hideFurnitureEgg(String itemId, String message) {
    final msg = message.trim();
    if (msg.isEmpty) return;
    furnitureEggs = {
      ...furnitureEggs,
      itemId: FurnitureEgg(
        itemId: itemId,
        authorId: userId,
        authorName: userName.isEmpty ? '宝宝' : userName,
        message: msg,
        found: false,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ),
    };
    notifyListeners();
    send({'type': 'egg_hide', 'itemId': itemId, 'message': msg});
  }

  void findFurnitureEgg(String itemId) {
    final egg = furnitureEggs[itemId];
    if (egg == null) return;
    if (!egg.found) {
      furnitureEggs = {
        ...furnitureEggs,
        itemId: FurnitureEgg(
          itemId: egg.itemId,
          authorId: egg.authorId,
          authorName: egg.authorName,
          message: egg.message,
          found: true,
          createdAt: egg.createdAt,
        ),
      };
      _bumpLovePoints(5);
      notifyListeners();
    }
    send({'type': 'egg_find', 'itemId': itemId});
  }

  // 5: 指尖同屏光点 · 隔空牵手
  void sendTouchDot(double x, double y, bool active) {
    send({
      'type': 'touch_dot',
      'x': x.clamp(0.0, 1.0),
      'y': y.clamp(0.0, 1.0),
      'active': active,
    });
  }

  // 6: 同桌自习室 / 一起专注
  void startFocusSession(String activity, int durationMinutes) {
    final now = DateTime.now().millisecondsSinceEpoch;
    focusSession = FocusSession(
      active: true,
      startedBy: userId,
      starterName: userName.isEmpty ? '宝宝' : userName,
      activity: activity.trim().isEmpty ? '一起专注' : activity.trim(),
      durationMinutes: durationMinutes,
      startedAt: now,
      endsAt: now + durationMinutes * 60000,
    );
    notifyListeners();
    send({
      'type': 'focus_start',
      'activity': focusSession!.activity,
      'durationMinutes': durationMinutes,
    });
  }

  void stopFocusSession({bool completed = false}) {
    if (focusSession?.active == true && completed) {
      _bumpLovePoints(8);
    }
    focusSession = null;
    notifyListeners();
    send({'type': 'focus_stop', 'completed': completed});
  }

  // 7: 小窝天气同步 & 晚安熄灯
  void setNestEnv({String? weather, bool? nightLampOff}) {
    if (weather != null) nestWeather = weather;
    if (nightLampOff != null) this.nightLampOff = nightLampOff;
    notifyListeners();
    send({
      'type': 'nest_env_set',
      if (weather != null) 'weather': weather,
      if (nightLampOff != null) 'nightLampOff': nightLampOff,
    });
  }

  // 9: 每日一问 · 同步揭晓
  void answerDailyQuestion(String answer) {
    final ans = answer.trim();
    if (ans.isEmpty) return;
    final nextMap = Map<String, DailyQuestionAnswer>.from(dailyQuestion.answers);
    nextMap[userId] = DailyQuestionAnswer(
      name: userName.isEmpty ? '宝宝' : userName,
      answer: ans,
      answeredAt: DateTime.now().millisecondsSinceEpoch,
    );
    dailyQuestion = DailyQuestionState(
      date: dailyQuestion.date,
      question: dailyQuestion.question,
      answers: nextMap,
    );
    _bumpLovePoints(4);
    notifyListeners();
    send({'type': 'daily_question_answer', 'answer': ans});
  }

  void nextDailyQuestion({String? customQuestion}) {
    const pool = [
      '如果今天能瞬间出现在对方城市 2 小时，最想一起干嘛？',
      '最近一件让你觉得我超可爱的小事是什么？',
      '下一次见面，你最想先给对方一个什么样的拥抱？',
      '今天心情如果是一种天气，你觉得是什么？为什么？',
      '我们之间让你印象最深的一次聊天是在什么时候？',
      '如果一起去一个没去过的地方旅行，你最想带我去哪里？',
      '今天有没有哪一瞬间突然很想我？',
    ];
    final idx = pool.indexOf(dailyQuestion.question);
    final nextQ = (customQuestion != null && customQuestion.trim().isNotEmpty)
        ? customQuestion.trim()
        : pool[(idx + 1) % pool.length];
    dailyQuestion = DailyQuestionState(
      date: DateTime.now().toIso8601String().substring(0, 10),
      question: nextQ,
      answers: const {},
    );
    notifyListeners();
    send({
      'type': 'daily_question_next',
      if (customQuestion != null && customQuestion.trim().isNotEmpty)
        'question': customQuestion.trim(),
    });
  }

  // 10: 今天吃什么 / 小事决定转盘
  void updateDecisionWheel(String title, List<String> options) {
    final clean = options.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (clean.length < 2) return;
    decisionWheel = DecisionWheelState(
      title: title.trim().isEmpty ? '今天吃什么？' : title.trim(),
      options: clean,
    );
    notifyListeners();
    send({'type': 'wheel_update', 'title': decisionWheel.title, 'options': clean});
  }

  void spinDecisionWheel(String result) {
    decisionWheel = DecisionWheelState(
      title: decisionWheel.title,
      options: decisionWheel.options,
      lastResult: result,
      spunBy: userName.isEmpty ? '宝宝' : userName,
      spunAt: DateTime.now().millisecondsSinceEpoch,
    );
    notifyListeners();
    send({'type': 'wheel_spin', 'result': result});
  }

  void sendStroke(DrawStroke stroke) {
    strokes = [...strokes, stroke];
    notifyListeners();
    send({'type': 'draw_stroke', 'stroke': stroke.toJson()});
  }

  void undoStroke() {
    for (int i = strokes.length - 1; i >= 0; i--) {
      if (strokes[i].userId == userId || !isConnected) {
        strokes = [...strokes]..removeAt(i);
        notifyListeners();
        break;
      }
    }
    send({'type': 'draw_undo'});
  }

  void clearStrokes() {
    strokes = [];
    notifyListeners();
    send({'type': 'draw_clear'});
  }

  void updateMood(String mood, {String? note}) {
    final name = userName.isEmpty ? '我' : userName;
    moods = {
      ...moods,
      userId: MoodData(
        userId: userId,
        name: name,
        mood: mood,
        note: note,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    };
    notifyListeners();
    send({'type': 'mood_update', 'mood': mood, if (note != null) 'note': note});
  }

  void _bumpLovePoints(int delta) {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final earnedToday = nest.dailyLoveDate == today ? nest.dailyLoveEarned : 0;
    final remaining = (dailyLoveCap - earnedToday).clamp(0, dailyLoveCap);
    final actual = delta.clamp(0, remaining);
    if (actual <= 0) return;

    final nextPoints = (nest.lovePoints + actual).clamp(0, maxLovePoints);
    nest = NestData(
      petName: nest.petName,
      petType: nest.petType,
      petHappiness: nest.petHappiness,
      petHunger: nest.petHunger,
      lovePoints: nextPoints,
      dailyLoveEarned: earnedToday + actual,
      dailyLoveDate: today,
      ownedItems: nest.ownedItems,
      placedItems: nest.placedItems,
    );
    if (loveHistory.isNotEmpty) {
      final updated = [...loveHistory];
      updated[updated.length - 1] = nextPoints;
      loveHistory = updated;
    }
  }

  static const Map<String, int> _furniturePrices = {
    'sofa': 30,
    'plant': 15,
    'lamp': 20,
    'rug': 25,
    'tv': 45,
    'bed': 35,
  };

  void nestAction(
    String action, {
    String? itemId,
    double? x,
    double? y,
    String? petName,
    String? petType,
  }) {
    var happiness = nest.petHappiness;
    var hunger = nest.petHunger;
    var points = nest.lovePoints;
    var dailyEarned = nest.dailyLoveEarned;
    var dailyDate = nest.dailyLoveDate;
    var name = nest.petName;
    var type = nest.petType;
    var owned = [...nest.ownedItems];
    var placed = [...nest.placedItems];

    if (action == 'feed_pet') {
      if (points < 5) {
        lastError = '心动值不足 5 点，去互动一下攒点心动值吧';
        notifyListeners();
        return;
      }
      points -= 5;
      hunger = (hunger + 25).clamp(0, 100);
      happiness = (happiness + 10).clamp(0, 100);
    } else if (action == 'pet_cat') {
      happiness = (happiness + 5).clamp(0, 100);
      _bumpLovePoints(1);
      points = nest.lovePoints;
      dailyEarned = nest.dailyLoveEarned;
      dailyDate = nest.dailyLoveDate;
    } else if (action == 'play_pet') {
      happiness = (happiness + 12).clamp(0, 100);
      hunger = (hunger - 5).clamp(0, 100);
      _bumpLovePoints(3);
      points = nest.lovePoints;
      dailyEarned = nest.dailyLoveEarned;
      dailyDate = nest.dailyLoveDate;
    } else if (action == 'rename_pet' &&
        petName != null &&
        petName.trim().isNotEmpty) {
      name = petName.trim().length > 12
          ? petName.trim().substring(0, 12)
          : petName.trim();
    } else if (action == 'change_pet_type' && petType != null) {
      type = petType;
    } else if (action == 'buy_furniture' && itemId != null) {
      final price = _furniturePrices[itemId] ?? 20;
      if (owned.contains(itemId)) {
        lastError = '已经拥有这件家具啦';
        notifyListeners();
        return;
      }
      if (points < price) {
        lastError = '心动值不足，需要 $price 点';
        notifyListeners();
        return;
      }
      points -= price;
      owned.add(itemId);
      placed.add(FurniturePlacement(itemId: itemId, x: 0.5, y: 0.65));
    } else if (action == 'place_furniture' &&
        itemId != null &&
        owned.contains(itemId)) {
      final nx = (x ?? 0.5).clamp(0.08, 0.92);
      final ny = (y ?? 0.65).clamp(0.2, 0.88);
      final idx = placed.indexWhere((p) => p.itemId == itemId);
      if (idx >= 0) {
        placed[idx] = FurniturePlacement(itemId: itemId, x: nx, y: ny);
      } else {
        placed.add(FurniturePlacement(itemId: itemId, x: nx, y: ny));
      }
    }

    nest = NestData(
      petName: name,
      petType: type,
      petHappiness: happiness,
      petHunger: hunger,
      lovePoints: points,
      dailyLoveEarned: dailyEarned,
      dailyLoveDate: dailyDate,
      ownedItems: owned,
      placedItems: placed,
    );
    notifyListeners();

    send({
      'type': 'nest_action',
      'action': action,
      if (itemId != null) 'itemId': itemId,
      if (x != null) 'x': x,
      if (y != null) 'y': y,
      if (petName != null) 'petName': petName,
      if (petType != null) 'petType': petType,
    });
  }

  bool _checkLocalGomokuWinner(
      List<List<int>> board, int row, int col, int player) {
    const dirs = [
      [0, 1],
      [1, 0],
      [1, 1],
      [1, -1],
    ];
    for (final d in dirs) {
      int count = 1;
      for (int s = 1; s < 5; s++) {
        final r = row + d[0] * s;
        final c = col + d[1] * s;
        if (r < 0 || r >= 15 || c < 0 || c >= 15 || board[r][c] != player) {
          break;
        }
        count++;
      }
      for (int s = 1; s < 5; s++) {
        final r = row - d[0] * s;
        final c = col - d[1] * s;
        if (r < 0 || r >= 15 || c < 0 || c >= 15 || board[r][c] != player) {
          break;
        }
        count++;
      }
      if (count >= 5) return true;
    }
    return false;
  }

  void makeGomokuMove(int row, int col) {
    if (gomoku.winner != 0 ||
        row < 0 ||
        row >= 15 ||
        col < 0 ||
        col >= 15) {
      return;
    }
    if (gomoku.board[row][col] != 0) return;

    if (!isConnected) {
      final newBoard = gomoku.board.map((r) => [...r]).toList();
      final player = gomoku.currentTurn;
      newBoard[row][col] = player;
      final hist = [
        ...gomoku.moveHistory,
        GomokuMove(row: row, col: col, player: player)
      ];
      final won = _checkLocalGomokuWinner(newBoard, row, col, player);
      gomoku = GomokuData(
        board: newBoard,
        currentTurn: won ? player : (player == 1 ? 2 : 1),
        winner: won ? player : 0,
        lastMove: {'row': row, 'col': col},
        moveHistory: hist,
      );
      if (won) _bumpLovePoints(15);
      notifyListeners();
      return;
    }

    send({'type': 'game_move', 'row': row, 'col': col});
  }

  void undoGomoku() {
    if (!isConnected) {
      if (gomoku.moveHistory.isEmpty || gomoku.winner != 0) return;
      final hist = [...gomoku.moveHistory];
      final last = hist.removeLast();
      final newBoard = gomoku.board.map((r) => [...r]).toList();
      newBoard[last.row][last.col] = 0;
      final prev = hist.isNotEmpty ? hist.last : null;
      gomoku = GomokuData(
        board: newBoard,
        currentTurn: last.player,
        winner: 0,
        lastMove: prev == null ? null : {'row': prev.row, 'col': prev.col},
        moveHistory: hist,
      );
      notifyListeners();
      return;
    }
    send({'type': 'game_undo'});
  }

  void resetGomoku() {
    gomoku = GomokuData.empty();
    notifyListeners();
    send({'type': 'game_reset'});
  }

  void addWish(String title) {
    final t = title.trim();
    if (t.isEmpty) return;
    wishes = [
      WishItem(
        id: 'w_${DateTime.now().millisecondsSinceEpoch}',
        title: t,
        done: false,
        createdBy: userName.isEmpty ? '我' : userName,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ),
      ...wishes,
    ];
    notifyListeners();
    send({'type': 'wish_add', 'title': t});
  }

  void toggleWish(String id) {
    wishes = wishes.map((w) {
      if (w.id != id) return w;
      final nextDone = !w.done;
      if (nextDone) _bumpLovePoints(10);
      return WishItem(
        id: w.id,
        title: w.title,
        done: nextDone,
        createdBy: w.createdBy,
        createdAt: w.createdAt,
      );
    }).toList();
    notifyListeners();
    send({'type': 'wish_toggle', 'id': id});
  }

  void deleteWish(String id) {
    wishes = wishes.where((w) => w.id != id).toList();
    notifyListeners();
    send({'type': 'wish_delete', 'id': id});
  }

  void setAnniversaryDate(String date) {
    if (date.trim().isEmpty) return;
    anniversaryDate = date.trim();
    notifyListeners();
    send({'type': 'anniversary_set', 'date': anniversaryDate});
  }

  Future<void> setAnniversaryPhoto(String base64) async {
    if (base64.isEmpty) return;
    anniversaryPhotoBase64 = base64;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('anniversaryPhotoBase64', base64);
    send({'type': 'anniversary_photo_set', 'photoBase64': base64});
  }

  void syncMedia({
    required String title,
    required String url,
    required String action,
    required int positionSec,
  }) {
    mediaSync = MediaSyncData(
      title: title,
      url: url,
      action: action,
      positionSec: positionSec,
      updatedBy: userId,
      updatedAt: DateTime.now().millisecondsSinceEpoch,
    );
    notifyListeners();
    send({
      'type': 'media_sync',
      'title': title,
      'url': url,
      'action': action,
      'positionSec': positionSec,
    });
  }

  void requestPartnerStatus() {
    send({
      'type': 'status_request',
      'requestId': 'req_${DateTime.now().millisecondsSinceEpoch}',
    });
  }

  void respondToStatusRequest({
    required bool granted,
    int durationMinutes = 60,
  }) {
    final req = pendingStatusRequest;
    if (req == null) return;
    send({
      'type': 'status_response',
      'requestId': req.requestId,
      'requesterId': req.requesterId,
      'granted': granted,
      'durationMinutes': durationMinutes,
    });
    pendingStatusRequest = null;
    notifyListeners();
  }

  void revokePartnerStatus(String targetUserId) {
    send({'type': 'status_revoke', 'targetUserId': targetUserId});
  }

  void requestPartnerScreen() {
    send({
      'type': 'screen_request',
      'requestId': 'scr_${DateTime.now().millisecondsSinceEpoch}',
    });
  }

  Future<void> respondToScreenRequest({
    required bool granted,
    int durationMinutes = 15,
  }) async {
    final req = pendingScreenRequest;
    if (req == null) return;
    pendingScreenRequest = null;

    if (!granted) {
      send({
        'type': 'screen_response',
        'requestId': req.requestId,
        'requesterId': req.requesterId,
        'granted': false,
      });
      notifyListeners();
      return;
    }

    NativeBridge.setScreenShareCallbacks(
      onFrame: (frameBase64, width, height) {
        if (!isConnected || !isSharingMyScreen) return;
        send({
          'type': 'screen_frame',
          'frameBase64': frameBase64,
          'width': width,
          'height': height,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
      },
      onStopped: () {
        if (isSharingMyScreen) {
          isSharingMyScreen = false;
          screenShareSession = null;
          send({'type': 'screen_stop'});
          notifyListeners();
        }
      },
    );

    final started = await NativeBridge.startScreenShare();
    if (started) {
      isSharingMyScreen = true;
      screenShareSession = ScreenShareSession(
        active: true,
        sharerId: userId,
        viewerId: req.requesterId,
        grantedUntil:
            DateTime.now().millisecondsSinceEpoch + durationMinutes * 60000,
      );
      send({
        'type': 'screen_response',
        'requestId': req.requestId,
        'requesterId': req.requesterId,
        'granted': true,
        'durationMinutes': durationMinutes,
      });
    } else {
      isSharingMyScreen = false;
      send({
        'type': 'screen_response',
        'requestId': req.requestId,
        'requesterId': req.requesterId,
        'granted': false,
      });
      lastError = '未能开启系统录屏权限（iOS 或未授权系统弹窗时暂不支持共享）';
    }
    notifyListeners();
  }

  Future<void> stopScreenShare() async {
    if (isSharingMyScreen) {
      await NativeBridge.stopScreenShare();
      isSharingMyScreen = false;
    }
    screenShareSession = null;
    latestScreenFrameBytes = null;
    send({'type': 'screen_stop'});
    notifyListeners();
  }

  void clearLatestPoke() {
    latestIncomingPoke = null;
    notifyListeners();
  }

  void clearError() {
    lastError = null;
    notifyListeners();
  }
}
