export interface Point {
  x: number;
  y: number;
}

export interface DrawStroke {
  id: string;
  userId: string;
  color: string;
  width: number;
  points: Point[];
}

export interface WidgetState {
  note: string;
  photoBase64?: string;
  senderId: string;
  senderName: string;
  updatedAt: number;
}

export interface MoodState {
  userId: string;
  name: string;
  mood: string;
  note?: string;
  updatedAt: number;
}

export interface PhoneStatus {
  userId: string;
  batteryLevel: number;
  isCharging: boolean;
  networkType: string;
  isScreenOn: boolean;
  stepsToday: number;
  updatedAt: number;
}

export interface StatusPermission {
  grantedUntil: number;
  grantedBy: string;
}

export interface ScreenShareSession {
  active: boolean;
  sharerId: string;
  viewerId: string;
  grantedUntil: number;
}

export interface FurniturePlacement {
  itemId: string;
  x: number;
  y: number;
}

export interface NestState {
  petName: string;
  petType: 'cat' | 'dog' | 'bunny';
  petHappiness: number; // 0..100
  petHunger: number; // 0..100
  lovePoints: number;
  dailyLoveEarned?: number;
  dailyLoveDate?: string;
  ownedItems: string[];
  placedItems: FurniturePlacement[];
  lastFedAt: number;
}

export interface DiaryEntry {
  id: string;
  authorId: string;
  authorName: string;
  date: string;
  mood: string;
  title: string;
  content: string;
  photoBase64?: string;
  createdAt: number;
}

export interface SurpriseBox {
  id: string;
  kind: 'scratch' | 'capsule' | 'passcode';
  senderId: string;
  senderName: string;
  title: string;
  content: string;
  unlockAt?: number;
  question?: string;
  passcode?: string;
  opened: boolean;
  createdAt: number;
}

export interface FurnitureEgg {
  itemId: string;
  authorId: string;
  authorName: string;
  message: string;
  found: boolean;
  createdAt: number;
}

export interface FocusSession {
  active: boolean;
  startedBy: string;
  starterName: string;
  activity: string;
  durationMinutes: number;
  startedAt: number;
  endsAt: number;
}

export interface DailyQuestionState {
  date: string;
  question: string;
  answers: Record<string, { name: string; answer: string; answeredAt: number }>;
}

export interface DecisionWheelState {
  title: string;
  options: string[];
  lastResult?: string;
  spunBy?: string;
  spunAt?: number;
}

export interface WishItem {
  id: string;
  title: string;
  done: boolean;
  createdBy: string;
  createdAt: number;
}

export interface GomokuState {
  board: number[][]; // 15x15: 0=empty, 1=player1, 2=player2
  currentTurn: 1 | 2;
  player1Id?: string;
  player2Id?: string;
  winner: 0 | 1 | 2 | 3; // 3 = draw
  lastMove?: { row: number; col: number };
  moveHistory?: { row: number; col: number; player: 1 | 2 }[];
}

export interface MediaSyncState {
  title: string;
  url: string;
  action: 'play' | 'pause' | 'seek';
  positionSec: number;
  updatedBy: string;
  updatedAt: number;
}

export interface PokeEvent {
  id: string;
  senderId: string;
  senderName: string;
  pattern: 'heartbeat' | 'sos' | 'kiss' | 'hug' | 'custom';
  customPattern?: number[];
  message?: string;
  timestamp: number;
}

export interface RoomState {
  roomCode: string;
  createdAt: number;
  anniversaryDate?: string;
  anniversaryPhotoBase64?: string;
  loveHistory: number[];
  wishes: WishItem[];
  diary: DiaryEntry[];
  surpriseBoxes: SurpriseBox[];
  furnitureEggs: Record<string, FurnitureEgg>;
  focusSession: FocusSession | null;
  nestWeather: string;
  nightLampOff: boolean;
  dailyQuestion: DailyQuestionState;
  decisionWheel: DecisionWheelState;
  pushTokens: Record<string, string>; // userId -> PushPlus token
  members: Record<string, { userId: string; name: string; device: string; online: boolean; lastSeen: number }>;
  widget: WidgetState | null;
  strokes: DrawStroke[];
  moods: Record<string, MoodState>;
  nest: NestState;
  gomoku: GomokuState;
  mediaSync: MediaSyncState | null;
  phoneStatuses: Record<string, PhoneStatus>;
  statusPermissions: Record<string, StatusPermission>; // key = viewer userId
  screenShare: ScreenShareSession | null;
  recentPokes: PokeEvent[];
}

export type ClientMessage =
  | { type: 'ping' }
  | { type: 'widget_update'; note: string; photoBase64?: string }
  | { type: 'poke'; pattern: PokeEvent['pattern']; customPattern?: number[]; message?: string }
  | { type: 'draw_stroke'; stroke: Omit<DrawStroke, 'userId'> }
  | { type: 'draw_undo' }
  | { type: 'draw_clear' }
  | { type: 'mood_update'; mood: string; note?: string }
  | { type: 'nest_action'; action: 'feed_pet' | 'pet_cat' | 'play_pet' | 'buy_furniture' | 'place_furniture' | 'rename_pet' | 'change_pet_type'; itemId?: string; x?: number; y?: number; petName?: string; petType?: 'cat' | 'dog' | 'bunny' }
  | { type: 'game_move'; row: number; col: number }
  | { type: 'game_undo' }
  | { type: 'game_reset' }
  | { type: 'wish_add'; title: string }
  | { type: 'wish_toggle'; id: string }
  | { type: 'wish_delete'; id: string }
  | { type: 'anniversary_set'; date: string }
  | { type: 'anniversary_photo_set'; photoBase64: string }
  | { type: 'push_token_set'; token: string }
  | { type: 'diary_add'; date: string; mood: string; title: string; content: string; photoBase64?: string }
  | { type: 'diary_delete'; id: string }
  | { type: 'touch_vibe'; intensity: number; durationMs: number }
  | { type: 'surprise_create'; kind: 'scratch' | 'capsule' | 'passcode'; title: string; content: string; unlockAt?: number; question?: string; passcode?: string }
  | { type: 'surprise_open'; id: string; passcode?: string }
  | { type: 'surprise_delete'; id: string }
  | { type: 'egg_hide'; itemId: string; message: string }
  | { type: 'egg_find'; itemId: string }
  | { type: 'touch_dot'; x: number; y: number; active: boolean }
  | { type: 'focus_start'; activity: string; durationMinutes: number }
  | { type: 'focus_stop'; completed?: boolean }
  | { type: 'nest_env_set'; weather?: string; nightLampOff?: boolean }
  | { type: 'daily_question_answer'; answer: string }
  | { type: 'daily_question_next'; question?: string }
  | { type: 'wheel_update'; title?: string; options: string[] }
  | { type: 'wheel_spin'; result: string }
  | { type: 'media_sync'; title: string; url: string; action: 'play' | 'pause' | 'seek'; positionSec: number }
  | { type: 'status_request'; requestId: string }
  | { type: 'status_response'; requestId: string; requesterId: string; granted: boolean; durationMinutes?: number }
  | { type: 'status_revoke'; targetUserId: string }
  | { type: 'status_report'; batteryLevel: number; isCharging: boolean; networkType: string; isScreenOn: boolean; stepsToday: number }
  | { type: 'screen_request'; requestId: string }
  | { type: 'screen_response'; requestId: string; requesterId: string; granted: boolean; durationMinutes?: number }
  | { type: 'screen_frame'; frameBase64: string; width?: number; height?: number; timestamp?: number }
  | { type: 'screen_stop' };
