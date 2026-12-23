import { TideTile } from './TideBoard';

export enum TidePanel {
  None,
  Help,
  Restart,
  Won,
  Over
}

const TITLES: string[] = ['', '怎么玩', '重新开始？', '合成了 2048！', '这局结束了'];
const DESCRIPTIONS: string[] = [
  '', '', '当前进度会被清除，最高分会保留。', '小船抵达灯塔，可以继续挑战更大的数字。', '棋盘已满，没有可以合并的数字了。'
];
const CONFIRM: string[] = ['', '知道了', '重新开始', '继续挑战', '再来一局'];
const SECONDARY: string[] = ['', '', '取消', '新一局', '撤销一步'];

@Extend(Text)
function ruleText() {
  .fontSize(15)
  .lineHeight(22)
  .fontColor('#274F60')
}

@Builder
function mergeExample() {
  Row({ space: 9 }) {
    TideTile({ numeral: 2, edge: 43 })
    Text('+')
      .fontSize(18)
      .fontColor('#497785')
    TideTile({ numeral: 2, edge: 43 })
    Text('=')
      .fontSize(18)
      .fontColor('#497785')
    TideTile({ numeral: 4, edge: 43 })
  }
  .margin({ top: 18, bottom: 6 })
  .accessibilityGroup(true)
  .accessibilityText('两个 2 合成一个 4，加 4 分。')
}

@Builder
function instructions() {
  Column({ space: 12 }) {
    Text('滑动棋盘或按方向键，所有方块会一起移动。相同数字相遇时合并，每块每步只能合并一次。')
      .ruleText()
    Text('合出的数字就是本次合并的得分。每移动一步，下一块会出现在随机空格。')
      .ruleText()
    Text('最大数字越大，小船离终点越近。合出 2048 即获胜，无法移动时游戏结束。')
      .ruleText()
    Text('可以撤销上一步，历史最高分会保留。')
      .ruleText()
  }
  .width('100%')
  .alignItems(HorizontalAlign.Start)
  .margin({ top: 14 })
}

@Builder
function dialogActions($$: TideDialogOptions) {
  Row({ space: 10 }) {
    if ($$.kind !== TidePanel.Help && ($$.kind !== TidePanel.Over || $$.canUndo)) {
      Button(SECONDARY[$$.kind], { type: ButtonType.Capsule })
        .layoutWeight(1)
        .height(48)
        .fontColor('#155267')
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .backgroundColor('#E5F4F4')
        .id('dialog-alternate')
        .onClick(() => $$.alternate())
    }
    Button(CONFIRM[$$.kind], { type: ButtonType.Capsule })
      .layoutWeight(1.18)
      .height(48)
      .fontColor(Color.White)
      .fontSize(16)
      .fontWeight(FontWeight.Bold)
      .backgroundColor('#087882')
      .id('dialog-confirm')
      .defaultFocus(true)
      .onClick(() => $$.accept())
  }
  .width('100%')
  .margin({ top: 22 })
}

interface TideDialogOptions {
  kind: TidePanel;
  score: number;
  moves: number;
  canUndo: boolean;
  maxPanelHeight: number;
  accept: () => void;
  alternate: () => void;
}

@Builder
export function TideDialog($$: TideDialogOptions) {
  Stack() {
    Column() {
      Scroll() {
        Column() {
          if ($$.maxPanelHeight >= 360) {
            Image($$.kind === TidePanel.Won ? $r('app.media.crown') : $r('app.media.boat'))
              .width(44)
              .height(44)
              .draggable(false)
              .margin({ bottom: 8 })
          }
          Text(TITLES[$$.kind])
            .fontSize(24)
            .maxFontScale(1.25)
            .fontWeight(FontWeight.Bold)
            .fontColor('#103F56')
            .id('dialog-title')
          if ($$.kind === TidePanel.Help) {
            if ($$.maxPanelHeight >= 420) {
              mergeExample()
            }
            instructions()
          } else {
            Text(DESCRIPTIONS[$$.kind])
              .fontSize(15)
              .fontColor('#446977')
              .textAlign(TextAlign.Center)
              .lineHeight(23)
              .margin({ top: 13 })
            if ($$.kind === TidePanel.Won || $$.kind === TidePanel.Over) {
              Text($$.score + ' 分   ·   ' + $$.moves + ' 步')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor('#0A7180')
                .margin({ top: 16 })
            }
          }
        }
        .width('100%')
      }
      .width('100%')
      .constraintSize({ maxHeight: Math.max(80, $$.maxPanelHeight - 118) })
      .scrollBar(BarState.Auto)
      dialogActions($$)
    }
    .padding(24)
    .width('88%')
    .constraintSize({ maxWidth: 360 })
    .backgroundColor('#FFFFFF')
    .borderRadius(28)
    .clip(true)
    .shadow({ radius: 28, color: '#35134453', offsetY: 10 })
  }
  .width('100%')
  .height('100%')
  .backgroundColor('#7A092F42')
  .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
  .id('game-dialog')
}
