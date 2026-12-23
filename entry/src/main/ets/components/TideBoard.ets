import { GOAL } from '../model/TideGame';
import { TideGrid } from '../model/TideLayout';

const FACES: string[] = [
  '#FFF9E9', '#FFDC91', '#FFAC67', '#E76342', '#CF3E58', '#AF4376',
  '#8552AB', '#5264B4', '#117F9C', '#07766E', '#FFCF48',
  '#153D5B', '#61368D', '#A12E60', '#A04419', '#12624B', '#284998'
];
const BASES: string[] = [
  '#E6DDC9', '#E8B663', '#E88549', '#C64632', '#AF2D46', '#8E325D',
  '#673C91', '#354592', '#0A6583', '#045A54', '#E7A51C',
  '#0D2C47', '#431F6B', '#781A47', '#743012', '#084735', '#173376'
];

// Keep adjacent powers distinct even beyond 2048, without reusing the gold goal tile.
const FIRST_HIGH = Math.log2(GOAL);

function paletteIndex(n: number): number {
  const rank = Math.max(0, Math.round(Math.log2(n)) - 1);
  return rank < FIRST_HIGH ? rank : FIRST_HIGH + (rank - FIRST_HIGH) % (FACES.length - FIRST_HIGH);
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
      .minFontSize($$.edge * Math.min(0.18, 1.3 / $$.numeral.toString().length))
      .maxFontScale(1)
      .fontWeight(800)
      .fontColor($$.numeral <= 8 || $$.numeral === GOAL ? '#153F51' : '#FFFFFF')
      .backgroundColor(FACES[paletteIndex($$.numeral)])
      .borderRadius($$.edge * 0.17)
      .padding({ left: $$.edge * 0.04, right: $$.edge * 0.04 })
  }
  .width($$.edge)
  .height($$.edge)
  .backgroundColor(BASES[paletteIndex($$.numeral)])
  .borderRadius($$.edge * 0.17)
}

function pulse(frame: TideFrame, cell: number): number {
  if (frame.spawn === cell) {
    return 0.35;
  }
  return frame.merges?.includes(cell) ? 1.10 : 1;
}

interface TideBoardOptions {
  grid: TideGrid;
  frame: TideFrame;
}

@Builder
export function TideBoard($$: TideBoardOptions) {
  Stack({ alignContent: Alignment.TopStart }) {
    ForEach($$.grid.cells, (cell: number) => {
      Column()
        .width($$.grid.tile)
        .height($$.grid.tile)
        .position({ x: $$.grid.x(cell), y: $$.grid.y(cell) })
        .borderRadius($$.grid.tile * 0.17)
        .backgroundColor('#32D5FFFB')
        .border({ width: { top: 1.5 }, color: '#14001F3D' })
        .accessibilityLevel('no')
    }, (cell: number) => 'slot-' + $$.grid.side + '-' + cell)

    ForEach($$.grid.cells, (cell: number) => {
      if ($$.frame.cells[cell] > 0) {
        Stack() {
          TideTile({ edge: $$.grid.tile, numeral: $$.frame.cells[cell] })
        }
        .position({ x: $$.grid.x(cell), y: $$.grid.y(cell) })
        .translate({
          x: $$.grid.x($$.frame.targets?.[cell] ?? cell) - $$.grid.x(cell),
          y: $$.grid.y($$.frame.targets?.[cell] ?? cell) - $$.grid.y(cell)
        })
        .scale({ x: pulse($$.frame, cell), y: pulse($$.frame, cell) })
        .id('tile-' + cell)
        .accessibilityGroup(true)
        .accessibilityText('第' + (Math.floor(cell / $$.grid.side) + 1) + '行第' + (cell % $$.grid.side + 1) +
          '列，' + $$.frame.cells[cell])
      }
    }, (cell: number) => 'piece-' + $$.grid.side + '-' + cell)
  }
  .width($$.grid.edge)
  .height($$.grid.edge)
  .borderRadius($$.grid.inset + $$.grid.tile * 0.16)
  .linearGradient({
    angle: 158,
    colors: [['#197D8D', 0], ['#14596E', 1]]
  })
  .shadow({ radius: 18, offsetY: 8, color: '#29115468' })
  .id('tide-board')
}
