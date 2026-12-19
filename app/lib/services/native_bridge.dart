import 'dart:io';
import 'package:flutter/services.dart';

class NativeBridge {
  static const MethodChannel _channel = MethodChannel('com.luvsync.app/native');
  static bool _handlerRegistered = false;

  static void Function(String frameBase64, int width, int height)? _onScreenFrame;
  static void Function()? _onScreenShareStopped;

  static void _ensureHandler() {
    if (_handlerRegistered) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onScreenFrame') {
        final args = call.arguments as Map<dynamic, dynamic>?;
        final b64 = args?['frameBase64'] as String?;
        final w = (args?['width'] as num?)?.toInt() ?? 0;
        final h = (args?['height'] as num?)?.toInt() ?? 0;
        if (b64 != null && b64.isNotEmpty) {
          _onScreenFrame?.call(b64, w, h);
        }
      } else if (call.method == 'onScreenShareStopped') {
        _onScreenShareStopped?.call();
      }
    });
  }

  static void setScreenShareCallbacks({
    required void Function(String frameBase64, int width, int height) onFrame,
    required void Function() onStopped,
  }) {
    _ensureHandler();
    _onScreenFrame = onFrame;
    _onScreenShareStopped = onStopped;
  }

  /// 启动后台保活前台服务（减少切后台/锁屏断连）
  static Future<void> startKeepAlive() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('startKeepAlive');
    } catch (_) {}
  }

  static Future<void> stopKeepAlive() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('stopKeepAlive');
    } catch (_) {}
  }

  static Future<bool> isIgnoringBatteryOptimizations() async {
    if (!Platform.isAndroid) return true;
    try {
      final res = await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations');
      return res ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> requestIgnoreBatteryOptimizations() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('requestIgnoreBatteryOptimizations');
    } catch (_) {}
  }

  /// 安卓 13+ 请求运行时通知权限，确保后台震动弹窗与前台保活栏可见
  static Future<void> requestNotificationPermission() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('requestNotificationPermission');
    } catch (_) {}
  }

  /// 打开系统应用详情页（方便开启「自启动 / 后台无限制运行」）
  static Future<void> openAppSettings() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('openAppSettings');
    } catch (_) {}
  }

  /// 检测屏幕是否真正点亮且已解锁
  static Future<bool> isScreenOn() async {
    if (!Platform.isAndroid) return true;
    try {
      final res = await _channel.invokeMethod<bool>('isScreenOn');
      return res ?? false;
    } catch (_) {
      return true;
    }
  }

  /// 即使 App 在后台也弹出系统级高优先级横幅/锁屏提醒
  static Future<void> showPokePopup({
    required String senderName,
    required String title,
    String message = '',
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('showPokePopup', {
        'senderName': senderName,
        'title': title,
        'message': message,
      });
    } catch (_) {}
  }

  /// 启动安卓屏幕共享（会弹出系统录屏授权提示）
  static Future<bool> startScreenShare() async {
    if (!Platform.isAndroid) return false;
    _ensureHandler();
    try {
      final ok = await _channel.invokeMethod<bool>('startScreenShare');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 停止安卓屏幕共享
  static Future<void> stopScreenShare() async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('stopScreenShare');
    } catch (_) {}
  }

  /// 触发自定义震动模式
  /// pattern: 'heartbeat' | 'sos' | 'kiss' | 'hug' | 'custom'
  static Future<void> vibratePattern(String pattern, {List<int>? customPattern}) async {
    if (!Platform.isAndroid) {
      await HapticFeedback.heavyImpact();
      return;
    }
    try {
      await _channel.invokeMethod('vibrate', {
        'pattern': pattern,
        'customPattern': customPattern,
      });
    } catch (_) {
      await HapticFeedback.vibrate();
    }
  }

  /// 更新安卓桌面小组件显示内容
  static Future<void> updateDesktopWidget({
    required String note,
    required String senderName,
    String? photoBase64,
    int lovePoints = 0,
    String petName = '糯米团',
  }) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod('updateWidget', {
        'note': note,
        'senderName': senderName,
        'photoBase64': photoBase64 ?? '',
        'lovePoints': lovePoints,
        'petName': petName,
      });
    } catch (_) {}
  }
}
