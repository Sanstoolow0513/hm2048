import { TideArchive } from '../model/TideGame';
import { TideTile } from './TideBoard';
import { gameLabel, TideSlots } from './TideSlots';

export enum TidePanel {
  None,
  Help,
  Restart,
  Won,
  Over,
  Slots,
  Overwrite,
  Load,
  Reload
}

const TITLES: string[] = [
  '', '怎么玩', '重新开始？', '合成了 2048！', '这局结束了', '游戏存档', '覆盖存档？', '读取存档？', '未能读取存档'
];
const CONFIRM: string[] = ['', '知道了', '重新开始', '继续挑战', '再来一局', '返回棋盘', '确认覆盖', '确认读取', '重新读取'];
const SECONDARY: string[] = ['', '', '取消', '新一局', '撤销一步', '', '取消', '取消', '返回棋盘'];

interface TideDialogOptions {
  kind: TidePanel;
  archive: TideArchive;
  slot: number;
  saving: boolean;
  saveFailed: boolean;
  retryFailed: boolean;
  savedSlot: number;
  maxPanelHeight: number;
  wideSlots: boolean;
  accept: () => void;
  alternate: () => void;
  viewBoard: () => void;
  save: (id: number) => void;
  load: (id: number) => void;
}

function description(kind: TidePanel, archive: TideArchive, slot: number): string {
  if (kind === TidePanel.Reload) {
    return '当前是临时对局，暂时无法保存。若本机有存档，重新读取会恢复原档并放弃临时对局。';
  }
  const saved = archive.slots[slot];
  if (kind === TidePanel.Load && saved) {
    return '读取存档 ' + (slot + 1) + ' 会覆盖 ' + gameLabel(saved.game) + ' 模式的当前进度，其他对局和最高分不受影响。';
  }
  if (kind === TidePanel.Overwrite && saved) {
    return '用当前对局覆盖存档 ' + (slot + 1) + '（' +
      gameLabel(saved.game) + '，' + saved.game.current.score + ' 分）？原存档将无法恢复。';
  }
  if (kind === TidePanel.Restart) {
    return '清除 ' + gameLabel(archive.game) + ' 模式的当前进度，保留最高分和手动存档。';
  }
  return kind === TidePanel.Won ? '小船抵达灯塔，可以继续挑战更大的数字。' : '棋盘已满，没有可以合并的数字了。';
}

function saveStatus(saving: boolean, failed: boolean, savedSlot: number): string {
  if (saving) {
    return '正在保存…';
  }
  if (failed) {
    return '保存失败，请重试';
  }
  return savedSlot >= 0 ? '已保存到存档 ' + (savedSlot + 1) : '不同尺寸和模式的进度会分别保存';
}

// Reserve the dialog padding and fixed actions before measuring the scrollable content.
function contentHeight(kind: TidePanel, available: number, wideSlots: boolean): number {
  if (kind === TidePanel.Slots) {
    return Math.max(70, available - (wideSlots ? 82 : 136));
  }
  const extra = kind === TidePanel.Won || kind === TidePanel.Over ? 44 : 0;
  return Math.max(70, available - 104 - extra);
}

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
    Text('经典模式合出 2048 即获胜，可以继续挑战。无尽模式不会在 2048 暂停。两种模式都在无法移动时结束。')
      .ruleText()
    Text('点计分栏下方的尺寸或模式切换对局。每种组合独立保存进度和最高分，撤销一步不会降低最高分。')
      .ruleText()
    Text('点存档可以手动保存或读取棋局。新一局只重开当前组合，手动存档会保留。')
      .ruleText()
  }
  .width('100%')
  .alignItems(HorizontalAlign.Start)
  .margin({ top: 14 })
}

@Builder
function dialogTitle($$: TideDialogOptions) {
  Text($$.kind === TidePanel.Reload && $$.retryFailed ? '仍无法读取，请稍后重试' : TITLES[$$.kind])
    .fontSize($$.wideSlots ? 21 : 24)
    .maxFontScale(1.25)
    .textAlign(TextAlign.Center)
    .fontWeight(FontWeight.Bold)
    .fontColor('#103F56')
    .id('dialog-title')
}

@Builder
function currentSummary($$: TideDialogOptions) {
  Text('当前：' + gameLabel($$.archive.game) + '  ·  ' + $$.archive.game.current.score + ' 分')
    .fontSize(14)
    .maxFontScale(1.15)
    .fontColor('#426C7B')
    .margin({ top: $$.wideSlots ? 0 : 6 })
}

@Builder
function archiveNotice($$: TideDialogOptions) {
  Text(saveStatus($$.saving, $$.saveFailed, $$.savedSlot))
    .height(32)
    .maxFontSize(14)
    .minFontSize(11)
    .maxLines(1)
    .fontColor($$.saveFailed ? '#9D3825' : '#087783')
    .id('save-status')
}

@Builder
function dialogActions($$: TideDialogOptions) {
  Row({ space: 10 }) {
    if ($$.wideSlots) {
      Column() {
        archiveNotice($$)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)
    } else if (SECONDARY[$$.kind] && ($$.kind !== TidePanel.Over || $$.archive.game.previous !== undefined)) {
      Button(SECONDARY[$$.kind], { type: ButtonType.Capsule })
        .layoutWeight(1)
        .height(48)
        .padding(0)
        .fontColor('#155267')
        .fontSize(16)
        .fontWeight(FontWeight.Medium)
        .backgroundColor('#E5F4F4')
        .id('dialog-alternate')
        .onClick(() => $$.alternate())
    }
    Button(CONFIRM[$$.kind], { type: ButtonType.Capsule })
      .layoutWeight($$.wideSlots ? 0.5 : 1.18)
      .height($$.wideSlots ? 44 : 48)
      .padding(0)
      .fontColor(Color.White)
      .fontSize(16)
      .fontWeight(FontWeight.Bold)
      .backgroundColor('#087882')
      .id('dialog-confirm')
      .defaultFocus(true)
      .onClick(() => $$.accept())
  }
  .width('100%')
  .margin({ top: $$.wideSlots ? 10 : 16 })
}

@Builder
export function TideDialog($$: TideDialogOptions) {
  Stack() {
    Column() {
      Scroll() {
        Column() {
          if ($$.maxPanelHeight >= 360 && $$.kind !== TidePanel.Slots) {
            Image($$.kind === TidePanel.Won ? $r('app.media.crown') : $r('app.media.boat'))
              .width(44)
              .height(44)
              .draggable(false)
              .margin({ bottom: 8 })
          }
          if ($$.wideSlots) {
            Row({ space: 16 }) {
              dialogTitle($$)
              currentSummary($$)
            }
          } else {
            dialogTitle($$)
          }
          if ($$.kind === TidePanel.Slots) {
            if (!$$.wideSlots) {
              currentSummary($$)
            }
            TideSlots({ slots: $$.archive.slots, wide: $$.wideSlots, save: $$.save, load: $$.load })
          } else if ($$.kind === TidePanel.Help) {
            if ($$.maxPanelHeight >= 420) {
              mergeExample()
            }
            instructions()
          } else {
            Text(description($$.kind, $$.archive, $$.slot))
              .fontSize(15)
              .fontColor('#446977')
              .textAlign(TextAlign.Center)
              .lineHeight(23)
              .margin({ top: 13 })
            if ($$.kind === TidePanel.Won || $$.kind === TidePanel.Over) {
              Text($$.archive.game.current.score + ' 分   ·   ' + $$.archive.game.current.moves + ' 步')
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
      .constraintSize({ maxHeight: contentHeight($$.kind, $$.maxPanelHeight, $$.wideSlots) })
      .scrollBar(BarState.Auto)
      if ($$.kind === TidePanel.Slots && !$$.wideSlots) {
        archiveNotice($$)
      }
      dialogActions($$)
      if ($$.kind === TidePanel.Won || $$.kind === TidePanel.Over) {
        Button('查看棋盘', { type: ButtonType.Capsule })
          .height(44)
          .fontSize(15)
          .fontColor('#155267')
          .backgroundColor(Color.Transparent)
          .id('view-board')
          .onClick(() => $$.viewBoard())
      }
    }
    .enabled(!$$.saving)
    .padding($$.wideSlots ? 14 : 20)
    .width('92%')
    .constraintSize({ maxWidth: $$.wideSlots ? 600 : ($$.kind === TidePanel.Slots ? 390 : 360) })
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
