import 'dart:async';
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
  String _petBubble = '今天也在乖乖等你们一起回来呀';
  Timer? _focusTickTimer;
  final _focusActivityCtrl = TextEditingController(text: '一起学习 / 工作');
  int _focusMinutes = 25;

  @override
  void initState() {
    super.initState();
    _focusTickTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final fs = widget.service.focusSession;
      if (fs != null && fs.active && mounted) {
        if (DateTime.now().millisecondsSinceEpoch >= fs.endsAt) {
          widget.service.stopFocusSession(completed: true);
        } else {
          setState(() {});
        }
      }
    });
  }

  @override
  void dispose() {
    _focusTickTimer?.cancel();
    _focusActivityCtrl.dispose();
    super.dispose();
  }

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
    'cat': '猫咪',
    'dog': '小狗',
    'bunny': '垂耳兔',
  };

  static const _catalog = <String, Map<String, dynamic>>{
    'rug': {'name': '云朵地毯', 'icon': 'cloud', 'fb': Icons.cloud_outlined, 'price': 25},
    'plant': {'name': '龟背竹绿植', 'icon': 'sprout', 'fb': Icons.spa_outlined, 'price': 15},
    'lamp': {'name': '暖光落地灯', 'icon': 'lamp', 'fb': Icons.light_outlined, 'price': 20},
    'sofa': {'name': '奶油双人沙发', 'icon': 'sofa', 'fb': Icons.weekend_outlined, 'price': 30},
    'bed': {'name': '软绵宠物窝', 'icon': 'bed', 'fb': Icons.bed_outlined, 'price': 35},
    'tv': {'name': '复古投影仪', 'icon': 'film', 'fb': Icons.movie_outlined, 'price': 45},
  };

  void _renamePetDialog() {
    final ctrl = TextEditingController(text: widget.service.nest.petName);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('给共同宠物改名', style: LuvText.sectionTitle),
        content: TextField(
          controller: ctrl,
          maxLength: 12,
          style: LuvText.bodyRegular,
          decoration: InputDecoration(
            hintText: '输入可爱的名字',
            hintStyle: LuvText.editorialLight,
            filled: true,
            fillColor: LuvColors.silkCream,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消', style: LuvText.labelBold),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: LuvColors.obsidian),
            onPressed: () {
              final next = ctrl.text.trim();
              if (next.isNotEmpty) {
                widget.service.nestAction('rename_pet', petName: next);
                setState(() => _petBubble = '我有新名字啦：叫我「$next」吧');
              }
              Navigator.pop(ctx);
            },
            child: const Text('确定', style: LuvText.labelBoldWhite),
          ),
        ],
      ),
    );
  }

  void _interact(String action, String bubble) {
    widget.service.nestAction(action);
    setState(() => _petBubble = bubble);
  }

  void _openFurnitureEggDialog(String itemId, String itemName) {
    final s = widget.service;
    final egg = s.furnitureEggs[itemId];
    if (egg != null && !egg.found && egg.authorId != s.userId) {
      s.findFurnitureEgg(itemId);
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text('在「$itemName」里发现了彩蛋！', style: LuvText.sectionTitle),
          content: Text(
            '${egg.message}\n\n—— ${egg.authorName} 偷偷藏的 (+5 心动值)',
            style: LuvText.bodyRegular,
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: LuvColors.obsidian),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('收下彩蛋', style: LuvText.labelBoldWhite),
            ),
          ],
        ),
      );
      return;
    }

    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('在「$itemName」里藏个小彩蛋', style: LuvText.sectionTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (egg != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: LuvColors.champagneBlush,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '当前彩蛋：${egg.message} (${egg.found ? "已被发现" : "待对方发现"})',
                  style: LuvText.editorialLight,
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: ctrl,
              maxLines: 2,
              style: LuvText.bodyRegular,
              decoration: InputDecoration(
                hintText: '写一句只有点开这个家具才能看到的悄悄话...',
                hintStyle: LuvText.editorialLight,
                filled: true,
                fillColor: LuvColors.silkCream,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('取消', style: LuvText.labelBold),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: LuvColors.obsidian),
            onPressed: () {
              if (ctrl.text.trim().isNotEmpty) {
                s.hideFurnitureEgg(itemId, ctrl.text);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: LuvColors.obsidian,
                    content: Text('已在「$itemName」里藏好彩蛋，等 Ta 来点开~', style: LuvText.labelBoldWhite),
                  ),
                );
              }
            },
            child: const Text('藏好彩蛋', style: LuvText.labelBoldWhite),
          ),
        ],
      ),
    );
  }

  List<Color> _roomGradient(String weather, bool lampOff) {
    if (lampOff) {
      return const [Color(0xFF141622), Color(0xFF23273A)];
    }
    switch (weather) {
      case 'rain':
        return const [Color(0xFFDDE6EE), Color(0xFFC8D6E5)];
      case 'snow':
        return const [Color(0xFFF3F7FA), Color(0xFFE3ECF5)];
      case 'starry':
        return const [Color(0xFF1F2235), Color(0xFF3A3556)];
      default:
        return const [LuvColors.silkCream, LuvColors.champagneBlush];
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.service;
    final nest = s.nest;
    final isDarkRoom = s.nightLampOff || s.nestWeather == 'starry';

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 110),
      children: [
        // 1. 宠物档案卡片（可改名、可换宠物类型、带照片与状态图表）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: SizedBox(
                      width: 64,
                      height: 64,
                      child: _buildPetImage(nest.petType, width: 64, height: 64),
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
                              const VectorIcon('pencil', size: 15, color: Colors.black, fallback: Icons.edit),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('点击名字可改名 · 心动值 ${nest.lovePoints} (今日 ${nest.dailyLoveEarned}/60)', style: LuvText.editorialLight),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 宠物对话气泡
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: LuvColors.champagneBlush,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(_petBubble, style: LuvText.bodyRegular),
              ),
              const SizedBox(height: 14),

              // 切换宠物类型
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
                          borderRadius: BorderRadius.circular(14),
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

              // 开源图表：开心度 & 饱腹度柱状对比
              SizedBox(
                height: 84,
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
                                ? '开心度 ${nest.petHappiness}%'
                                : '饱腹度 ${nest.petHunger}%';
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
                            width: 38,
                            color: LuvColors.velvetRose,
                            borderRadius: BorderRadius.circular(10),
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: 100,
                              color: LuvColors.silkCream,
                            ),
                          ),
                        ],
                      ),
                      BarChartGroupData(
                        x: 1,
                        barRods: [
                          BarChartRodData(
                            toY: nest.petHunger.toDouble(),
                            width: 38,
                            color: LuvColors.obsidian,
                            borderRadius: BorderRadius.circular(10),
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: 100,
                              color: LuvColors.silkCream,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 三个真实互动按钮
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _interact('pet_cat', '呼噜呼噜～被摸头好开心 (+1 心动)'),
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: LuvColors.champagneBlush,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: const Text('摸摸头 +1', style: LuvText.labelBold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _interact('play_pet', '耶！一起玩耍超快乐 (+3 心动)'),
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: LuvColors.warmLinen,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: const Text('逗它玩 +3', style: LuvText.labelBold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => _interact('feed_pet', '真香！吃饱饱啦 (-5 心动)'),
                      child: Container(
                        height: 44,
                        decoration: BoxDecoration(
                          color: LuvColors.obsidian,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: const Text('喂食 -5', style: LuvText.labelBoldWhite),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2. 共同小窝布置画布（含天气同步、晚安熄灯与家具彩蛋）
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VectorIcon('home', size: 20, color: Colors.black, fallback: Icons.home_outlined),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('我们的小窝布置', style: LuvText.sectionTitle)),
                  GestureDetector(
                    onTap: () => s.setNestEnv(nightLampOff: !s.nightLampOff),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: s.nightLampOff ? LuvColors.obsidian : LuvColors.champagneBlush,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          VectorIcon(
                            s.nightLampOff ? 'moon' : 'sun',
                            size: 14,
                            color: s.nightLampOff ? Colors.white : Colors.black,
                            fallback: s.nightLampOff ? Icons.bedtime : Icons.wb_sunny_outlined,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            s.nightLampOff ? '已熄灯' : '晚安熄灯',
                            style: s.nightLampOff ? LuvText.labelBoldWhite : LuvText.labelBold,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text('点击家具可藏/拆彩蛋；选下方「摆放」再点房间可移动', style: LuvText.editorialLight),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final w in [
                    ('sunny', '晴天'),
                    ('rain', '小雨'),
                    ('snow', '初雪'),
                    ('starry', '星空'),
                  ])
                    GestureDetector(
                      onTap: () => s.setNestEnv(weather: w.$1),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: s.nestWeather == w.$1 ? LuvColors.obsidian : LuvColors.silkCream,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          w.$2,
                          style: s.nestWeather == w.$1 ? LuvText.labelBoldWhite : LuvText.labelBold,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  const roomHeight = 220.0;
                  return GestureDetector(
                    onTapDown: (details) {
                      if (_placingItemId == null) return;
                      final x = (details.localPosition.dx / constraints.maxWidth).clamp(0.08, 0.92);
                      final y = (details.localPosition.dy / roomHeight).clamp(0.2, 0.88);
                      s.nestAction('place_furniture', itemId: _placingItemId, x: x, y: y);
                      setState(() => _placingItemId = null);
                    },
                    child: Container(
                      height: roomHeight,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: _roomGradient(s.nestWeather, s.nightLampOff),
                        ),
                        borderRadius: BorderRadius.circular(22),
                        border: _placingItemId != null
                            ? Border.all(color: LuvColors.velvetRose, width: 2)
                            : null,
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            top: 10,
                            right: 12,
                            child: Text(
                              s.nightLampOff
                                  ? '晚安模式 · 熄灯'
                                  : (s.nestWeather == 'rain'
                                      ? '小雨淅沥'
                                      : s.nestWeather == 'snow'
                                          ? '初雪飘落'
                                          : s.nestWeather == 'starry'
                                              ? '漫天星辰'
                                              : '暖阳晴天'),
                              style: TextStyle(
                                color: isDarkRoom ? Colors.white : Colors.black,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (_placingItemId != null)
                            Align(
                              alignment: Alignment.topCenter,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: LuvColors.obsidian,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Text('点击房间任意位置摆放', style: LuvText.labelBoldWhite),
                                ),
                              ),
                            ),
                          ...nest.placedItems.map((item) {
                            final meta = _catalog[item.itemId];
                            final egg = s.furnitureEggs[item.itemId];
                            final hasUndiscoveredEgg =
                                egg != null && !egg.found && egg.authorId != s.userId;
                            return Positioned(
                              left: item.x * constraints.maxWidth - 26,
                              top: item.y * roomHeight - 24,
                              child: GestureDetector(
                                onTap: _placingItemId != null
                                    ? null
                                    : () => _openFurnitureEggDialog(
                                          item.itemId,
                                          meta?['name'] as String? ?? '家具',
                                        ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        VectorIcon(
                                          meta?['icon'] as String? ?? 'sprout',
                                          size: 28,
                                          color: isDarkRoom ? Colors.white : Colors.black,
                                          fallback: meta?['fb'] as IconData? ?? Icons.chair_outlined,
                                        ),
                                        if (hasUndiscoveredEgg)
                                          Positioned(
                                            right: -4,
                                            top: -4,
                                            child: Container(
                                              width: 10,
                                              height: 10,
                                              decoration: const BoxDecoration(
                                                color: LuvColors.velvetRose,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                    Text(
                                      (meta?['name'] as String? ?? '').replaceAll('双人', ''),
                                      style: TextStyle(
                                        color: isDarkRoom ? Colors.white : Colors.black,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                          Align(
                            alignment: Alignment.center,
                            child: ClipOval(
                              child: SizedBox(
                                width: 58,
                                height: 58,
                                child: _buildPetImage(nest.petType, width: 58, height: 58),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 2.5 同桌自习室 · 一起专注
        AtelierCard(
          color: LuvColors.champagneBlush,
          child: Builder(
            builder: (context) {
              final fs = s.focusSession;
              final active = fs != null && fs.active;
              final remainMs = active
                  ? (fs.endsAt - DateTime.now().millisecondsSinceEpoch).clamp(0, 86400000)
                  : 0;
              final remainMin = (remainMs ~/ 60000).toString().padLeft(2, '0');
              final remainSec = ((remainMs % 60000) ~/ 1000).toString().padLeft(2, '0');
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      VectorIcon('timer', size: 20, color: Colors.black, fallback: Icons.timer_outlined),
                      SizedBox(width: 8),
                      Text('同桌自习室 · 一起专注', style: LuvText.sectionTitle),
                    ],
                  ),
                  const SizedBox(height: 4),
                  const Text('同步开启番茄钟陪伴学习/工作，完成一起领 +8 心动值', style: LuvText.editorialLight),
                  const SizedBox(height: 12),
                  if (active) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: LuvColors.obsidian,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        children: [
                          Text(
                            '${fs.starterName} 发起了「${fs.activity}」',
                            style: LuvText.editorialLightWhite,
                          ),
                          const SizedBox(height: 6),
                          Text('$remainMin:$remainSec', style: LuvText.displayWhite),
                          const SizedBox(height: 12),
                          GestureDetector(
                            onTap: () => s.stopFocusSession(completed: false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Text('提前结束', style: LuvText.labelBold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    TextField(
                      controller: _focusActivityCtrl,
                      style: LuvText.bodyRegular,
                      decoration: InputDecoration(
                        hintText: '写下一起专注的事（如：背单词、赶报告）...',
                        hintStyle: LuvText.editorialLight,
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final m in [25, 45, 60])
                          GestureDetector(
                            onTap: () => setState(() => _focusMinutes = m),
                            child: Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: _focusMinutes == m ? LuvColors.obsidian : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                '${m}m',
                                style: _focusMinutes == m ? LuvText.labelBoldWhite : LuvText.labelBold,
                              ),
                            ),
                          ),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => s.startFocusSession(_focusActivityCtrl.text, _focusMinutes),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                            decoration: BoxDecoration(
                              color: LuvColors.obsidian,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Text('开始专注', style: LuvText.labelBoldWhite),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),

        // 3. 家具商店
        AtelierCard(
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('小窝家具店', style: LuvText.sectionTitle),
              const SizedBox(height: 4),
              const Text('传纸条、震动、下棋和完成心愿都能赚心动值', style: LuvText.editorialLight),
              const SizedBox(height: 12),
              ..._catalog.entries.map((e) {
                final id = e.key;
                final info = e.value;
                final owned = nest.ownedItems.contains(id);
                final isPlacing = _placingItemId == id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: LuvColors.silkCream,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      children: [
                        VectorIcon(
                          info['icon'] as String,
                          size: 22,
                          color: Colors.black,
                          fallback: info['fb'] as IconData,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(info['name'] as String, style: LuvText.labelBold),
                              Text(
                                owned ? '已拥有 · 可自由摆放' : '需要 ${info['price']} 心动值',
                                style: LuvText.editorialLight,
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
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: owned
                                  ? (isPlacing ? LuvColors.velvetRose : LuvColors.champagneBlush)
                                  : LuvColors.obsidian,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              owned ? (isPlacing ? '点上方放置' : '摆放') : '购买',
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
