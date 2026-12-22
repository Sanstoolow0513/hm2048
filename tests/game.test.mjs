import assert from 'node:assert/strict';
import { test } from 'node:test';
import {
  continueGame, gameStatus, largestTile, newGame, play, restoreGame, slide, swipeDirection, undo
} from '../entry/src/main/ets/model/TideGame.ts';

function boardWith(...numbers) {
  return numbers.concat(Array(16 - numbers.length).fill(0));
}

function gameWith(...numbers) {
  return {
    best: 0,
    current: { board: boardWith(...numbers), score: 0, moves: 0, next: 2, continued: false }
  };
}

const zero = () => 0;
const last = () => 0.9999999;

test('开局不覆盖已有方块，2 和 4 的分界是 90%，预告独立抽取', () => {
  const draws = [0.89999, 0, 0.90, 0, 0.8];
  const game = newGame(12, () => draws.shift());
  assert.deepEqual(game.current.board, boardWith(2, 4));
  assert.equal(game.current.next, 2);
  assert.equal(game.best, 12);
  assert.deepEqual(newGame(0, last).current.board, [...Array(14).fill(0), 4, 4]);
});

test('滑动按位移较大的轴判断方向，忽略轻触和短距离抖动', () => {
  assert.equal(swipeDirection(11, -11), undefined);
  assert.equal(swipeDirection(NaN, 30), undefined);
  assert.equal(swipeDirection(12, 0), 'right');
  assert.equal(swipeDirection(-24, 8), 'left');
  assert.equal(swipeDirection(17, -91), 'up');
  assert.equal(swipeDirection(-39, 70), 'down');
});

test('四个相同数字两两合并；三连优先靠目标端；新块本轮不再参与', () => {
  const board = [2, 2, 2, 2, 0, 2, 2, 4, 4, 0, 4, 4, 0, 0, 8, 0];
  const move = slide(board, 'left');
  assert.deepEqual(move.board, [4, 4, 0, 0, 4, 4, 0, 0, 8, 4, 0, 0, 8, 0, 0, 0]);
  assert.deepEqual(move.merges, [0, 1, 4, 8]);
  assert.equal(move.gain, 20);
  assert.deepEqual(slide(board, 'right').board.slice(8, 12), [0, 0, 4, 8]);
  assert.equal(largestTile(move.board), 8);
});

// Independent reference: push one number at a time into a stack, locking merged entries.
function expectedLine(input) {
  const stack = [];
  let gain = 0;
  for (const n of input) {
    if (n === 0) continue;
    const top = stack.at(-1);
    if (top && top.n === n && !top.locked) {
      top.n *= 2;
      top.locked = true;
      gain += top.n;
    } else {
      stack.push({ n, locked: false });
    }
  }
  const values = stack.map(item => item.n);
  return { values: values.concat(Array(4 - values.length).fill(0)), gain };
}

test('穷举每条行列和四个方向的 20,736 种情况，核对分数、位移和动画终点', () => {
  const options = [0, 2, 4, 8, 16, 32];
  for (let code = 0; code < options.length ** 4; code++) {
    const line = [0, 1, 2, 3].map(i => options[Math.floor(code / options.length ** i) % options.length]);
    const expected = expectedLine(line);
    for (let lane = 0; lane < 4; lane++) {
      const row = [0, 1, 2, 3].map(i => 4 * lane + i);
      const col = [0, 1, 2, 3].map(i => 4 * i + lane);
      const lanes = { left: row, right: row.toReversed(), up: col, down: col.toReversed() };
      for (const [dir, indices] of Object.entries(lanes)) {
        const board = boardWith();
        const output = boardWith();
        indices.forEach((index, i) => {
          board[index] = line[i];
          output[index] = expected.values[i];
        });
        const actual = slide(Object.freeze(board), dir);
        assert.deepEqual(actual.board, output);
        assert.equal(actual.gain, expected.gain);
        assert.equal(actual.moved, board.some((tile, i) => output[i] !== tile));
        const animated = boardWith();
        board.forEach((tile, i) => { animated[actual.destinations[i]] += tile; });
        assert.deepEqual(animated, output);
        assert.equal(actual.merges.reduce((sum, i) => sum + output[i], 0), actual.gain);
      }
    }
  }
});

test('有效移动只在空格补预告数字，再抽下一块；原始快照保持不变', () => {
  const game = gameWith(0, 2, 2);
  game.current.next = 4;
  const before = structuredClone(game);
  const turn = play(game, 'left', last);
  assert.equal(turn.spawned, 15);
  assert.deepEqual(turn.game.current.board, [4, ...Array(14).fill(0), 4]);
  assert.equal(turn.game.current.next, 4);
  assert.equal(turn.game.current.score, 4);
  assert.equal(turn.game.best, 4);
  assert.equal(turn.game.current.moves, 1);
  assert.deepEqual(game, before);
});

test('无效操作不消耗随机数，也不清除撤销；撤销恢复预告但不降低最高分', () => {
  const start = gameWith(2, 0, 2);
  const after = play(start, 'left', zero).game;
  assert.equal(play(after, 'left', () => assert.fail('不能抽取新块')), undefined);
  const previous = undo(after);
  assert.deepEqual(previous.current, start.current);
  assert.equal(previous.best, 4);
  assert.equal(undo(previous), previous);
  assert.equal(newGame(previous.best).best, 4);
});

test('填满后仍能纵向或横向合并时不判负，行尾和下一行首不能跨行合并', () => {
  const full = gameWith(2, 4, 2, 4, 4, 2, 4, 2, 2, 4, 2, 4, 4, 2, 4, 2);
  assert.equal(gameStatus(full.current), 'over');
  assert.equal(play(full, 'right'), undefined);
  full.current.board[15] = 4;
  assert.equal(gameStatus(full.current), 'playing');
  full.current.board[14] = 8;
  assert.equal(gameStatus(full.current), 'playing');
});

test('第一次合出 2048 暂停，选择继续后同一局不重复庆祝', () => {
  const start = gameWith(1024, 1024, 8, 8);
  const won = play(start, 'left', zero).game;
  assert.equal(won.current.score, 2064);
  assert.equal(gameStatus(won.current), 'won');
  assert.equal(play(won, 'down'), undefined);
  assert.equal(gameStatus(undo(won).current), 'playing');
  const continued = continueGame(restoreGame(JSON.stringify(won)));
  assert.equal(gameStatus(continued.current), 'playing');
  const next = play(continued, 'down', last).game;
  assert.equal(gameStatus(next.current), 'playing');
  assert.equal(gameStatus(restoreGame(JSON.stringify(next)).current), 'playing');
});

test('同一步获胜且无路可走：先显示胜利，继续后结算，仍可撤销', () => {
  const start = gameWith(1024, 1024, 8, 16, 8, 16, 2, 4, 4, 8, 4, 2, 2, 4, 8, 16);
  const won = play(start, 'left', zero).game;
  assert.equal(gameStatus(won.current), 'won');
  const end = continueGame(won);
  assert.equal(gameStatus(end.current), 'over');
  assert.deepEqual(undo(end).current, start.current);
});

test('重放手机模拟器棋局：满盘获胜后撤销，反向合并、读档并继续计分', () => {
  const start = gameWith(1024, 1024, 8, 16, 8, 16, 8, 4, 4, 8, 4, 2, 2, 4, 8, 16);
  start.current.score = 18704;
  start.current.moves = 958;
  start.best = 19404;
  const left = play(start, 'left', zero).game;
  assert.equal(gameStatus(continueGame(left).current), 'over');
  const again = undo(continueGame(left));
  assert.deepEqual(again.current, start.current);
  assert.equal(again.best, 20752);

  // Both directions reach the goal; only the right move leaves a playable column.
  const right = restoreGame(JSON.stringify(play(again, 'right', zero).game));
  assert.equal(gameStatus(right.current), 'won');
  let game = continueGame(right);
  for (const [dir, gain, spawn, next] of [['up', 16, 14, 2], ['left', 56, 3, 2], ['down', 36, 1, 4]]) {
    const draws = [0, next === 4 ? 0.95 : 0];
    const turn = play(game, dir, () => draws.shift());
    assert.equal(turn.spawned, spawn);
    assert.equal(turn.game.current.score, game.current.score + gain);
    game = restoreGame(JSON.stringify(turn.game));
    assert.equal(gameStatus(game.current), 'playing');
  }
  assert.equal(game.current.moves, 962);
  assert.equal(game.current.next, 4);
  assert.equal(game.best, 20860);
  assert.equal(newGame(game.best).best, 20860);
});

test('存档可往返还原当前局、撤销点和最高分', () => {
  const game = play(play(newGame(500, last), 'left', zero).game, 'up', last).game;
  assert.deepEqual(restoreGame(JSON.stringify(game)), game);
  assert.deepEqual(undo(restoreGame(JSON.stringify(game))), undo(game));
});

test('损坏存档回退到两枚新块，尽量保留最高分，非法撤销点单独舍弃', () => {
  for (const saved of ['', '{bad', 'null', '123', '[]']) {
    const game = restoreGame(saved);
    assert.equal(game.current.board.filter(Boolean).length, 2);
    assert.equal(game.current.moves, 0);
  }
  for (const bad of [[], boardWith(), boardWith(1, 2), boardWith('2', 2), boardWith(3, 2),
    boardWith(8, -8), boardWith(262144, 2)]) {
    const saved = gameWith(2, 2);
    saved.best = 444;
    saved.current.board = bad;
    const recovered = restoreGame(JSON.stringify(saved));
    assert.equal(recovered.current.board.filter(Boolean).length, 2);
    assert.ok(recovered.current.board.every(n => [0, 2, 4].includes(n)));
    assert.equal(recovered.best, 444);
  }
  const good = gameWith(16, 32);
  assert.deepEqual(restoreGame(JSON.stringify({ ...good, previous: { board: [] } })), good);
});

test('连续两次有效移动只能撤销一次，重新开局不会恢复旧局', () => {
  const start = gameWith(2, 2);
  const step1 = play(start, 'right', zero).game;
  const step2 = play(step1, 'down', zero).game;
  const restored = undo(restoreGame(JSON.stringify(step2)));
  assert.deepEqual(restored.current, step1.current);
  assert.equal(undo(restored), restored);
  const fresh = newGame(step2.best, last);
  assert.equal(undo(fresh), fresh);
  assert.equal(fresh.best, step2.best);
  assert.equal(fresh.current.score, 0);
  assert.equal(fresh.current.moves, 0);
});

test('无效的预告、分数、步数和胜利标志不能带入新局', () => {
  const start = gameWith(8, 16);
  start.best = 112;
  for (const patch of [{ next: 8 }, { moves: 1.5 }, { score: -4 }, { score: 3 }, { continued: true }]) {
    const saved = { ...start, current: { ...start.current, ...patch } };
    const restored = restoreGame(JSON.stringify(saved));
    assert.equal(restored.best, 112);
    assert.equal(restored.current.moves, 0);
    assert.equal(restored.current.score, 0);
    assert.ok(largestTile(restored.current.board) <= 4);
  }
});

test('固定随机序列连续玩 48 局，检查每步总和、分数、历史及终局', () => {
  let seed = 4815;
  function draw() {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 4294967296;
  }
  const sum = board => board.reduce((a, b) => a + b, 0);
  for (let run = 0; run < 48; run++) {
    let game = newGame(0, draw);
    while (gameStatus(game.current) !== 'over') {
      game = continueGame(game);
      const before = game.current;
      const options = ['up', 'down', 'left', 'right'].filter(dir => slide(before.board, dir).moved);
      assert.ok(options.length > 0);
      const move = play(game, options[Math.floor(draw() * options.length)], draw);
      const after = move.game.current;
      assert.equal(sum(after.board), sum(before.board) + before.next);
      assert.equal(after.board[move.spawned], before.next);
      assert.equal(after.score, before.score + sum(move.merges.map(i => after.board[i])));
      assert.equal(after.moves, before.moves + 1);
      assert.deepEqual(undo(move.game).current, before);
      assert.ok(after.moves < 10000);
      game = restoreGame(JSON.stringify(move.game));
      assert.deepEqual(game, move.game);
    }
    assert.ok(['up', 'down', 'left', 'right'].every(dir => !slide(game.current.board, dir).moved));
  }
});
