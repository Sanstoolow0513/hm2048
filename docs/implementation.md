# 鸿蒙数字合并游戏：实现调研与验证

## 常见实现与本作取舍

这种游戏每回合只需处理 16 个格子。用原生组件显示数字和响应手势即可，不需要引入持续运行的游戏循环。

| 问题 | 调研结果 | 叠浪的实现 |
| --- | --- | --- |
| 棋盘怎么存 | [HarmonyOS 2048 案例](https://github.com/amazingcoderpro/HarmonyOS_2048)介绍了二维数组；[ArkTS 示例](https://dev.to/harmonyos/building-2048-with-arkts-2-527g)演示了一维数组和 GridItem。 | 用长度为 16 的数组按行存储，0 表示空格。格子编号同时用于移动、动画和读屏描述。 |
| 四个方向怎么复用规则 | [伯克利 CS 61B 的规则说明](https://sp24.datastructur.es/projects/proj0/)强调先合并靠目标端的一对，且新块在同一步不能再合并。 | 不旋转整个数组。按方向选择每条行或列的起点和读取顺序，共用一套配对逻辑。 |
| 何时补块 | [An Investigation into 2048 AI Strategies，第 I 节](https://phil.rodgers.ai/papers/2048_CIG2014.pdf)描述了两个初始方块、有效移动后补块以及 2 和 4 的常见概率。 | 2 的概率为 90%，4 为 10%。提前抽取并显示下一块的数字，在有效移动后才从空格中等概率选位置。 |
| 怎么识别手势 | [华为 PanGesture 文档](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-references/ts-basic-gestures-pangesture/)说明了滑动方向、最小距离及回调。 | 手势结束时按位移较大的轴决定方向，忽略短于 12 vp 的操作。一个手势只结算一步；方向键和 W/A/S/D 也调用同一个入口。 |
| 怎么保存 | [华为 Preferences 开发指南](https://developer.huawei.com/consumer/cn/doc/harmonyOS-guides/data-persistence-by-preferences/)说明了轻量键值存储及 XML 模式的持久化操作。 | 把当前局、前一步和最高分作为一个版本化键的值。写入缓存后串行异步 flush，连续操作只保留最近待写的快照。 |

## 一步的实际过程

以向左滑动为例，以下结果都还没有加随机块：

| 输入（0 为空格） | 输出 | 本步得分 |
| --- | --- | ---: |
| `[2, 0, 2, 4]` | `[4, 4, 0, 0]` | 4 |
| `[2, 2, 2, 0]` | `[4, 2, 0, 0]` | 4 |
| `[2, 2, 2, 2]` | `[4, 4, 0, 0]` | 8 |
| `[2, 4, 8, 0]` | 不变，保留原预告和撤销点 | 0 |

1. [TideGame.ts](../entry/src/main/ets/model/TideGame.ts) 从目标边缘依次收集非空格，遇到相等的一对就同时消耗两个输入，同时记下每个旧块的终点。每格只处理常数次，N×N 棋盘的时间复杂度为 O(N²)。
2. 有效移动后补块、计分并保存上一步。先判断是否首次合出 2048，再检查空格和横纵相邻数字。胜利与满盘同时发生时，先显示胜利；若继续后确实无路可走，再进入结算。
3. [Index.ets](../entry/src/main/ets/pages/Index.ets) 先更新逻辑状态，再让 [TideBoard.ets](../entry/src/main/ets/components/TideBoard.ets) 在固定底格上平移数字、突出新块和合并块。快速连续输入时，旧动画的结束回调不能改写新一步。
4. [TideStore.ets](../entry/src/main/ets/model/TideStore.ets) 通过 Preferences 保存在应用沙箱。恢复时检查棋盘大小、数字、步数和预告。若撤销点损坏，仍保留当前局；若当前局损坏，尽可能保留有效最高分。
5. [TideLayout.ts](../entry/src/main/ets/model/TideLayout.ts) 比较上下排列和左右排列时可用的棋盘边长。[计分区和航线](../entry/src/main/ets/components/TideDashboard.ets)用最高方块的翻倍次数表示进度，达到目标后仍可继续合并。

海岸插画和方块由本工程自行绘制。图标源文件在 [artwork](../artwork/)，应用资源采用两张 1024 × 1024 PNG，另附启动图。参见[华为应用图标规范](https://developer.huawei.com/consumer/cn/doc/design-guides/application-icon-0000001953444009/)。

## v1.0.1 手机旋转与升级验证

在 Mate 90 Pro Max 模拟器（HarmonyOS 7.0.0，26.0.1）上，v1.0.0 已有宽屏布局，但转动手机时窗口仍停在竖屏。v1.0.1 在 [module.json5](../entry/src/main/module.json5) 为 EntryAbility 指定 `auto_rotation_unspecified`，遵循系统旋转设置。窗口尺寸变化时沿用原来的布局计算，不重建棋局。参见[华为窗口旋转指南](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/window-rotation/)与 [module.json5 配置说明](https://developer.huawei.com/consumer/cn/doc/HarmonyOS-Guides/module-configuration-file/)。

| 场景 | 操作和结果 |
| --- | --- |
| 安装与续局 | 本机开启虚拟化后，设备模拟器可以正常启动。安装 v1.0.0 的 release HAP，DevEco 启动检查通过。验证无效滑动不加步，玩法页可用系统返回键关闭，重开取消后棋盘不变。有效移动后停止应用再打开，棋盘和撤销点都能恢复。 |
| 覆盖升级 | 在同一模拟器保留应用数据，从 v1.0.0 覆盖安装 v1.0.1。启动检查通过，系统显示版本号 1.0.1（1000001）。升级前后都是第 1 步，三个 2 的位置、得分、最高分和预告 4 一致；能撤销到升级前的开局。 |
| 旋转与操作 | 从[竖屏](preview/emulator-portrait.png)切到[横屏](preview/emulator-landscape.png)，棋盘移到右侧且保持正方形。横屏向右滑动后转回竖屏，再撤销，恢复两个初始方块及预告。另用[回归脚本](../tests/EmulatorRotation.ps1)核对转屏前后方块的位置和数值、分数、预告及撤销按钮状态。 |
| 胜负与计分 | 用独立包名和临近胜利的初始存档测试同一套规则。左滑合出 2048 后满盘无解，继续后出现结算页。撤销，再向右合并，重启仍显示胜利页。继续后依次上、左、下滑，分别加 16、56、36 分。新开一局并重启后，最高分仍为 20860。测试包已卸载，交付包不含预置棋局。 |
| 本地检查 | [规则测试](../tests/game.test.mjs)包含上述模拟器对局的固定落子重放，与[布局测试](../tests/layout.test.mjs)共 18 项，全部通过。ArkTS 检查、代码检查、debug 与 release 构建通过。Windows 试玩窗口内嵌的 HAP 与交付包逐字节一致，已验证鼠标拖动、键盘输入、帮助弹窗和存档。 |

以上手机操作通过 DevEco CLI 的滑动、点击、界面布局树和截图核对。没有连接实体手机或平板，未验证真机签名安装和其他系统版本的兼容性。

## v1.0.0 首次构建与原生预览

- **逻辑与布局**：17 项 Node 测试。用独立的栈式算法交叉检查 20,736 种单行或单列组合，固定随机序列跑完 48 局；另检查 19,881 组窗口尺寸下的布局计算。尺寸计算不等同于在这些设备上逐一运行。
- **构建**：DevEco CLI 的 ArkTS 检查、代码检查、debug 和 release 构建。发布签名未配置。未将测试依赖打入 HAP。
- **原生预览**：使用 Windows SDK 的 [ArkUI 预览器](https://github.com/openharmony/ide_previewer/blob/master/README_zh.md)运行编译产物。检查手机竖屏、小窗口、横屏和平板；[手机截图](preview/phone.jpg)和[平板截图](preview/tablet.jpg)展示由规则引擎生成的第 239 步。
- **交互**：拖动与键盘、合并和预告、撤销、重开取消和确认、玩法弹窗、关闭后读档。另在隔离存档中预置临近胜利和结束的局面，检查胜利后继续、结束后撤销及重新开局。这些测试数据不随游戏分发。
- **存档故障**：让预览器的隔离目录暂时不可写，在 320×480、780×275 和 390×790 vp 下检查警告。空间不足时，警告替代航线，操作按钮不移位。恢复写入后，下一次成功保存时警告消失。
- **当时的环境限制**：首次构建时 Windows 虚拟化功能未启用，设备模拟器报 `00801001`。后续环境已恢复，补测结果见上表。参见[华为模拟器问题排查](https://developer.huawei.com/consumer/cn/doc/harmonyos-guides/ide-emulator-faqs/)。
