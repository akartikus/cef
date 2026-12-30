extends RefCounted
## Rule values that are not in data/. Change them here after playtests.

const MIN_PLAYERS := 2
const MAX_PLAYERS := 6
const SOCKS_PER_PLAYER := 6
const PAIRS_TO_WIN := 2
## Turns to skip after the 1st, 2nd, 3rd... wrong pair. The last value repeats.
const PENALTIES: Array[int] = [2, 3, 4]
