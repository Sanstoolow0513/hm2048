import assert from 'node:assert/strict';
import { test } from 'node:test';
import { measureTide, statusSlot, TideGrid } from '../entry/src/main/ets/model/TideLayout.ts';

test('手机竖屏保留大棋盘，横屏与宽屏平板采用左右布局', () => {
  const phone = measureTide(390, 784);
  assert.equal(phone.wide, false);
  assert.ok(phone.board >= 350);
  assert.ok(phone.hint > 0);
  assert.equal(measureTide(784, 390).wide, true);
  assert.equal(measureTide(1104, 740).wide, true);
  assert.equal(measureTide(600, 718).wide, false);
});

test('小窗口存档失败时借用航线区域警告，写入恢复后让出该区域', () => {
  for (const [w, h] of [[320, 480], [360, 520], [320, 320], [780, 275]]) {
    const compact = measureTide(w, h);
    assert.equal(compact.hint, 0);
    assert.equal(statusSlot(compact, true), 'route');
    assert.equal(statusSlot(compact, false), 'hidden');
  }
  const phone = measureTide(390, 790);
  assert.equal(statusSlot(phone, true), 'footer');
  assert.equal(statusSlot(phone, false), 'footer');
});

test('在不同窗口尺寸下，棋盘、计分栏和操作区不超出可用空间', () => {
  for (let w = 320; w <= 1440; w += 8) {
    for (let h = 320; h <= 1440; h += 8) {
      const ui = measureTide(w, h);
      const sideHeight = ui.banner * 0.42 + ui.scores + ui.picker + ui.route + ui.controls + ui.hint;
      const contentHeight = ui.wide ? Math.max(sideHeight, ui.board) : sideHeight + ui.board + ui.gap;
      const contentWidth = Math.max(ui.panel, ui.banner) + (ui.wide ? ui.board + ui.gap : 0);
      assert.ok(contentWidth <= w, 'width: ' + w + '×' + h);
      assert.ok(contentHeight <= h, 'height: ' + w + '×' + h);
      assert.ok(ui.controls >= 42 && ui.picker >= 48 && ui.board > 0);
      assert.ok(ui.panel >= 232, 'width for the five selector buttons');
      assert.notEqual(statusSlot(ui, true), 'hidden');
      assert.ok(ui.dialogHeight < h);
    }
  }
});

test('三种尺寸下格子等距、对称，移动终点与底格重合，4×4 延续原比例', () => {
  const close = (actual, expected) => assert.ok(Math.abs(actual - expected) < 1e-8);
  for (const edge of [122, 285, 354.5, 540, 650]) {
    for (const side of [4, 5, 6]) {
      const grid = new TideGrid(side, edge);
      assert.equal(grid.cells.length, side * side);
      assert.ok(grid.stride > grid.tile && grid.tile > 0);
      close(grid.x(0), grid.y(0));
      close(grid.x(side - 1) + grid.tile, edge - grid.inset);
      close(grid.y(side * side - 1) + grid.tile, edge - grid.inset);
      for (const cell of grid.cells) {
        const col = cell % side;
        const row = Math.floor(cell / side);
        close(grid.x(cell) - grid.x(row * side), col * grid.stride);
        close(grid.y(cell) - grid.y(col), row * grid.stride);
      }
      if (side === 4) {
        close(grid.tile, edge * 0.218);
        close(grid.stride, edge * 0.238);
      }
    }
  }
});
