import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { TideArchive } from './TideGame';
import { TideWriter } from './TideWriter';

const SAVE_KEY = 'game_v2';

// One key commits all six autosaves, the selected game and the manual slots together.
export class TideStore {
  private writer?: TideWriter;

  open(context: common.Context, temporary: TideArchive): TideArchive | undefined {
    this.writer = undefined;
    try {
      // The Windows previewer can create its directory but return no store on first launch.
      const options: preferences.Options = { name: 'tide_2048' };
      const store = preferences.getPreferencesSync(context, options) ?? preferences.getPreferencesSync(context, options);
      if (!store) {
        return undefined;
      }
      const value = store.getSync(SAVE_KEY, '');
      const saved = typeof value === 'string' ? value : '';
      const legacy = store.getSync('game_v1', '');
      const archive = TideArchive.restore(saved, typeof legacy === 'string' ? legacy : '', temporary);
      this.writer = new TideWriter(saved, (json: string) => store.putSync(SAVE_KEY, json), () => store.flush());
      return archive;
    } catch {
      hilog.warn(0x0000, 'TideStore', 'Could not open the saved game');
      return undefined;
    }
  }

  async save(archive: TideArchive): Promise<boolean> {
    try {
      if (!this.writer) {
        return false;
      }
      await this.writer.save(JSON.stringify(archive));
      return true;
    } catch {
      hilog.error(0x0000, 'TideStore', 'Failed to save the archive');
      return false;
    }
  }
}
