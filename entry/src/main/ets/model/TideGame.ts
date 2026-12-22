// Pure game rules. Coordinates are row-major; zero marks an empty cell.
export const SIDE = 4;
export const GOAL = 2048;
const COUNT = SIDE * SIDE;
// Even starting from 4s, every further doubling needs one more workspace cell.
const MAX_TILE = 4 * (2 ** (COUNT - 1));

export type TideDirection = 'left' | 'right' | 'up' | 'down';
export type TideStatus = 'playing' | 'won' | 'over';
type RandomSource = () => number;

export interface TideRound {
  board: number[];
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

function cellAt(dir: TideDirection, line: number, depth: number): number {
  const offset = dir === 'right' || dir === 'down' ? SIDE - 1 - depth : depth;
  return dir === 'left' || dir === 'right' ? line * SIDE + offset : offset * SIDE + line;
}

export function slide(board: number[], dir: TideDirection): TideSlide {
  const result: TideSlide = {
    board: new Array<number>(COUNT).fill(0),
    destinations: [],
    merges: [],
    gain: 0,
    moved: false
  };
  for (let i = 0; i < COUNT; i++) {
    result.destinations.push(i);
  }
  for (let line = 0; line < SIDE; line++) {
    // Read from the destination edge and keep source indices for the animation.
    const sources: number[] = [];
    for (let depth = 0; depth < SIDE; depth++) {
      const cell = cellAt(dir, line, depth);
      if (board[cell] !== 0) {
        sources.push(cell);
      }
    }
    let write = 0;
    for (let read = 0; read < sources.length; read++) {
      const src = sources[read];
      const dst = cellAt(dir, line, write++);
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
  if (!round.continued && largestTile(round.board) >= GOAL) {
    return 'won';
  }
  for (let i = 0; i < COUNT; i++) {
    const tile = round.board[i];
    if (tile === 0 ||
      (i % SIDE !== SIDE - 1 && tile === round.board[i + 1]) ||
      (i + SIDE < COUNT && tile === round.board[i + SIDE])) {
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
  for (let i = 0; i < COUNT; i++) {
    if (board[i] === 0) {
      empty.push(i);
    }
  }
  const slot = empty[Math.floor(random() * empty.length)];
  board[slot] = tile;
  return slot;
}

export function newGame(best: number = 0, random: RandomSource = Math.random): TideGame {
  const board = new Array<number>(COUNT).fill(0);
  place(board, drawTile(random), random);
  place(board, drawTile(random), random);
  const initial: TideRound = { board, score: 0, moves: 0, next: drawTile(random), continued: false };
  return { current: initial, best };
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
    board: before.board, score: before.score, moves: before.moves, next: before.next, continued: true
  };
  return { current: after, best: game.best, previous: game.previous };
}

function validScore(score: number): boolean {
  return Number.isSafeInteger(score) && score >= 0 && score % 4 === 0;
}

function readRound(raw?: TideRound): TideRound | undefined {
  if (!raw || !Array.isArray(raw.board) || raw.board.length !== COUNT ||
    !validScore(raw.score) || !Number.isSafeInteger(raw.moves) || raw.moves < 0 ||
    (raw.next !== 2 && raw.next !== 4) || typeof raw.continued !== 'boolean') {
    return undefined;
  }
  let occupied = 0;
  for (const tile of raw.board) {
    if (tile === 0) {
      continue;
    }
    if (!Number.isSafeInteger(tile) || tile < 2 || tile > MAX_TILE || (tile & (tile - 1)) !== 0) {
      return undefined;
    }
    occupied++;
  }
  if (occupied < 2 || (raw.continued && largestTile(raw.board) < GOAL)) {
    return undefined;
  }
  return {
    board: raw.board.slice(), score: raw.score, moves: raw.moves, next: raw.next, continued: raw.continued
  };
}

// Invalid snapshots never reach the UI. Salvage the record even if the board is corrupt.
export function restoreGame(saved: string): TideGame {
  if (!saved) {
    return newGame();
  }
  try {
    const raw = JSON.parse(saved) as TideGame;
    const best = raw && validScore(raw.best) ? raw.best : 0;
    const current = readRound(raw?.current);
    if (!current) {
      return newGame(best);
    }
    const previous = readRound(raw.previous);
    const recovered: TideGame = { current, best: Math.max(best, current.score) };
    if (previous && previous.moves + 1 === current.moves && previous.score <= current.score &&
      gameStatus(previous) === 'playing') {
      recovered.previous = previous;
    }
    return recovered;
  } catch {
    return newGame();
  }
}
