import 'package:flutter_test/flutter_test.dart';
import 'package:luvsync/models/room_models.dart';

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
}
