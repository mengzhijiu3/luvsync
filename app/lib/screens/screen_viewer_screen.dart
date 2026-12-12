import 'package:flutter/material.dart';
import '../services/room_service.dart';

class ScreenViewerScreen extends StatelessWidget {
  final RoomService service;
  const ScreenViewerScreen({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        final frame = service.latestScreenFrameBytes;
        final session = service.screenShareSession;
        final partnerName = service.partner?.name ?? '对方';

        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black87,
            foregroundColor: Colors.white,
            title: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: session?.active == true ? Colors.greenAccent : Colors.grey,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$partnerName 的手机屏幕',
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
            actions: [
              TextButton.icon(
                onPressed: () async {
                  await service.stopScreenShare();
                  if (context.mounted) Navigator.pop(context);
                },
                icon: const Icon(Icons.stop_circle_outlined, color: Colors.redAccent),
                label: const Text('结束观看', style: TextStyle(color: Colors.redAccent)),
              ),
            ],
          ),
          body: Center(
            child: session == null || !session.active
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.screen_share_outlined, size: 56, color: Colors.white54),
                      const SizedBox(height: 12),
                      const Text(
                        '屏幕共享已结束',
                        style: TextStyle(color: Colors.white70, fontSize: 16),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('返回'),
                      ),
                    ],
                  )
                : frame == null
                    ? const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: Color(0xFFFF4D6D)),
                          SizedBox(height: 14),
                          Text(
                            '正在等待对方画面传回...',
                            style: TextStyle(color: Colors.white70, fontSize: 14),
                          ),
                        ],
                      )
                    : InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 4.0,
                        child: Image.memory(
                          frame,
                          gaplessPlayback: true,
                          fit: BoxFit.contain,
                        ),
                      ),
          ),
        );
      },
    );
  }
}
