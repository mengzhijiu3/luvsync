import 'package:flutter/material.dart';

import '../services/room_service.dart';
import '../theme/luv_theme.dart';
import '../widgets/vector_icon.dart';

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
          body: Stack(
            children: [
              Center(
                child: session == null || !session.active
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const VectorIcon('monitor-off', size: 48, color: Colors.white, fallback: Icons.screen_share_outlined),
                          const SizedBox(height: 12),
                          const Text('屏幕共享已结束', style: LuvText.sectionTitleWhite),
                          const SizedBox(height: 18),
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                              decoration: BoxDecoration(
                                color: LuvColors.velvetRose,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text('返回', style: LuvText.labelBoldWhite),
                            ),
                          ),
                        ],
                      )
                    : frame == null
                        ? const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              CircularProgressIndicator(color: Colors.white),
                              SizedBox(height: 14),
                              Text('正在等待对方画面传回...', style: LuvText.editorialLightWhite),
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
              Positioned(
                top: 20,
                left: 18,
                right: 18,
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                        ),
                        child: const VectorIcon('arrow-left', size: 18, color: Colors.white, fallback: Icons.arrow_back),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$partnerName 的实时屏幕',
                        style: LuvText.labelBoldWhite,
                      ),
                    ),
                    GestureDetector(
                      onTap: () async {
                        await service.stopScreenShare();
                        if (context.mounted) Navigator.pop(context);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: LuvColors.velvetRose,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Text('结束观看', style: LuvText.labelBoldWhite),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
