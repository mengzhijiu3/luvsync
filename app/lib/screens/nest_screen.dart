import 'package:flutter/material.dart';
import '../services/room_service.dart';

class NestScreen extends StatefulWidget {
  final RoomService service;
  const NestScreen({super.key, required this.service});

  @override
  State<NestScreen> createState() => _NestScreenState();
}

class _NestScreenState extends State<NestScreen> {
  String? _placingItemId;

  static const _catalog = <String, Map<String, dynamic>>{
    'rug': {'name': '云朵地毯', 'icon': '☁️', 'price': 25},
    'plant': {'name': '龟背竹绿植', 'icon': '🪴', 'price': 15},
    'lamp': {'name': '暖光落地灯', 'icon': '🛋️', 'price': 20},
    'sofa': {'name': '奶油双人沙发', 'icon': '🪑', 'price': 30},
    'bed': {'name': '猫咪小窝垫', 'icon': '🛏️', 'price': 35},
    'tv': {'name': '复古投影仪', 'icon': '📽️', 'price': 45},
  };

  void _renamePetDialog() {
    final ctrl = TextEditingController(text: widget.service.nest.petName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('给共同宠物改名'),
        content: TextField(
          controller: ctrl,
          maxLength: 12,
          decoration: const InputDecoration(hintText: '输入可爱的名字'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          FilledButton(
            onPressed: () {
              widget.service.nestAction('rename_pet', petName: ctrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final nest = widget.service.nest;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: _renamePetDialog,
                      child: Row(
                        children: [
                          const Text('🐱', style: TextStyle(fontSize: 28)),
                          const SizedBox(width: 8),
                          Text(
                            nest.petName,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.edit, size: 15, color: Colors.grey),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Chip(
                      avatar: const Icon(Icons.favorite, color: Color(0xFFFF4D6D), size: 16),
                      label: Text('心动值 ${nest.lovePoints}'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('开心度 ${nest.petHappiness}%', style: const TextStyle(fontSize: 12)),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(value: nest.petHappiness / 100),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('饱腹度 ${nest.petHunger}%', style: const TextStyle(fontSize: 12)),
                          const SizedBox(height: 4),
                          LinearProgressIndicator(value: nest.petHunger / 100),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // 小窝房间画布
                LayoutBuilder(
                  builder: (context, constraints) {
                    const roomHeight = 210.0;
                    return GestureDetector(
                      onTapDown: (details) {
                        if (_placingItemId == null) return;
                        final x = (details.localPosition.dx / constraints.maxWidth).clamp(0.08, 0.92);
                        final y = (details.localPosition.dy / roomHeight).clamp(0.2, 0.88);
                        widget.service.nestAction('place_furniture', itemId: _placingItemId, x: x, y: y);
                        setState(() => _placingItemId = null);
                      },
                      child: Container(
                        height: roomHeight,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFFFF1E6), Color(0xFFFFE5D9)],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _placingItemId != null ? const Color(0xFFFF4D6D) : Colors.orange.shade100,
                            width: _placingItemId != null ? 2 : 1,
                          ),
                        ),
                        child: Stack(
                          children: [
                            if (_placingItemId != null)
                              const Align(
                                alignment: Alignment.topCenter,
                                child: Padding(
                                  padding: EdgeInsets.only(top: 8),
                                  child: Chip(label: Text('点击房间任意位置摆放家具')),
                                ),
                              ),
                            ...nest.placedItems.map((item) {
                              final meta = _catalog[item.itemId];
                              return Positioned(
                                left: item.x * constraints.maxWidth - 20,
                                top: item.y * roomHeight - 20,
                                child: Text(
                                  meta?['icon'] as String? ?? '🪴',
                                  style: const TextStyle(fontSize: 34),
                                ),
                              );
                            }),
                            const Align(
                              alignment: Alignment.center,
                              child: Text('🐈', style: TextStyle(fontSize: 48)),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: () => widget.service.nestAction('pet_cat'),
                        icon: const Icon(Icons.pets),
                        label: const Text('摸摸头 (+1心动)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => widget.service.nestAction('feed_pet'),
                        icon: const Icon(Icons.rice_bowl_outlined),
                        label: const Text('喂食 (-5心动)'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('小窝家具店（传纸条/震动/下棋都能赚心动值）',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                ..._catalog.entries.map((e) {
                  final id = e.key;
                  final info = e.value;
                  final owned = nest.ownedItems.contains(id);
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Text(info['icon'] as String, style: const TextStyle(fontSize: 28)),
                    title: Text(info['name'] as String),
                    subtitle: Text(owned ? '已拥有 · 点击右侧可调整摆放位置' : '需要 ${info['price']} 心动值'),
                    trailing: owned
                        ? OutlinedButton(
                            onPressed: () => setState(() => _placingItemId = id),
                            child: Text(_placingItemId == id ? '点击上方房间' : '摆放'),
                          )
                        : FilledButton(
                            onPressed: () => widget.service.nestAction('buy_furniture', itemId: id),
                            child: const Text('购买'),
                          ),
                  );
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
