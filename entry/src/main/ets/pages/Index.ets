import { KeyCode } from '@kit.InputKit';
import { TideBoard, TideFrame } from '../components/TideBoard';
import { TideBanner, TideRoute, TideScores } from '../components/TideDashboard';
import { TideDialog, TidePanel } from '../components/TideDialog';
import {
  boardSide, continueGame, gameStatus, largestTile, play, restartGame, swipeDirection, TideArchive, TideDirection,
  TideGame, TideMode, TideTurn, undo
} from '../model/TideGame';
import { measureTide, statusSlot, TideGrid, TideLayout } from '../model/TideLayout';
import { TideStore } from '../model/TideStore';

type TideSaveState = 'unavailable' | 'ready' | 'writeFailed';

function keyDirection(code: number): TideDirection | undefined {
  switch (code) {
    case KeyCode.KEYCODE_DPAD_LEFT:
    case KeyCode.KEYCODE_A:
      return 'left';
    case KeyCode.KEYCODE_DPAD_RIGHT:
    case KeyCode.KEYCODE_D:
      return 'right';
    case KeyCode.KEYCODE_DPAD_UP:
    case KeyCode.KEYCODE_W:
      return 'up';
    case KeyCode.KEYCODE_DPAD_DOWN:
    case KeyCode.KEYCODE_S:
      return 'down';
    default:
      return undefined;
  }
}

@Entry
@Component
struct Index {
  @State private archive: TideArchive = TideArchive.restore();
  @State private frame: TideFrame = { cells: this.archive.game.current.board };
  @State private metrics: TideLayout = measureTide(360, 734);
  @State private grid: TideGrid = new TideGrid(4, this.metrics.board);
  @State private panel: TidePanel = TidePanel.None;
  @State private saveState: TideSaveState = 'unavailable';
  @State private retryFailed: boolean = false;
  @State private saving: boolean = false;
  @State private slot: number = -1;
  @State private savedSlot: number = -1;
  private store: TideStore = new TideStore();
  private animationId: number = 0;

  aboutToAppear(): void {
    if (!this.readArchive()) {
      this.showGame();
    }
  }

  aboutToDisappear(): void {
    this.animationId++;
  }

  onBackPress(): boolean {
    if (this.saving) {
      return true;
    }
    if (this.panel === TidePanel.Won) {
      this.confirmPanel();
      return true;
    }
    if (this.panel === TidePanel.Over) {
      this.panel = TidePanel.None;
      return true;
    }
    if (this.panel !== TidePanel.None) {
      this.alternatePanel();
      return true;
    }
    return false;
  }

  private readArchive(): boolean {
    const context = this.getUIContext().getHostContext();
    const restored = context ? this.store.open(context, this.archive) : undefined;
    if (!restored) {
      this.saveState = 'unavailable';
      return false;
    }
    this.saveState = 'ready';
    this.activate(restored);
    return true;
  }

  private async persist(): Promise<void> {
    if (this.saveState !== 'unavailable') {
      const saved = await this.store.save(this.archive);
      this.saveState = saved ? 'ready' : 'writeFailed';
    }
  }

  private showResult(): void {
    const status = gameStatus(this.archive.game.current);
    if (status === 'won') {
      this.panel = TidePanel.Won;
    } else if (status === 'over') {
      this.panel = TidePanel.Over;
    } else {
      this.panel = TidePanel.None;
    }
  }

  private syncGrid(): void {
    const side = boardSide(this.archive.game.current.board);
    if (this.grid.side !== side || this.grid.edge !== this.metrics.board) {
      this.grid = new TideGrid(side, this.metrics.board);
    }
  }

  private showGame(): void {
    this.animationId++;
    this.syncGrid();
    this.frame = { cells: this.archive.game.current.board };
    this.showResult();
  }

  private activate(archive: TideArchive): void {
    this.archive = archive;
    this.persist();
    this.showGame();
  }

  private replaceGame(game: TideGame): void {
    this.activate(this.archive.update(game));
  }

  private selectGame(side: number, mode: TideMode): void {
    const selected = this.archive.select(side, mode);
    if (selected !== this.archive) {
      this.activate(selected);
    }
  }

  private requestSave(id: number): void {
    this.slot = id;
    if (this.archive.slots[id]) {
      this.panel = TidePanel.Overwrite;
    } else {
      this.saveCheckpoint();
    }
  }

  private async saveCheckpoint(): Promise<void> {
    const updated = this.archive.saveSlot(this.slot);
    this.panel = TidePanel.Slots;
    this.saving = true;
    this.savedSlot = -1;
    // Only publish the new checkpoint after Preferences has flushed it.
    const saved = await this.store.save(updated);
    if (saved) {
      this.archive = updated;
      this.savedSlot = this.slot;
    }
    this.saveState = saved ? 'ready' : 'writeFailed';
    this.saving = false;
  }

  private confirmPanel(): void {
    if (this.panel === TidePanel.Restart || this.panel === TidePanel.Over) {
      this.replaceGame(restartGame(this.archive.game));
    } else if (this.panel === TidePanel.Won) {
      this.replaceGame(continueGame(this.archive.game));
    } else if (this.panel === TidePanel.Overwrite) {
      this.saveCheckpoint();
    } else if (this.panel === TidePanel.Load) {
      this.activate(this.archive.loadSlot(this.slot));
    } else if (this.panel === TidePanel.Reload) {
      this.retryFailed = !this.readArchive();
      if (!this.retryFailed) {
        this.panel = TidePanel.Slots;
      }
    } else {
      this.panel = TidePanel.None;
    }
  }

  private alternatePanel(): void {
    if (this.panel === TidePanel.Over) {
      this.replaceGame(undo(this.archive.game));
    } else if (this.panel === TidePanel.Won) {
      this.panel = TidePanel.Restart;
    } else if (this.panel === TidePanel.Overwrite || this.panel === TidePanel.Load) {
      this.panel = TidePanel.Slots;
    } else if (this.panel === TidePanel.Restart) {
      this.showResult();
    } else {
      this.panel = TidePanel.None;
    }
  }

  private openPanel(kind: TidePanel): void {
    this.showGame();
    this.savedSlot = -1;
    this.retryFailed = false;
    this.panel = kind === TidePanel.Slots && this.saveState === 'unavailable' ? TidePanel.Reload : kind;
  }

  private landTiles(turn: TideTurn, token: number): void {
    if (token !== this.animationId) {
      return;
    }
    const cells = turn.game.current.board;
    this.frame = { cells, spawn: turn.spawned, merges: turn.merges };
    this.getUIContext().animateTo({
      duration: 145,
      curve: Curve.EaseOut,
      onFinish: () => {
        if (token === this.animationId) {
          this.showResult();
        }
      }
    }, () => {
      this.frame = { cells };
    });
  }

  private move(dir: TideDirection): void {
    if (this.panel !== TidePanel.None) {
      return;
    }
    const turn = play(this.archive.game, dir);
    if (!turn) {
      this.showResult();
      return;
    }
    // Commit immediately. A second swipe starts from the completed board even
    // if the first animation is still in flight. Old callbacks cannot overwrite it.
    const token = ++this.animationId;
    const cells = this.archive.game.current.board;
    this.frame = { cells };
    this.archive = this.archive.update(turn.game);
    this.persist();
    this.getUIContext().animateTo({
      duration: 105,
      curve: Curve.EaseOut,
      onFinish: () => this.landTiles(turn, token)
    }, () => {
      this.frame = { cells, targets: turn.destinations };
    });
  }

  private handleKey(event: KeyEvent): boolean {
    if (this.panel !== TidePanel.None || event.type !== KeyType.Down) {
      return false;
    }
    const dir = keyDirection(event.keyCode);
    if (dir) {
      this.move(dir);
      return true;
    }
    return false;
  }

  @Builder
  board() {
    Stack() {
      TideBoard({ grid: this.grid, frame: this.frame })
    }
    .focusable(true)
    .defaultFocus(true)
    .gesture(
      PanGesture({ fingers: 1, direction: PanDirection.All, distance: 12 })
        .onActionEnd((event: GestureEvent) => {
          const dir = swipeDirection(event.offsetX, event.offsetY);
          if (dir) {
            this.move(dir);
          }
        })
    )
  }

  @Builder
  action(label: string, icon: Resource, id: string, primary: boolean, callback: () => void) {
    Button({ type: ButtonType.Capsule }) {
      Row({ space: 4 }) {
        if (this.metrics.panel >= 320) {
          Image(icon)
            .width(18)
            .height(18)
            .draggable(false)
        }
        Text(label)
          .fontWeight(FontWeight.Bold)
          .maxFontScale(1.15)
          .fontSize(this.metrics.panel < 320 ? 14 : 15)
          .maxLines(1)
          .fontColor(primary ? '#FFFFFF' : '#155267')
      }
    }
    .height(this.metrics.controls)
    .layoutWeight(primary ? 1.32 : 1)
    .padding(0)
    .backgroundColor(primary ? '#087783' : '#FFFFFF')
    .shadow({ radius: 10, offsetY: 4, color: primary ? '#26065C71' : '#10065C71' })
    .enabled(id !== 'undo' || this.archive.game.previous !== undefined)
    .accessibilityText(label)
    .id(id)
    .onClick(callback)
  }

  @Builder
  controls() {
    Row({ space: this.metrics.panel < 320 ? 5 : 8 }) {
      this.action('撤销', $r('app.media.undo'), 'undo', false, () => {
        this.replaceGame(undo(this.archive.game));
      })
      this.action('新一局', $r('app.media.restart'), 'restart', true, () => {
        this.openPanel(TidePanel.Restart);
      })
      this.action('存档', $r('app.media.save'), 'archive', false, () => {
        this.openPanel(TidePanel.Slots);
      })
      this.action('玩法', $r('app.media.help'), 'help', false, () => {
        this.openPanel(TidePanel.Help);
      })
    }
    .width('100%')
    if (statusSlot(this.metrics, this.saveState !== 'ready') === 'footer') {
      this.statusLine()
    }
  }

  @Builder
  statusLine() {
    Row({ space: 7 }) {
      if (this.archive.game.current.moves === 0 && this.saveState === 'ready') {
        Image($r('app.media.swipe'))
          .width(17)
          .height(17)
          .draggable(false)
      }
      Text(this.hintText())
        .fontSize(13)
        .maxFontScale(1.15)
        .fontColor(this.saveState !== 'ready' ? '#9D3825' : '#416C7B')
        .fontWeight(FontWeight.Medium)
        .maxLines(1)
        .id('hint')
    }
    .height(this.metrics.hint > 0 ? this.metrics.hint : this.metrics.route)
  }

  private hintText(): string {
    if (this.saveState === 'unavailable') {
      return '存档未载入，当前为临时对局';
    }
    if (this.saveState === 'writeFailed') {
      return '进度未保存，退出后可能丢失';
    }
    const game = this.archive.game;
    if (game.current.moves === 0) {
      return '滑动棋盘，合并相同数字';
    }
    const gain = game.current.score - (game.previous?.score ?? game.current.score);
    return '已移动 ' + game.current.moves + ' 步' + (gain > 0 ? '  ·  本步 +' + gain : '');
  }

  @Builder
  dashboard() {
    Column() {
      if (this.metrics.banner > 0) {
        TideBanner({ span: this.metrics.banner })
      }
      TideScores({
        score: this.archive.game.current.score, best: this.archive.game.best,
        nextTile: this.archive.game.current.next, barHeight: this.metrics.scores,
        pickerHeight: this.metrics.picker, compact: this.metrics.panel < 280, side: this.grid.side,
        mode: this.archive.game.current.mode, select: (side: number, mode: TideMode) => this.selectGame(side, mode)
      })
      if (!this.metrics.wide) {
        Column()
          .height(this.metrics.gap)
        this.board()
      }
      if (statusSlot(this.metrics, this.saveState !== 'ready') === 'route') {
        this.statusLine()
      } else if (gameStatus(this.archive.game.current) !== 'playing') {
        Button(gameStatus(this.archive.game.current) === 'won' ? '已合成 2048 · 查看结果' : '本局结束 · 查看结果')
          .height(this.metrics.route)
          .backgroundColor(Color.Transparent)
          .fontColor('#087783')
          .fontSize(15)
          .id('show-result')
          .onClick(() => this.showResult())
      } else {
        TideRoute({
          peak: largestTile(this.archive.game.current.board),
          unbounded: this.archive.game.current.mode === 'endless' || this.archive.game.current.continued,
          rowHeight: this.metrics.route,
          compact: this.metrics.panel < 270
        })
      }
      this.controls()
    }
    .width(this.metrics.panel)
  }

  build() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .linearGradient({
          direction: GradientDirection.Bottom,
          colors: [['#CBEFF8', 0], ['#F5FCF6', 0.245], ['#E5F6F3', 0.92], ['#D6F3F0', 1]]
        })
        .expandSafeArea([SafeAreaType.SYSTEM, SafeAreaType.CUTOUT], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])

      Stack({ alignContent: Alignment.Bottom }) {
        Image($r('app.media.foam'))
          .width('100%')
          .height('9%')
          .objectFit(ImageFit.Fill)
          .draggable(false)

        // Overlap the solid edge of foam.svg to avoid a hairline at fractional pixel heights.
        Column()
          .width('100%')
          .height('0.5%')
          .backgroundColor('#87D6D9')
          .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
      }
      .width('100%')
      .height('100%')
      .hitTestBehavior(HitTestMode.None)

      Row({ space: this.metrics.gap }) {
        this.dashboard()
        if (this.metrics.wide) {
          this.board()
        }
      }
      .enabled(this.panel === TidePanel.None)
      .accessibilityLevel(this.panel === TidePanel.None ? 'auto' : 'no-hide-descendants')

      if (this.panel !== TidePanel.None) {
        TideDialog({
          kind: this.panel,
          archive: this.archive,
          slot: this.slot,
          saving: this.saving,
          saveFailed: this.saveState === 'writeFailed',
          retryFailed: this.retryFailed,
          savedSlot: this.savedSlot,
          maxPanelHeight: this.metrics.dialogHeight,
          wideSlots: this.metrics.wide && this.panel === TidePanel.Slots,
          accept: () => this.confirmPanel(),
          alternate: () => this.alternatePanel(),
          viewBoard: () => { this.panel = TidePanel.None; },
          save: (id: number) => this.requestSave(id),
          load: (id: number) => {
            this.slot = id;
            this.panel = TidePanel.Load;
          }
        })
      }
    }
    .width('100%')
    .height('100%')
    .onKeyEvent((event: KeyEvent): boolean => this.handleKey(event))
    .onSizeChange((_oldSize: SizeOptions, newSize: SizeOptions) => {
      const w = Number(newSize.width);
      const h = Number(newSize.height);
      if (w > 0 && h > 0) {
        this.metrics = measureTide(w, h);
        this.syncGrid();
      }
    })
  }
}
