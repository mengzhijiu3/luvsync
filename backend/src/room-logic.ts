import type { ClientMessage, GomokuState, NestState, RoomState } from './types';

export const FURNITURE_CATALOG: Record<string, { name: string; price: number }> = {
  sofa: { name: '奶油双人沙发', price: 30 },
  plant: { name: '龟背竹绿植', price: 15 },
  lamp: { name: '暖光落地灯', price: 20 },
  rug: { name: '云朵地毯', price: 25 },
  tv: { name: '复古投影仪', price: 45 },
  bed: { name: '猫咪小窝垫', price: 35 },
};

export function createEmptyBoard(): number[][] {
  return Array.from({ length: 15 }, () => Array.from({ length: 15 }, () => 0));
}

export const DAILY_LOVE_CAP = 60;
export const MAX_LOVE_POINTS = 9999;

export function awardLovePoints(nest: NestState, delta: number, now = Date.now()): number {
  const today = new Date(now).toISOString().slice(0, 10);
  if (nest.dailyLoveDate !== today) {
    nest.dailyLoveDate = today;
    nest.dailyLoveEarned = 0;
  }
  const earned = nest.dailyLoveEarned ?? 0;
  const remaining = Math.max(0, DAILY_LOVE_CAP - earned);
  const actual = Math.min(delta, remaining);
  if (actual <= 0) return 0;
  nest.dailyLoveEarned = earned + actual;
  nest.lovePoints = Math.min(MAX_LOVE_POINTS, nest.lovePoints + actual);
  return actual;
}

export function createInitialNest(now = Date.now()): NestState {
  const today = new Date(now).toISOString().slice(0, 10);
  return {
    petName: '小七',
    petType: 'cat',
    petHappiness: 80,
    petHunger: 75,
    lovePoints: 50,
    dailyLoveEarned: 0,
    dailyLoveDate: today,
    ownedItems: ['rug'],
    placedItems: [{ itemId: 'rug', x: 0.5, y: 0.72 }],
    lastFedAt: now,
  };
}

export function createInitialGomoku(): GomokuState {
  return {
    board: createEmptyBoard(),
    currentTurn: 1,
    winner: 0,
    moveHistory: [],
  };
}

export const DAILY_QUESTIONS_POOL: string[] = [
  '如果今天能瞬间出现在对方城市 2 小时，最想一起干嘛？',
  '最近一件让你觉得我超可爱的小事是什么？',
  '下一次见面，你最想先给对方一个什么样的拥抱？',
  '今天心情如果是一种天气，你觉得是什么？为什么？',
  '我们之间让你印象最深的一次聊天是在什么时候？',
  '如果一起去一个没去过的地方旅行，你最想带我去哪里？',
  '今天有没有哪一瞬间突然很想我？',
];

export function createInitialRoomState(roomCode: string, now = Date.now()): RoomState {
  const today = new Date(now).toISOString().slice(0, 10);
  return {
    roomCode,
    createdAt: now,
    anniversaryDate: today,
    loveHistory: [18, 24, 31, 29, 38, 44, 50],
    wishes: [
      { id: 'w1', title: '一起看一次日落海边', done: false, createdBy: 'system', createdAt: now },
      { id: 'w2', title: '连麦看完一部浪漫电影', done: false, createdBy: 'system', createdAt: now },
    ],
    diary: [],
    surpriseBoxes: [],
    furnitureEggs: {},
    focusSession: null,
    nestWeather: 'sunny',
    nightLampOff: false,
    dailyQuestion: {
      date: today,
      question: DAILY_QUESTIONS_POOL[0],
      answers: {},
    },
    decisionWheel: {
      title: '今天吃什么？',
      options: ['火锅', '烤肉', '日料', '麻辣烫', '轻食沙拉', '奶茶炸鸡'],
    },
    pushTokens: {},
    members: {},
    widget: null,
    strokes: [],
    moods: {},
    nest: createInitialNest(now),
    gomoku: createInitialGomoku(),
    mediaSync: null,
    phoneStatuses: {},
    statusPermissions: {},
    screenShare: null,
    recentPokes: [],
  };
}

export function checkGomokuWinner(board: number[][], row: number, col: number, player: 1 | 2): boolean {
  const dirs = [
    [0, 1],
    [1, 0],
    [1, 1],
    [1, -1],
  ];
  for (const [dr, dc] of dirs) {
    let count = 1;
    for (let step = 1; step < 5; step++) {
      const r = row + dr * step;
      const c = col + dc * step;
      if (r < 0 || r >= 15 || c < 0 || c >= 15 || board[r][c] !== player) break;
      count++;
    }
    for (let step = 1; step < 5; step++) {
      const r = row - dr * step;
      const c = col - dc * step;
      if (r < 0 || r >= 15 || c < 0 || c >= 15 || board[r][c] !== player) break;
      count++;
    }
    if (count >= 5) return true;
  }
  return false;
}

export function isBoardFull(board: number[][]): boolean {
  for (let r = 0; r < 15; r++) {
    for (let c = 0; c < 15; c++) {
      if (board[r][c] === 0) return false;
    }
  }
  return true;
}

export interface DispatchOutput {
  broadcast?: Record<string, unknown>;
  toUser?: { userId: string; payload: Record<string, unknown> }[];
  reply?: Record<string, unknown>;
  pushNotify?: { title: string; content: string; excludeUserId: string };
  stateChanged: boolean;
}

export function sanitizeRoomForUser(state: RoomState, viewerId: string, now = Date.now()): Record<string, unknown> {
  const perm = state.statusPermissions[viewerId];
  const canViewPartnerStatus = Boolean(perm && perm.grantedUntil > now);

  const visibleStatuses: Record<string, unknown> = {};
  for (const [uid, st] of Object.entries(state.phoneStatuses)) {
    if (uid === viewerId || canViewPartnerStatus) {
      visibleStatuses[uid] = st;
    }
  }

  return {
    roomCode: state.roomCode,
    anniversaryDate: state.anniversaryDate ?? new Date(state.createdAt).toISOString().slice(0, 10),
    anniversaryPhotoBase64: state.anniversaryPhotoBase64 ?? null,
    loveHistory: state.loveHistory ?? [18, 24, 31, 29, 38, 44, 50],
    wishes: state.wishes ?? [],
    diary: state.diary ?? [],
    surpriseBoxes: state.surpriseBoxes ?? [],
    furnitureEggs: state.furnitureEggs ?? {},
    focusSession: state.focusSession ?? null,
    nestWeather: state.nestWeather ?? 'sunny',
    nightLampOff: state.nightLampOff ?? false,
    dailyQuestion: state.dailyQuestion ?? {
      date: new Date(now).toISOString().slice(0, 10),
      question: DAILY_QUESTIONS_POOL[0],
      answers: {},
    },
    decisionWheel: state.decisionWheel ?? {
      title: '今天吃什么？',
      options: ['火锅', '烤肉', '日料', '麻辣烫', '轻食沙拉', '奶茶炸鸡'],
    },
    myPushToken: state.pushTokens?.[viewerId] ?? '',
    members: state.members,
    widget: state.widget,
    strokes: state.strokes,
    moods: state.moods,
    nest: state.nest,
    gomoku: state.gomoku,
    mediaSync: state.mediaSync,
    phoneStatuses: visibleStatuses,
    statusPermissionGrantedUntil: perm && perm.grantedUntil > now ? perm.grantedUntil : null,
    screenShare: state.screenShare && state.screenShare.grantedUntil > now ? state.screenShare : null,
    recentPokes: state.recentPokes.slice(-10),
  };
}

export function handleRoomMessage(
  state: RoomState,
  senderId: string,
  senderName: string,
  msg: ClientMessage,
  now = Date.now()
): DispatchOutput {
  if (msg.type === 'ping') {
    return { reply: { type: 'pong', ts: now }, stateChanged: false };
  }

  if (msg.type === 'widget_update') {
    const note = (msg.note ?? '').slice(0, 200);
    // Cap photoBase64 to ~350KB text to stay well within WS/DO limits
    const photoBase64 = msg.photoBase64 && msg.photoBase64.length <= 480_000 ? msg.photoBase64 : undefined;
    state.widget = {
      note,
      photoBase64,
      senderId,
      senderName,
      updatedAt: now,
    };
    awardLovePoints(state.nest, 5, now);
    return {
      stateChanged: true,
      broadcast: {
        type: 'widget_updated',
        widget: state.widget,
        lovePoints: state.nest.lovePoints,
      },
      pushNotify: {
        excludeUserId: senderId,
        title: `${senderName} 发来了一张新纸条`,
        content: note || '给你发了一张新照片，快点开小窝看看~',
      },
    };
  }

  if (msg.type === 'poke') {
    const poke = {
      id: `${now}-${Math.random().toString(36).slice(2, 7)}`,
      senderId,
      senderName,
      pattern: msg.pattern,
      customPattern: msg.customPattern,
      message: msg.message?.slice(0, 80),
      timestamp: now,
    };
    state.recentPokes.push(poke);
    if (state.recentPokes.length > 30) {
      state.recentPokes = state.recentPokes.slice(-30);
    }
    awardLovePoints(state.nest, 2, now);
    const labelMap: Record<string, string> = {
      heartbeat: '心跳震动',
      kiss: '亲亲连震',
      hug: '抱抱长震',
      sos: '紧急呼唤',
      custom: '指尖震动',
    };
    return {
      stateChanged: true,
      broadcast: {
        type: 'poke_received',
        poke,
        lovePoints: state.nest.lovePoints,
      },
      pushNotify: {
        excludeUserId: senderId,
        title: `${senderName} 发来了「${labelMap[msg.pattern] ?? '心动震动'}」`,
        content: msg.message?.trim() ? `悄悄话：${msg.message.trim()}` : '你的小窝正在想你，快点开 LuvSync 看看~',
      },
    };
  }

  if (msg.type === 'draw_stroke') {
    const stroke = {
      ...msg.stroke,
      userId: senderId,
      points: msg.stroke.points.slice(0, 1000),
    };
    state.strokes.push(stroke);
    if (state.strokes.length > 400) {
      state.strokes = state.strokes.slice(-400);
    }
    return {
      stateChanged: true,
      broadcast: { type: 'draw_stroke', stroke },
    };
  }

  if (msg.type === 'draw_undo') {
    for (let i = state.strokes.length - 1; i >= 0; i--) {
      if (state.strokes[i].userId === senderId) {
        const [removed] = state.strokes.splice(i, 1);
        return {
          stateChanged: true,
          broadcast: { type: 'draw_undo', strokeId: removed.id, userId: senderId },
        };
      }
    }
    return { stateChanged: false };
  }

  if (msg.type === 'draw_clear') {
    state.strokes = [];
    return {
      stateChanged: true,
      broadcast: { type: 'draw_clear', userId: senderId },
    };
  }

  if (msg.type === 'mood_update') {
    const moodState = {
      userId: senderId,
      name: senderName,
      mood: msg.mood.slice(0, 32),
      note: msg.note?.slice(0, 80),
      updatedAt: now,
    };
    state.moods[senderId] = moodState;
    return {
      stateChanged: true,
      broadcast: { type: 'mood_updated', mood: moodState },
    };
  }

  if (msg.type === 'nest_action') {
    const nest = state.nest;
    if (msg.action === 'feed_pet') {
      if (nest.lovePoints < 5) {
        return { reply: { type: 'error', message: '心动值不足 5 点，去互动一下攒点心动值吧' }, stateChanged: false };
      }
      nest.lovePoints -= 5;
      nest.petHunger = Math.min(100, nest.petHunger + 25);
      nest.petHappiness = Math.min(100, nest.petHappiness + 10);
      nest.lastFedAt = now;
    } else if (msg.action === 'pet_cat') {
      nest.petHappiness = Math.min(100, nest.petHappiness + 5);
      awardLovePoints(nest, 1, now);
    } else if (msg.action === 'play_pet') {
      nest.petHappiness = Math.min(100, nest.petHappiness + 12);
      nest.petHunger = Math.max(0, nest.petHunger - 5);
      awardLovePoints(nest, 3, now);
    } else if (msg.action === 'rename_pet' && msg.petName) {
      nest.petName = msg.petName.trim().slice(0, 12) || nest.petName;
    } else if (msg.action === 'change_pet_type' && msg.petType) {
      if (msg.petType === 'cat' || msg.petType === 'dog' || msg.petType === 'bunny') {
        nest.petType = msg.petType;
      }
    } else if (msg.action === 'buy_furniture' && msg.itemId) {
      const item = FURNITURE_CATALOG[msg.itemId];
      if (!item) {
        return { reply: { type: 'error', message: '未知家具' }, stateChanged: false };
      }
      if (nest.ownedItems.includes(msg.itemId)) {
        return { reply: { type: 'error', message: '已经拥有这件家具啦' }, stateChanged: false };
      }
      if (nest.lovePoints < item.price) {
        return { reply: { type: 'error', message: `心动值不足，需要 ${item.price} 点` }, stateChanged: false };
      }
      nest.lovePoints -= item.price;
      nest.ownedItems.push(msg.itemId);
      nest.placedItems.push({ itemId: msg.itemId, x: 0.5, y: 0.65 });
    } else if (msg.action === 'place_furniture' && msg.itemId) {
      if (!nest.ownedItems.includes(msg.itemId)) {
        return { reply: { type: 'error', message: '尚未解锁该家具' }, stateChanged: false };
      }
      const x = Math.max(0.08, Math.min(0.92, msg.x ?? 0.5));
      const y = Math.max(0.2, Math.min(0.88, msg.y ?? 0.65));
      const existing = nest.placedItems.find((p) => p.itemId === msg.itemId);
      if (existing) {
        existing.x = x;
        existing.y = y;
      } else {
        nest.placedItems.push({ itemId: msg.itemId, x, y });
      }
    }
    return {
      stateChanged: true,
      broadcast: { type: 'nest_updated', nest },
    };
  }

  if (msg.type === 'game_move') {
    const g = state.gomoku;
    if (g.winner !== 0) {
      return { reply: { type: 'error', message: '本局已结束，请点击重开' }, stateChanged: false };
    }
    const { row, col } = msg;
    if (row < 0 || row >= 15 || col < 0 || col >= 15 || g.board[row][col] !== 0) {
      return { stateChanged: false };
    }
    if (!g.player1Id) g.player1Id = senderId;
    else if (!g.player2Id && g.player1Id !== senderId) g.player2Id = senderId;

    const playerNum: 1 | 2 = g.player1Id === senderId ? 1 : 2;
    if (g.currentTurn !== playerNum) {
      return { reply: { type: 'error', message: '还没轮到你落子哦' }, stateChanged: false };
    }

    g.board[row][col] = playerNum;
    g.lastMove = { row, col };
    if (!g.moveHistory) g.moveHistory = [];
    g.moveHistory.push({ row, col, player: playerNum });

    if (checkGomokuWinner(g.board, row, col, playerNum)) {
      g.winner = playerNum;
      awardLovePoints(state.nest, 15, now);
    } else if (isBoardFull(g.board)) {
      g.winner = 3;
      awardLovePoints(state.nest, 8, now);
    } else {
      g.currentTurn = playerNum === 1 ? 2 : 1;
    }

    return {
      stateChanged: true,
      broadcast: { type: 'gomoku_updated', gomoku: g, lovePoints: state.nest.lovePoints },
    };
  }

  if (msg.type === 'game_undo') {
    const g = state.gomoku;
    if (!g.moveHistory || g.moveHistory.length === 0 || g.winner !== 0) {
      return { stateChanged: false };
    }
    const last = g.moveHistory.pop()!;
    g.board[last.row][last.col] = 0;
    g.currentTurn = last.player;
    const prev = g.moveHistory[g.moveHistory.length - 1];
    g.lastMove = prev ? { row: prev.row, col: prev.col } : undefined;
    return {
      stateChanged: true,
      broadcast: { type: 'gomoku_updated', gomoku: g, lovePoints: state.nest.lovePoints },
    };
  }

  if (msg.type === 'game_reset') {
    state.gomoku = createInitialGomoku();
    return {
      stateChanged: true,
      broadcast: { type: 'gomoku_updated', gomoku: state.gomoku, lovePoints: state.nest.lovePoints },
    };
  }

  if (msg.type === 'wish_add') {
    const title = (msg.title ?? '').trim().slice(0, 60);
    if (!title) return { stateChanged: false };
    if (!state.wishes) state.wishes = [];
    state.wishes.unshift({
      id: `w_${now}_${Math.random().toString(36).slice(2, 6)}`,
      title,
      done: false,
      createdBy: senderName,
      createdAt: now,
    });
    if (state.wishes.length > 30) state.wishes = state.wishes.slice(0, 30);
    return {
      stateChanged: true,
      broadcast: { type: 'wishes_updated', wishes: state.wishes },
    };
  }

  if (msg.type === 'wish_toggle') {
    if (!state.wishes) state.wishes = [];
    const target = state.wishes.find((w) => w.id === msg.id);
    if (!target) return { stateChanged: false };
    target.done = !target.done;
    if (target.done) {
      awardLovePoints(state.nest, 10, now);
    }
    return {
      stateChanged: true,
      broadcast: { type: 'wishes_updated', wishes: state.wishes, lovePoints: state.nest.lovePoints },
    };
  }

  if (msg.type === 'wish_delete') {
    if (!state.wishes) state.wishes = [];
    state.wishes = state.wishes.filter((w) => w.id !== msg.id);
    return {
      stateChanged: true,
      broadcast: { type: 'wishes_updated', wishes: state.wishes },
    };
  }

  if (msg.type === 'anniversary_set') {
    const date = (msg.date ?? '').trim().slice(0, 20);
    if (!date) return { stateChanged: false };
    state.anniversaryDate = date;
    return {
      stateChanged: true,
      broadcast: { type: 'anniversary_updated', anniversaryDate: state.anniversaryDate },
    };
  }

  if (msg.type === 'anniversary_photo_set') {
    const photoBase64 = msg.photoBase64 && msg.photoBase64.length <= 480_000 ? msg.photoBase64 : undefined;
    if (!photoBase64) return { stateChanged: false };
    state.anniversaryPhotoBase64 = photoBase64;
    return {
      stateChanged: true,
      broadcast: { type: 'anniversary_photo_updated', anniversaryPhotoBase64: photoBase64 },
    };
  }

  if (msg.type === 'push_token_set') {
    if (!state.pushTokens) state.pushTokens = {};
    const token = (msg.token ?? '').trim().slice(0, 80);
    if (token) {
      state.pushTokens[senderId] = token;
    } else {
      delete state.pushTokens[senderId];
    }
    return {
      stateChanged: true,
      reply: { type: 'push_token_saved', token },
    };
  }

  if (msg.type === 'diary_add') {
    if (!state.diary) state.diary = [];
    const title = (msg.title ?? '').trim().slice(0, 50);
    const content = (msg.content ?? '').trim().slice(0, 1000);
    if (!title && !content) return { stateChanged: false };
    const photoBase64 = msg.photoBase64 && msg.photoBase64.length <= 480_000 ? msg.photoBase64 : undefined;
    const entry = {
      id: `d_${now}_${Math.random().toString(36).slice(2, 6)}`,
      authorId: senderId,
      authorName: senderName,
      date: (msg.date || new Date(now).toISOString().slice(0, 10)).slice(0, 20),
      mood: (msg.mood || '开心').slice(0, 20),
      title: title || '今天的记录',
      content,
      photoBase64,
      createdAt: now,
    };
    state.diary.unshift(entry);
    if (state.diary.length > 60) state.diary = state.diary.slice(0, 60);
    awardLovePoints(state.nest, 5, now);
    return {
      stateChanged: true,
      broadcast: {
        type: 'diary_updated',
        diary: state.diary,
        lovePoints: state.nest.lovePoints,
      },
      pushNotify: {
        excludeUserId: senderId,
        title: `${senderName} 写了一篇新恋爱日记`,
        content: `${entry.title}：${entry.content.slice(0, 50)}`,
      },
    };
  }

  if (msg.type === 'diary_delete') {
    if (!state.diary) state.diary = [];
    state.diary = state.diary.filter((d) => d.id !== msg.id);
    return {
      stateChanged: true,
      broadcast: { type: 'diary_updated', diary: state.diary },
    };
  }

  if (msg.type === 'touch_vibe') {
    const durationMs = Math.max(40, Math.min(800, Math.round(msg.durationMs || 120)));
    const intensity = Math.max(1, Math.min(255, Math.round(msg.intensity || 180)));
    return {
      stateChanged: false,
      broadcast: {
        type: 'touch_vibe_received',
        senderId,
        senderName,
        intensity,
        durationMs,
        timestamp: now,
      },
    };
  }

  if (msg.type === 'surprise_create') {
    if (!state.surpriseBoxes) state.surpriseBoxes = [];
    const title = (msg.title ?? '').trim().slice(0, 40) || '一份小惊喜';
    const content = (msg.content ?? '').trim().slice(0, 300);
    if (!content) return { stateChanged: false };
    const box = {
      id: `box_${now}_${Math.random().toString(36).slice(2, 6)}`,
      kind: msg.kind,
      senderId,
      senderName,
      title,
      content,
      unlockAt: msg.unlockAt,
      question: msg.question?.trim().slice(0, 80),
      passcode: msg.passcode?.trim().slice(0, 30),
      opened: false,
      createdAt: now,
    };
    state.surpriseBoxes.unshift(box);
    if (state.surpriseBoxes.length > 30) state.surpriseBoxes = state.surpriseBoxes.slice(0, 30);
    awardLovePoints(state.nest, 3, now);
    return {
      stateChanged: true,
      broadcast: {
        type: 'surprise_updated',
        surpriseBoxes: state.surpriseBoxes,
        lovePoints: state.nest.lovePoints,
      },
      pushNotify: {
        excludeUserId: senderId,
        title: `${senderName} 给你藏了一个惊喜盲盒`,
        content: `「${title}」已放进小窝，快去拆开看看~`,
      },
    };
  }

  if (msg.type === 'surprise_open') {
    if (!state.surpriseBoxes) state.surpriseBoxes = [];
    const box = state.surpriseBoxes.find((b) => b.id === msg.id);
    if (!box) return { stateChanged: false };
    if (box.kind === 'capsule' && box.unlockAt && now < box.unlockAt) {
      return { reply: { type: 'error', message: '时光胶囊还没到解锁时间哦' }, stateChanged: false };
    }
    if (box.kind === 'passcode' && box.passcode) {
      const attempt = (msg.passcode ?? '').trim().toLowerCase();
      if (attempt !== box.passcode.trim().toLowerCase()) {
        return { reply: { type: 'error', message: '暗号不对哦，再想想看~' }, stateChanged: false };
      }
    }
    box.opened = true;
    awardLovePoints(state.nest, 3, now);
    return {
      stateChanged: true,
      broadcast: {
        type: 'surprise_updated',
        surpriseBoxes: state.surpriseBoxes,
        lovePoints: state.nest.lovePoints,
      },
    };
  }

  if (msg.type === 'surprise_delete') {
    if (!state.surpriseBoxes) state.surpriseBoxes = [];
    state.surpriseBoxes = state.surpriseBoxes.filter((b) => b.id !== msg.id);
    return {
      stateChanged: true,
      broadcast: { type: 'surprise_updated', surpriseBoxes: state.surpriseBoxes },
    };
  }

  if (msg.type === 'egg_hide') {
    if (!state.furnitureEggs) state.furnitureEggs = {};
    const message = (msg.message ?? '').trim().slice(0, 120);
    if (!message || !msg.itemId) return { stateChanged: false };
    state.furnitureEggs[msg.itemId] = {
      itemId: msg.itemId,
      authorId: senderId,
      authorName: senderName,
      message,
      found: false,
      createdAt: now,
    };
    return {
      stateChanged: true,
      broadcast: { type: 'eggs_updated', furnitureEggs: state.furnitureEggs },
      pushNotify: {
        excludeUserId: senderId,
        title: `小七在家里发现了一点小秘密`,
        content: `${senderName} 偷偷在家具里藏了一个小彩蛋，快去小窝翻翻看~`,
      },
    };
  }

  if (msg.type === 'egg_find') {
    if (!state.furnitureEggs) state.furnitureEggs = {};
    const egg = state.furnitureEggs[msg.itemId];
    if (!egg) return { stateChanged: false };
    if (!egg.found) {
      egg.found = true;
      awardLovePoints(state.nest, 5, now);
    }
    return {
      stateChanged: true,
      broadcast: {
        type: 'eggs_updated',
        furnitureEggs: state.furnitureEggs,
        lovePoints: state.nest.lovePoints,
      },
    };
  }

  if (msg.type === 'touch_dot') {
    return {
      stateChanged: false,
      broadcast: {
        type: 'touch_dot_received',
        userId: senderId,
        name: senderName,
        x: Math.max(0, Math.min(1, msg.x)),
        y: Math.max(0, Math.min(1, msg.y)),
        active: Boolean(msg.active),
        timestamp: now,
      },
    };
  }

  if (msg.type === 'focus_start') {
    const mins = Math.max(5, Math.min(120, Math.round(msg.durationMinutes || 25)));
    state.focusSession = {
      active: true,
      startedBy: senderId,
      starterName: senderName,
      activity: (msg.activity || '一起专注').slice(0, 30),
      durationMinutes: mins,
      startedAt: now,
      endsAt: now + mins * 60_000,
    };
    return {
      stateChanged: true,
      broadcast: { type: 'focus_updated', focusSession: state.focusSession },
    };
  }

  if (msg.type === 'focus_stop') {
    const wasActive = state.focusSession?.active;
    state.focusSession = null;
    if (wasActive && msg.completed) {
      awardLovePoints(state.nest, 8, now);
    }
    return {
      stateChanged: true,
      broadcast: {
        type: 'focus_updated',
        focusSession: null,
        lovePoints: state.nest.lovePoints,
      },
    };
  }

  if (msg.type === 'nest_env_set') {
    if (msg.weather) state.nestWeather = msg.weather.slice(0, 20);
    if (typeof msg.nightLampOff === 'boolean') state.nightLampOff = msg.nightLampOff;
    return {
      stateChanged: true,
      broadcast: {
        type: 'nest_env_updated',
        nestWeather: state.nestWeather,
        nightLampOff: state.nightLampOff,
      },
    };
  }

  if (msg.type === 'daily_question_answer') {
    const today = new Date(now).toISOString().slice(0, 10);
    if (!state.dailyQuestion) {
      state.dailyQuestion = { date: today, question: DAILY_QUESTIONS_POOL[0], answers: {} };
    }
    const ans = (msg.answer ?? '').trim().slice(0, 200);
    if (!ans) return { stateChanged: false };
    state.dailyQuestion.answers[senderId] = {
      name: senderName,
      answer: ans,
      answeredAt: now,
    };
    awardLovePoints(state.nest, 4, now);
    return {
      stateChanged: true,
      broadcast: {
        type: 'daily_question_updated',
        dailyQuestion: state.dailyQuestion,
        lovePoints: state.nest.lovePoints,
      },
    };
  }

  if (msg.type === 'daily_question_next') {
    const today = new Date(now).toISOString().slice(0, 10);
    const currentQ = state.dailyQuestion?.question ?? '';
    const idx = DAILY_QUESTIONS_POOL.indexOf(currentQ);
    const nextQ = msg.question?.trim().slice(0, 80) || DAILY_QUESTIONS_POOL[(idx + 1) % DAILY_QUESTIONS_POOL.length];
    state.dailyQuestion = {
      date: today,
      question: nextQ,
      answers: {},
    };
    return {
      stateChanged: true,
      broadcast: {
        type: 'daily_question_updated',
        dailyQuestion: state.dailyQuestion,
      },
    };
  }

  if (msg.type === 'wheel_update') {
    const opts = (msg.options ?? []).map((o) => o.trim().slice(0, 20)).filter(Boolean).slice(0, 12);
    if (opts.length < 2) return { stateChanged: false };
    state.decisionWheel = {
      title: (msg.title ?? state.decisionWheel?.title ?? '今天吃什么？').slice(0, 30),
      options: opts,
    };
    return {
      stateChanged: true,
      broadcast: { type: 'wheel_updated', decisionWheel: state.decisionWheel },
    };
  }

  if (msg.type === 'wheel_spin') {
    if (!state.decisionWheel) {
      state.decisionWheel = {
        title: '今天吃什么？',
        options: ['火锅', '烤肉', '日料', '麻辣烫'],
      };
    }
    state.decisionWheel.lastResult = (msg.result ?? '').slice(0, 30);
    state.decisionWheel.spunBy = senderName;
    state.decisionWheel.spunAt = now;
    return {
      stateChanged: true,
      broadcast: { type: 'wheel_updated', decisionWheel: state.decisionWheel },
    };
  }

  if (msg.type === 'media_sync') {
    state.mediaSync = {
      title: msg.title.slice(0, 100),
      url: msg.url.slice(0, 500),
      action: msg.action,
      positionSec: Math.max(0, msg.positionSec),
      updatedBy: senderId,
      updatedAt: now,
    };
    return {
      stateChanged: true,
      broadcast: { type: 'media_synced', mediaSync: state.mediaSync },
    };
  }

  if (msg.type === 'status_request') {
    const otherIds = Object.keys(state.members).filter((id) => id !== senderId);
    return {
      stateChanged: false,
      toUser: otherIds.map((uid) => ({
        userId: uid,
        payload: {
          type: 'status_requested',
          requestId: msg.requestId,
          requesterId: senderId,
          requesterName: senderName,
          timestamp: now,
        },
      })),
    };
  }

  if (msg.type === 'status_response') {
    const durationMinutes = Math.max(5, Math.min(1440, msg.durationMinutes ?? 60));
    if (msg.granted) {
      state.statusPermissions[msg.requesterId] = {
        grantedUntil: now + durationMinutes * 60_000,
        grantedBy: senderId,
      };
    } else {
      delete state.statusPermissions[msg.requesterId];
    }

    const partnerStatus = state.phoneStatuses[senderId];
    return {
      stateChanged: true,
      toUser: [
        {
          userId: msg.requesterId,
          payload: {
            type: 'status_response_received',
            requestId: msg.requestId,
            granted: msg.granted,
            grantedUntil: msg.granted ? state.statusPermissions[msg.requesterId].grantedUntil : null,
            responderId: senderId,
            responderName: senderName,
            status: msg.granted ? partnerStatus ?? null : null,
          },
        },
      ],
    };
  }

  if (msg.type === 'status_revoke') {
    delete state.statusPermissions[msg.targetUserId];
    return {
      stateChanged: true,
      toUser: [
        {
          userId: msg.targetUserId,
          payload: {
            type: 'status_revoked',
            revokedBy: senderId,
          },
        },
      ],
    };
  }

  if (msg.type === 'status_report') {
    const status = {
      userId: senderId,
      batteryLevel: Math.max(0, Math.min(100, msg.batteryLevel)),
      isCharging: Boolean(msg.isCharging),
      networkType: msg.networkType.slice(0, 32),
      isScreenOn: Boolean(msg.isScreenOn),
      stepsToday: Math.max(0, msg.stepsToday),
      updatedAt: now,
    };
    state.phoneStatuses[senderId] = status;

    const authorizedTargets = Object.entries(state.statusPermissions)
      .filter(([uid, perm]) => uid !== senderId && perm.grantedBy === senderId && perm.grantedUntil > now)
      .map(([uid]) => uid);

    return {
      stateChanged: true,
      toUser: authorizedTargets.map((uid) => ({
        userId: uid,
        payload: {
          type: 'partner_status_updated',
          status,
        },
      })),
    };
  }

  if (msg.type === 'screen_request') {
    const otherIds = Object.keys(state.members).filter((id) => id !== senderId);
    return {
      stateChanged: false,
      toUser: otherIds.map((uid) => ({
        userId: uid,
        payload: {
          type: 'screen_requested',
          requestId: msg.requestId,
          requesterId: senderId,
          requesterName: senderName,
          timestamp: now,
        },
      })),
    };
  }

  if (msg.type === 'screen_response') {
    const durationMinutes = Math.max(1, Math.min(120, msg.durationMinutes ?? 15));
    if (msg.granted) {
      state.screenShare = {
        active: true,
        sharerId: senderId,
        viewerId: msg.requesterId,
        grantedUntil: now + durationMinutes * 60_000,
      };
    } else if (state.screenShare?.viewerId === msg.requesterId) {
      state.screenShare = null;
    }

    return {
      stateChanged: true,
      toUser: [
        {
          userId: msg.requesterId,
          payload: {
            type: 'screen_response_received',
            requestId: msg.requestId,
            granted: msg.granted,
            grantedUntil: msg.granted ? state.screenShare?.grantedUntil ?? null : null,
            responderId: senderId,
            responderName: senderName,
          },
        },
      ],
    };
  }

  if (msg.type === 'screen_frame') {
    const session = state.screenShare;
    if (!session || !session.active || session.sharerId !== senderId || session.grantedUntil <= now) {
      return { stateChanged: false };
    }
    if (!msg.frameBase64 || msg.frameBase64.length > 450_000) {
      return { stateChanged: false };
    }
    return {
      stateChanged: false,
      toUser: [
        {
          userId: session.viewerId,
          payload: {
            type: 'screen_frame',
            sharerId: senderId,
            frameBase64: msg.frameBase64,
            width: msg.width ?? 0,
            height: msg.height ?? 0,
            timestamp: msg.timestamp ?? now,
          },
        },
      ],
    };
  }

  if (msg.type === 'screen_stop') {
    if (!state.screenShare) {
      return { stateChanged: false };
    }
    state.screenShare = null;
    return {
      stateChanged: true,
      broadcast: {
        type: 'screen_stopped',
        stoppedBy: senderId,
        stoppedByName: senderName,
      },
    };
  }

  return { stateChanged: false };
}
