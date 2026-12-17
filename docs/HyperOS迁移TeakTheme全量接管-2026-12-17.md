# HyperOS 迁移·TeakTheme 全量接管复盘（2026-12-17）

> 范围：把 `AppThemeHost` / `AppPalette` / `AppTokens` 从 app 迁入 `teak_ui`，
> 重命名为 `TeakTheme` / `TeakColorScheme` / `TeakTokens`，删除 app 侧主题宿主。
> 基线：`27eb51f`（工作区干净）。
> 回滚：`git revert <本批提交>`。

## 一、现象

- 结束文本收敛后，`AppThemeHost` 仍被 108 个 lib 文件读取；
- `AppPalette`（24 个颜色角色）/ `AppTokens`（brightness + colors）/
  `AppThemeHost`（InheritedWidget）仍定义在
  `lib/core/shell/app_theme_host.dart`；
- `teak_ui` 只有 `TeakPalette` / `TeakStyle` 常量，没有运行时主题宿主；
- 全库 122 个文件 import app 侧主题宿主，Token 所有权仍在应用层。

## 二、定因

阶段 0–4 的过渡策略把主题宿主留在 app，`teak_ui` 只承担色板与风格常量；
文本/静态 Token 收敛后，宿主只剩「明暗 + 调色板 + 墨色」，已具备迁入
`teak_ui` 的条件。

## 三、方案与执行

### 3.1 teak_ui 新增主题宿主

`packages/teak_ui/lib/src/theme/teak_theme.dart`：

| 类 | 职责 |
|---|---|
| `TeakColorScheme` | 24 个颜色角色（与 ColorScheme 字段一一对齐），取值全部来自 `TeakPalette.hyperLight*` / `hyperDark*` |
| `TeakTokens` | `brightness` + `colors` + `ink` getter |
| `TeakTheme` | InheritedWidget，`tokensFor` / `of` / `updateShouldNotify` |

- `TeakColorScheme.light` / `dark` / `darkPureBlack` 与旧 `AppPalette` **逐字段同值**；
- `surface` = 页面底色、`surfaceContainer` = 卡片面等 3F 契约保持；
- `teak_ui.dart` barrel 新增 `export 'src/theme/teak_theme.dart';`。

### 3.2 app 侧全量替换

- `AppThemeHost` → `TeakTheme`
- `AppTokens` → `TeakTokens`
- `AppPalette` → `TeakColorScheme`
- 122 个 `import 'package:winwin/core/shell/app_theme_host.dart';`
  改为 `package:teak_ui/teak_ui.dart`（已有 teak_ui `show` 导入的文件
  追加所需符号，共清理 51 个 show 列表）；
- 5 个相对导入（`app_shell` / `app_scaffold` / `miuix_compat` /
  `app_transparent_host` / `main.dart`）同步改写；
- 删除 `lib/core/shell/app_theme_host.dart`。

### 3.3 测试与门禁

- `test/support/app_test_host.dart`、3A/3B/3C、shell、palette、
  dialog 对比、miuix adoption、integration 3B/3F 全部改名；
- 清理测试中 4 处冗余 `flutter_miuix` 直连导入；
- `stage4d` 改为检查 `packages/teak_ui/lib/src/theme/teak_theme.dart`：
  三个类存在、无 miuix 桥字段、无静态 Token 字段、
  `lib/core/shell/app_theme_host.dart` **不存在**。

## 四、验证

| 闸门 | 结果 |
|---|---|
| `dart analyze lib test integration_test` | 0 issue |
| 定向无头（4D + palette + shell + 3A/3B/3C + dialog + adoption） | 73/73 通过 |
| 全量 `flutter test` | **431 通过** |
| `flutter build windows --debug` | 通过（32.6s） |
| `flutter build windows --release` | 通过（79.8s） |
| 实机启动 + 会话日志审计 | Release PID 4764，`Responding=True`；`advancedMaterial=true`、`glass preload loaded=6 error=none`；22:38 后无 `[E]/[F]`、无新增崩溃 |

## 五、指标

| 指标 | 接管前 | 接管后 |
|---|---|---|
| app 侧主题宿主文件 | `app_theme_host.dart`（3 类） | **已删除** |
| `AppThemeHost` 导入文件 | 122 | **0** |
| 读取主题宿主的文件 | 108（AppThemeHost） | 108（TeakTheme，宿主归 teak_ui） |
| `teak_ui` 主题出口 | 仅 `TeakPalette` / `TeakStyle` | +`TeakColorScheme` / `TeakTokens` / `TeakTheme` |

## 六、遗留与踩坑

1. `show` 导入需要按文件实际使用补符号；一次性追加三个类会产生
   `unused_shown_name`，本轮用「符号出现次数 > 1」的规则批量清理 51 个文件。
2. 5 个相对导入（同目录 `app_theme_host.dart`）没有被包路径脚本覆盖，
   需单独处理。
3. 机械替换会把名为 `appTokens` 的局部变量误改成 `TeakTokens`（大小写
   不匹配的意外命中），需按 analyzer 的 `non_constant_identifier_names`
   修正；本轮修正 1 处。
4. `TeakTheme.of` 仍保留「未挂宿主按平台亮度回退」语义，测试与未包裹子树
   行为不变。
5. 下一阶段：自绘 miuix 重复组件与 `teak_ui` 二选一、`flutter_miuix`
   物理移除（含 `miuix_compat` 退出）。

## 七、总结

Token 所有权完成从 app 到 `teak_ui` 的转移：`TeakColorScheme` 持有
24 个角色，`TeakTokens` 只保留明暗 + 调色板 + 墨色，`TeakTheme` 负责注入。
app 侧不再有主题宿主，`AppThemeHost` / `AppPalette` / `AppTokens` 三个
过渡类全部退役。
