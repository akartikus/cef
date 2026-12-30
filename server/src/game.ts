// Full game state and rules. The same rules as project/rules/game.gd: change both together.
// The state is plain data, so a room can save it and sleep.

import { actionIds, answer, cards, drawnPerPlayer, families, isPair, sockDeck } from "./cards";

export const MIN_PLAYERS = 2;
export const MAX_PLAYERS = 6;
const SOCKS_PER_PLAYER = 6;
const PAIRS_TO_WIN = 2;
/** Turns to skip after the 1st, 2nd, 3rd... wrong pair. The last value repeats. */
const PENALTIES = [2, 3, 4];

const STEAL = "steal";
const DOUBLE_KNOT = "double-knot";
const DRAUGHT = "draught";
/** Value of "to" for an event that every player receives. */
const EVERYONE = -1;

export interface Sock {
  card: string;
  markers: { family: string; yes: boolean }[];
}

export interface Player {
  slots: (Sock | null)[];
  laid: (string | null)[];
  pairs: string[][];
  hand: Record<string, number>;
  used: string[];
  errors: number;
  skips: number;
}

export interface Theft {
  thief: number;
  thief_slot: number;
  target: number;
  target_slot: number;
}

export interface Game {
  players: Player[];
  current: number;
  theft: Theft | null;
  peekSlot: number;
  finished: boolean;
  blocked: boolean;
  winners: number[];
}

export interface GameEvent {
  to: number;
  data: { kind: string; [key: string]: unknown };
}

export interface Result {
  ok: boolean;
  error: string;
  events: GameEvent[];
}

/** Secure and unbiased whole number from 0 to max - 1. */
export function randomBelow(max: number): number {
  const limit = Math.floor(0x100000000 / max) * max;
  const buffer = new Uint32Array(1);
  do crypto.getRandomValues(buffer);
  while (buffer[0] >= limit);
  return buffer[0] % max;
}

function shuffle(list: string[]): void {
  for (let i = list.length - 1; i > 0; i--) {
    const j = randomBelow(i + 1);
    [list[i], list[j]] = [list[j], list[i]];
  }
}

export function newGame(playerCount: number): Game {
  const socks = sockDeck();
  shuffle(socks);
  const players: Player[] = [];
  for (let i = 0; i < playerCount; i++) {
    const slots: Sock[] = [];
    for (let s = 0; s < SOCKS_PER_PLAYER; s++) slots.push({ card: socks.pop()!, markers: [] });
    const hand: Record<string, number> = {};
    for (const id of actionIds()) hand[id] = cards[id].starting_hand!;
    players.push({
      slots,
      laid: Array(SOCKS_PER_PLAYER).fill(null),
      pairs: [],
      hand,
      used: [],
      errors: 0,
      skips: 0,
    });
  }
  const draw: string[] = [];
  for (const id of actionIds()) {
    for (let i = 0; i < cards[id].in_draw!; i++) draw.push(id);
  }
  shuffle(draw);
  for (const player of players) {
    for (let i = 0; i < drawnPerPlayer; i++) player.hand[draw.pop()!] += 1;
  }
  return {
    players,
    current: randomBelow(playerCount),
    theft: null,
    peekSlot: -1,
    finished: false,
    blocked: false,
    winners: [],
  };
}

/** Applies one action. An invalid action changes nothing. */
export function apply(game: Game, player: number, action: Record<string, unknown>): Result {
  const events: GameEvent[] = [];
  const error = dispatch(game, player, action, events);
  return { ok: error === "", error, events };
}

/** The current player ran out of time: the turn is passed. A peek stays unmarked. */
export function expireTurn(game: Game): Result {
  const events: GameEvent[] = [];
  if (game.finished || game.theft) return { ok: false, error: "no_turn_to_expire", events };
  game.peekSlot = -1;
  emit(events, { kind: "time_up", player: game.current });
  endTurn(game, events);
  return { ok: true, error: "", events };
}

function emit(events: GameEvent[], data: GameEvent["data"], to: number = EVERYONE): void {
  events.push({ to, data });
}

function dispatch(
  game: Game,
  player: number,
  action: Record<string, unknown>,
  events: GameEvent[],
): string {
  if (game.finished) return "game_over";
  if (player < 0 || player >= game.players.length) return "unknown_player";
  const type = String(action.type ?? "");
  if (game.theft) {
    if (type !== "answer_steal" || player !== game.theft.target) return "waiting_for_theft_answer";
    return answerTheft(game, String(action.choice ?? ""), events);
  }
  if (player !== game.current) return "not_your_turn";
  if (game.peekSlot >= 0) {
    if (type !== "mark") return "waiting_for_mark";
    return mark(game, String(action.family ?? ""), events);
  }
  switch (type) {
    case "ask":
      return ask(game, index(action, "slot"), String(action.family ?? ""), events);
    case "propose_pair":
      return proposePair(game, index(action, "slot"), index(action, "other_slot"), events);
    case "steal":
      return steal(
        game,
        index(action, "slot"),
        index(action, "target"),
        index(action, "target_slot"),
        events,
      );
    case "peek":
      return peek(game, index(action, "slot"), events);
  }
  return "unknown_action";
}

function index(action: Record<string, unknown>, key: string): number {
  const value = action[key];
  return Number.isInteger(value) ? (value as number) : -1;
}

function hasSock(game: Game, player: number, slot: number): boolean {
  if (slot < 0 || slot >= SOCKS_PER_PLAYER) return false;
  return game.players[player].slots[slot] !== null;
}

function ask(game: Game, slot: number, family: string, events: GameEvent[]): string {
  if (!hasSock(game, game.current, slot)) return "empty_slot";
  if (!families.includes(family)) return "unknown_family";
  showToOthers(game, [slot], family, events);
  addMarker(game, "answer", slot, family, events);
  endTurn(game, events);
  return "";
}

/** The current player shows socks without seeing them. family is "" for a pair. */
function showToOthers(game: Game, slots: number[], family: string, events: GameEvent[]): void {
  const shown = slots.map((slot) => game.players[game.current].slots[slot]!.card);
  for (let other = 0; other < game.players.length; other++) {
    if (other === game.current) continue;
    emit(
      events,
      { kind: "cards_shown", player: game.current, slots: [...slots], cards: [...shown], family },
      other,
    );
  }
}

function addMarker(
  game: Game,
  kind: string,
  slot: number,
  family: string,
  events: GameEvent[],
): void {
  const sock = game.players[game.current].slots[slot]!;
  const yes = answer(sock.card, family);
  sock.markers.push({ family, yes });
  emit(events, { kind, player: game.current, slot, family, yes });
}

function proposePair(game: Game, slot: number, other: number, events: GameEvent[]): string {
  const current = game.current;
  if (slot === other || !hasSock(game, current, slot) || !hasSock(game, current, other)) {
    return "empty_slot";
  }
  const player = game.players[current];
  const a = player.slots[slot]!.card;
  const b = player.slots[other]!.card;
  showToOthers(game, [slot, other], "", events);
  if (isPair(a, b)) {
    player.pairs.push([a, b]);
    player.laid[slot] = a;
    player.laid[other] = b;
    player.slots[slot] = null;
    player.slots[other] = null;
    emit(events, {
      kind: "pair_success",
      player: current,
      slot,
      other_slot: other,
      cards: [a, b],
    });
    if (player.pairs.length >= PAIRS_TO_WIN) {
      finish(game, [current], events);
      return "";
    }
  } else {
    player.errors += 1;
    player.skips = PENALTIES[Math.min(player.errors, PENALTIES.length) - 1];
    emit(events, { kind: "pair_fail", player: current, slot, other_slot: other, skips: player.skips });
  }
  endTurn(game, events);
  return "";
}

function steal(
  game: Game,
  slot: number,
  target: number,
  targetSlot: number,
  events: GameEvent[],
): string {
  const current = game.current;
  if (game.players[current].hand[STEAL] <= 0) return "no_card";
  if (target < 0 || target >= game.players.length || target === current) return "bad_target";
  if (!hasSock(game, current, slot) || !hasSock(game, target, targetSlot)) return "empty_slot";
  spend(game, current, STEAL);
  game.theft = { thief: current, thief_slot: slot, target, target_slot: targetSlot };
  emit(events, { kind: "steal_announced", ...game.theft });
  // Only the target learns whether it can block. Everyone else always waits.
  emit(
    events,
    { kind: "steal_received", can_block: game.players[target].hand[DOUBLE_KNOT] > 0 },
    target,
  );
  return "";
}

function answerTheft(game: Game, choice: string, events: GameEvent[]): string {
  const theft = game.theft!;
  if (choice === "double_knot") {
    if (game.players[theft.target].hand[DOUBLE_KNOT] <= 0) return "no_card";
    spend(game, theft.target, DOUBLE_KNOT);
    emit(events, { kind: "steal_cancelled", thief: theft.thief, target: theft.target });
  } else if (choice === "allow") {
    const thiefSlots = game.players[theft.thief].slots;
    const targetSlots = game.players[theft.target].slots;
    const given = thiefSlots[theft.thief_slot];
    // The whole slot moves, so markers follow their sock.
    thiefSlots[theft.thief_slot] = targetSlots[theft.target_slot];
    targetSlots[theft.target_slot] = given;
    emit(events, { kind: "steal_done", ...theft });
  } else {
    return "bad_choice";
  }
  game.theft = null;
  endTurn(game, events);
  return "";
}

function peek(game: Game, slot: number, events: GameEvent[]): string {
  const current = game.current;
  if (game.players[current].hand[DRAUGHT] <= 0) return "no_card";
  if (!hasSock(game, current, slot)) return "empty_slot";
  spend(game, current, DRAUGHT);
  game.peekSlot = slot;
  emit(events, { kind: "peek", player: current, slot });
  emit(
    events,
    { kind: "card_seen", slot, card: game.players[current].slots[slot]!.card },
    current,
  );
  return "";
}

/** An empty family means "say nothing". */
function mark(game: Game, family: string, events: GameEvent[]): string {
  if (family !== "") {
    if (!families.includes(family)) return "unknown_family";
    addMarker(game, "marker", game.peekSlot, family, events);
  }
  game.peekSlot = -1;
  endTurn(game, events);
  return "";
}

function spend(game: Game, player: number, card: string): void {
  game.players[player].hand[card] -= 1;
  game.players[player].used.push(card);
}

function endTurn(game: Game, events: GameEvent[]): void {
  if (isBlocked(game)) {
    game.blocked = true;
    const best = Math.max(...game.players.map((player) => player.pairs.length));
    const leaders = game.players
      .map((player, i) => (player.pairs.length === best ? i : -1))
      .filter((i) => i >= 0);
    finish(game, leaders, events);
    return;
  }
  for (;;) {
    game.current = (game.current + 1) % game.players.length;
    const player = game.players[game.current];
    if (player.skips === 0) break;
    player.skips -= 1;
    emit(events, { kind: "turn_skipped", player: game.current, skips: player.skips });
  }
  emit(events, { kind: "turn", player: game.current });
}

/** Blocked: no Steal left in any hand, and no possible pair in any line. */
function isBlocked(game: Game): boolean {
  for (const player of game.players) {
    if (player.hand[STEAL] > 0) return false;
    const socks = player.slots.filter((slot) => slot !== null).map((slot) => slot!.card);
    for (let i = 0; i < socks.length; i++) {
      for (let j = i + 1; j < socks.length; j++) {
        if (isPair(socks[i], socks[j])) return false;
      }
    }
  }
  return true;
}

function finish(game: Game, winners: number[], events: GameEvent[]): void {
  game.finished = true;
  game.winners = winners;
  emit(events, { kind: "end", winners: [...winners], blocked: game.blocked });
}
