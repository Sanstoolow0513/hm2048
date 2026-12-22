// All distances are vp in the content area (system bars excluded).
export interface TideLayout {
  wide: boolean;
  panel: number;
  board: number;
  banner: number;
  scores: number;
  gap: number;
  route: number;
  controls: number;
  hint: number;
  dialogHeight: number;
}

// Storage failures must stay visible even when the optional hint does not fit.
export function statusSlot(layout: TideLayout, saveFailed: boolean): 'footer' | 'route' | 'hidden' {
  if (layout.hint > 0) {
    return 'footer';
  }
  return saveFailed ? 'route' : 'hidden';
}

function limit(n: number, low: number, high: number): number {
  return Math.max(low, Math.min(Math.round(n), high));
}

export function measureTide(w: number, h: number): TideLayout {
  const gutter = limit(w * 0.047, 10, 30);
  const sidePanel = limit(w * 0.395, 210, 390);
  const wideBoard = Math.min(w - sidePanel - 3 * gutter, h - 2 * gutter, 650);
  const stackedBoard = Math.max(1, Math.min(w - 2 * gutter, Math.floor(h * 0.525), 540));
  const wide = w >= 480 && wideBoard > stackedBoard;
  const board = wide ? wideBoard : stackedBoard;
  const panel = wide ? sidePanel : Math.min(w - 2 * gutter, Math.max(board, 270));
  // Reserve the board first. Compact windows spend less space on the illustration.
  const room = wide ? Math.min(h - 20, panel * 1.42) : h - board;
  const scores = limit(room * 0.18, 56, 94);
  const gap = wide ? gutter : limit(room * 0.043, 8, 24);
  const route = limit(room * 0.152, 36, 82);
  const controls = limit(room * 0.125, 42, 64);
  const hint = room >= 264 ? limit(room * 0.131, 34, 78) : 0;
  const spare = room - scores - route - controls - hint - (wide ? 0 : gap) - (hint === 0 ? 20 : 0);
  const banner = Math.max(0, Math.min(wide ? panel * 1.09 : w, Math.floor(spare / 0.42), 610));
  return { wide, panel, board, banner, scores, gap, route, controls, hint, dialogHeight: h - 32 };
}
