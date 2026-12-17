# HyperOS 迁移·AppThemeHost 静态 Token 收敛复盘（2026-12-17）

> 范围：把形状 / 外壳 / 字距 Token 从 `AppTokens` 移出，改为静态单例直读；
> 删除未使用的 flutter_miuix 桥字段。
> 基线：`d6ee2f6`（工作区干净）。
> 回滚：`git revert <本批提交>`。

## 一、现象

- `AppThemeHost.of(context)` 被 **114 个 lib 文件**读取，共 282 处；
- `AppTokens` 仍包含 6 个字段：
  `brightness / colors / miuix / shapes / typography / chrome / text`；
- 其中 `shapes`、`chrome`、`typography` 是**与明暗无关的静态单例**，
  却仍经 InheritedWidget 传递，迫使文件为了圆角/字距也读取整个主题；
- `miuix`（MiuixColors 桥）字段在全库 **0 处读取**，属于死字段。

## 二、定因

MD3 库级退役 B2 阶段把设计 Token 收进 `AppTokens`，B7-a 后
`AppShapes/AppChrome/AppTypography` 已变成纯 Token 类，但字段没有随之退出，
形成「静态 Token 走主题通道」的历史包袱。

## 三、方案与执行

### 3.1 静态 Token 改直读

| 旧读取 | 新读取 | 处数 |
|---|---|---|
| `tokens.shapes` / `AppThemeHost.of(context).shapes` | `AppShapes.miuix` | 34 |
| `tokens.chrome` | `AppChrome.miuix` | 7 |
| `tokens.typography` | `AppTypography.miuix` | 6 |

- `app_components.dart` 的 `_Tokens.of(context)` 改为 `const _Tokens()`，
  内部三个字段直接取静态单例，不再需要 `BuildContext`。
- 机械替换后清理了 6 个文件的未使用 `tokens` 局部变量与 5 个未使用导入。

### 3.2 AppTokens 瘦身

`AppTokens` 从 6 个字段收敛为 3 个：

```dart
const AppTokens({
  required this.brightness,
  required this.colors,
  this.text = AppTextStyles.fallback,
});
```

- 删除 `miuix`：MiuixColors 桥仍由 `miuix_theme_bridge` 提供给
  `MiuixThemeData` / `AppShell`，但不再进入 `AppTokens`。
- 删除 `shapes` / `typography` / `chrome`。
- `==` / `hashCode` 同步只比较 `brightness` + `colors`。
- `tokensFor` 只装配 `colors` 与 `text`。

### 3.3 验收

- `stage4d` 新增两条断言：
  1. lib 内零 `tokens.shapes|chrome|typography` 与
     `AppThemeHost.of(context).shapes|chrome|typography`；
  2. `app_theme_host.dart` 不再声明 `MiuixColors miuix` /
     `AppShapes shapes` / `AppTypography typography` / `AppChrome chrome`。
- 3A/3B/3C、`app_shell_layer`、`app_palette_consistency` 的 `tokens.shapes`
  同步改为 `AppShapes.miuix`。

## 四、验证

| 闸门 | 结果 |
|---|---|
| `dart analyze lib test` | 0 issue |
| 定向无头（4D + 3A/3B/3C + shell + palette） | 38/38 通过 |
| 全量 `flutter test` | **430 通过** |
| `flutter build windows --debug` | 通过（35.4s） |
| `flutter build windows --release` | 通过（83.4s） |
| 实机启动 + 会话日志审计 | Release PID 11480，`Responding=True`；`advancedMaterial=true`、`glass preload loaded=6 error=none`；22:17 后无 `[E]/[F]`、无新增崩溃 |

## 五、指标

| 指标 | 收敛前 | 收敛后 |
|---|---|---|
| 读取 `AppThemeHost.of` 的 lib 文件数 | 114 | **108** |
| `AppTokens` 字段数 | 6 | **3** |
| 静态 Token 经主题通道读取 | 47 处 | **0** |
| `AppTokens.miuix` 读取 | 0（死字段） | 字段已删除 |

> 剩余 108 个文件均依赖 `colors`（414 处）或 `text`（241 处），
> 属于主题相关 Token，需按颜色 / 文本两个独立批次继续收敛。

## 六、遗留与踩坑

1. `AppThemeHost.of(context)` 的文件数只从 114 降到 108：静态 Token 虽然
   退出，但绝大多数文件同时使用颜色或文本，仍需要主题宿主。
2. 机械替换后必须清理「只为 shapes 读取」的 `tokens` 局部变量，否则
   `unused_local_variable` 会拦截；本轮共清理 6 个文件。
3. `const shapes = AppShapes.miuix;` 可用，因为静态单例本身是 `const`；
   若未来改为运行时 Token，需要回退为 `final`。
4. 下一批建议顺序：
   - 文本：把 `AppTextStyles` 的墨色槽位收敛为 `tokens.colors.onSurface`
     组合，减少 241 处 `.text.*`；
   - 颜色：以 `TeakPalette` 为唯一真源，迁移 414 处 `.colors.*`，
     最终删除 `AppPalette`。

## 七、总结

本批把「静态 Token 走 InheritedWidget」的历史设计收口：形状/外壳/字距
恢复为静态单例直读，`AppTokens` 从 6 字段瘦身到 3 字段，死字段
`miuix` 删除，并新增可复跑的 4D 闸门。颜色与文本仍是下一阶段的主战场。
