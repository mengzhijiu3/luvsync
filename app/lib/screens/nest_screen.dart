import 'package:cached_network_image/cached_network_image.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../services/room_service.dart';
import '../theme/luv_theme.dart';
import '../widgets/vector_icon.dart';

class NestScreen extends StatefulWidget {
  final RoomService service;
  const NestScreen({super.key, required this.service});

  @override
  State<NestScreen> createState() => _NestScreenState();
}

class _NestScreenState extends State<NestScreen> {
  String? _placingItemId;
  String _petBubble = '摇摇尾巴～今天也乖乖等你们回家啦';

  static const _petImages = {
    'dog': 'https://images.unsplash.com/photo-1543466835-00a7907e9de1?w=600&q=80',
    'bunny': 'https://images.unsplash.com/photo-1585110396000-c9ffd4e4b308?w=600&q=80',
  };

  Widget _buildPetImage(String petType, {double? width, double? height}) {
    if (petType == 'cat') {
      return Image.asset(
        'assets/images/cat_avatar.jpg',
        width: width,
        height: height,
        fit: BoxFit.cover,
        gaplessPlayback: true,
      );
    }
    return CachedNetworkImage(
      imageUrl: _petImages[petType] ?? _petImages['dog']!,
      width: width,
      height: height,
      fit: BoxFit.cover,
      placeholder: (_, __) => Container(color: LuvColors.champagneBlush),
      errorWidget: (_, __, ___) => Container(color: LuvColors.champagneBlush),
    );
  }

  static const _petLabels = {
    'cat': '小猫咪',
    'dog': '小狗狗',
    'bunny': '垂耳兔',
  };

  static const _catalog = <String, Map<String, dynamic>>{
    'rug': {'name': '云朵地毯', 'icon': 'cloud', 'fb': Icons.cloud_outlined, 'price': 25},
    'plant': {'name': '龟背竹', 'icon': 'sprout', 'fb': Icons.spa_outlined, 'price': 15},
    'lamp': {'name': '暖光台灯', 'icon': 'lamp', 'fb': Icons.light_outlined, 'price': 20},
    'sofa': {'name': '奶油沙发', 'icon': 'sofa', 'fb': Icons.weekend_outlined, 'price': 30},
    'bed': {'name': '软绵小窝', 'icon': 'bed', 'fb': Icons.bed_outlined, 'price': 35},
    'tv': {'name': '小投影仪', 'icon': 'film', 'fb': Icons.movie_outlined, 'price': 45},
  };

  void _renamePetDialog() {
    final ctrl = TextEditingController(text: widget.service.nest.petName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: LuvColors.silkCream,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: const Text('给毛孩子起新名字', style: LuvText.sectionTitle),
        content: TextField(
          controller: ctrl,
          maxLength: 12,
          style: LuvText.bodyRegular,
          decoration: InputDecoration(
            hintText: '输入软萌的名字',
            hintStyle: LuvText.editorialLight,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: LuvColors.softBorder),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('算了', style: LuvText.labelBold),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: LuvColors.velvetRose,
              shape: const StadiumBorder(),
            ),
            onPressed: () {
              final next = ctrl.text.trim();
              if (next.isNotEmpty) {
                widget.service.nestAction('rename_pet', petName: next);
                setState(() => _petBubble = '嘿嘿，以后我就叫「$next」啦');
              }
              Navigator.pop(ctx);
            },
            child: const Text('就这个', style: LuvText.labelBoldWhite),
          ),
        ],
      ),
    );
  }

  void _interact(String action, String bubble) {
    widget.service.nestAction(action);
    setState(() => _petBubble = bubble);
  }

  @override
  Widget build(BuildContext context) {
    final nest = widget.service.nest;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 114),
      children: [
        // 1. 软萌宠物档案卡（参考 Widgetable & SumOne）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: LuvColors.roseSilk, width: 2.5),
                    ),
                    child: ClipOval(
                      child: SizedBox(
                        width: 66,
                        height: 66,
                        child: _buildPetImage(nest.petType, width: 66, height: 66),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: _renamePetDialog,
                          child: Row(
                            children: [
                              Text(nest.petName, style: LuvText.sectionTitle),
                              const SizedBox(width: 6),
                              const VectorIcon('pencil', size: 14, color: LuvColors.velvetRose, fallback: Icons.edit),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            StickerTag(text: '心动 ${nest.lovePoints}', color: LuvColors.champagneBlush),
                            StickerTag(text: '今日 ${nest.dailyLoveEarned}/60', color: LuvColors.butterCream),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 圆圆的宠物对话气泡
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
                decoration: BoxDecoration(
                  color: LuvColors.butterCream,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const VectorIcon('message-circle-heart', size: 16, color: LuvColors.velvetRose, fallback: Icons.chat_bubble_outline),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_petBubble, style: LuvText.bodyRegular)),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // 切换宠物类型（可爱胶囊）
              Row(
                children: _petLabels.entries.map((e) {
                  final selected = nest.petType == e.key;
                  return Expanded(
                    child: GestureDetector(
                      onTap: () {
                        widget.service.nestAction('change_pet_type', petType: e.key);
                        setState(() => _petBubble = '变身成${e.value}啦，快摸摸我');
                      },
                      child: Container(
                        margin: EdgeInsets.only(right: e.key == 'bunny' ? 0 : 8),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: selected ? LuvColors.obsidian : LuvColors.silkCream,
                          borderRadius: BorderRadius.circular(99),
                          border: selected ? null : Border.all(color: LuvColors.softBorder),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          e.value,
                          style: selected ? LuvText.labelBoldWhite : LuvText.labelBold,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // 开心度 & 饱腹度柱状对比（zero duration 防闪烁）
              SizedBox(
                height: 86,
                child: BarChart(
                  duration: Duration.zero,
                  BarChartData(
                    maxY: 100,
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          getTitlesWidget: (val, _) {
                            final label = val.toInt() == 0
                                ? '开心 ${nest.petHappiness}%'
                                : '饱腹 ${nest.petHunger}%';
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(label, style: LuvText.labelBold),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: [
                      BarChartGroupData(
                        x: 0,
                        barRods: [
                          BarChartRodData(
                            toY: nest.petHappiness.toDouble(),
                            width: 42,
                            color: LuvColors.velvetRose,
                            borderRadius: BorderRadius.circular(14),
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: 100,
                              color: LuvColors.champagneBlush,
                            ),
                          ),
                        ],
                      ),
                      BarChartGroupData(
                        x: 1,
                        barRods: [
                          BarChartRodData(
                            toY: nest.petHunger.toDouble(),
                            width: 42,
                            color: LuvColors.obsidian,
                            borderRadius: BorderRadius.circular(14),
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: 100,
                              color: LuvColors.warmLinen,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 三个圆润互动按钮
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _interact('pet_cat', '呼噜呼噜～被摸头好舒服 (+1)'),
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: LuvColors.champagneBlush,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        alignment: Alignment.center,
                        child: const Text('摸摸头 +1', style: LuvText.labelBold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _interact('play_pet', '耶！扑到毛线球啦 (+3)'),
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: LuvColors.softSage,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        alignment: Alignment.center,
                        child: const Text('逗它玩 +3', style: LuvText.labelBold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _interact('feed_pet', '啊呜啊呜～小鱼干真香 (-5)'),
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: LuvColors.velvetRose,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        alignment: Alignment.center,
                        child: const Text('喂零食 -5', style: LuvText.labelBoldWhite),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. 奶油小窝布置画布（有温暖地板与墙壁分层感）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('home', size: 19, color: LuvColors.velvetRose, fallback: Icons.home_outlined),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('一起布置小房间', style: LuvText.sectionTitle)),
                  if (_placingItemId != null)
                    const StickerTag(text: '点击房间摆放', color: LuvColors.champagneBlush),
                ],
              ),
              const SizedBox(height: 4),
              const Text('点下面家具的「摆放」，再点一下房间里的空位就好啦', style: LuvText.editorialLight),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  const roomHeight = 225.0;
                  return GestureDetector(
                    onTapDown: (details) {
                      if (_placingItemId == null) return;
                      final x = (details.localPosition.dx / constraints.maxWidth).clamp(0.08, 0.92);
                      final y = (details.localPosition.dy / roomHeight).clamp(0.2, 0.86);
                      widget.service.nestAction('place_furniture', itemId: _placingItemId, x: x, y: y);
                      setState(() => _placingItemId = null);
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Container(
                        height: roomHeight,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          border: _placingItemId != null
                              ? Border.all(color: LuvColors.velvetRose, width: 2)
                              : Border.all(color: LuvColors.softBorder),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Stack(
                          children: [
                            // 墙面 + 木地板分层，像插画小屋
                            Column(
                              children: [
                                Expanded(
                                  flex: 56,
                                  child: Container(color: LuvColors.skyMilk),
                                ),
                                Container(height: 3, color: LuvColors.softBorder),
                                Expanded(
                                  flex: 44,
                                  child: Container(color: LuvColors.warmLinen),
                                ),
                              ],
                            ),
                            // 小窗户装饰
                            Positioned(
                              top: 18,
                              left: 24,
                              child: Container(
                                width: 54,
                                height: 54,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.78),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: Colors.white, width: 3),
                                ),
                                child: const Center(
                                  child: VectorIcon('sun', size: 22, color: LuvColors.velvetRose, fallback: Icons.wb_sunny_outlined),
                                ),
                              ),
                            ),
                            ...nest.placedItems.map((item) {
                              final meta = _catalog[item.itemId];
                              return Positioned(
                                left: item.x * constraints.maxWidth - 26,
                                top: item.y * roomHeight - 24,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(alpha: 0.9),
                                        shape: BoxShape.circle,
                                        border: Border.all(color: LuvColors.softBorder),
                                      ),
                                      child: VectorIcon(
                                        meta?['icon'] as String? ?? 'sprout',
                                        size: 22,
                                        color: Colors.black,
                                        fallback: meta?['fb'] as IconData? ?? Icons.chair_outlined,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      meta?['name'] as String? ?? '',
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            Align(
                              alignment: const Alignment(0, 0.25),
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: ClipOval(
                                  child: SizedBox(
                                    width: 58,
                                    height: 58,
                                    child: _buildPetImage(nest.petType, width: 58, height: 58),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 3. 家具小铺
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('store', size: 19, color: LuvColors.velvetRose, fallback: Icons.storefront_outlined),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('小屋家具铺', style: LuvText.sectionTitle)),
                  StickerTag(text: '余额 ${nest.lovePoints}', color: LuvColors.butterCream),
                ],
              ),
              const SizedBox(height: 4),
              const Text('传纸条、写日记、下棋都会慢慢攒心动值', style: LuvText.editorialLight),
              const SizedBox(height: 12),
              ..._catalog.entries.map((e) {
                final id = e.key;
                final info = e.value;
                final owned = nest.ownedItems.contains(id);
                final isPlacing = _placingItemId == id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: owned ? LuvColors.softSage : LuvColors.silkCream,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: VectorIcon(
                            info['icon'] as String,
                            size: 19,
                            color: Colors.black,
                            fallback: info['fb'] as IconData,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(info['name'] as String, style: LuvText.labelBold),
                              Text(
                                owned ? '已抱回家 · 可以摆放' : '${info['price']} 心动值',
                                style: const TextStyle(fontSize: 11.5, color: Colors.black),
                              ),
                            ],
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            if (owned) {
                              setState(() => _placingItemId = isPlacing ? null : id);
                            } else {
                              widget.service.nestAction('buy_furniture', itemId: id);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
                            decoration: BoxDecoration(
                              color: owned
                                  ? (isPlacing ? LuvColors.velvetRose : Colors.white)
                                  : LuvColors.obsidian,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              owned ? (isPlacing ? '去点房间' : '摆放') : '带回家',
                              style: (!owned || isPlacing)
                                  ? LuvText.labelBoldWhite
                                  : LuvText.labelBold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }
}
