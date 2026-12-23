import { boardSide, SLOT_IDS, TideGame, TideSlot } from '../model/TideGame';

export function gameLabel(game: TideGame): string {
  const side = boardSide(game.current.board);
  return side + '×' + side + (game.current.mode === 'endless' ? ' 无尽' : ' 经典');
}

function slotTime(timestamp: number): string {
  const date = new Date(timestamp);
  return (date.getMonth() + 1) + '月' + date.getDate() + '日  ' +
    date.getHours().toString().padStart(2, '0') + ':' + date.getMinutes().toString().padStart(2, '0');
}

function slotLabel(id: number, slot: TideSlot | null): string {
  return '存档 ' + (id + 1) + (slot ? '  ·  ' + gameLabel(slot.game) : '');
}

function slotStats(slot: TideSlot | null): string {
  if (!slot) {
    return '尚未保存';
  }
  const round = slot.game.current;
  const separator = round.score.toString().length + round.moves.toString().length > 11 ? '\n' : '  ·  ';
  return round.score + ' 分' + separator + round.moves + ' 步';
}

interface TideSlotActions {
  save: (id: number) => void;
  load: (id: number) => void;
}

interface TideSlotsOptions extends TideSlotActions {
  slots: (TideSlot | null)[];
  wide: boolean;
}

interface TideSlotInfo {
  slotId: number;
  slot: TideSlot | null;
  centered: boolean;
}

interface TideSlotButtons extends TideSlotActions {
  slotId: number;
  occupied: boolean;
}

@Extend(Text)
function slotDetail() {
  .width('100%')
  .maxLines(2)
  .maxFontSize(13)
  .minFontSize(9)
  .maxFontScale(1.15)
  .fontColor('#426C7B')
}

@Builder
function slotInfo($$: TideSlotInfo) {
  Column({ space: 3 }) {
    Text(slotLabel($$.slotId, $$.slot))
      .width('100%')
      .maxFontSize(15)
      .minFontSize(11)
      .maxFontScale(1.15)
      .maxLines(1)
      .textAlign($$.centered ? TextAlign.Center : TextAlign.Start)
      .fontWeight(FontWeight.Bold)
      .fontColor('#103F56')
      .id('slot-label-' + $$.slotId)
    Text(slotStats($$.slot))
      .slotDetail()
      .textAlign($$.centered ? TextAlign.Center : TextAlign.Start)
      .id('slot-stats-' + $$.slotId)
    if ($$.slot) {
      Text(slotTime($$.slot.savedAt))
        .slotDetail()
        .textAlign($$.centered ? TextAlign.Center : TextAlign.Start)
    }
  }
  .width('100%')
  .alignItems(HorizontalAlign.Start)
  .accessibilityGroup(true)
}

@Builder
function slotButtons($$: TideSlotButtons) {
  Row({ space: 6 }) {
    Button($$.occupied ? '覆盖' : '保存', { type: ButtonType.Capsule })
      .width(56)
      .height(40)
      .padding(0)
      .fontSize(14)
      .fontWeight(FontWeight.Medium)
      .fontColor($$.occupied ? '#155267' : '#FFFFFF')
      .backgroundColor($$.occupied ? '#D6EBEA' : '#087783')
      .accessibilityText(($$.occupied ? '覆盖存档 ' : '保存到存档 ') + ($$.slotId + 1))
      .id('slot-save-' + $$.slotId)
      .onClick(() => $$.save($$.slotId))
    if ($$.occupied) {
      Button('读取', { type: ButtonType.Capsule })
        .width(56)
        .height(40)
        .padding(0)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor('#FFFFFF')
        .backgroundColor('#087783')
        .accessibilityText('读取存档 ' + ($$.slotId + 1))
        .id('slot-load-' + $$.slotId)
        .onClick(() => $$.load($$.slotId))
    }
  }
}

@Builder
export function TideSlots($$: TideSlotsOptions) {
  if ($$.wide) {
    Row({ space: 8 }) {
      ForEach(SLOT_IDS, (id: number) => {
        Column({ space: 6 }) {
          Column() {
            slotInfo({ slotId: id, slot: $$.slots[id], centered: true })
          }
          .constraintSize({ minHeight: 56 })
          .justifyContent(FlexAlign.Center)
          slotButtons({ slotId: id, occupied: $$.slots[id] !== null, save: $$.save, load: $$.load })
        }
        .layoutWeight(1)
        .padding({ left: 6, right: 6, top: 8, bottom: 8 })
        .backgroundColor('#EFF8F7')
        .borderRadius(16)
      }, (id: number) => 'checkpoint-' + id)
    }
    .width('100%')
    .margin({ top: 10 })
  } else {
    Column({ space: 8 }) {
      ForEach(SLOT_IDS, (id: number) => {
        Row({ space: 6 }) {
          Column() {
            slotInfo({ slotId: id, slot: $$.slots[id], centered: false })
          }
          .layoutWeight(1)
          slotButtons({ slotId: id, occupied: $$.slots[id] !== null, save: $$.save, load: $$.load })
        }
        .width('100%')
        .constraintSize({ minHeight: 74 })
        .padding({ left: 12, right: 10, top: 8, bottom: 8 })
        .backgroundColor('#EFF8F7')
        .borderRadius(16)
      }, (id: number) => 'checkpoint-' + id)
    }
    .width('100%')
    .margin({ top: 12 })
  }
}
