// Pure game rules. Coordinates are row-major; zero marks an empty cell.
export const SIDES: number[] = [4, 5, 6];
export const GOAL = 2048;

export type TideMode = 'classic' | 'endless';
export const MODES: TideMode[] = ['classic', 'endless'];
export const SLOT_IDS: number[] = [0, 1, 2];
export type TideDirection = 'left' | 'right' | 'up' | 'down';
export type TideStatus = 'playing' | 'won' | 'over';
type RandomSource = () => number;

export interface TideRound {
  board: number[];
  mode: TideMode;
  score: number;
  moves: number;
  next: number;
  continued: boolean;
}

export interface TideGame {
  current: TideRound;
  best: number;
  previous?: TideRound;
}

export interface TideSlide {
  board: number[];
  // For each original cell, where should its tile travel before the next spawn?
  destinations: number[];
  merges: number[];
  gain: number;
  moved: boolean;
}

export interface TideTurn {
  game: TideGame;
  destinations: number[];
  merges: number[];
  spawned: number;
}

export function swipeDirection(dx: number, dy: number): TideDirection | undefined {
  if (!Number.isFinite(dx) || !Number.isFinite(dy) || Math.max(Math.abs(dx), Math.abs(dy)) < 12) {
    return undefined;
  }
  if (Math.abs(dx) >= Math.abs(dy)) {
    return dx < 0 ? 'left' : 'right';
  }
  return dy < 0 ? 'up' : 'down';
}

// The board is the single source of truth for the dimensions, including after undo.
export function boardSide(board: number[]): number {
  const side = Math.sqrt(board.length);
  if (!SIDES.includes(side)) {
    throw new RangeError('Unsupported board length');
  }
  return side;
}

function cellAt(side: number, dir: TideDirection, line: number, depth: number): number {
  const offset = dir === 'right' || dir === 'down' ? side - 1 - depth : depth;
  return dir === 'left' || dir === 'right' ? line * side + offset : offset * side + line;
}

export function slide(board: number[], dir: TideDirection): TideSlide {
  const side = boardSide(board);
  const result: TideSlide = {
    board: new Array<number>(board.length).fill(0),
    destinations: [],
    merges: [],
    gain: 0,
    moved: false
  };
  for (let i = 0; i < board.length; i++) {
    result.destinations.push(i);
  }
  for (let line = 0; line < side; line++) {
    // Read from the destination edge and keep source indices for the animation.
    const sources: number[] = [];
    for (let depth = 0; depth < side; depth++) {
      const cell = cellAt(side, dir, line, depth);
      if (board[cell] !== 0) {
        sources.push(cell);
      }
    }
    let write = 0;
    for (let read = 0; read < sources.length; read++) {
      const src = sources[read];
      const dst = cellAt(side, dir, line, write++);
      result.destinations[src] = dst;
      result.board[dst] = board[src];
      if (src !== dst) {
        result.moved = true;
      }
      if (read + 1 < sources.length && board[src] === board[sources[read + 1]]) {
        // Consume both inputs. A number just produced cannot merge again this turn.
        read++;
        result.destinations[sources[read]] = dst;
        result.board[dst] *= 2;
        result.gain += result.board[dst];
        result.merges.push(dst);
        result.moved = true;
      }
    }
  }
  return result;
}

export function largestTile(board: number[]): number {
  let highest = 0;
  for (const tile of board) {
    highest = Math.max(highest, tile);
  }
  return highest;
}

export function gameStatus(round: TideRound): TideStatus {
  if (round.mode !== 'endless' && !round.continued && largestTile(round.board) >= GOAL) {
    return 'won';
  }
  const side = boardSide(round.board);
  for (let i = 0; i < round.board.length; i++) {
    const tile = round.board[i];
    if (tile === 0 ||
      (i % side !== side - 1 && tile === round.board[i + 1]) ||
      (i + side < round.board.length && tile === round.board[i + side])) {
      return 'playing';
    }
  }
  return 'over';
}

function drawTile(random: RandomSource): number {
  return random() < 0.9 ? 2 : 4;
}

// Only called with a fresh board that has at least one free cell.
function place(board: number[], tile: number, random: RandomSource): number {
  const empty: number[] = [];
  for (let i = 0; i < board.length; i++) {
    if (board[i] === 0) {
      empty.push(i);
    }
  }
  const slot = empty[Math.floor(random() * empty.length)];
  board[slot] = tile;
  return slot;
}

export function newGame(best: number = 0, random: RandomSource = Math.random, side: number = 4,
  mode: TideMode = 'classic'): TideGame {
  if (!SIDES.includes(side)) {
    throw new RangeError('Unsupported board size');
  }
  const board = new Array<number>(side * side).fill(0);
  place(board, drawTile(random), random);
  place(board, drawTile(random), random);
  const initial: TideRound = { board, mode, score: 0, moves: 0, next: drawTile(random), continued: false };
  return { current: initial, best };
}

export function restartGame(game: TideGame): TideGame {
  return newGame(game.best, Math.random, boardSide(game.current.board), game.current.mode);
}

export function play(game: TideGame, dir: TideDirection, random: RandomSource = Math.random): TideTurn | undefined {
  const before = game.current;
  if (gameStatus(before) !== 'playing') {
    return undefined;
  }
  const motion = slide(before.board, dir);
  if (!motion.moved) {
    return undefined;
  }
  const spawned = place(motion.board, before.next, random);
  const after: TideRound = {
    board: motion.board,
    mode: before.mode,
    score: before.score + motion.gain,
    moves: before.moves + 1,
    next: drawTile(random),
    continued: before.continued
  };
  const updated: TideGame = { current: after, best: Math.max(game.best, after.score), previous: before };
  return { game: updated, destinations: motion.destinations, merges: motion.merges, spawned };
}

export function undo(game: TideGame): TideGame {
  return game.previous ? { current: game.previous, best: game.best } : game;
}

export function continueGame(game: TideGame): TideGame {
  const before = game.current;
  if (gameStatus(before) !== 'won') {
    return game;
  }
  const after: TideRound = {
    board: before.board, mode: before.mode, score: before.score, moves: before.moves, next: before.next, continued: true
  };
  return { current: after, best: game.best, previous: game.previous };
}

function validScore(score: number): boolean {
  return Number.isSafeInteger(score) && score >= 0 && score % 4 === 0;
}

function readRound(raw: TideRound | undefined, legacy: boolean): TideRound | undefined {
  if (!raw || !Array.isArray(raw.board) || !SIDES.includes(Math.sqrt(raw.board.length)) ||
    !validScore(raw.score) || !Number.isSafeInteger(raw.moves) || raw.moves < 0 ||
    (raw.next !== 2 && raw.next !== 4) || typeof raw.continued !== 'boolean') {
    return undefined;
  }
  const mode = legacy && raw.mode === undefined && raw.board.length === 16 ? 'classic' : raw.mode;
  if (mode !== 'classic' && mode !== 'endless') {
    return undefined;
  }
  // Larger boards can exceed 32-bit integers. Bitwise power-of-two tests truncate them.
  const maxTile = 4 * (2 ** (raw.board.length - 1));
  let occupied = 0;
  for (const tile of raw.board) {
    if (tile === 0) {
      continue;
    }
    if (!Number.isSafeInteger(tile) || tile < 2 || tile > maxTile || 2 ** Math.round(Math.log2(tile)) !== tile) {
      return undefined;
    }
    occupied++;
  }
  if (occupied < 2 || (raw.continued && (mode === 'endless' || largestTile(raw.board) < GOAL))) {
    return undefined;
  }
  return {
    board: raw.board.slice(), mode, score: raw.score, moves: raw.moves, next: raw.next, continued: raw.continued
  };
}

function readGame(raw?: TideGame, legacy: boolean = false): TideGame | undefined {
  const current = readRound(raw?.current, legacy);
  if (!raw || !current) {
    return undefined;
  }
  const previous = readRound(raw.previous, legacy);
  const best = validScore(raw.best) ? Math.max(raw.best, current.score) : current.score;
  const recovered: TideGame = { current, best };
  if (previous && previous.board.length === current.board.length && previous.mode === current.mode &&
    previous.moves + 1 === current.moves && previous.score <= current.score &&
    (!previous.continued || current.continued) && gameStatus(previous) === 'playing') {
    recovered.previous = previous;
  }
  return recovered;
}

// Invalid snapshots never reach the UI. Salvage the record even if the board is corrupt.
export function restoreGame(saved: string): TideGame {
  if (!saved) {
    return newGame();
  }
  try {
    const raw = JSON.parse(saved) as TideGame;
    const best = raw && validScore(raw.best) ? raw.best : 0;
    return readGame(raw, true) ?? newGame(best);
  } catch {
    return newGame();
  }
}

export interface TideSlot {
  game: TideGame;
  savedAt: number;
}

// game_v2 uses a stable order: 4 classic, 4 endless, 5 classic, 5 endless, ...
function gameIndex(side: number, mode: TideMode): number {
  return SIDES.indexOf(side) * MODES.length + MODES.indexOf(mode);
}

function restoreSlot(slot: TideSlot | null): TideSlot | null {
  if (!slot || !Number.isSafeInteger(slot.savedAt) || slot.savedAt < 0 || slot.savedAt > 8640000000000000) {
    return null;
  }
  const game = readGame(slot.game);
  return game ? { game, savedAt: slot.savedAt } : null;
}

interface TideArchiveData {
  active: number;
  games: TideGame[];
  slots: (TideSlot | null)[];
}

function parseArchive(saved: string): TideArchiveData | undefined {
  if (saved) {
    try {
      return JSON.parse(saved) as TideArchiveData;
    } catch {
      return undefined;
    }
  }
  return undefined;
}

// Rounds are immutable. Updating an autosave never changes an earlier manual checkpoint.
export class TideArchive implements TideArchiveData {
  readonly active: number;
  readonly games: TideGame[];
  readonly slots: (TideSlot | null)[];

  private constructor(active: number, games: TideGame[], slots: (TideSlot | null)[]) {
    this.active = active;
    this.games = games;
    this.slots = slots;
  }

  static restore(saved: string = '', legacy: string = '', temporary?: TideArchive): TideArchive {
    // Only adopt a temporary session if a successful read found no prior data.
    if (!saved && !legacy && temporary) {
      return temporary;
    }
    const raw = parseArchive(saved);
    const source: TideGame[] = raw && Array.isArray(raw.games) ? raw.games : [];
    if (!source.length && legacy) {
      source.push(restoreGame(legacy));
    }
    const games: TideGame[] = [];
    for (const side of SIDES) {
      for (const mode of MODES) {
        const item = source[gameIndex(side, mode)];
        const restored = readGame(item);
        if (restored && restored.current.board.length === side * side && restored.current.mode === mode) {
          games.push(restored);
        } else {
          const best = item && validScore(item.best) ? item.best : 0;
          games.push(newGame(best, Math.random, side, mode));
        }
      }
    }
    const slots: (TideSlot | null)[] = [];
    for (const id of SLOT_IDS) {
      slots.push(raw && Array.isArray(raw.slots) ? restoreSlot(raw.slots[id]) : null);
    }
    const active = raw?.active ?? 0;
    return new TideArchive(Number.isInteger(active) && active >= 0 && active < games.length ? active : 0, games, slots);
  }

  get game(): TideGame {
    return this.games[this.active];
  }

  select(side: number, mode: TideMode): TideArchive {
    if (!SIDES.includes(side) || !MODES.includes(mode)) {
      return this;
    }
    const index = gameIndex(side, mode);
    return index === this.active ? this : new TideArchive(index, this.games, this.slots);
  }

  // Loading a checkpoint activates its own board and preserves the higher record.
  update(game: TideGame): TideArchive {
    const index = gameIndex(boardSide(game.current.board), game.current.mode);
    const games = this.games.slice();
    const best = Math.max(games[index].best, game.best);
    games[index] = best === game.best ? game : { current: game.current, previous: game.previous, best };
    return new TideArchive(index, games, this.slots);
  }

  saveSlot(id: number): TideArchive {
    if (!SLOT_IDS.includes(id)) {
      return this;
    }
    const slots = this.slots.slice();
    slots[id] = { game: this.game, savedAt: Date.now() };
    return new TideArchive(this.active, this.games, slots);
  }

  loadSlot(id: number): TideArchive {
    const slot = this.slots[id];
    return slot ? this.update(slot.game) : this;
  }
}
