// One game, one room. It deals, keeps the cards secret, applies the rules and tells
// each player what they may see. It sleeps between messages, so everything that
// matters is saved after each change.

import { DurableObject } from "cloudflare:workers";
import style from "../../data/style.json";
import texts from "../../data/texts-fr.json";
import { apply, expireTurn, Game, MAX_PLAYERS, MIN_PLAYERS, newGame, Result } from "./game";
import type { Env } from "./index";
import { buildView, eventsFor } from "./view";

const PROTOCOL = 1;
const TURN_MS = style.durations_ms.turn;
const THEFT_MS = style.durations_ms.double_knot_reaction;
/** The longest a phone may take to show what happened before its clock starts anyway. */
const GRACE_MS = 12_000;
const ENDED_MS = 60 * 60 * 1000;
const IDLE_MS = 24 * 60 * 60 * 1000;
const AVATARS = ["night", "snack", "sport", "flowers", "stripes", "double-knot"];
const NAME_LENGTH = 12;

interface Seat {
  name: string;
  avatar: string;
  token: string;
}

/** The running time limit: a turn, or the answer to a theft. */
interface Clock {
  kind: "turn" | "theft";
  seat: number;
  deadline: number;
  /** True until the phone of this seat has shown what happened. */
  waiting: boolean;
  /** Time of the turn still to play. */
  turnLeft: number;
}

interface State {
  code: string;
  players: Seat[];
  game: Game | null;
  clock: Clock | null;
  finishedAt: number;
  activity: number;
}

type Message = Record<string, unknown>;

export class Room extends DurableObject<Env> {
  private state: State | null = null;

  constructor(ctx: DurableObjectState, env: Env) {
    super(ctx, env);
    ctx.blockConcurrencyWhile(async () => {
      this.state = (await ctx.storage.get<State>("state")) ?? null;
    });
  }

  /** Takes a new code for a game. False if a game already uses it. */
  async reserve(code: string): Promise<boolean> {
    if (this.state) return false;
    this.state = {
      code,
      players: [],
      game: null,
      clock: null,
      finishedAt: 0,
      activity: Date.now(),
    };
    await this.save();
    return true;
  }

  async fetch(_request: Request): Promise<Response> {
    const pair = new WebSocketPair();
    this.ctx.acceptWebSocket(pair[1]);
    return new Response(null, { status: 101, webSocket: pair[0] });
  }

  async webSocketMessage(socket: WebSocket, raw: string | ArrayBuffer): Promise<void> {
    if (typeof raw !== "string" || raw.length > 1000) return;
    let message: Message;
    try {
      message = JSON.parse(raw);
    } catch {
      return;
    }
    if (typeof message !== "object" || message === null) return;
    if (message.v !== PROTOCOL) return this.refuse(socket, "old_version");
    if (!this.state) return this.refuse(socket, "no_room");
    const type = String(message.type ?? "");
    if (type === "create" || type === "join") return this.join(socket, message);
    if (type === "rejoin") return this.rejoin(socket, String(message.token ?? ""));

    const seat = this.seatOf(socket);
    if (seat < 0) return this.refuse(socket, "unknown_player");
    this.state.activity = Date.now();
    if (type === "start") return this.start(socket, seat);
    if (type === "ready") return this.ready(socket, seat);
    if (type === "leave") return this.leave(socket, seat);
    if (!this.state.game) return this.refuse(socket, "not_started");
    const result = apply(this.state.game, seat, message);
    if (!result.ok) return this.refuse(socket, result.error);
    await this.afterMove(result);
  }

  async webSocketClose(socket: WebSocket): Promise<void> {
    await this.gone(socket);
  }

  async webSocketError(socket: WebSocket): Promise<void> {
    await this.gone(socket);
  }

  async alarm(): Promise<void> {
    const state = this.state;
    if (!state) return;
    const now = Date.now();
    if (now >= this.expiry()) {
      for (const socket of this.ctx.getWebSockets()) socket.close(4001, "expired");
      this.state = null;
      await this.ctx.storage.deleteAll();
      return;
    }
    const clock = state.clock;
    if (state.game && clock && now >= clock.deadline) {
      const result =
        clock.kind === "theft"
          ? apply(state.game, clock.seat, { type: "answer_steal", choice: "allow" })
          : expireTurn(state.game);
      if (result.ok) return this.afterMove(result);
    }
    await this.save();
  }

  // --- Lobby ---

  private async join(socket: WebSocket, message: Message): Promise<void> {
    const state = this.state!;
    if (this.seatOf(socket) >= 0) return this.refuse(socket, "already_in");
    if (state.game) return this.refuse(socket, "already_started");
    if (state.players.length >= MAX_PLAYERS) return this.refuse(socket, "room_full");
    const name = String(message.name ?? "")
      .replace(/[\p{C}]/gu, "")
      .trim()
      .slice(0, NAME_LENGTH);
    const avatar = String(message.avatar ?? "");
    if (name === "" || !AVATARS.includes(avatar)) return this.refuse(socket, "bad_name");
    const token = [...crypto.getRandomValues(new Uint8Array(32))]
      .map((byte) => byte.toString(16).padStart(2, "0"))
      .join("");
    state.players.push({ name, avatar, token });
    state.activity = Date.now();
    socket.serializeAttachment({ token });
    this.send(socket, { type: "joined", code: state.code, token });
    await this.save();
    this.sendLobby();
  }

  /** A player comes back with their token, in the lobby or in the middle of a game. */
  private async rejoin(socket: WebSocket, token: string): Promise<void> {
    const state = this.state!;
    const seat = state.players.findIndex((player) => player.token === token);
    if (seat < 0) return this.refuse(socket, "no_seat");
    for (const other of this.ctx.getWebSockets()) {
      if (other !== socket && other.deserializeAttachment()?.token === token) {
        other.serializeAttachment(null);
        other.close(4000, "replaced");
      }
    }
    socket.serializeAttachment({ token });
    state.activity = Date.now();
    this.send(socket, { type: "joined", code: state.code, token });
    await this.save();
    if (!state.game) return this.sendLobby();
    this.sendView(socket, seat, []);
  }

  /** The creator starts a game, or a new one once it is over. */
  private async start(socket: WebSocket, seat: number): Promise<void> {
    const state = this.state!;
    if (seat !== 0) return this.refuse(socket, "not_host");
    if (state.game && !state.game.finished) return this.refuse(socket, "already_started");
    // Those who left are not dealt in again.
    const present = state.players.filter((player) => this.connected(player.token));
    if (present.length < MIN_PLAYERS) return this.refuse(socket, "too_few");
    state.players = present;
    state.game = newGame(present.length);
    state.finishedAt = 0;
    this.setClock([], true);
    await this.save();
    this.broadcast([]);
  }

  private async leave(socket: WebSocket, seat: number): Promise<void> {
    const state = this.state!;
    socket.serializeAttachment(null);
    socket.close(1000, "left");
    // In a game the seat is kept: the turns are passed until the player comes back.
    if (state.game) return this.gone(socket, seat);
    state.players.splice(seat, 1);
    await this.save();
    this.sendLobby();
  }

  private async gone(socket: WebSocket, seat: number = this.seatOf(socket)): Promise<void> {
    const state = this.state;
    if (!state || seat < 0) return;
    const player = state.players[seat];
    socket.serializeAttachment(null);
    if (this.connected(player.token)) return;
    if (!state.game) return this.sendLobby();
    const clock = state.clock;
    if (clock && clock.seat === seat && clock.waiting) {
      // Nobody is going to say they are ready: the clock runs from now.
      clock.waiting = false;
      clock.deadline = Date.now() + (clock.kind === "theft" ? THEFT_MS : clock.turnLeft);
      await this.save();
    }
    for (const other of this.ctx.getWebSockets()) {
      if (this.seatOf(other) >= 0) this.send(other, { type: "left", name: player.name });
    }
  }

  // --- Game ---

  /** The phone of the player to act has shown the events: their time starts now. */
  private async ready(socket: WebSocket, seat: number): Promise<void> {
    const clock = this.state!.clock;
    if (!clock || clock.seat !== seat) return;
    // Only once, so that nobody can win time by saying it again.
    if (clock.waiting) {
      clock.waiting = false;
      clock.deadline = Date.now() + (clock.kind === "theft" ? THEFT_MS : clock.turnLeft);
      await this.save();
    }
    this.send(socket, { type: "clock", ...this.times() });
  }

  private async afterMove(result: Result): Promise<void> {
    const state = this.state!;
    const newTurn = result.events.some((event) => event.data.kind === "turn");
    this.setClock(result.events, newTurn);
    if (state.game!.finished) state.finishedAt = Date.now();
    await this.save();
    this.broadcast(result.events);
  }

  private setClock(_events: Result["events"], newTurn: boolean): void {
    const state = this.state!;
    const game = state.game!;
    const before = state.clock;
    if (game.finished) {
      state.clock = null;
      return;
    }
    let turnLeft = TURN_MS;
    // Looking at a sock does not give a new turn.
    if (!newTurn && before?.kind === "turn") {
      turnLeft = before.waiting ? before.turnLeft : Math.max(0, before.deadline - Date.now());
    }
    const kind = game.theft ? "theft" : "turn";
    const seat = game.theft ? game.theft.target : game.current;
    const waiting = this.connected(state.players[seat].token);
    const base = kind === "theft" ? THEFT_MS : turnLeft;
    const deadline = Date.now() + base + (waiting ? GRACE_MS : 0);
    state.clock = { kind, seat, deadline, waiting, turnLeft };
  }

  /** Seconds left, as the phones show them. */
  private times() {
    const clock = this.state!.clock;
    if (!clock) return { turn_left: 0, theft_left: 0 };
    const left = Math.max(0, clock.deadline - Date.now());
    const turn = clock.kind === "turn" ? (clock.waiting ? clock.turnLeft : left) : 0;
    const theft = clock.kind === "theft" ? (clock.waiting ? THEFT_MS : left) : 0;
    return { turn_left: turn / 1000, theft_left: theft / 1000 };
  }

  // --- Messages ---

  private broadcast(events: Result["events"]): void {
    for (const socket of this.ctx.getWebSockets()) {
      const seat = this.seatOf(socket);
      if (seat >= 0) this.sendView(socket, seat, events);
    }
  }

  private sendView(socket: WebSocket, seat: number, events: Result["events"]): void {
    const state = this.state!;
    this.send(socket, {
      type: "view",
      view: buildView(state.game!, seat),
      events: eventsFor(events, seat),
      seats: state.players.map(({ name, avatar }) => ({ name, avatar })),
      host: seat === 0,
      ...this.times(),
    });
  }

  private sendLobby(): void {
    const state = this.state!;
    const players = state.players.map((player) => ({
      name: player.name,
      avatar: player.avatar,
      connected: this.connected(player.token),
    }));
    for (const socket of this.ctx.getWebSockets()) {
      const seat = this.seatOf(socket);
      if (seat >= 0) this.send(socket, { type: "lobby", code: state.code, seat, players });
    }
  }

  private send(socket: WebSocket, message: Message): void {
    try {
      socket.send(JSON.stringify({ v: PROTOCOL, ...message }));
    } catch {
      // The socket closed in the meantime: its close event follows.
    }
  }

  private refuse(socket: WebSocket, code: string): void {
    // The text is empty for a move the screen does not allow: there is nothing to tell.
    const text = (texts as unknown as Record<string, string>)[`error_${code}`] ?? "";
    this.send(socket, { type: "error", code, text });
  }

  // --- Helpers ---

  private seatOf(socket: WebSocket): number {
    const token = socket.deserializeAttachment()?.token;
    if (!token || !this.state) return -1;
    return this.state.players.findIndex((player) => player.token === token);
  }

  private connected(token: string): boolean {
    return this.ctx
      .getWebSockets()
      .some((socket) => socket.deserializeAttachment()?.token === token);
  }

  private expiry(): number {
    const state = this.state!;
    return state.finishedAt ? state.finishedAt + ENDED_MS : state.activity + IDLE_MS;
  }

  /** Saves the state and sets the only alarm to the next thing to happen. */
  private async save(): Promise<void> {
    const state = this.state!;
    await this.ctx.storage.put("state", state);
    const next = Math.min(this.expiry(), state.clock?.deadline ?? Infinity);
    await this.ctx.storage.setAlarm(next);
  }
}
