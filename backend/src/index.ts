import { createInitialRoomState, handleRoomMessage, sanitizeRoomForUser } from './room-logic';
import type { ClientMessage, RoomState } from './types';

export interface Env {
  COUPLE_ROOMS: DurableObjectNamespace;
}

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type',
};

function jsonResponse(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json', ...CORS_HEADERS },
  });
}

function generateRoomCode(): string {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  let code = '';
  for (let i = 0; i < 6; i++) {
    code += chars[Math.floor(Math.random() * chars.length)];
  }
  return code;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);
    const path = url.pathname;

    if (path === '/' || path === '/health') {
      return jsonResponse({ ok: true, service: 'luvsync-backend' });
    }

    if (path === '/api/rooms' && request.method === 'POST') {
      const roomCode = generateRoomCode();
      const id = env.COUPLE_ROOMS.idFromName(roomCode);
      const stub = env.COUPLE_ROOMS.get(id);
      await stub.fetch(new Request(`https://room/init?code=${roomCode}`, { method: 'POST' }));
      return jsonResponse({ roomCode });
    }

    const match = path.match(/^\/api\/rooms\/([A-Z0-9]{4,12})\/(ws|widget|state)$/i);
    if (match) {
      const roomCode = match[1].toUpperCase();
      const action = match[2];
      const id = env.COUPLE_ROOMS.idFromName(roomCode);
      const stub = env.COUPLE_ROOMS.get(id);
      const forwardUrl = new URL(request.url);
      forwardUrl.pathname = `/${action}`;
      forwardUrl.searchParams.set('code', roomCode);
      return stub.fetch(new Request(forwardUrl.toString(), request));
    }

    return jsonResponse({ error: 'Not Found' }, 404);
  },
};

export class CoupleRoom {
  private state: DurableObjectState;
  private roomState: RoomState | null = null;
  private sockets = new Map<WebSocket, { userId: string; name: string }>();

  constructor(state: DurableObjectState) {
    this.state = state;
  }

  private async getRoom(roomCode: string): Promise<RoomState> {
    if (this.roomState) return this.roomState;
    const stored = await this.state.storage.get<RoomState>('room');
    if (stored) {
      this.roomState = stored;
      return stored;
    }
    const created = createInitialRoomState(roomCode);
    this.roomState = created;
    await this.state.storage.put('room', created);
    return created;
  }

  private async saveRoom(): Promise<void> {
    if (this.roomState) {
      await this.state.storage.put('room', this.roomState);
    }
  }

  private sendJson(ws: WebSocket, data: unknown): void {
    try {
      ws.send(JSON.stringify(data));
    } catch {
      // Ignore closed sockets
    }
  }

  private broadcast(data: unknown): void {
    const payload = JSON.stringify(data);
    for (const ws of this.sockets.keys()) {
      try {
        ws.send(payload);
      } catch {
        // Ignore closed sockets
      }
    }
  }

  private sendToUser(userId: string, data: unknown): void {
    const payload = JSON.stringify(data);
    for (const [ws, info] of this.sockets.entries()) {
      if (info.userId === userId) {
        try {
          ws.send(payload);
        } catch {
          // Ignore closed sockets
        }
      }
    }
  }

  async fetch(request: Request): Promise<Response> {
    const url = new URL(request.url);
    const roomCode = (url.searchParams.get('code') || 'DEFAULT').toUpperCase();
    const room = await this.getRoom(roomCode);

    if (url.pathname === '/init' && request.method === 'POST') {
      return jsonResponse({ ok: true, roomCode: room.roomCode });
    }

    if (url.pathname === '/widget') {
      return jsonResponse({
        roomCode: room.roomCode,
        widget: room.widget,
        lovePoints: room.nest.lovePoints,
        petName: room.nest.petName,
      });
    }

    if (url.pathname === '/state') {
      const userId = url.searchParams.get('userId') || '';
      return jsonResponse(sanitizeRoomForUser(room, userId));
    }

    if (url.pathname === '/ws') {
      if (request.headers.get('Upgrade') !== 'websocket') {
        return new Response('Expected WebSocket', { status: 426 });
      }
      const userId = url.searchParams.get('userId') || `user-${Math.random().toString(36).slice(2, 8)}`;
      const name = (url.searchParams.get('name') || 'Ta').slice(0, 24);
      const device = (url.searchParams.get('device') || 'Android').slice(0, 24);

      const pair = new WebSocketPair();
      const [client, server] = Object.values(pair);
      server.accept();

      this.sockets.set(server, { userId, name });
      room.members[userId] = {
        userId,
        name,
        device,
        online: true,
        lastSeen: Date.now(),
      };
      await this.saveRoom();

      this.sendJson(server, {
        type: 'init',
        state: sanitizeRoomForUser(room, userId),
      });

      this.broadcast({
        type: 'presence',
        members: room.members,
      });

      server.addEventListener('message', async (event) => {
        try {
          const msg = JSON.parse(String(event.data)) as ClientMessage;
          const result = handleRoomMessage(room, userId, name, msg);
          if (result.stateChanged) {
            await this.saveRoom();
          }
          if (result.reply) {
            this.sendJson(server, result.reply);
          }
          if (result.broadcast) {
            this.broadcast(result.broadcast);
          }
          if (result.toUser) {
            for (const target of result.toUser) {
              this.sendToUser(target.userId, target.payload);
            }
          }
        } catch {
          this.sendJson(server, { type: 'error', message: '消息格式错误' });
        }
      });

      const handleClose = async () => {
        this.sockets.delete(server);
        const stillConnected = Array.from(this.sockets.values()).some((s) => s.userId === userId);
        if (!stillConnected && room.members[userId]) {
          room.members[userId].online = false;
          room.members[userId].lastSeen = Date.now();
          await this.saveRoom();
          this.broadcast({ type: 'presence', members: room.members });
        }
      };

      server.addEventListener('close', handleClose);
      server.addEventListener('error', handleClose);

      return new Response(null, { status: 101, webSocket: client });
    }

    return jsonResponse({ error: 'Not Found' }, 404);
  }
}
