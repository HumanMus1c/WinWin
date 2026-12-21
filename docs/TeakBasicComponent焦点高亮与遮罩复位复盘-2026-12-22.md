# TeakBasicComponent 焦点高亮与遮罩复位复盘（2026-12-22）

## 一、现象

上一批 `fdbac1d` 把 `TeakBasicComponent` 由 flutter_miuix 委托改为 teak_ui
原生 hover / 按压弹簧遮罩后，复核发现两处与上游 `MiuixPressable` 的细项差异：

1. 键盘 Tab 聚焦设置行时没有任何焦点高亮，Enter / Space 也无法激活行
   （上游 `MiuixPressable` 有 8% 焦点遮罩与键盘激活）。
2. 行由可点击变为不可点击（`enabled: true→false` 或 `onClick` 被移除）时，
   `didUpdateWidget` 只把 `_hovered` / `_pressed` 复位为 false，没有把遮罩动画
   目标改回 0；若此刻鼠标正悬停在行上，遮罩会残留（停在 6% 或 16%）。

## 二、定因

1. 5C 内化与 `fdbac1d` 都只移植了 `MiuixPressable` 的鼠标路径
   （`MouseRegion` + `GestureDetector`），未移植其 `FocusableActionDetector`
   包装（`onShowFocusHighlight`、Enter/Space/numpadEnter 快捷键映射与
   `ActivateIntent` 动作）。
2. `_overlay` 是 `AnimationController.unbounded`，只在 `_setHovered` /
   `_setPressed` 触发弹簧动画；交互态撤销分支只清布尔值，没有任何
   `_animateOverlay` 调用，控制器值停在原地。

## 三、方案

`packages/teak_ui/lib/src/components/teak_basic_component.dart`：

1. `TeakBasicComponentDefaults` 新增 `focusAlpha = 0.08`
   （对齐 `MiuixPressable` 的 `_kFocusAlphaDelta`）。
2. State 新增 `_focused` 态与 `_setFocused`：焦点进/出沿用 hover 进/出弹簧
   （1.0/0.6 ↔ 0.96/0.2，与 `MiuixPressable` 一致）；`_targetAlpha` 变为
   hover 0.06 + focus 0.08 + press/heldDown 0.10，可叠加（上限 0.24）。
3. `build` 在 `MouseRegion` 与 `GestureDetector` 之间包一层
   `FocusableActionDetector`（`enabled: _interactive`、
   `onShowFocusHighlight: _setFocused`、Enter/Space/numpadEnter →
   `ActivateIntent` → `widget.onClick!()`）；纯展示行 `_interactive=false`，
   不可聚焦也不注册动作。
4. `didUpdateWidget` 的交互态撤销分支改为：只要 `_hovered || _focused ||
   _pressed` 任一为真，清掉三态并 `_animateOverlay(_hoverExitSpring)`，
   把遮罩弹簧拉回 0；`holdDownState` 语义与之前一致（仅可点击行生效）。

测试新增 2 条到 `test/ui/components/teak_basic_component_interaction_test.dart`：

- 键盘焦点高亮 8%，Enter 激活，失焦后退场（`highlightStrategy` 置
  `alwaysTraditional`，Tab 聚焦 → 断言 8% → Enter 触发 onClick →
  unfocus 后遮罩清空）；
- 交互态撤销后 hover 遮罩归零（`StatefulBuilder` 把 `onClick` 置 null，
  断言遮罩从 6% 归零到无遮罩）。

## 四、验证

- `dart analyze lib test packages/teak_ui`：0 issue；
- 定向 `flutter test test/ui/components/teak_basic_component_interaction_test.dart`：
  4/4 通过；
- 全量 `flutter test`：**472 通过**（原 470 + 新增 2 条）；
- `flutter build windows --debug`：40.7s 通过；
- `flutter build windows --release`：116.8s 通过；
- Release 启动（PID 3824，Responding=True），`D:\Documents\logs\runtime.log`
  本次会话新增 13 行全为 `[W]`、无 `[E]/[F]`，`advancedMaterial=true`、
  `glass preload loaded=6 error=none`；`D:\Documents\.winwin_logs.json` 无新增
  （仍为 12-17 历史项）。

## 五、提交与回滚

- 改动前工作区干净，`git stash create` 无对象可存；回滚基准 `HEAD=c67ee9d`。
- 代码提交：`a378e50`（feat(teak): TeakBasicComponent 补键盘焦点高亮与
  交互态撤销遮罩复位）。
- 回滚：`git reset --hard c67ee9d`（仅回滚本批）或 `git revert a378e50`；
  无存储 / 迁移成本。

## 六、遗留与踩坑

- 单测里 `FocusableActionDetector` 的 `onShowFocusHighlight` 受
  `FocusManager.instance.highlightStrategy` 影响：默认自动策略下测试环境
  未必判为 traditional，需显式置 `alwaysTraditional` 并在 teardown 还原，
  否则焦点高亮回调不触发。
- 键盘焦点高亮的弹簧复用 hover 进/出弹簧（与 `MiuixPressable` 的
  `_setFocused` 相同），没有新增弹簧规格。
- `holdDownState` 在非交互行仍不显示遮罩（沿用 5C 的
  `effectiveEnabled && holdDownState` 口径）。

## 七、总结

补齐了 `TeakBasicComponent` 与 flutter_miuix `MiuixPressable` 的最后两处交互
差异：键盘可达性（Tab 焦点高亮 8% + Enter/Space 激活）与交互态撤销时的
遮罩复位。
