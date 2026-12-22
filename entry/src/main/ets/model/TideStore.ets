import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { restoreGame, TideGame } from './TideGame';

const SAVE_KEY = 'game_v1';

// One key keeps the current board, high score and undo snapshot consistent.
export class TideStore {
  private prefs?: preferences.Preferences;
  private pending: string = '';
  private flushing: boolean = false;

  open(context: common.Context): TideGame | undefined {
    try {
      // The Windows previewer can create its directory but return no store on first launch.
      const options: preferences.Options = { name: 'tide_2048' };
      const store = preferences.getPreferencesSync(context, options) ?? preferences.getPreferencesSync(context, options);
      if (!store) {
        return undefined;
      }
      const json = store.getSync(SAVE_KEY, '');
      this.prefs = store;
      return restoreGame(typeof json === 'string' ? json : '');
    } catch {
      hilog.warn(0x0000, 'TideStore', 'Could not open the saved game');
      return undefined;
    }
  }

  async save(game: TideGame, report: (failed: boolean) => void): Promise<void> {
    const store = this.prefs;
    if (!store) {
      report(true);
      return;
    }
    this.pending = JSON.stringify(game);
    if (this.flushing) {
      return;
    }
    this.flushing = true;
    try {
      // Rapid moves replace the pending snapshot, never an in-flight disk write.
      while (this.pending.length > 0) {
        const snapshot = this.pending;
        this.pending = '';
        try {
          store.putSync(SAVE_KEY, snapshot);
          await store.flush();
          report(false);
        } catch {
          hilog.error(0x0000, 'TideStore', 'Failed to save the current round');
          report(true);
        }
      }
    } finally {
      this.flushing = false;
    }
  }
}
