// The Worker: it creates games and sends each player to the room of their code.

import { randomBelow } from "./game";
import { Room } from "./room";

export { Room };

export interface Env {
  ROOMS: DurableObjectNamespace<Room>;
  JOIN_LIMIT: { limit(options: { key: string }): Promise<{ success: boolean }> };
}

/** No 0, O, 1 or I: they are too easy to confuse. */
const ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
const CODE_LENGTH = 6;

function newCode(): string {
  let code = "";
  for (let i = 0; i < CODE_LENGTH; i++) code += ALPHABET[randomBelow(ALPHABET.length)];
  return code;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const match = new URL(request.url).pathname.match(/^\/ws\/(new|[A-HJ-NP-Z2-9]{6})$/);
    if (!match) return new Response("Not found", { status: 404 });
    if (request.headers.get("Upgrade")?.toLowerCase() !== "websocket") {
      return new Response("Expected a WebSocket", { status: 426 });
    }
    const address = request.headers.get("CF-Connecting-IP") ?? "local";
    if (!(await env.JOIN_LIMIT.limit({ key: address })).success) {
      return new Response("Too many tries", { status: 429 });
    }
    let code = match[1];
    if (code === "new") {
      for (let attempt = 0; ; attempt++) {
        if (attempt === 5) return new Response("No free code", { status: 503 });
        code = newCode();
        if (await env.ROOMS.get(env.ROOMS.idFromName(code)).reserve(code)) break;
      }
    }
    return env.ROOMS.get(env.ROOMS.idFromName(code)).fetch(request);
  },
};
