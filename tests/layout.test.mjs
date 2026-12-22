import assert from 'node:assert/strict';
import { test } from 'node:test';
import { measureTide, statusSlot } from '../entry/src/main/ets/model/TideLayout.ts';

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
      const sideHeight = ui.banner * 0.42 + ui.scores + ui.route + ui.controls + ui.hint;
      const contentHeight = ui.wide ? Math.max(sideHeight, ui.board) : sideHeight + ui.board + ui.gap;
      const contentWidth = Math.max(ui.panel, ui.banner) + (ui.wide ? ui.board + ui.gap : 0);
      assert.ok(contentWidth <= w, 'width: ' + w + '×' + h);
      assert.ok(contentHeight <= h, 'height: ' + w + '×' + h);
      assert.ok(ui.controls >= 42 && ui.board > 0);
      assert.notEqual(statusSlot(ui, true), 'hidden');
      assert.ok(ui.dialogHeight < h);
    }
  }
});
