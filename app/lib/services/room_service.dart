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
  // 默认后端地址（用户部署 Cloudflare Workers 后可在 App 登录页修改并自动保存）
  String serverUrl = '';
  String roomCode = '';
  String userId = '';
  String userName = '';
  String deviceName = Platform.isIOS ? 'iPhone' : 'Android';

  bool isConnected = false;
  bool isConnecting = false;
  bool isLocalDemoMode = false;
  String? lastError;

  Map<String, RoomMember> members = {};
  String anniversaryDate = DateTime.now().toIso8601String().substring(0, 10);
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

  WebSocketChannel? _channel;
  StreamSubscription? _sub;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  Timer? _statusReportTimer;
  bool _manualDisconnect = false;

  final Battery _battery = Battery();
  final Connectivity _connectivity = Connectivity();

  Future<void> enterLocalDemoMode({String name = '小夏'}) async {
    isLocalDemoMode = true;
    isConnected = false;
    isConnecting = false;
    userName = name.trim().isEmpty ? '小夏' : name.trim();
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
    if (serverUrl == 'local://demo') {
      isLocalDemoMode = true;
    }
    if (userId.isEmpty) {
      userId = 'u_${DateTime.now().millisecondsSinceEpoch}_${(100 + DateTime.now().millisecond % 899)}';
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
    userName = name.trim().isEmpty ? '我' : name.trim();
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

  Future<void> connect() async {
    if (serverUrl.isEmpty || roomCode.isEmpty || isLocalDemoMode || serverUrl == 'local://demo') {
      return;
    }
    _manualDisconnect = false;
    _reconnectTimer?.cancel();
    isConnecting = true;
    lastError = null;
    notifyListeners();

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
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        send({'type': 'ping'});
      });

      _statusReportTimer?.cancel();
      _reportMyPhoneStatus();
      _statusReportTimer = Timer.periodic(const Duration(seconds: 45), (_) {
        _reportMyPhoneStatus();
      });
    } catch (e) {
      _handleDisconnect('无法连接服务器: $e');
    }
  }

  void _handleDisconnect(String reason) {
    isConnected = false;
    isConnecting = false;
    lastError = reason;
    _heartbeatTimer?.cancel();
    _statusReportTimer?.cancel();
    notifyListeners();

    if (!_manualDisconnect) {
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(const Duration(seconds: 4), () {
        if (!_manualDisconnect && serverUrl.isNotEmpty && roomCode.isNotEmpty) {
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
          widgetNote = WidgetNoteData.fromJson(msg['widget'] as Map<String, dynamic>);
          if (msg['lovePoints'] != null) {
            nest = NestData(
              petName: nest.petName,
              petType: nest.petType,
              petHappiness: nest.petHappiness,
              petHunger: nest.petHunger,
              lovePoints: (msg['lovePoints'] as num).toInt(),
              ownedItems: nest.ownedItems,
              placedItems: nest.placedItems,
            );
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
            nest = NestData(
              petName: nest.petName,
              petType: nest.petType,
              petHappiness: nest.petHappiness,
              petHunger: nest.petHunger,
              lovePoints: (msg['lovePoints'] as num).toInt(),
              ownedItems: nest.ownedItems,
              placedItems: nest.placedItems,
            );
          }
          if (poke.senderId != userId) {
            latestIncomingPoke = poke;
            NativeBridge.vibratePattern(poke.pattern, customPattern: poke.customPattern);
          }
          break;
        case 'draw_stroke':
          final stroke = DrawStroke.fromJson(msg['stroke'] as Map<String, dynamic>);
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
            nest = NestData(
              petName: nest.petName,
              petType: nest.petType,
              petHappiness: nest.petHappiness,
              petHunger: nest.petHunger,
              lovePoints: (msg['lovePoints'] as num).toInt(),
              ownedItems: nest.ownedItems,
              placedItems: nest.placedItems,
            );
          }
          break;
        case 'wishes_updated':
          wishes = (msg['wishes'] as List<dynamic>? ?? [])
              .map((e) => WishItem.fromJson(e as Map<String, dynamic>))
              .toList();
          if (msg['lovePoints'] != null) {
            nest = NestData(
              petName: nest.petName,
              petType: nest.petType,
              petHappiness: nest.petHappiness,
              petHunger: nest.petHunger,
              lovePoints: (msg['lovePoints'] as num).toInt(),
              ownedItems: nest.ownedItems,
              placedItems: nest.placedItems,
            );
          }
          break;
        case 'anniversary_updated':
          anniversaryDate = msg['anniversaryDate'] as String? ?? anniversaryDate;
          break;
        case 'media_synced':
          mediaSync = MediaSyncData.fromJson(msg['mediaSync'] as Map<String, dynamic>);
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
            statusPermissionGrantedUntil = (msg['grantedUntil'] as num?)?.toInt();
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
          final parsed = PhoneStatusData.fromJson(msg['status'] as Map<String, dynamic>);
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

  void _applyInitState(Map<String, dynamic> state) {
    _applyMembers(state['members'] as Map<String, dynamic>? ?? {});
    if (state['anniversaryDate'] is String) {
      anniversaryDate = state['anniversaryDate'] as String;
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
    if (state['widget'] != null) {
      widgetNote = WidgetNoteData.fromJson(state['widget'] as Map<String, dynamic>);
    } else {
      widgetNote = null;
    }
    strokes = (state['strokes'] as List<dynamic>? ?? [])
        .map((e) => DrawStroke.fromJson(e as Map<String, dynamic>))
        .toList();

    final rawMoods = state['moods'] as Map<String, dynamic>? ?? {};
    moods = rawMoods.map((k, v) => MapEntry(k, MoodData.fromJson(v as Map<String, dynamic>)));

    if (state['nest'] != null) {
      nest = NestData.fromJson(state['nest'] as Map<String, dynamic>);
    }
    if (state['gomoku'] != null) {
      gomoku = GomokuData.fromJson(state['gomoku'] as Map<String, dynamic>);
    }
    if (state['mediaSync'] != null) {
      mediaSync = MediaSyncData.fromJson(state['mediaSync'] as Map<String, dynamic>);
    }
    final rawStatuses = state['phoneStatuses'] as Map<String, dynamic>? ?? {};
    phoneStatuses = rawStatuses.map(
      (k, v) => MapEntry(k, PhoneStatusData.fromJson(v as Map<String, dynamic>)),
    );
    statusPermissionGrantedUntil = (state['statusPermissionGrantedUntil'] as num?)?.toInt();
    if (state['screenShare'] != null) {
      screenShareSession = ScreenShareSession.fromJson(state['screenShare'] as Map<String, dynamic>);
    } else {
      screenShareSession = null;
    }
    recentPokes = (state['recentPokes'] as List<dynamic>? ?? [])
        .map((e) => PokeItem.fromJson(e as Map<String, dynamic>))
        .toList();
    _syncNativeWidget();
  }

  void _applyMembers(Map<String, dynamic> raw) {
    members = raw.map((k, v) => MapEntry(k, RoomMember.fromJson(v as Map<String, dynamic>)));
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

  Future<void> _reportMyPhoneStatus() async {
    if (!isConnected) return;
    try {
      final level = await _battery.batteryLevel;
      final state = await _battery.batteryState;
      final conn = await _connectivity.checkConnectivity();
      String netName = '离线';
      if (conn.contains(ConnectivityResult.wifi)) {
        netName = 'Wi-Fi';
      } else if (conn.contains(ConnectivityResult.mobile)) {
        netName = '移动网络';
      } else if (conn.contains(ConnectivityResult.ethernet)) {
        netName = '有线网络';
      }
      send({
        'type': 'status_report',
        'batteryLevel': level,
        'isCharging': state == BatteryState.charging || state == BatteryState.full,
        'networkType': netName,
        'isScreenOn': true,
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

  // 业务操作封装（支持在线同步 + 本地即时响应/演示模式）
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

  void sendPoke(String pattern, {List<int>? customPattern, String? message}) {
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
    final nextPoints = (nest.lovePoints + delta).clamp(0, 99999);
    nest = NestData(
      petName: nest.petName,
      petType: nest.petType,
      petHappiness: nest.petHappiness,
      petHunger: nest.petHunger,
      lovePoints: nextPoints,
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
    // 本地即时更新（离线/演示模式同样可流畅互动，在线时服务器广播会保持一致）
    var happiness = nest.petHappiness;
    var hunger = nest.petHunger;
    var points = nest.lovePoints;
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
      points += 1;
    } else if (action == 'play_pet') {
      happiness = (happiness + 12).clamp(0, 100);
      hunger = (hunger - 5).clamp(0, 100);
      points += 3;
    } else if (action == 'rename_pet' && petName != null && petName.trim().isNotEmpty) {
      name = petName.trim().length > 12 ? petName.trim().substring(0, 12) : petName.trim();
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
    } else if (action == 'place_furniture' && itemId != null && owned.contains(itemId)) {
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

  bool _checkLocalGomokuWinner(List<List<int>> board, int row, int col, int player) {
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
        if (r < 0 || r >= 15 || c < 0 || c >= 15 || board[r][c] != player) break;
        count++;
      }
      for (int s = 1; s < 5; s++) {
        final r = row - d[0] * s;
        final c = col - d[1] * s;
        if (r < 0 || r >= 15 || c < 0 || c >= 15 || board[r][c] != player) break;
        count++;
      }
      if (count >= 5) return true;
    }
    return false;
  }

  void makeGomokuMove(int row, int col) {
    if (gomoku.winner != 0 || row < 0 || row >= 15 || col < 0 || col >= 15) return;
    if (gomoku.board[row][col] != 0) return;

    if (!isConnected) {
      // 离线/单机双人同屏模式：黑白交替落子并即时判胜负
      final newBoard = gomoku.board.map((r) => [...r]).toList();
      final player = gomoku.currentTurn;
      newBoard[row][col] = player;
      final hist = [...gomoku.moveHistory, GomokuMove(row: row, col: col, player: player)];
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

  void respondToStatusRequest({required bool granted, int durationMinutes = 60}) {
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
        grantedUntil: DateTime.now().millisecondsSinceEpoch + durationMinutes * 60000,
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
