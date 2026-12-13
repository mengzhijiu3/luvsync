class DrawPoint {
  final double x;
  final double y;

  const DrawPoint(this.x, this.y);

  factory DrawPoint.fromJson(Map<String, dynamic> json) => DrawPoint(
        (json['x'] as num).toDouble(),
        (json['y'] as num).toDouble(),
      );

  Map<String, dynamic> toJson() => {'x': x, 'y': y};
}

class DrawStroke {
  final String id;
  final String userId;
  final String color;
  final double width;
  final List<DrawPoint> points;

  const DrawStroke({
    required this.id,
    required this.userId,
    required this.color,
    required this.width,
    required this.points,
  });

  factory DrawStroke.fromJson(Map<String, dynamic> json) => DrawStroke(
        id: json['id'] as String? ?? '',
        userId: json['userId'] as String? ?? '',
        color: json['color'] as String? ?? '#FF4D6D',
        width: (json['width'] as num?)?.toDouble() ?? 4.0,
        points: (json['points'] as List<dynamic>? ?? [])
            .map((e) => DrawPoint.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'color': color,
        'width': width,
        'points': points.map((p) => p.toJson()).toList(),
      };
}

class WidgetNoteData {
  final String note;
  final String? photoBase64;
  final String senderId;
  final String senderName;
  final int updatedAt;

  const WidgetNoteData({
    required this.note,
    this.photoBase64,
    required this.senderId,
    required this.senderName,
    required this.updatedAt,
  });

  factory WidgetNoteData.fromJson(Map<String, dynamic> json) => WidgetNoteData(
        note: json['note'] as String? ?? '',
        photoBase64: json['photoBase64'] as String?,
        senderId: json['senderId'] as String? ?? '',
        senderName: json['senderName'] as String? ?? 'Ta',
        updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      );
}

class RoomMember {
  final String userId;
  final String name;
  final String device;
  final bool online;
  final int lastSeen;

  const RoomMember({
    required this.userId,
    required this.name,
    required this.device,
    required this.online,
    required this.lastSeen,
  });

  factory RoomMember.fromJson(Map<String, dynamic> json) => RoomMember(
        userId: json['userId'] as String? ?? '',
        name: json['name'] as String? ?? 'Ta',
        device: json['device'] as String? ?? 'Phone',
        online: json['online'] as bool? ?? false,
        lastSeen: (json['lastSeen'] as num?)?.toInt() ?? 0,
      );
}

class MoodData {
  final String userId;
  final String name;
  final String mood;
  final String? note;
  final int updatedAt;

  const MoodData({
    required this.userId,
    required this.name,
    required this.mood,
    this.note,
    required this.updatedAt,
  });

  factory MoodData.fromJson(Map<String, dynamic> json) => MoodData(
        userId: json['userId'] as String? ?? '',
        name: json['name'] as String? ?? 'Ta',
        mood: json['mood'] as String? ?? '开心',
        note: json['note'] as String?,
        updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      );
}

class PhoneStatusData {
  final String userId;
  final int batteryLevel;
  final bool isCharging;
  final String networkType;
  final bool isScreenOn;
  final int stepsToday;
  final int updatedAt;

  const PhoneStatusData({
    required this.userId,
    required this.batteryLevel,
    required this.isCharging,
    required this.networkType,
    required this.isScreenOn,
    required this.stepsToday,
    required this.updatedAt,
  });

  factory PhoneStatusData.fromJson(Map<String, dynamic> json) => PhoneStatusData(
        userId: json['userId'] as String? ?? '',
        batteryLevel: (json['batteryLevel'] as num?)?.toInt() ?? 0,
        isCharging: json['isCharging'] as bool? ?? false,
        networkType: json['networkType'] as String? ?? '未知',
        isScreenOn: json['isScreenOn'] as bool? ?? true,
        stepsToday: (json['stepsToday'] as num?)?.toInt() ?? 0,
        updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      );
}

class FurniturePlacement {
  final String itemId;
  final double x;
  final double y;

  const FurniturePlacement({
    required this.itemId,
    required this.x,
    required this.y,
  });

  factory FurniturePlacement.fromJson(Map<String, dynamic> json) =>
      FurniturePlacement(
        itemId: json['itemId'] as String? ?? '',
        x: (json['x'] as num?)?.toDouble() ?? 0.5,
        y: (json['y'] as num?)?.toDouble() ?? 0.65,
      );
}

class NestData {
  final String petName;
  final String petType;
  final int petHappiness;
  final int petHunger;
  final int lovePoints;
  final int dailyLoveEarned;
  final String dailyLoveDate;
  final List<String> ownedItems;
  final List<FurniturePlacement> placedItems;

  const NestData({
    required this.petName,
    required this.petType,
    required this.petHappiness,
    required this.petHunger,
    required this.lovePoints,
    this.dailyLoveEarned = 0,
    this.dailyLoveDate = '',
    required this.ownedItems,
    required this.placedItems,
  });

  factory NestData.empty() => const NestData(
        petName: '糯米团',
        petType: 'cat',
        petHappiness: 80,
        petHunger: 75,
        lovePoints: 50,
        dailyLoveEarned: 0,
        dailyLoveDate: '',
        ownedItems: ['rug'],
        placedItems: [FurniturePlacement(itemId: 'rug', x: 0.5, y: 0.72)],
      );

  factory NestData.fromJson(Map<String, dynamic> json) => NestData(
        petName: json['petName'] as String? ?? '糯米团',
        petType: json['petType'] as String? ?? 'cat',
        petHappiness: (json['petHappiness'] as num?)?.toInt() ?? 80,
        petHunger: (json['petHunger'] as num?)?.toInt() ?? 75,
        lovePoints: (json['lovePoints'] as num?)?.toInt() ?? 50,
        dailyLoveEarned: (json['dailyLoveEarned'] as num?)?.toInt() ?? 0,
        dailyLoveDate: json['dailyLoveDate'] as String? ?? '',
        ownedItems: (json['ownedItems'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        placedItems: (json['placedItems'] as List<dynamic>? ?? [])
            .map((e) => FurniturePlacement.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class GomokuMove {
  final int row;
  final int col;
  final int player;

  const GomokuMove({
    required this.row,
    required this.col,
    required this.player,
  });

  factory GomokuMove.fromJson(Map<String, dynamic> json) => GomokuMove(
        row: (json['row'] as num).toInt(),
        col: (json['col'] as num).toInt(),
        player: (json['player'] as num?)?.toInt() ?? 1,
      );
}

class GomokuData {
  final List<List<int>> board;
  final int currentTurn;
  final String? player1Id;
  final String? player2Id;
  final int winner;
  final Map<String, int>? lastMove;
  final List<GomokuMove> moveHistory;

  const GomokuData({
    required this.board,
    required this.currentTurn,
    this.player1Id,
    this.player2Id,
    required this.winner,
    this.lastMove,
    this.moveHistory = const [],
  });

  factory GomokuData.empty() => GomokuData(
        board: List.generate(15, (_) => List.filled(15, 0)),
        currentTurn: 1,
        winner: 0,
        moveHistory: const [],
      );

  factory GomokuData.fromJson(Map<String, dynamic> json) {
    final rawBoard = json['board'] as List<dynamic>? ?? [];
    final board = rawBoard.isEmpty
        ? List.generate(15, (_) => List.filled(15, 0))
        : rawBoard
            .map((row) => (row as List<dynamic>)
                .map((cell) => (cell as num).toInt())
                .toList())
            .toList();
    final lm = json['lastMove'] as Map<String, dynamic>?;
    final rawHist = json['moveHistory'] as List<dynamic>? ?? [];
    return GomokuData(
      board: board,
      currentTurn: (json['currentTurn'] as num?)?.toInt() ?? 1,
      player1Id: json['player1Id'] as String?,
      player2Id: json['player2Id'] as String?,
      winner: (json['winner'] as num?)?.toInt() ?? 0,
      lastMove: lm == null
          ? null
          : {
              'row': (lm['row'] as num).toInt(),
              'col': (lm['col'] as num).toInt(),
            },
      moveHistory: rawHist
          .map((e) => GomokuMove.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class WishItem {
  final String id;
  final String title;
  final bool done;
  final String createdBy;
  final int createdAt;

  const WishItem({
    required this.id,
    required this.title,
    required this.done,
    required this.createdBy,
    required this.createdAt,
  });

  factory WishItem.fromJson(Map<String, dynamic> json) => WishItem(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        done: json['done'] as bool? ?? false,
        createdBy: json['createdBy'] as String? ?? '我们',
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      );
}

class MediaSyncData {
  final String title;
  final String url;
  final String action;
  final int positionSec;
  final String updatedBy;
  final int updatedAt;

  const MediaSyncData({
    required this.title,
    required this.url,
    required this.action,
    required this.positionSec,
    required this.updatedBy,
    required this.updatedAt,
  });

  factory MediaSyncData.fromJson(Map<String, dynamic> json) => MediaSyncData(
        title: json['title'] as String? ?? '',
        url: json['url'] as String? ?? '',
        action: json['action'] as String? ?? 'pause',
        positionSec: (json['positionSec'] as num?)?.toInt() ?? 0,
        updatedBy: json['updatedBy'] as String? ?? '',
        updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
      );
}

class PokeItem {
  final String id;
  final String senderId;
  final String senderName;
  final String pattern;
  final List<int>? customPattern;
  final String? message;
  final int timestamp;

  const PokeItem({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.pattern,
    this.customPattern,
    this.message,
    required this.timestamp,
  });

  factory PokeItem.fromJson(Map<String, dynamic> json) => PokeItem(
        id: json['id'] as String? ?? '',
        senderId: json['senderId'] as String? ?? '',
        senderName: json['senderName'] as String? ?? 'Ta',
        pattern: json['pattern'] as String? ?? 'heartbeat',
        customPattern: (json['customPattern'] as List<dynamic>?)
            ?.map((e) => (e as num).toInt())
            .toList(),
        message: json['message'] as String?,
        timestamp: (json['timestamp'] as num?)?.toInt() ?? 0,
      );
}

class StatusRequestEvent {
  final String requestId;
  final String requesterId;
  final String requesterName;
  final int timestamp;

  const StatusRequestEvent({
    required this.requestId,
    required this.requesterId,
    required this.requesterName,
    required this.timestamp,
  });
}

class ScreenRequestEvent {
  final String requestId;
  final String requesterId;
  final String requesterName;
  final int timestamp;

  const ScreenRequestEvent({
    required this.requestId,
    required this.requesterId,
    required this.requesterName,
    required this.timestamp,
  });
}

class ScreenShareSession {
  final bool active;
  final String sharerId;
  final String viewerId;
  final int grantedUntil;

  const ScreenShareSession({
    required this.active,
    required this.sharerId,
    required this.viewerId,
    required this.grantedUntil,
  });

  factory ScreenShareSession.fromJson(Map<String, dynamic> json) =>
      ScreenShareSession(
        active: json['active'] as bool? ?? false,
        sharerId: json['sharerId'] as String? ?? '',
        viewerId: json['viewerId'] as String? ?? '',
        grantedUntil: (json['grantedUntil'] as num?)?.toInt() ?? 0,
      );
}

class DiaryEntry {
  final String id;
  final String authorId;
  final String authorName;
  final String date;
  final String mood;
  final String title;
  final String content;
  final String? photoBase64;
  final int createdAt;

  const DiaryEntry({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.date,
    required this.mood,
    required this.title,
    required this.content,
    this.photoBase64,
    required this.createdAt,
  });

  factory DiaryEntry.fromJson(Map<String, dynamic> json) => DiaryEntry(
        id: json['id'] as String? ?? '',
        authorId: json['authorId'] as String? ?? '',
        authorName: json['authorName'] as String? ?? '我们',
        date: json['date'] as String? ?? '',
        mood: json['mood'] as String? ?? '开心',
        title: json['title'] as String? ?? '',
        content: json['content'] as String? ?? '',
        photoBase64: json['photoBase64'] as String?,
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      );
}

class SurpriseBox {
  final String id;
  final String kind; // 'scratch' | 'capsule' | 'passcode'
  final String senderId;
  final String senderName;
  final String title;
  final String content;
  final int? unlockAt;
  final String? question;
  final String? passcode;
  final bool opened;
  final int createdAt;

  const SurpriseBox({
    required this.id,
    required this.kind,
    required this.senderId,
    required this.senderName,
    required this.title,
    required this.content,
    this.unlockAt,
    this.question,
    this.passcode,
    required this.opened,
    required this.createdAt,
  });

  factory SurpriseBox.fromJson(Map<String, dynamic> json) => SurpriseBox(
        id: json['id'] as String? ?? '',
        kind: json['kind'] as String? ?? 'scratch',
        senderId: json['senderId'] as String? ?? '',
        senderName: json['senderName'] as String? ?? 'Ta',
        title: json['title'] as String? ?? '',
        content: json['content'] as String? ?? '',
        unlockAt: (json['unlockAt'] as num?)?.toInt(),
        question: json['question'] as String?,
        passcode: json['passcode'] as String?,
        opened: json['opened'] as bool? ?? false,
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      );
}

class FurnitureEgg {
  final String itemId;
  final String authorId;
  final String authorName;
  final String message;
  final bool found;
  final int createdAt;

  const FurnitureEgg({
    required this.itemId,
    required this.authorId,
    required this.authorName,
    required this.message,
    required this.found,
    required this.createdAt,
  });

  factory FurnitureEgg.fromJson(Map<String, dynamic> json) => FurnitureEgg(
        itemId: json['itemId'] as String? ?? '',
        authorId: json['authorId'] as String? ?? '',
        authorName: json['authorName'] as String? ?? 'Ta',
        message: json['message'] as String? ?? '',
        found: json['found'] as bool? ?? false,
        createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      );
}

class FocusSession {
  final bool active;
  final String startedBy;
  final String starterName;
  final String activity;
  final int durationMinutes;
  final int startedAt;
  final int endsAt;

  const FocusSession({
    required this.active,
    required this.startedBy,
    required this.starterName,
    required this.activity,
    required this.durationMinutes,
    required this.startedAt,
    required this.endsAt,
  });

  factory FocusSession.fromJson(Map<String, dynamic> json) => FocusSession(
        active: json['active'] as bool? ?? false,
        startedBy: json['startedBy'] as String? ?? '',
        starterName: json['starterName'] as String? ?? 'Ta',
        activity: json['activity'] as String? ?? '一起专注',
        durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 25,
        startedAt: (json['startedAt'] as num?)?.toInt() ?? 0,
        endsAt: (json['endsAt'] as num?)?.toInt() ?? 0,
      );
}

class DailyQuestionAnswer {
  final String name;
  final String answer;
  final int answeredAt;

  const DailyQuestionAnswer({
    required this.name,
    required this.answer,
    required this.answeredAt,
  });

  factory DailyQuestionAnswer.fromJson(Map<String, dynamic> json) =>
      DailyQuestionAnswer(
        name: json['name'] as String? ?? 'Ta',
        answer: json['answer'] as String? ?? '',
        answeredAt: (json['answeredAt'] as num?)?.toInt() ?? 0,
      );
}

class DailyQuestionState {
  final String date;
  final String question;
  final Map<String, DailyQuestionAnswer> answers;

  const DailyQuestionState({
    required this.date,
    required this.question,
    required this.answers,
  });

  factory DailyQuestionState.empty() => DailyQuestionState(
        date: DateTime.now().toIso8601String().substring(0, 10),
        question: '如果今天能瞬间出现在对方城市 2 小时，最想一起干嘛？',
        answers: const {},
      );

  factory DailyQuestionState.fromJson(Map<String, dynamic> json) {
    final raw = json['answers'] as Map<String, dynamic>? ?? {};
    return DailyQuestionState(
      date: json['date'] as String? ?? '',
      question: json['question'] as String? ?? '',
      answers: raw.map(
        (k, v) => MapEntry(
          k,
          DailyQuestionAnswer.fromJson(v as Map<String, dynamic>),
        ),
      ),
    );
  }
}

class DecisionWheelState {
  final String title;
  final List<String> options;
  final String? lastResult;
  final String? spunBy;
  final int? spunAt;

  const DecisionWheelState({
    required this.title,
    required this.options,
    this.lastResult,
    this.spunBy,
    this.spunAt,
  });

  factory DecisionWheelState.empty() => const DecisionWheelState(
        title: '今天吃什么？',
        options: ['火锅', '烤肉', '日料', '麻辣烫', '轻食沙拉', '奶茶炸鸡'],
      );

  factory DecisionWheelState.fromJson(Map<String, dynamic> json) =>
      DecisionWheelState(
        title: json['title'] as String? ?? '今天吃什么？',
        options: (json['options'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        lastResult: json['lastResult'] as String?,
        spunBy: json['spunBy'] as String?,
        spunAt: (json['spunAt'] as num?)?.toInt(),
      );
}
