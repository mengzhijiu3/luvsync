import 'package:flutter_test/flutter_test.dart';
import 'package:luvsync/models/room_models.dart';
import 'package:luvsync/services/room_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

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

    await service.setWallpaperPreset('matcha');
    expect(service.wallpaperPreset, 'matcha');
  });
}
