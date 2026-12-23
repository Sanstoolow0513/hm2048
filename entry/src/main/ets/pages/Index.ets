import { KeyCode } from '@kit.InputKit';
import { TideBoard, TideFrame } from '../components/TideBoard';
import { TideBanner, TideRoute, TideScores } from '../components/TideDashboard';
import { TideDialog, TidePanel } from '../components/TideDialog';
import {
  continueGame, gameStatus, largestTile, newGame, play, swipeDirection, TideDirection, TideGame, TideTurn, undo
} from '../model/TideGame';
import { measureTide, statusSlot, TideLayout } from '../model/TideLayout';
import { TideStore } from '../model/TideStore';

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
  @State private game: TideGame = newGame();
  @State private frame: TideFrame = { cells: this.game.current.board };
  @State private metrics: TideLayout = measureTide(360, 734);
  @State private panel: TidePanel = TidePanel.None;
  @State private saveFailed: boolean = false;
  private store: TideStore = new TideStore();
  private animationId: number = 0;

  aboutToAppear(): void {
    const context = this.getUIContext().getHostContext();
    const restored = context ? this.store.open(context) : undefined;
    if (restored) {
      this.game = restored;
      this.persist();
    } else {
      this.saveFailed = true;
    }
    this.showGame();
  }

  aboutToDisappear(): void {
    this.animationId++;
  }

  onBackPress(): boolean {
    if (this.panel === TidePanel.Restart || this.panel === TidePanel.Help) {
      this.showGame();
      return true;
    }
    if (this.panel === TidePanel.Won) {
      this.confirmPanel();
      return true;
    }
    return false;
  }

  private persist(): void {
    this.store.save(this.game, (failed: boolean) => {
      this.saveFailed = failed;
    });
  }

  private showResult(): void {
    const status = gameStatus(this.game.current);
    if (status === 'won') {
      this.panel = TidePanel.Won;
    } else if (status === 'over') {
      this.panel = TidePanel.Over;
    } else {
      this.panel = TidePanel.None;
    }
  }

  private showGame(): void {
    this.animationId++;
    this.frame = { cells: this.game.current.board };
    this.showResult();
  }

  private replaceGame(game: TideGame): void {
    this.game = game;
    this.persist();
    this.showGame();
  }

  private confirmPanel(): void {
    if (this.panel === TidePanel.Restart || this.panel === TidePanel.Over) {
      this.replaceGame(newGame(this.game.best));
    } else if (this.panel === TidePanel.Won) {
      this.replaceGame(continueGame(this.game));
    } else {
      this.showGame();
    }
  }

  private alternatePanel(): void {
    if (this.panel === TidePanel.Over) {
      this.replaceGame(undo(this.game));
    } else if (this.panel === TidePanel.Won) {
      this.panel = TidePanel.Restart;
    } else {
      this.showGame();
    }
  }

  private openPanel(kind: TidePanel): void {
    this.showGame();
    if (this.panel === TidePanel.None) {
      this.panel = kind;
    }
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
    const turn = play(this.game, dir);
    if (!turn) {
      return;
    }
    // Commit immediately. A second swipe starts from the completed board even
    // if the first animation is still in flight. Old callbacks cannot overwrite it.
    const token = ++this.animationId;
    const cells = this.game.current.board;
    this.frame = { cells };
    this.game = turn.game;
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
      TideBoard({ edge: this.metrics.board, frame: this.frame })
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
      Row({ space: 6 }) {
        if (this.metrics.panel >= 268) {
          Image(icon)
            .width(20)
            .height(20)
            .draggable(false)
        }
        Text(label)
          .fontWeight(FontWeight.Bold)
          .maxFontScale(1.15)
          .fontSize(this.metrics.panel < 320 ? 14 : 16)
          .maxLines(1)
          .fontColor(primary ? '#FFFFFF' : '#155267')
      }
    }
    .height(this.metrics.controls)
    .layoutWeight(primary ? 1.32 : 1)
    .padding(0)
    .backgroundColor(primary ? '#087783' : '#FFFFFF')
    .shadow({ radius: 10, offsetY: 4, color: primary ? '#26065C71' : '#10065C71' })
    .enabled(id !== 'undo' || this.game.previous !== undefined)
    .accessibilityText(label)
    .id(id)
    .onClick(callback)
  }

  @Builder
  controls() {
    Row({ space: this.metrics.panel < 320 ? 6 : 12 }) {
      this.action('撤销', $r('app.media.undo'), 'undo', false, () => {
        this.replaceGame(undo(this.game));
      })
      this.action('新一局', $r('app.media.restart'), 'restart', true, () => {
        this.openPanel(TidePanel.Restart);
      })
      this.action('玩法', $r('app.media.help'), 'help', false, () => {
        this.openPanel(TidePanel.Help);
      })
    }
    .width('100%')
    if (statusSlot(this.metrics, this.saveFailed) === 'footer') {
      this.statusLine()
    }
  }

  @Builder
  statusLine() {
    Row({ space: 7 }) {
      if (this.game.current.moves === 0 && !this.saveFailed) {
        Image($r('app.media.swipe'))
          .width(17)
          .height(17)
          .draggable(false)
      }
      Text(this.hintText())
        .fontSize(13)
        .maxFontScale(1.15)
        .fontColor(this.saveFailed ? '#9D3825' : '#416C7B')
        .fontWeight(FontWeight.Medium)
        .maxLines(1)
        .id('hint')
    }
    .height(this.metrics.hint > 0 ? this.metrics.hint : this.metrics.route)
  }

  private hintText(): string {
    if (this.saveFailed) {
      return '进度未保存，退出后可能丢失';
    }
    if (this.game.current.moves === 0) {
      return '滑动棋盘，合并相同数字';
    }
    const gain = this.game.current.score - (this.game.previous?.score ?? this.game.current.score);
    return '已移动 ' + this.game.current.moves + ' 步' + (gain > 0 ? '  ·  本步 +' + gain : '');
  }

  @Builder
  dashboard() {
    Column() {
      if (this.metrics.banner > 0) {
        TideBanner({ span: this.metrics.banner })
      }
      TideScores({
        score: this.game.current.score, best: this.game.best,
        nextTile: this.game.current.next, barHeight: this.metrics.scores
      })
      if (!this.metrics.wide) {
        Column()
          .height(this.metrics.gap)
        this.board()
      }
      if (statusSlot(this.metrics, this.saveFailed) === 'route') {
        this.statusLine()
      } else {
        TideRoute({
          peak: largestTile(this.game.current.board),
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
          score: this.game.current.score,
          moves: this.game.current.moves,
          canUndo: this.game.previous !== undefined,
          maxPanelHeight: this.metrics.dialogHeight,
          accept: () => this.confirmPanel(),
          alternate: () => this.alternatePanel()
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
      }
    })
  }
}
