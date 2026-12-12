import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:battery_plus/battery_plus.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/io.dart';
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
  String? lastError;

  Map<String, RoomMember> members = {};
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

  Future<void> loadSavedConfig() async {
    final prefs = await SharedPreferences.getInstance();
    serverUrl = prefs.getString('serverUrl') ?? '';
    roomCode = prefs.getString('roomCode') ?? '';
    userId = prefs.getString('userId') ?? '';
    userName = prefs.getString('userName') ?? '';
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
    final resp = await _postWithDnsFallback(Uri.parse('$base/api/rooms'));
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

  /// 当国内运营商 DNS 把 workers.dev 解析到异常 IP 导致连接超时时，自动通过 DoH (阿里公共 DNS) 解析真实 IP 直连
  Future<List<InternetAddress>> _resolveHostSafely(String host) async {
    try {
      final sysIps = await InternetAddress.lookup(host).timeout(const Duration(seconds: 4));
      if (sysIps.isNotEmpty) {
        final first = sysIps.first.address;
        // 常见异常解析特征：IPv6 假地址或已知非 Cloudflare IP
        if (!host.endsWith('.workers.dev') || first.startsWith('104.') || first.startsWith('172.64.') || first.startsWith('172.67.') || first.startsWith('162.159.')) {
          return sysIps;
        }
      }
    } catch (_) {}

    // 尝试通过阿里公共 DoH 解析 A 记录
    try {
      final dohResp = await http
          .get(Uri.parse('https://223.5.5.5/resolve?name=${Uri.encodeComponent(host)}&type=A'))
          .timeout(const Duration(seconds: 5));
      if (dohResp.statusCode == 200) {
        final json = jsonDecode(dohResp.body) as Map<String, dynamic>;
        final answers = (json['Answer'] as List<dynamic>? ?? []);
        final list = <InternetAddress>[];
        for (final a in answers) {
          final map = a as Map<String, dynamic>;
          if ((map['type'] as num?)?.toInt() == 1 && map['data'] is String) {
            final parsed = InternetAddress.tryParse(map['data'] as String);
            if (parsed != null) list.add(parsed);
          }
        }
        if (list.isNotEmpty) return list;
      }
    } catch (_) {}

    // 兜底 Cloudflare 泛播 IP（仅用于 *.workers.dev）
    if (host.endsWith('.workers.dev')) {
      return [
        InternetAddress('104.21.33.102'),
        InternetAddress('172.67.189.205'),
      ];
    }
    return await InternetAddress.lookup(host).timeout(const Duration(seconds: 6));
  }

  Future<http.Response> _postWithDnsFallback(Uri uri) async {
    try {
      return await http.post(uri).timeout(const Duration(seconds: 7));
    } catch (_) {
      final addrs = await _resolveHostSafely(uri.host);
      Exception? lastErr;
      for (final addr in addrs) {
        try {
          final client = HttpClient();
          client.connectionFactory = (Uri targetUri, String? proxyHost, int? proxyPort) {
            return Socket.startConnect(addr, targetUri.port);
          };
          client.connectionTimeout = const Duration(seconds: 10);
          try {
            final req = await client.postUrl(uri).timeout(const Duration(seconds: 10));
            final resp = await req.close().timeout(const Duration(seconds: 10));
            final body = await resp.transform(utf8.decoder).join();
            return http.Response(body, resp.statusCode);
          } finally {
            client.close(force: true);
          }
        } catch (e) {
          lastErr = Exception(e.toString());
        }
      }
      throw lastErr ?? Exception('连接服务器超时');
    }
  }

  Future<WebSocketChannel> _connectWsWithFallback(Uri uri) async {
    try {
      final ch = WebSocketChannel.connect(uri);
      await ch.ready.timeout(const Duration(seconds: 8));
      return ch;
    } catch (_) {
      final addrs = await _resolveHostSafely(uri.host);
      Exception? lastErr;
      for (final addr in addrs) {
        try {
          final client = HttpClient();
          client.connectionFactory = (Uri targetUri, String? proxyHost, int? proxyPort) {
            return Socket.startConnect(addr, targetUri.port);
          };
          client.connectionTimeout = const Duration(seconds: 10);
          final ws = await WebSocket.connect(
            uri.toString(),
            customClient: client,
          ).timeout(const Duration(seconds: 10));
          return IOWebSocketChannel(ws);
        } catch (e) {
          lastErr = Exception(e.toString());
        }
      }
      throw lastErr ?? Exception('WebSocket 连接超时');
    }
  }

  Future<void> connect() async {
    if (serverUrl.isEmpty || roomCode.isEmpty) return;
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
      final ch = await _connectWsWithFallback(uri);
      _channel = ch;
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

  // 业务操作封装
  void sendWidgetNote(String note, {String? photoBase64}) {
    send({
      'type': 'widget_update',
      'note': note,
      if (photoBase64 != null) 'photoBase64': photoBase64,
    });
  }

  void sendPoke(String pattern, {List<int>? customPattern, String? message}) {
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

  void undoStroke() => send({'type': 'draw_undo'});
  void clearStrokes() => send({'type': 'draw_clear'});

  void updateMood(String mood, {String? note}) {
    send({'type': 'mood_update', 'mood': mood, if (note != null) 'note': note});
  }

  void nestAction(String action, {String? itemId, double? x, double? y, String? petName}) {
    send({
      'type': 'nest_action',
      'action': action,
      if (itemId != null) 'itemId': itemId,
      if (x != null) 'x': x,
      if (y != null) 'y': y,
      if (petName != null) 'petName': petName,
    });
  }

  void makeGomokuMove(int row, int col) {
    send({'type': 'game_move', 'row': row, 'col': col});
  }

  void resetGomoku() => send({'type': 'game_reset'});

  void syncMedia({
    required String title,
    required String url,
    required String action,
    required int positionSec,
  }) {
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
