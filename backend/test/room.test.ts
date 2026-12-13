import { describe, expect, test } from 'bun:test';
import { createInitialRoomState, handleRoomMessage, sanitizeRoomForUser } from '../src/room-logic';

describe('LuvSync Room Logic', () => {
  test('widget update stores note/photo and awards love points', () => {
    const room = createInitialRoomState('LUV888', 1000);
    const res = handleRoomMessage(room, 'u1', '小夏', {
      type: 'widget_update',
      note: '记得喝水呀',
      photoBase64: 'abc123',
    }, 2000);

    expect(res.stateChanged).toBe(true);
    expect(room.widget?.note).toBe('记得喝水呀');
    expect(room.widget?.photoBase64).toBe('abc123');
    expect(room.nest.lovePoints).toBe(55);
  });

  test('poke triggers broadcast and stores recent poke', () => {
    const room = createInitialRoomState('LUV888', 1000);
    const res = handleRoomMessage(room, 'u1', '小夏', {
      type: 'poke',
      pattern: 'heartbeat',
      message: '想你了',
    }, 2500);

    expect(res.stateChanged).toBe(true);
    expect(room.recentPokes.length).toBe(1);
    expect(room.recentPokes[0].pattern).toBe('heartbeat');
    expect((res.broadcast as any).type).toBe('poke_received');
  });

  test('drawing board supports stroke, undo, and clear', () => {
    const room = createInitialRoomState('LUV888', 1000);
    handleRoomMessage(room, 'u1', 'A', {
      type: 'draw_stroke',
      stroke: { id: 's1', color: '#FF4D6D', width: 4, points: [{ x: 10, y: 10 }] },
    });
    handleRoomMessage(room, 'u2', 'B', {
      type: 'draw_stroke',
      stroke: { id: 's2', color: '#4EA8DE', width: 4, points: [{ x: 20, y: 20 }] },
    });
    expect(room.strokes.length).toBe(2);

    handleRoomMessage(room, 'u1', 'A', { type: 'draw_undo' });
    expect(room.strokes.length).toBe(1);
    expect(room.strokes[0].id).toBe('s2');

    handleRoomMessage(room, 'u2', 'B', { type: 'draw_clear' });
    expect(room.strokes.length).toBe(0);
  });

  test('nest supports feeding pet and buying/placing furniture', () => {
    const room = createInitialRoomState('LUV888', 1000);
    const buyRes = handleRoomMessage(room, 'u1', 'A', {
      type: 'nest_action',
      action: 'buy_furniture',
      itemId: 'sofa',
    });
    expect(buyRes.stateChanged).toBe(true);
    expect(room.nest.lovePoints).toBe(20);
    expect(room.nest.ownedItems).toContain('sofa');

    const feedRes = handleRoomMessage(room, 'u1', 'A', {
      type: 'nest_action',
      action: 'feed_pet',
    });
    expect(feedRes.stateChanged).toBe(true);
    expect(room.nest.lovePoints).toBe(15);
    expect(room.nest.petHunger).toBe(100);
  });

  test('gomoku enforces turns and detects 5-in-a-row winner', () => {
    const room = createInitialRoomState('LUV888', 1000);
    for (let i = 0; i < 4; i++) {
      handleRoomMessage(room, 'u1', 'A', { type: 'game_move', row: 7, col: i });
      handleRoomMessage(room, 'u2', 'B', { type: 'game_move', row: 8, col: i });
    }
    const winMove = handleRoomMessage(room, 'u1', 'A', { type: 'game_move', row: 7, col: 4 });
    expect(winMove.stateChanged).toBe(true);
    expect(room.gomoku.winner).toBe(1);
  });

  test('status viewing requires explicit consent and respects revocation', () => {
    const room = createInitialRoomState('LUV888', 1000);
    room.members['u1'] = { userId: 'u1', name: 'A', device: 'HarmonyOS', online: true, lastSeen: 1000 };
    room.members['u2'] = { userId: 'u2', name: 'B', device: 'iQOO', online: true, lastSeen: 1000 };

    // u2 reports status before granting permission
    handleRoomMessage(room, 'u2', 'B', {
      type: 'status_report',
      batteryLevel: 82,
      isCharging: true,
      networkType: 'WiFi',
      isScreenOn: true,
      stepsToday: 4321,
    }, 1500);

    // u1 cannot see u2's status yet
    let view1 = sanitizeRoomForUser(room, 'u1', 1600);
    expect((view1.phoneStatuses as any)['u2']).toBeUndefined();

    // u2 grants permission for 30 minutes
    handleRoomMessage(room, 'u2', 'B', {
      type: 'status_response',
      requestId: 'req-1',
      requesterId: 'u1',
      granted: true,
      durationMinutes: 30,
    }, 2000);

    view1 = sanitizeRoomForUser(room, 'u1', 2500);
    expect((view1.phoneStatuses as any)['u2'].batteryLevel).toBe(82);

    // u2 revokes permission
    handleRoomMessage(room, 'u2', 'B', {
      type: 'status_revoke',
      targetUserId: 'u1',
    }, 3000);

    view1 = sanitizeRoomForUser(room, 'u1', 3100);
    expect((view1.phoneStatuses as any)['u2']).toBeUndefined();
  });

  test('screen share requires consent, relays frames only to viewer, and stops cleanly', () => {
    const room = createInitialRoomState('LUV888', 1000);
    room.members['u1'] = { userId: 'u1', name: 'A', device: 'HarmonyOS', online: true, lastSeen: 1000 };
    room.members['u2'] = { userId: 'u2', name: 'B', device: 'iQOO', online: true, lastSeen: 1000 };

    // Request screen share
    const reqRes = handleRoomMessage(room, 'u1', 'A', {
      type: 'screen_request',
      requestId: 'scr-1',
    }, 1500);
    expect(reqRes.toUser?.[0].userId).toBe('u2');
    expect(reqRes.toUser?.[0].payload.type).toBe('screen_requested');

    // Frame before consent is ignored
    const earlyFrame = handleRoomMessage(room, 'u2', 'B', {
      type: 'screen_frame',
      frameBase64: 'ZmFrZQ==',
      width: 480,
      height: 960,
    }, 1600);
    expect(earlyFrame.toUser).toBeUndefined();

    // u2 grants screen share for 15 minutes
    const grantRes = handleRoomMessage(room, 'u2', 'B', {
      type: 'screen_response',
      requestId: 'scr-1',
      requesterId: 'u1',
      granted: true,
      durationMinutes: 15,
    }, 2000);
    expect(grantRes.stateChanged).toBe(true);
    expect(room.screenShare?.active).toBe(true);
    expect(room.screenShare?.sharerId).toBe('u2');
    expect(room.screenShare?.viewerId).toBe('u1');

    // Frame after consent is relayed to u1
    const frameRes = handleRoomMessage(room, 'u2', 'B', {
      type: 'screen_frame',
      frameBase64: 'ZmFrZQ==',
      width: 480,
      height: 960,
    }, 2500);
    expect(frameRes.stateChanged).toBe(false);
    expect(frameRes.toUser?.[0].userId).toBe('u1');
    expect(frameRes.toUser?.[0].payload.type).toBe('screen_frame');

    // Stop screen share
    const stopRes = handleRoomMessage(room, 'u2', 'B', {
      type: 'screen_stop',
    }, 3000);
    expect(stopRes.stateChanged).toBe(true);
    expect(room.screenShare).toBeNull();
    expect((stopRes.broadcast as any).type).toBe('screen_stopped');
  });

  test('wishes, anniversary, pet type, and gomoku undo work properly', () => {
    const room = createInitialRoomState('LUV888', 1000);
    handleRoomMessage(room, 'u1', '小夏', { type: 'anniversary_set', date: '2024-05-20' });
    expect(room.anniversaryDate).toBe('2024-05-20');

    handleRoomMessage(room, 'u1', '小夏', { type: 'wish_add', title: '一起去迪士尼' }, 2000);
    const added = room.wishes[0];
    expect(added.title).toBe('一起去迪士尼');
    handleRoomMessage(room, 'u2', 'Ta', { type: 'wish_toggle', id: added.id }, 2500);
    expect(room.wishes[0].done).toBe(true);
    expect(room.nest.lovePoints).toBe(60);

    handleRoomMessage(room, 'u1', '小夏', { type: 'nest_action', action: 'change_pet_type', petType: 'bunny' });
    expect(room.nest.petType).toBe('bunny');

    handleRoomMessage(room, 'u1', 'A', { type: 'game_move', row: 7, col: 7 });
    expect(room.gomoku.board[7][7]).toBe(1);
    handleRoomMessage(room, 'u2', 'B', { type: 'game_undo' });
    expect(room.gomoku.board[7][7]).toBe(0);
    expect(room.gomoku.currentTurn).toBe(1);
  });

  test('daily lovePoints cap limits daily gain to 60 and diary + touch_vibe + push token work', () => {
    const room = createInitialRoomState('LUV999', 1000);
    for (let i = 0; i < 20; i++) {
      handleRoomMessage(room, 'u1', '宝宝', { type: 'widget_update', note: `n${i}` }, 2000 + i);
    }
    expect(room.nest.dailyLoveEarned).toBe(60);
    expect(room.nest.lovePoints).toBe(110);

    handleRoomMessage(room, 'u2', '狐狐', { type: 'push_token_set', token: 'tok_abc123' }, 3000);
    expect(room.pushTokens['u2']).toBe('tok_abc123');

    const diaryRes = handleRoomMessage(room, 'u1', '宝宝', {
      type: 'diary_add',
      date: '2026-12-12',
      mood: '甜蜜',
      title: '今天一起看了日落',
      content: '风很温柔，你也很温柔。',
    }, 5000);
    expect(diaryRes.stateChanged).toBe(true);
    expect((diaryRes.broadcast as any).type).toBe('diary_updated');
    expect(diaryRes.pushNotify?.title).toContain('恋爱日记');
    expect(room.diary.length).toBe(1);

    const vibeRes = handleRoomMessage(room, 'u1', '宝宝', {
      type: 'touch_vibe',
      intensity: 200,
      durationMs: 140,
    }, 6000);
    expect(vibeRes.stateChanged).toBe(false);
    expect((vibeRes.broadcast as any).type).toBe('touch_vibe_received');
  });

  test('surprise boxes, furniture eggs, focus, env, daily question, and wheel work', () => {
    const room = createInitialRoomState('LUV777', 1000);

    // 1/3/4: Surprise boxes (scratch, capsule, passcode)
    handleRoomMessage(room, 'u1', '宝宝', {
      type: 'surprise_create',
      kind: 'passcode',
      title: '暗号盒子',
      content: '今晚一起吃火锅！',
      question: '我们第一次见面穿什么颜色？',
      passcode: '白色',
    }, 2000);
    expect(room.surpriseBoxes.length).toBe(1);
    const boxId = room.surpriseBoxes[0].id;
    const wrong = handleRoomMessage(room, 'u2', '狐狐', { type: 'surprise_open', id: boxId, passcode: '黑色' }, 2100);
    expect((wrong.reply as any).type).toBe('error');
    const right = handleRoomMessage(room, 'u2', '狐狐', { type: 'surprise_open', id: boxId, passcode: '白色' }, 2200);
    expect(right.stateChanged).toBe(true);
    expect(room.surpriseBoxes[0].opened).toBe(true);

    // 2: Furniture egg
    handleRoomMessage(room, 'u1', '宝宝', { type: 'egg_hide', itemId: 'rug', message: '地毯下有亲亲券' }, 2300);
    expect(room.furnitureEggs['rug'].found).toBe(false);
    handleRoomMessage(room, 'u2', '狐狐', { type: 'egg_find', itemId: 'rug' }, 2400);
    expect(room.furnitureEggs['rug'].found).toBe(true);

    // 6 & 7: Focus & Env
    handleRoomMessage(room, 'u1', '宝宝', { type: 'focus_start', activity: '一起看书', durationMinutes: 25 }, 2500);
    expect(room.focusSession?.active).toBe(true);
    handleRoomMessage(room, 'u1', '宝宝', { type: 'focus_stop', completed: true }, 2600);
    expect(room.focusSession).toBeNull();
    handleRoomMessage(room, 'u1', '宝宝', { type: 'nest_env_set', weather: 'rainy', nightLampOff: true }, 2700);
    expect(room.nestWeather).toBe('rainy');
    expect(room.nightLampOff).toBe(true);

    // 9: Daily question
    handleRoomMessage(room, 'u1', '宝宝', { type: 'daily_question_answer', answer: '想去抱抱你' }, 2800);
    handleRoomMessage(room, 'u2', '狐狐', { type: 'daily_question_answer', answer: '想一起吃夜宵' }, 2900);
    expect(Object.keys(room.dailyQuestion.answers).length).toBe(2);

    // 10: Decision wheel
    handleRoomMessage(room, 'u1', '宝宝', { type: 'wheel_spin', result: '火锅' }, 3000);
    expect(room.decisionWheel.lastResult).toBe('火锅');
  });
});
