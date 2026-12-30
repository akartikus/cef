// Card data read from data/cards.json. Same behaviour as project/rules/cards.gd.

import data from "../../data/cards.json";

export interface Card {
  id: string;
  type: string;
  name: string;
  families?: string[];
  copies: number;
  starting_hand?: number;
  in_draw?: number;
}

/** Action cards each player draws on top of the starting ones. */
export const drawnPerPlayer: number = data.drawn_per_player;

export const families: string[] = data.families.map((family) => family.id);

export const cards: Record<string, Card> = Object.fromEntries(
  (data.cards as Card[]).map((card) => [card.id, card]),
);

/** One id per physical sock. */
export function sockDeck(): string[] {
  const deck: string[] = [];
  for (const card of Object.values(cards)) {
    if (card.type !== "sock") continue;
    for (let i = 0; i < card.copies; i++) deck.push(card.id);
  }
  return deck;
}

export function actionIds(): string[] {
  return Object.values(cards)
    .filter((card) => card.type === "action")
    .map((card) => card.id);
}

export function answer(sock: string, family: string): boolean {
  return cards[sock].families!.includes(family);
}

export function isPair(a: string, b: string): boolean {
  return cards[a].families!.some((family) => answer(b, family));
}
