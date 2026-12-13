import 'package:flutter_test/flutter_test.dart';
import 'package:luvsync/models/room_models.dart';
import 'package:luvsync/services/room_service.dart';

void main() {
  test('NestData.empty initializes with default pet and lovePoints', () {
    final nest = NestData.empty();
    expect(nest.petName, '糯米团');
    expect(nest.lovePoints, 50);
    expect(nest.ownedItems, contains('rug'));
  });

  test('GomokuData.empty initializes 15x15 empty board', () {
    final g = GomokuData.empty();
    expect(g.board.length, 15);
    expect(g.board[0].length, 15);
    expect(g.winner, 0);
  });

  test('RoomService supports local interactive pet, gomoku, and wishes', () async {
    final service = RoomService();
    await service.enterLocalDemoMode(name: '小夏');
    expect(service.isLocalDemoMode, true);

    service.nestAction('rename_pet', petName: '小橘');
    expect(service.nest.petName, '小橘');

    service.nestAction('change_pet_type', petType: 'bunny');
    expect(service.nest.petType, 'bunny');

    service.makeGomokuMove(7, 7);
    expect(service.gomoku.board[7][7], 1);
    service.undoGomoku();
    expect(service.gomoku.board[7][7], 0);

    service.addWish('一起看日落');
    expect(service.wishes.first.title, '一起看日落');
    service.toggleWish(service.wishes.first.id);
    expect(service.wishes.first.done, true);

    for (var i = 0; i < 20; i++) {
      service.sendWidgetNote('note $i');
    }
    expect(service.nest.dailyLoveEarned, RoomService.dailyLoveCap);

    service.addDiaryEntry(
      date: '2026-12-12',
      mood: '甜蜜',
      title: '散步',
      content: '一起买了热奶茶',
    );
    expect(service.diary.length, 1);
    expect(service.diary.first.title, '散步');

    // 1,3,4: 惊喜盲盒（刮刮卡、时光胶囊、暗号盒子）
    service.createSurpriseBox(
      kind: 'scratch',
      title: '小纸条',
      content: '今晚一起吃火锅',
    );
    expect(service.surpriseBoxes.length, 1);
    expect(service.openSurpriseBox(service.surpriseBoxes.first.id), true);
    expect(service.surpriseBoxes.first.opened, true);

    service.createSurpriseBox(
      kind: 'passcode',
      title: '暗号盒',
      content: '抽屉里有小礼物',
      question: '我们第一次吃什么',
      passcode: '火锅',
    );
    final passId = service.surpriseBoxes.first.id;
    expect(service.openSurpriseBox(passId, passcode: '奶茶'), false);
    expect(service.openSurpriseBox(passId, passcode: '火锅'), true);

    service.createSurpriseBox(
      kind: 'capsule',
      title: '未来胶囊',
      content: '一个月后的情书',
      unlockAt: DateTime.now().millisecondsSinceEpoch + 3600000,
    );
    expect(service.openSurpriseBox(service.surpriseBoxes.first.id), false);

    // 2: 家具彩蛋
    service.hideFurnitureEgg('rug', '地毯下藏了拥抱券');
    expect(service.furnitureEggs['rug']?.found, false);
    service.findFurnitureEgg('rug');
    expect(service.furnitureEggs['rug']?.found, true);

    // 6: 同桌自习室
    service.startFocusSession('背单词', 25);
    expect(service.focusSession?.active, true);
    service.stopFocusSession(completed: true);
    expect(service.focusSession, isNull);

    // 7: 天气 & 晚安熄灯
    service.setNestEnv(weather: 'rain', nightLampOff: true);
    expect(service.nestWeather, 'rain');
    expect(service.nightLampOff, true);

    // 9: 每日一问
    service.answerDailyQuestion('想一起去海边');
    expect(service.dailyQuestion.answers[service.userId]?.answer, '想一起去海边');

    // 10: 决定转盘
    service.updateDecisionWheel('今晚吃什么', ['火锅', '烤肉', '日料']);
    service.spinDecisionWheel('火锅');
    expect(service.decisionWheel.lastResult, '火锅');
  });
}
