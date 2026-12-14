# HyperOS 迁移阶段 2C 复盘：Ctrl+K 全局搜索层（2026-12-14）

## 一、现象

- 应用没有全局搜索快捷键；首页、宽屏侧栏、窄窗胶囊各自直接 push
  `SearchPage`，重复触发可能叠加多个搜索路由。
- 桌面端首次启动可能没有焦点节点，仅靠 `Focus.onKeyEvent` 的快捷键方案不可靠。

## 二、定因

- 缺少统一的搜索入口与全局按键层；搜索页 push 逻辑分散在三个入口。

## 三、方案

- 新增 `lib/core/input/app_search_scope.dart`：
  - `AppSearchShortcutScope` 使用 `HardwareKeyboard.instance.addHandler`
    全局按键处理器（`KeyDownEvent + Ctrl + K`），窗口内任意位置可用；
  - 输入框聚焦时（复用 `isTextInputFocused()`）让出按键，不抢文本编辑；
  - `openSearchPage(context)` / `openSearchPageFromNavigator(navigator)`
    统一入口：静态重入保护 + `RouteSettings(name: 'SearchPage')`。
- `AppShell` 在 `AppEscapeScope` 外层挂 `AppSearchShortcutScope`。
- 首页「完整榜单」、宽屏侧栏搜索键、窄窗胶囊搜索键统一改用 `openSearchPage`。
- 命中时落 `[W] Coverage: Ctrl+K open search`，供日志审计取证。

## 四、验证

- `dart analyze`：**No issues found!**
- 门槛测试：**9 passed**。
- `flutter build windows --debug`：**√ Built**（27.3s）。
- `flutter build windows --release`：**√ Built**（75.3s）。
- 启动 Release 产物（PID 13856），本次会话日志审计：
  - 会话 12 行，**无 `[E]`、无异常、无溢出、无断言失败**；
  - `glass preload loaded=6 error=none`；
  - 其余均为启动/插件/尺寸变更常规日志。
- Ctrl+K 属交互键，需实机按一次；按下后日志应出现
  `Coverage: Ctrl+K open search`。

## 五、提交与回滚

- 2C 基于已提交的 2B（`892b8ae`，工作区干净），回滚点即该提交：
  `git reset --hard 892b8ae46aa349c061f8808a207ec63bce7dedc4`。
- 2C 代码提交：`851f28370ffa9165f980de994811f93a26090733`。
- 本文档与进度追踪随同一批次推送 `origin/main`。

## 六、遗留与踩坑

- 弹层路由打开时 Ctrl+K 仍会 push 搜索页（未接 `escapeObserver.hasPopupOnTop`
  门控）；后续可补「弹层在最上层时让出快捷键」。
- 快捷键仅 `Ctrl+K`（Windows）；未做 macOS `Cmd+K`。
- 从搜索页进入详情时搜索路由仍在栈中，重入保护会跳过 Ctrl+K（预期行为，
  需退回搜索页再重新打开）。

## 七、总结

2C 完成全局搜索入口：Ctrl+K 全局按键、输入框保护、统一重入保护与路由名，
首页/侧栏/胶囊三入口收敛到 `openSearchPage`。静态检查、门槛测试、双编译与
会话日志审计全部通过，下一步 2D 顶栏一致性、库级玻璃门控与保修回归。
