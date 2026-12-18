# 项目开发规范与智能体全局规则 (AGENTS.md)

## 核心规则 1：改动前必须打持久化 Snapshot（快照）
- **前置强制要求**：在对任何代码、配置或项目文件执行创建、编辑、重构或替换操作前，**必须首先执行全量暂存与快照持久化流程**，严禁只在内存中创建游离对象。
- **快照标准执行指令**：
  ```bash
  git add -A; git stash create | ForEach-Object { git update-ref refs/snapshots/latest $_; git stash store -m "snapshot_$(Get-Date -Format 'yyyyMMdd_HHmmss')" $_; $_ }; git reset
  ```
  1. `git add -A`：确保所有修改文件及**未跟踪的新建文件（Untracked Files）**均被完整纳入快照。
  2. `git stash create`：生成快照 Commit 对象 Hash。
  3. `git update-ref refs/snapshots/latest <hash>`：显式更新快照引用指针。
  4. `git stash store -m "snapshot_..." <hash>`：存入 Git Stash 历史列表，确保在 `git stash list` 中清晰可见。
  5. `git reset`：恢复工作区修改状态，准备开始执行代码编辑。
- **执行透明度**：在执行任何代码修改指令前，必须在回答或计划中明确注明当前快照状态、Hash 以及对应的 `refs/snapshots/latest` / `stash@{0}`。
- **快速回滚保障**：若后续修改出现逻辑偏差、编译错误或用户要求还原，可基于快照 Hash 或 `git stash apply/pop` 秒级精准回滚到改动前状态。

## 核心规则 2：Flutter 开发、热重载与 Windows 双分支编译构建规范
- 在修改任何 Dart / Flutter 代码后，检查应用运行状态并主动触发热重载或反馈运行状态。
- 执行代码改动后**严禁仅做 `dart analyze` 静态分析**，**必须依次完成以下三项完整验证**：
  1. 静态检查：运行 `dart analyze`，确保零编译错误和零警告；
  2. Windows Debug 分支编译验证：运行 `flutter build windows --debug`，确保 Debug 产物生成成功；
  3. Windows Release 分支编译验证：运行 `flutter build windows --release`，确保 Release 产物生成成功。
- 只有上述静态分析与 Windows 双模式构建全部通过后，方可进入代码提交与推送流程。

## 核心规则 3：改动完成后必须全量提交并推送到 GitHub (git commit & git push)
- **后置强制要求**：每次完成代码编辑、重构或任务修复并通过静态分析后，**必须将当前工作区改动全量提交并立即推送到 GitHub 远程仓库（`origin/main`）**。
- **标准提交推送流程**：
  ```bash
  git add -A
  git commit -m "<清晰的语义化提交信息>"
  git push origin main
  ```
- 确保用户在 GitHub 仓库网页端与 commit 记录中随时可见每一次改动的最新提交。

## 核心规则 4：优先复用与移植成熟实现，严禁盲目造轮子
- **检索与移植绝对优先原则**：在承接任何功能开发、逻辑修复、协议对接、播放器控制或策略重构任务时，**必须首先深度检索本地关联项目（如 PiliPlus、BiliPai）以及全网权威开源实现**，寻找可直接移植、参考或适配的成熟代码方案。
- **杜绝低效凭空发明**：
  1. **本地检索优先**：先扫描本地相关参考库（如 `D:\Documents\GitHub\PiliPlus`、`D:\Documents\GitHub\BiliPai` 等）是否已有成熟的算法、数据模型、API 参数及异常兜底逻辑。
  2. **全网检索补充**：若本地未覆盖，利用工具或权威源检索官方与第三方开源社区经过验证的成熟方案。
  3. **充分吸收与适配**：在现有优秀架构基础上进行直接移植、接口对齐并针对当前平台（如 Windows / Flutter）做必要的边界修复与健壮性增强。
- **原创编写门槛约束**：**只有在本地参考库与全网深度检索后，确认 100% 完全不存在任何可参考、可借鉴或可移植的成熟代码时**，才允许从零构建全新的自研实现。

## 核心规则 5：构建验证工作流（Windows 双分支）
- 每次进入双分支编译（`flutter build windows --debug/--release`）前，**自动结束占用 `WebView2Loader.dll` 的残留 `winwin.exe` 进程**（免手动处理 DLL 锁死）。
- 构建全部完成后，**自动启动本轮最后一次成功构建的产物**（debug 或 release 的 `winwin.exe`），供用户直接实机验证。

## 核心规则 6：文档纪律（改动与文档同批闭环）
- 每次代码改动必须同步落实到文档：新建/追补复盘（现象/定因/方案/验证/提交回滚五要素 + 遗留与踩坑 + 总结）+ `docs/HyperOS迁移进度追踪-2026-12-13.md` 进度表回填（MD3 归档线仍保留 `docs/MD3库级退役进度追踪-2026-10-07.md`），与代码**同批提交推送**，不拖欠。
- **复盘缺档即视为任务未闭环**。

## 项目概况与环境要点
- WinWin = Bilibili 第三方 Flutter Windows 客户端；播放内核 **fvp/mdk**（非 media_kit）；上游参考 PiliPlus / BiliPai。
- **运行时日志真实路径**：`D:\Documents\.winwin_logs.json`（catcher NDJSON 崩溃落盘）与 `D:\Documents\logs\runtime.log`；`getApplicationDocumentsDirectory()` 在本机重定向到 `D:\Documents`，排查日志勿查 `C:\Users\...\Documents`（2026-10-09 三轮误判的根因）。
- **Git 提交信息**：经 UTF-8 临时文件 + `git commit -F` 写入（PowerShell 5.1 管道会破坏中文）；`git push` 偶发 443 超时，重试即可。
- **UI 图标约定（B6-2 起）**：全库裸 `Icon(Icons.)` 已归零；新增/修改一律使用 `AppIcon(AppIcons.语义方法())`；语义方法为运行时映射，**不能加 `const`**。

## HyperOS 迁移进度与当前基线（2026-12-14 封板）
- 主线：前端 UI/UX 从 Miuix 通用观感迁往 bdFun 式 HyperOS 4；`flutter_miuix` 经 `teak_ui` barrel 过渡共存（lib 零直连）。
- 阶段 0–4 全部 ✅：依赖共存 → Token 收口 → 双形态壳层 → 高频页 5 面 + 语义统一 → 收尾与发布；3A–4D 验收门禁全绿，发布清单已封板。
- 闸门现状：`lib` 直连 `flutter_miuix` 0 文件、`material_ui` 0 文件、`outline` 前景色 0 处、裸 `Icon(Icons.*)` 0 处、旧 `Style.radius*` 0 处、字号裸数字 0（图标字形 `ParagraphStyle` 豁免 1）、`theme` 外裸 `Color(0x...)` 0 处、app 侧主题宿主 0 文件（已迁 `teak_ui`）；全量无头测试通过；Windows debug/release 双编译通过。
- 每阶段验收一条命令：`pwsh -File tool/acceptance.ps1 -Stage <x>`（静态 → 无头 → 实机 → 会话日志）。
- 刻意保留 / 后续立项：`flutter_miuix` 物理移除（含 `miuix_compat` 退出）；组件内化采用**页面分批 + 组件类别**，5A 关于页（`TeakHorizontalDivider` / `TeakIconButton`）与 5B 登录页（`TeakButton` / `TeakTextField`）已完成，且 5B 的 Button/TextField 已切换为 teak_ui 原生实现（超椭圆圆角/Teak 配色/兼容层内化，`MiuixCompat` 生产消费 0）；5C 的 Switch/Dropdown 已原生化（`TeakSwitch` / `TeakDropdownEntry/Item`；登录页国际冠码改用 `TeakDropdownMenu`（HyperOS 4 玻璃锚定菜单：Miuix 同源弧线双弹簧 + 弹簧过冲回弹 + 退场运动模糊）+ 官方 240 条国家码快照，弹层壳 `AppPopupMenu` 仅供其余页面），其余 Teak 组件暂委托 flutter_miuix；`TeakTheme` / `TeakColorScheme` / `TeakTokens` 已由 `teak_ui` 全量接管。根级 `WidgetsApp` 已补 `GlobalMaterialLocalizations.delegates`（文本框选择工具栏在根 Overlay 构建，缺失会 release 崩溃）。逐条理由见 `docs/HyperOS迁移遗留项清理与处置表-2026-12-14.md`。
- 进度与细节以 `docs/HyperOS迁移进度追踪-2026-12-13.md` 为准；MD3 退役归档见 `docs/MD3库级退役进度追踪-2026-10-07.md`。


