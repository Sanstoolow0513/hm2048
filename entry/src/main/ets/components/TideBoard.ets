import { SIDE } from '../model/TideGame';

const CELL_IDS: number[] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15];
const FACES: string[] = [
  '#FFF9E9', '#FFDC91', '#FFAC67', '#E76342', '#CF3E58', '#AF4376',
  '#8552AB', '#5264B4', '#117F9C', '#07766E', '#FFCF48', '#153D5B'
];
const BASES: string[] = [
  '#E6DDC9', '#E8B663', '#E88549', '#C64632', '#AF2D46', '#8E325D',
  '#673C91', '#354592', '#0A6583', '#045A54', '#E7A51C', '#0D2C47'
];

function paletteIndex(n: number): number {
  return Math.max(0, Math.min(FACES.length - 1, Math.round(Math.log2(n)) - 1));
}

export interface TideFrame {
  cells: number[];
  targets?: number[];
  merges?: number[];
  spawn?: number;
}

interface TideTileOptions {
  numeral: number;
  edge: number;
}

@Builder
export function TideTile($$: TideTileOptions) {
  Stack({ alignContent: Alignment.Top }) {
    Text($$.numeral.toString())
      .width('100%')
      .height('96%')
      .textAlign(TextAlign.Center)
      .maxLines(1)
      .maxFontSize($$.edge * 0.51)
      .minFontSize($$.edge * 0.18)
      .fontWeight(800)
      .fontColor($$.numeral <= 8 || $$.numeral === 2048 ? '#153F51' : '#FFFFFF')
      .backgroundColor(FACES[paletteIndex($$.numeral)])
      .borderRadius($$.edge * 0.17)
      .padding({ left: $$.edge * 0.04, right: $$.edge * 0.04 })
  }
  .width($$.edge)
  .height($$.edge)
  .backgroundColor(BASES[paletteIndex($$.numeral)])
  .borderRadius($$.edge * 0.17)
}

// Keep the slots stationary; apply only the displacement to the moving pieces.
const TILE_RATIO = 0.218;
const STRIDE = 0.238;
const INSET = (1 - (SIDE - 1) * STRIDE - TILE_RATIO) / 2;

function xAt(cell: number, edge: number): number {
  return (INSET + (cell % SIDE) * STRIDE) * edge;
}

function yAt(cell: number, edge: number): number {
  return (INSET + Math.floor(cell / SIDE) * STRIDE) * edge;
}

function pulse(frame: TideFrame, cell: number): number {
  if (frame.spawn === cell) {
    return 0.35;
  }
  return frame.merges?.includes(cell) ? 1.10 : 1;
}

interface TideBoardOptions {
  edge: number;
  frame: TideFrame;
}

@Builder
export function TideBoard($$: TideBoardOptions) {
  Stack({ alignContent: Alignment.TopStart }) {
    ForEach(CELL_IDS, (cell: number) => {
      Column()
        .width($$.edge * TILE_RATIO)
        .height($$.edge * TILE_RATIO)
        .position({ x: xAt(cell, $$.edge), y: yAt(cell, $$.edge) })
        .borderRadius($$.edge * 0.037)
        .backgroundColor('#32D5FFFB')
        .border({ width: { top: 1.5 }, color: '#14001F3D' })
        .accessibilityLevel('no')
    }, (cell: number) => 'slot-' + cell)

    ForEach(CELL_IDS, (cell: number) => {
      if ($$.frame.cells[cell] > 0) {
        Stack() {
          TideTile({ edge: $$.edge * TILE_RATIO, numeral: $$.frame.cells[cell] })
        }
        .position({ x: xAt(cell, $$.edge), y: yAt(cell, $$.edge) })
        .translate({
          x: xAt($$.frame.targets?.[cell] ?? cell, $$.edge) - xAt(cell, $$.edge),
          y: yAt($$.frame.targets?.[cell] ?? cell, $$.edge) - yAt(cell, $$.edge)
        })
        .scale({ x: pulse($$.frame, cell), y: pulse($$.frame, cell) })
        .id('tile-' + cell)
        .accessibilityGroup(true)
        .accessibilityText('第' + (Math.floor(cell / SIDE) + 1) + '行第' + (cell % SIDE + 1) +
          '列，' + $$.frame.cells[cell])
      }
    }, (cell: number) => 'piece-' + cell)
  }
  .width($$.edge)
  .height($$.edge)
  .borderRadius($$.edge * 0.069)
  .linearGradient({
    angle: 158,
    colors: [['#197D8D', 0], ['#14596E', 1]]
  })
  .shadow({ radius: 18, offsetY: 8, color: '#29115468' })
  .id('tide-board')
}
