import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  continueGame, gameStatus, newGame, play, restartGame, TideArchive, undo
} from '../entry/src/main/ets/model/TideGame.ts';
import { TideWriter } from '../entry/src/main/ets/model/TideWriter.ts';

const zero = () => 0;
const reload = archive => TideArchive.restore(JSON.stringify(archive));

function merged(side, mode, tile = 2) {
  const start = newGame(0, zero, side, mode);
  start.current.board.splice(0, 2, tile, tile);
  return play(start, 'left', zero).game;
}

test('升级旧版：经典 4×4 的预告、最高分、胜利和撤销点保留，已有新版数据优先', () => {
  const won = merged(4, 'classic', 1024);
  won.best = 18000;
  won.current.next = 4;
  const old = JSON.stringify(won, (key, value) => key === 'mode' ? undefined : value);
  const archive = TideArchive.restore('', old);
  assert.deepEqual(archive.game, won);
  assert.equal(gameStatus(archive.game.current), 'won');
  assert.deepEqual(undo(archive.game).current, won.previous);
  assert.equal(archive.select(4, 'endless').game.best, 0);
  const continued = archive.update(continueGame(won)).select(6, 'endless');
  const restored = TideArchive.restore(JSON.stringify(continued), old);
  assert.deepEqual(restored, continued);
  assert.equal(gameStatus(restored.select(4, 'classic').game.current), 'playing');
  assert.equal(TideArchive.restore('{broken', old).game.best, won.best);
  assert.equal(TideArchive.restore('', '{"best":888}').game.best, 888);
});

test('存储恢复后只在本机无存档时保留临时局，原有新旧存档均优先于临时进度', () => {
  const temporary = TideArchive.restore().update(merged(6, 'endless', 32));
  const original = TideArchive.restore().update(merged(5, 'classic', 8)).saveSlot(1);
  const restored = TideArchive.restore(JSON.stringify(original), '', temporary);
  assert.deepEqual(restored, original);
  assert.deepEqual(restored.slots[1].game, original.game);
  assert.equal(restored.select(6, 'endless').game.current.moves, 0);
  const oldGame = merged(4, 'classic', 16);
  const legacy = JSON.stringify(oldGame, (key, value) => key === 'mode' ? undefined : value);
  assert.deepEqual(TideArchive.restore('', legacy, temporary).game, oldGame);
  assert.equal(TideArchive.restore('', '', temporary), temporary);
});

test('六个组合独立续局，切换和重启保持当前选择、分数、预告、历史和最高分', () => {
  let archive = TideArchive.restore();
  const snapshots = [];
  for (const side of [4, 5, 6]) {
    for (const mode of ['classic', 'endless']) {
      archive = archive.select(side, mode);
      assert.equal(archive.game.current.board.length, side * side);
      assert.equal(archive.game.current.mode, mode);
      assert.equal(archive.game.current.moves, 0);
      const game = merged(side, mode, 2 ** (snapshots.length + 1));
      archive = reload(archive.update(game));
      assert.deepEqual(archive.game, game);
      snapshots.push(game);
    }
  }
  assert.deepEqual(archive.games, snapshots);
  assert.equal(archive.select(6, 'endless'), archive);
  assert.equal(archive.select(3, 'classic'), archive);
  assert.equal(archive.select(4, 'other'), archive);
  archive = archive.select(5, 'classic');
  archive = reload(archive.update(restartGame(archive.game)));
  assert.equal(archive.game.best, snapshots[2].best);
  assert.equal(archive.game.current.moves, 0);
  assert.deepEqual(archive.select(5, 'endless').game, snapshots[3]);
});

test('跨棋盘读档仅替换目标组合，恢复撤销点，不降低最高分，也不改写手动存档', () => {
  const saved = merged(5, 'endless', 8);
  const newer = merged(5, 'endless', 64);
  const other = merged(6, 'classic');
  const before = TideArchive.restore().update(saved).saveSlot(0);
  const archive = reload(before.update(newer).update(other).saveSlot(1));
  assert.deepEqual(archive.slots[0].game, saved);
  assert.deepEqual(archive.slots[1].game, other);
  assert.equal(archive.slots[2], null);
  assert.equal(archive.loadSlot(2), archive);
  assert.equal(archive.saveSlot(-1), archive);
  const loaded = reload(archive.loadSlot(0));
  assert.deepEqual(loaded.game.current, saved.current);
  assert.deepEqual(undo(loaded.game).current, saved.previous);
  assert.equal(loaded.game.best, newer.best);
  assert.deepEqual(loaded.select(6, 'classic').game, other);
  assert.deepEqual(loaded.slots, archive.slots);
  const overwritten = reload(loaded.saveSlot(1));
  assert.deepEqual(overwritten.slots[1].game, loaded.game);
  assert.deepEqual(archive.slots[1].game, other);
  assert.deepEqual(overwritten.slots[0], before.slots[0]);
});

test('经典达标、继续挑战和无尽终局可分别存档，读档后仍能撤销', () => {
  const won = merged(6, 'classic', 1024);
  const endless = newGame(0, zero, 4, 'endless');
  endless.current.board = [1024, 1024, 8, 16, 8, 16, 8, 4, 4, 8, 4, 2, 2, 4, 8, 16];
  const over = play(endless, 'left', zero).game;
  const archive = reload(TideArchive.restore().update(won).saveSlot(0)
    .update(continueGame(won)).saveSlot(1).update(over).saveSlot(2));
  assert.equal(gameStatus(archive.loadSlot(0).game.current), 'won');
  assert.equal(gameStatus(archive.loadSlot(1).game.current), 'playing');
  assert.equal(gameStatus(archive.loadSlot(2).game.current), 'over');
  assert.deepEqual(undo(archive.loadSlot(2).game).current, endless.current);
  assert.equal(archive.loadSlot(1).select(6, 'endless').game.current.moves, 0);
});

test('损坏的自动存档、撤销点和手动存档分别处理，不把其他尺寸或模式带入当前局', () => {
  const saved = TideArchive.restore().update(merged(4, 'classic')).saveSlot(0)
    .update(merged(5, 'endless')).saveSlot(1).update(merged(6, 'classic')).saveSlot(2);
  const data = JSON.parse(JSON.stringify(saved));
  data.games[0].current.board = Array(25).fill(2);
  data.games[0].best = 500;
  data.games[1].current.mode = 'classic';
  data.games[3].previous.mode = 'classic';
  data.games[4].previous.board = Array(16).fill(2);
  data.slots[0].game.current.mode = 'invalid';
  data.slots[1].savedAt = -1;
  data.active = 6;
  const restored = reload(data);
  assert.equal(restored.active, 0);
  assert.equal(restored.game.current.board.length, 16);
  assert.equal(restored.game.current.moves, 0);
  assert.equal(restored.game.best, 500);
  assert.equal(restored.games[1].current.mode, 'endless');
  for (const index of [3, 4]) {
    assert.equal(restored.games[index].previous, undefined);
    assert.deepEqual(restored.games[index].current, saved.games[index].current);
  }
  assert.deepEqual(restored.slots, [null, null, saved.slots[2]]);
  for (const bad of ['', 'null', '{}', '{"games":[null,1],"slots":"x"}', '[1]', 'broken']) {
    const fallback = TideArchive.restore(bad);
    assert.equal(fallback.games.length, 6);
    assert.deepEqual(fallback.slots, [null, null, null]);
  }
});

test('6×6 可读回超过 32 位的方块，不能把低位为零或一的非法数当作二次幂', () => {
  const large = merged(6, 'endless', 2 ** 34);
  const archive = TideArchive.restore().update(large).saveSlot(2);
  assert.deepEqual(reload(archive).game, large);
  for (const tile of [3 * 2 ** 32, 2 ** 35 + 1, 2 ** 38]) {
    const data = JSON.parse(JSON.stringify(archive));
    data.slots[2].game.current.board[0] = tile;
    assert.equal(reload(data).slots[2], null);
  }
});

test('连续移动、切换和存档串行落盘，等待中的旧快照可跳过，最后一个快照不可丢', async () => {
  const writes = [];
  const first = Promise.withResolvers();
  const writer = new TideWriter('', json => writes.push(json), () => writes.length === 1 ? first.promise : Promise.resolve());
  const a = TideArchive.restore().update(merged(4, 'classic'));
  const b = a.update(merged(5, 'endless'));
  const c = b.saveSlot(1);
  const writing = writer.save(JSON.stringify(a));
  await Promise.resolve();
  const switching = writer.save(JSON.stringify(b));
  const saving = writer.save(JSON.stringify(c));
  assert.deepEqual(writes, [JSON.stringify(a)]);
  first.resolve();
  await Promise.all([writing, switching, saving]);
  assert.deepEqual(writes, [JSON.stringify(a), JSON.stringify(c)]);
  assert.deepEqual(TideArchive.restore(writes.at(-1)), c);
});

test('写入缓存或落盘失败不会把覆盖失败的存档当成已保存，恢复写入后可以重试', async () => {
  let cached = 'old';
  const writer = new TideWriter(cached, json => {
    if (json === 'cannot-put') throw new Error('put');
    cached = json;
  }, async () => {
    if (cached === 'cannot-flush') throw new Error('flush');
  });
  await assert.rejects(writer.save('cannot-put'), /put/);
  assert.equal(cached, 'old');
  await writer.save('saved');
  await assert.rejects(writer.save('cannot-flush'), /flush/);
  assert.equal(cached, 'saved');
  await writer.save('retried');
  assert.equal(cached, 'retried');
});

test('旧写入失败时仍写入排队的新快照，后续回滚以最后一次成功落盘为准', async () => {
  const first = Promise.withResolvers();
  let cached = 'original';
  const writer = new TideWriter(cached, json => { cached = json; }, () => {
    if (cached === 'first') return first.promise;
    if (cached === 'last') return Promise.reject(new Error('failed'));
    return Promise.resolve();
  });
  const initial = writer.save('first');
  await Promise.resolve();
  const next = writer.save('newer');
  first.reject(new Error('interrupted'));
  await Promise.all([initial, next]);
  assert.equal(cached, 'newer');
  await assert.rejects(writer.save('last'), /failed/);
  assert.equal(cached, 'newer');
});
