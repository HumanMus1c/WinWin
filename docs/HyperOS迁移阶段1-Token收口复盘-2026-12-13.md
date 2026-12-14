# HyperOS 迁移阶段 1 复盘：Token 收口（2026-12-13）

## 一、现象

- 阶段 0 已引入 `teak_ui` 与 `flutter_miuix 1.4.0`，但界面仍使用旧 iOS 混合色板：
  浅色页底 `#FAF9FA`、容器 `#F5F4F5`；深色页底 `#131316`、容器 `#1E1E22`，
  与 bdFun 的 HyperOS 色板（`#F3F3F3` / 纯黑 / `#242424`）明显不同。
- 自绘类 miuix 组件走 `AppPalette`（colors.dart 常量），库组件走 `MiuixTheme` 桥；
  两条色源并行，且桥只覆盖 14/27 个角色。
- 玻璃与动效参数散落在各组件内硬编码，无法统一调参与降级。

## 二、定因

1. `AppPalette` 是 `const` 静态投影，不读取 `MiuixColors`——只改桥接不会影响自绘组件。
2. `AppPalette` 残留 7 个 M3 基线值（`onSecondaryContainer`、`surfaceContainerLow/High`、
   `inverseSurface`、`onInverseSurface`、`onError` 以及 `darkPureBlack` 独立调色板）。
3. 玻璃材质（模糊半径/透明度/描边/阴影）与动效（按压/转场时长）没有集中 Token。

## 三、方案

### 3.1 颜色收口

- `colors.dart` 的 `miuixLight*/miuixDark*` 全量切为 HyperOS 值：
  - 浅色：品牌粉 `#FB7299`、页底 `#F3F3F3`、白卡 `#FFFFFF`、`#E8E8E8` 高容器、
    `#D9D9D9` 描边、`#E0E0E0` 分割、`#191919` 主文字、`#6F6F6F` 次文字。
  - 深色：纯黑页底/表面、`#242424` 卡片、`#2D2D2D` 最高容器、`#404040` 描边、
    `#393939` 分割、`#F2F2F2` 主文字、`#A6A6A6` 次文字。
- `AppPalette` 残留清零：`onSecondaryContainer` → `#191919/#F2F2F2`；
  `surfaceContainerLow` → `#F8F8F8/#121212`；`surfaceContainerHigh` → `#E8E8E8/#242424`；
  `inverseSurface` → `#242424/#F2F2F2`；`onInverseSurface` → `#F2F2F2/#191919`；
  `onError` → 白色；`darkPureBlack = dark`（HyperOS 深色恒纯黑）。
- 语义映射（阶段 3 再统一）：`AppPalette.surface` 保留「卡片白面」（浅 `#FFF`/深 `#000`），
  `background` 为页底（`#F3F3F3`/纯黑）；`MiuixColors.surface` 为页底。
  这样避免一次性改动 35 处 `.surface` 调用点。
- `miuix_theme_bridge` 改为 `TeakPalette.hyperLightColors/hyperDarkColors`
  27 角色全量映射（品牌粉/经典蓝由 `TeakStyle` 决定，当前取官方粉）。

### 3.2 材质 Token

- 新增 `lib/theme/app_glass.dart` 的 `AppGlassTokens`：
  浮层透明度 0.85、顶栏 0.72、悬浮控件 0.72/0.55、模糊 16/20、圆角 12、
  描边 12%/18%、面板/合并栏阴影、媒体玻璃胶囊与分隔线。
- 替换 `miuix_frosted_surface.dart`、`app_top_bar_surface.dart`、
  `glass_contrast_widgets.dart`、`miuix_overlay_panel.dart` 的硬编码。
- 新增「高级材质」开关（默认开，`SettingBoxKey.advancedMaterial`）：
  关闭后 `MiuixFrostedSurface`、`AppTopBarSurface`、`GlassCapsule`、
  `ProgressiveGlass` 回退半透明平面，不再创建 `BackdropFilter`。

### 3.3 动效 Token

- 新增 `AppMotionTokens`（`app_motion.dart`）：按压 `0.96 / 90ms / 200ms /
  easeOutCubic / easeOutBack`；页面转场 300ms；顶栏折叠 220ms；对话框 200ms；
  返回按钮 180ms。
- `AppPressFeedback` 默认值、`app_transition`、`app_scaffold`、`app_dialogs`、
  `global_back_button` 全部接入。阶段 1 只集中不调参，观感不变。

## 四、验证

- `dart analyze`（根工程）：**No issues found!**
- `dart analyze`（`packages/teak_ui`）：**No issues found!**
- `flutter test test/core/shell/app_palette_consistency_test.dart test/theme/material_ui_absence_test.dart`：
  **9 passed**（调色板一致性与 B7 门槛均通过）。
- `flutter build windows --debug`：**√ Built**（82.7s）。
- `flutter build windows --release`：**√ Built**（149.6s）。
- 已结束残留 `winwin.exe`（PID 38956）；已启动本轮 Release 产物（PID 42672）。
- 玻璃探针（`D:\Documents\logs\runtime.log`）：

```text
Coverage: miuixAdopt: scope active isDark=true font=PingFang SC
Coverage: miuixAdopt: glass loaded=0 error=none
Coverage: miuixAdopt: glass preload loaded=6 error=none
```

本轮为**可见视觉变化**（全库色板切换），需实机逐页验收浅色/深色/纯黑三种模式。

## 五、提交与回滚

- 改动前快照：`09c8ad5370691948c4f1f08d5cf1df213c37d909`（`refs/snapshots/latest`，
  `stash@{0}` = `snapshot_20261213_214035`）。
- 回滚：`git reset --hard 09c8ad5370691948c4f1f08d5cf1df213c37d909`。
- 本轮代码提交：`20722f909fed0511658cebccaad6c34abbcabf35`
  （feat(ui): Token 收口——HyperOS 色板、玻璃/动效 Token 与高级材质开关）。
- 本文档与进度追踪随同一批次推送 `origin/main`。

## 六、遗留与踩坑

- `AppPalette.surface`（卡片白面）与 `MiuixColors.surface`（页底）语义暂不一致，
  阶段 3 页面重排时统一；当前视觉上白卡 + 灰底已符合 bdFun。
- 「纯黑主题」开关在 HyperOS 深色下成为视觉 no-op（深色恒纯黑），保留待阶段 3 决定去留。
- 「高级材质」关闭目前只覆盖自绘玻璃组件；`MiuixGlass*` 库组件尚未使用，
  阶段 2 接入时需在调用点统一门控。
- 品牌语义硬编码（徽章/等级/演示模式/封面角标）按计划保留，阶段 0 已登记。
- 色板变化影响所有页面：浅色白卡与纯黑深色的对比度、开关轨道、禁用态、分割线
  需实机逐项检查。

## 七、总结

阶段 1 完成 Token 收口：颜色从旧 iOS 混合色板整体切到 bdFun HyperOS 色板，
`AppPalette` 的 M3 残留清零，库组件与自绘组件统一到 `TeakPalette` 源；
玻璃与动效硬编码集中为 `AppGlassTokens` / `AppMotionTokens`，并新增可热生效的
「高级材质」开关。静态检查、门槛测试、双编译与玻璃探针全部通过，下一步进入双形态壳层。
