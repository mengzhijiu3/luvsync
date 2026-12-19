import fs from 'node:fs';
import path from 'node:path';
import type { ClientMessage, RoomState } from './types';
import { createInitialRoomState, handleRoomMessage, sanitizeRoomForUser } from './room-logic';

const PORT = Number(process.env.PORT || 3000);
const DATA_DIR = process.env.DATA_DIR || path.join(process.cwd(), 'data');

if (!fs.existsSync(DATA_DIR)) {
  fs.mkdirSync(DATA_DIR, { recursive: true });
}

interface SocketMeta {
  roomCode: string;
  userId: string;
  name: string;
}

const rooms = new Map<string, RoomState>();
const roomSockets = new Map<string, Set<any>>();
const socketMeta = new Map<any, SocketMeta>();

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
};

function roomFile(roomCode: string): string {
  return path.join(DATA_DIR, `${roomCode}.json`);
}

function getOrCreateRoom(roomCode: string): RoomState {
  const code = roomCode.toUpperCase();
  const cached = rooms.get(code);
  if (cached) return cached;

  const file = roomFile(code);
  if (fs.existsSync(file)) {
    try {
      const parsed = JSON.parse(fs.readFileSync(file, 'utf8')) as RoomState;
      rooms.set(code, parsed);
      return parsed;
    } catch {
      // Fallback to fresh room
    }
  }

  const created = createInitialRoomState(code);
  rooms.set(code, created);
  saveRoom(created);
  return created;
}

function saveRoom(room: RoomState): void {
  try {
    fs.writeFileSync(roomFile(room.roomCode), JSON.stringify(room), 'utf8');
  } catch {
    // Ignore disk write issues on ephemeral environments
  }
}

function generateRoomCode(): string {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let code = '';
  for (let i = 0; i < 6; i++) {
    code += chars[Math.floor(Math.random() * chars.length)];
  }
  return code;
}

function jsonResponse(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json', ...CORS_HEADERS },
  });
}

function sendJson(ws: any, payload: unknown): void {
  try {
    ws.send(JSON.stringify(payload));
  } catch {}
}

function broadcastRoom(roomCode: string, payload: unknown): void {
  const set = roomSockets.get(roomCode);
  if (!set) return;
  const text = JSON.stringify(payload);
  for (const ws of set) {
    try {
      ws.send(text);
    } catch {}
  }
}

function sendToUser(roomCode: string, userId: string, payload: unknown): void {
  const set = roomSockets.get(roomCode);
  if (!set) return;
  const text = JSON.stringify(payload);
  for (const ws of set) {
    const meta = socketMeta.get(ws);
    if (meta && meta.userId === userId) {
      try {
        ws.send(text);
      } catch {}
    }
  }
}

async function triggerWeChatFallbackPush(
  room: RoomState,
  roomCode: string,
  notify: { title: string; content: string; excludeUserId: string }
): Promise<void> {
  const tokens = room.pushTokens ?? {};
  const set = roomSockets.get(roomCode);
  const onlineIds = new Set<string>();
  if (set) {
    for (const ws of set) {
      const m = socketMeta.get(ws);
      if (m) onlineIds.add(m.userId);
    }
  }

  for (const [uid, token] of Object.entries(tokens)) {
    if (!token || uid === notify.excludeUserId) continue;
    // 对方已掉线（如鸿蒙/卓易通切后台被冻结）时，立刻走「虾推啥」微信推送兜底（免费每天 300 条）
    if (!onlineIds.has(uid)) {
      const safeToken = token.trim();
      if (!safeToken) continue;
      try {
        const body = new URLSearchParams({
          text: notify.title,
          desp: notify.content,
        });
        await fetch(`https://wx.xtuis.cn/${encodeURIComponent(safeToken)}.send`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/x-www-form-urlencoded;charset=UTF-8' },
          body: body.toString(),
        });
      } catch {
        // Ignore network issues on fallback push
      }
    }
  }
}

const server = Bun.serve<SocketMeta>({
  port: PORT,
  fetch(req, bunServer) {
    if (req.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(req.url);
    const pathname = url.pathname;

    if (pathname === '/' || pathname === '/health') {
      return jsonResponse({ ok: true, service: 'luvsync-backend-standalone' });
    }

    if (pathname === '/api/rooms' && req.method === 'POST') {
      const code = generateRoomCode();
      getOrCreateRoom(code);
      return jsonResponse({ roomCode: code });
    }

    const match = pathname.match(/^\/api\/rooms\/([A-Z0-9]{4,12})\/(ws|widget|state)$/i);
    if (match) {
      const roomCode = match[1].toUpperCase();
      const action = match[2];
      const room = getOrCreateRoom(roomCode);

      if (action === 'widget') {
        return jsonResponse({
          roomCode: room.roomCode,
          widget: room.widget,
          lovePoints: room.nest.lovePoints,
          petName: room.nest.petName,
        });
      }

      if (action === 'state') {
        const userId = url.searchParams.get('userId') || '';
        return jsonResponse(sanitizeRoomForUser(room, userId));
      }

      if (action === 'ws') {
        const userId = url.searchParams.get('userId') || `user-${Math.random().toString(36).slice(2, 8)}`;
        const name = (url.searchParams.get('name') || 'Ta').slice(0, 24);
        const ok = bunServer.upgrade(req, {
          data: { roomCode, userId, name },
        });
        if (ok) return undefined as unknown as Response;
        return new Response('WebSocket upgrade failed', { status: 400 });
      }
    }

    return jsonResponse({ error: 'Not Found' }, 404);
  },
  websocket: {
    open(ws) {
      const { roomCode, userId, name } = ws.data;
      const room = getOrCreateRoom(roomCode);
      socketMeta.set(ws, ws.data);

      let set = roomSockets.get(roomCode);
      if (!set) {
        set = new Set();
        roomSockets.set(roomCode, set);
      }
      set.add(ws);

      room.members[userId] = {
        userId,
        name,
        device: 'Mobile',
        online: true,
        lastSeen: Date.now(),
      };
      saveRoom(room);

      sendJson(ws, {
        type: 'init',
        state: sanitizeRoomForUser(room, userId),
      });

      broadcastRoom(roomCode, {
        type: 'presence',
        members: room.members,
      });
    },
    message(ws, raw) {
      const { roomCode, userId, name } = ws.data;
      const room = getOrCreateRoom(roomCode);
      try {
        const msg = JSON.parse(typeof raw === 'string' ? raw : Buffer.from(raw).toString('utf8')) as ClientMessage;
        const result = handleRoomMessage(room, userId, name, msg);
        if (result.stateChanged) {
          saveRoom(room);
        }
        if (result.reply) {
          sendJson(ws, result.reply);
        }
        if (result.broadcast) {
          broadcastRoom(roomCode, result.broadcast);
        }
        if (result.toUser) {
          for (const target of result.toUser) {
            sendToUser(roomCode, target.userId, target.payload);
          }
        }
        if (result.pushNotify) {
          void triggerWeChatFallbackPush(room, roomCode, result.pushNotify);
        }
      } catch {
        sendJson(ws, { type: 'error', message: '消息格式错误' });
      }
    },
    close(ws) {
      const { roomCode, userId } = ws.data;
      socketMeta.delete(ws);
      const set = roomSockets.get(roomCode);
      if (set) {
        set.delete(ws);
      }
      const room = getOrCreateRoom(roomCode);
      const stillOnline = set ? Array.from(set).some((s) => socketMeta.get(s)?.userId === userId) : false;
      if (!stillOnline && room.members[userId]) {
        room.members[userId].online = false;
        room.members[userId].lastSeen = Date.now();
        saveRoom(room);
        broadcastRoom(roomCode, {
          type: 'presence',
          members: room.members,
        });
      }
    },
  },
});

console.log(`LuvSync standalone server listening on port ${server.port}`);
