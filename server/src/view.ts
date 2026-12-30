// What one player is allowed to see. Built field by field: never copy the state.
// The same as project/rules/player_view.gd: change both together.

import type { Game, GameEvent } from "./game";

const HIDDEN = "hidden";

export function buildView(game: Game, me: number) {
  const players = game.players.map((source, i) => ({
    // Every sock on the table is face down for everybody: a view never names one.
    slots: source.slots.map((slot) =>
      slot === null ? null : { card: HIDDEN, markers: slot.markers.map((marker) => ({ ...marker })) },
    ),
    laid: [...source.laid],
    pairs: source.pairs.map((pair) => [...pair]),
    used: [...source.used],
    action_count: Object.values(source.hand).reduce((sum, count) => sum + count, 0),
    errors: source.errors,
    skips: source.skips,
    ...(i === me ? { hand: { ...source.hand } } : {}),
  }));
  return {
    me,
    current: game.current,
    players,
    theft: game.theft ? { ...game.theft } : {},
    peek: game.peekSlot < 0 ? {} : { player: game.current, slot: game.peekSlot },
    finished: game.finished,
    blocked: game.blocked,
    winners: [...game.winners],
  };
}

/** Events of a result that this player may receive. */
export function eventsFor(events: GameEvent[], me: number) {
  return events.filter((event) => event.to === -1 || event.to === me).map((event) => event.data);
}
