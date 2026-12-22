import { GOAL } from '../model/TideGame';
import { TideTile } from './TideBoard';

const INK = '#103F56';
const MUTED = '#426C7B';
const LEVELS: number[] = [2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, GOAL];

interface TideBannerOptions {
  span: number;
}

@Builder
export function TideBanner($$: TideBannerOptions) {
  Stack({ alignContent: Alignment.TopStart }) {
    Image($r('app.media.coast'))
      .width($$.span)
      .height($$.span * 0.55)
      .objectFit(ImageFit.Contain)
      .position({ x: 0, y: 0 })
      .draggable(false)
      .accessibilityLevel('no')
    Column({ space: $$.span * 0.009 }) {
      Row({ space: $$.span * 0.018 }) {
        Image($r('app.media.wave_mark'))
          .width($$.span * 0.067)
          .height($$.span * 0.049)
          .draggable(false)
        Text('叠浪')
          .fontSize($$.span * 0.05 + 'vp')
          .letterSpacing($$.span * 0.006)
          .fontWeight(FontWeight.Bold)
          .fontColor(INK)
      }
      Image($r('app.media.wordmark'))
        .width($$.span * 0.412)
        .height($$.span * 0.151)
        .objectFit(ImageFit.Contain)
        .draggable(false)
    }
    .alignItems(HorizontalAlign.Start)
    .position({ x: $$.span * 0.071, y: $$.span * 0.063 })
    .accessibilityGroup(true)
    .accessibilityText('叠浪 2048')
  }
  .width($$.span)
  .height($$.span * 0.42)
}

@Extend(Text)
function metricLabel() {
  .fontSize(13)
  .maxFontScale(1.2)
  .fontWeight(FontWeight.Medium)
  .fontColor(MUTED)
  .maxLines(1)
}

@Extend(Text)
function scoreDigits(cap: number) {
  .width('96%')
  .height(cap * 1.2)
  .maxFontSize(cap)
  .minFontSize(12)
  .maxLines(1)
  .fontWeight(800)
  .textAlign(TextAlign.Center)
  .fontColor(INK)
}

@Builder
function scoreDivider() {
  Column()
    .width(1)
    .height('53%')
    .backgroundColor('#DFEEEB')
}

interface TideScoresOptions {
  score: number;
  best: number;
  nextTile: number;
  barHeight: number;
}

@Builder
export function TideScores($$: TideScoresOptions) {
  Row() {
    Column({ space: 2 }) {
      Text('本局得分')
        .metricLabel()
      Text($$.score.toString())
        .scoreDigits($$.barHeight * 0.37)
        .id('score')
    }
    .layoutWeight(1)
    .accessibilityGroup(true)
    scoreDivider()
    Column({ space: 2 }) {
      Row({ space: 4 }) {
        Image($r('app.media.crown'))
          .width(16)
          .height(16)
          .objectFit(ImageFit.Contain)
          .draggable(false)
        Text('最高分')
          .metricLabel()
      }
      Text($$.best.toString())
        .scoreDigits($$.barHeight * 0.37)
        .id('best-score')
    }
    .layoutWeight(1)
    .accessibilityGroup(true)
    scoreDivider()
    Column({ space: 3 }) {
      Text('下一块')
        .metricLabel()
      Stack() {
        TideTile({ numeral: $$.nextTile, edge: $$.barHeight * 0.43 })
      }
      .id('next-tile')
      .border({ width: 1, color: '#10094F63', radius: $$.barHeight * 0.075 })
    }
    .layoutWeight(0.82)
    .accessibilityGroup(true)
    .accessibilityText('下一块 ' + $$.nextTile)
  }
  .width('100%')
  .height($$.barHeight)
  .backgroundColor('#FCFFFFFF')
  .borderRadius(Math.min(22, $$.barHeight * 0.27))
  .shadow({ radius: 16, offsetY: 5, color: '#140D5868' })
}

function sailed(peak: number): string {
  const level = Math.max(0, Math.min(LEVELS.length - 1, Math.log2(peak) - 1));
  return (level * 100 / (LEVELS.length - 1)) + '%';
}

interface TideRouteOptions {
  peak: number;
  rowHeight: number;
  compact: boolean;
}

@Builder
export function TideRoute($$: TideRouteOptions) {
  Row({ space: 6 }) {
    Text('最大')
      .metricLabel()
    Text($$.peak.toString())
      .fontSize(17)
      .maxFontScale(1.15)
      .fontWeight(FontWeight.Bold)
      .fontColor(INK)
      .id('peak')
    Stack({ alignContent: Alignment.Start }) {
      Row()
        .height(2)
        .width('100%')
        .backgroundColor('#ADD4D3')
      Row()
        .height(3)
        .width(sailed($$.peak))
        .backgroundColor('#179EA5')
        .animation({ duration: 260, curve: Curve.EaseOut })
      if (!$$.compact) {
        Row() {
          ForEach(LEVELS, (level: number) => {
            Column()
              .width(6)
              .height(6)
              .borderRadius(3)
              .backgroundColor(level <= $$.peak ? '#159DA4' : '#93C8C9')
          }, (level: number) => 'level-' + level)
        }
        .width('100%')
        .justifyContent(FlexAlign.SpaceBetween)
      }
      Image($r('app.media.boat'))
        .width(28)
        .height(28)
        .draggable(false)
        .position({ x: sailed($$.peak), y: 0 })
        .translate({ x: -14 })
        .animation({ duration: 260, curve: Curve.EaseOut })
    }
    .layoutWeight(1)
    .height(28)
    .margin({ left: 15, right: 11 })
    .accessibilityLevel('no')
    Image($r('app.media.flag'))
      .height(19)
      .width(17)
      .draggable(false)
    Text(GOAL.toString())
      .fontSize(17)
      .fontWeight(FontWeight.Bold)
      .maxFontScale(1.15)
      .fontColor(INK)
  }
  .height($$.rowHeight)
  .width('97%')
  .accessibilityGroup(true)
  .accessibilityText('当前最大数字 ' + $$.peak + '，目标 ' + GOAL)
}
