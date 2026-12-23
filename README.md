# 叠浪 2048

原生 HarmonyOS 单机数字合并游戏，使用 ArkTS、ArkUI 和 Stage 模型，支持手机和平板。无需登录，不申请网络权限。**v1.1.0** 提供 4×4、5×5、6×6 三种棋盘、经典与无尽两种模式，以及自动续局和手动存档。

<p>
  <img src="docs/preview/phone-5x5.jpg" alt="手机竖屏 5×5 经典模式" width="230">
  <img src="docs/preview/tablet-6x6.jpg" alt="平板横屏 6×6 无尽模式，已合成 4096" width="510">
</p>

上图为 DevEco 预览器中的两局游戏。首次打开默认进入 4×4 经典模式，每局从两个随机方块开始。屏幕随系统设置旋转，转屏不重开。

## 直接试玩

**本机鸿蒙模拟器**：Mate 90 Pro Max 模拟器已安装叠浪 2048。点桌面图标即可打开，用鼠标在棋盘上按住拖动。模拟器未运行时，先在 DevEco Studio 的设备管理器中启动它，或执行以下命令（仅连接这一台设备时）：

```powershell
devecocli emulator start "Mate 90 Pro Max"
# 等待模拟器进入桌面
devecocli device app start --bundle com.tidepuzzle.hm2048 --ability EntryAbility
```

**本机 Windows**：双击交付目录中的 `artifacts\Tide2048-Preview.exe`。用鼠标在棋盘上拖动，或按方向键、W/A/S/D。这个窗口通过本机 DevEco Studio 的预览器运行内嵌的鸿蒙 HAP，不需要 Hyper-V。它不是手机安装包。

**鸿蒙手机或平板**：用 DevEco Studio 打开包含 `build-profile.json5` 的工程根目录，连接已开启开发者调试的设备。在 **File → Project Structure → Project → Signing Configs** 配置[调试签名](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-signing-auto/)，选择 `entry` 后运行。交付的 `artifacts/Tide2048-1.1.0-unsigned.hap` 是未签名的 release 包，不能直接在真机安装。

## 玩法

- 点计分栏下方的尺寸或模式即可切换。三种棋盘都可以从开局选择**经典**或**无尽**。
- 向四个方向滑动，所有方块一起移动。相同数字相遇就合并，得分增加合出的数值。每块每步最多合并一次。
- 下一块显示即将出现的数字。只有棋盘发生变化时，才会在随机空格落下这块数字。无效滑动不计步，也不会消耗撤销机会。
- 经典模式首次合出 **2048** 时暂停。点**继续挑战**可以在原局继续，不会覆盖无尽模式的进度。无尽模式的航线终点显示 **∞**，合出 2048 不暂停。
- 无法移动时游戏结束。可以撤销一步、再来一局，或点**查看棋盘**后切换对局或读档。

## 存档与续局

- **自动保存**：六种组合分别记录棋盘、得分、步数、下一块、撤销点和最高分。切换回来能继续原局，重新打开应用会回到上次选择。覆盖升级旧版时，原存档归入 4×4 经典模式。
- **手动存档**：点棋盘下方的[存档](docs/preview/saves.jpg)，在三个共用存档位中选一个保存。已有存档会显示尺寸、模式、分数、步数和保存时间。覆盖前需要确认。
- **读取**：确认后，回到存档对应的尺寸和模式，替换该组合的当前进度。其他对局和手动存档不变。想保留同一组合的两个进度，可以先存到另一个空位。
- **撤销与重开**：撤销恢复上一步；新一局只重开当前组合。撤销、重开和读档都不会降低最高分。

数据仅保存在本机，Windows 试玩、模拟器与真机之间不共享。若写入失败，请在退出前重试。若启动时无法读取存档，游戏会标明当前是临时对局，暂停保存。点**存档 → 重新读取**，若本机已有进度，会恢复原档并放弃临时对局；若本机没有存档，则保留临时对局。

## 从源码构建

本次构建环境为 Windows 11 x64、DevEco Studio 26.0、HarmonyOS SDK 26.0.1、DevEco CLI 1.3.14-alpha。最低兼容版本配置为 HarmonyOS 5.0.0（API 12），目标 SDK 为 26.0.0。应用包名为 `com.tidepuzzle.hm2048`。

在工程根目录执行：

```powershell
devecocli build --build-mode release
```

输出目录：`entry/build/default/outputs/default/`。调试设备连接且签名已配置后，也可以用 `devecocli run` 构建并部署调试版。调试密钥、证书、含本机密码的签名配置和编译产物不应提交到 Git。

要从源码安装到运行中的模拟器，先用 `devecocli emulator list` 查看序列号，将下例中的地址替换为实际值。默认覆盖安装，不要加 `--uninstall`，否则会先卸载并清空原存档。

```powershell
devecocli run --build-mode release --device 127.0.0.1:5555
```

重新生成可选的 Windows 试玩窗口：

```powershell
.\tools\windows\Build-Preview.ps1
```

脚本默认读取上一步的 `entry-default-unsigned.hap`，也可以用 `-Hap` 指定本工程的其他构建包。需要 Windows x64 的 .NET Framework 4.8 及 DevEco Studio 的 Windows 预览器，已验证 SDK 26.0.1。非默认安装位置可通过 `DEVECO_SDK_HOME` 指定 SDK 目录或其 `default` 子目录。窗口使用本机命名管道和回环连接传递输入与画面，存档在 `%LOCALAPPDATA%\Tide2048\Preview`。这是开发辅助工具，不影响鸿蒙端构建。

## 测试与版本

使用支持原生 TypeScript 类型擦除的 Node.js（本次为 26.15.0），无需安装测试依赖：

```powershell
node --test tests/game.test.mjs tests/layout.test.mjs tests/archive.test.mjs
devecocli check arkts
devecocli check lint entry/src/main/ets
```

可选的[横竖屏回归测试](tests/EmulatorRotation.ps1)：在开启自动旋转的手机模拟器中，以竖屏打开棋盘并关闭弹窗。用 PowerShell 7 在工程根目录执行：

```powershell
.\tests\EmulatorRotation.ps1
```

多台模拟器同时运行时加 `-Device 127.0.0.1:5555` 指定目标。脚本将模拟器转至横屏再转回竖屏，检查所选尺寸与模式、方块位置、得分、最高分、预告和撤销按钮状态。它不滑动棋盘，不修改系统旋转设置。

默认只检查当前局。加 `-CheckAllBoards` 会依次点击尺寸和模式，检查全部六种组合后切回原局。若切换时遇到结算弹窗，脚本会点**查看棋盘**，不会重开或继续挑战。

在 Windows 上加 `-CheckNavigationBar` 可同时检查底部导航区。脚本会在每次转屏前后截图，沿系统手势条两侧逐行检查海浪底色是否延伸到屏幕底边，检查后删除临时截图。

[实现调研与验证记录](docs/implementation.md)包含算法示例、源码位置、测试范围及参考资料。

本地 Git 的 `master` 保存 DevEco 初始工程。`v1.0.0` 标记首个可玩版本，`v1.0.1` 标记手机旋转修复。可用 `git log --oneline --decorate --all` 查看历史。交付目录 `artifacts/` 不纳入版本库；重新克隆后请按上文构建。如果使用随附的 Git 备份，可在另一个目录恢复本次开发分支的源码和历史：

```powershell
git clone --branch feature/board-saves-endless .\artifacts\Tide2048-1.1.0.bundle .\hm2048-restored
```
