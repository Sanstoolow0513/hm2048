// Preferences updates its memory cache before flush completes. Keep one in-flight
// write and one latest snapshot; all callers wait for that last snapshot.
export class TideWriter {
  private committed: string;
  private pending: string = '';
  private writing?: Promise<void>;
  private readonly put: (json: string) => void;
  private readonly flush: () => Promise<void>;

  constructor(saved: string, put: (json: string) => void, flush: () => Promise<void>) {
    this.committed = saved;
    this.put = put;
    this.flush = flush;
  }

  save(snapshot: string): Promise<void> {
    this.pending = snapshot;
    if (!this.writing) {
      this.writing = Promise.resolve().then(() => this.drain());
    }
    return this.writing;
  }

  private async drain(): Promise<void> {
    try {
      while (this.pending) {
        const snapshot = this.pending;
        this.pending = '';
        try {
          this.put(snapshot);
          await this.flush();
          this.committed = snapshot;
        } catch (error) {
          if (!this.pending) {
            // A failed manual overwrite must not appear on reopening the cached store.
            this.put(this.committed);
            throw error;
          }
        }
      }
    } finally {
      this.writing = undefined;
    }
  }
}
