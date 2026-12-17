# HyperOS 迁移·文本 Token 收敛复盘（2026-12-17）

> 范围：把 `AppTextStyles` 的 10 个槽位收敛为单一 `tokens.ink`，
> 删除文本字段与样式面类。
> 基线：`bc7952e`（工作区干净）。
> 回滚：`git revert <本批提交>`。

## 一、现象

- `tokens.text.*` 仍有约 241 处，覆盖 63 个文件；
- `AppTextStyles` 名义上有 10 个槽位（title/body/label/headline），
  但 `light` / `dark` 两组取值**全部指向同一个墨色 TextStyle**：
  只有 `color / decoration / decorationColor`，没有字号、字重、行高；
- 调用点普遍写成 `tokens.text.bodySmall?.copyWith(fontSize: ...)`，
  槽位名与实际语义不符，容易误以为自带字号；
- 槽位为可空类型，导致大量 `?.`、`?? const TextStyle()` 兜底样板。

## 二、定因

B7-a 从 Material `textTheme` 投影时保留了 10 个槽位名，但项目实际
只用到「墨色」这一项；字号由调用点与 `AppFontSizes` 提供，
字重/行高由 `copyWith` 覆盖。槽位体系是历史投影残留。

## 三、方案与执行

### 3.1 单一墨色 getter

`AppTokens` 新增：

```dart
TextStyle get ink => TextStyle(
      color: colors.onSurface,
      decoration: TextDecoration.none,
      decorationColor: colors.onSurface,
    );
```

与 `AppTextStyles.light/dark` 的逐字段取值完全一致，零视觉变化。

### 3.2 全库替换

- `tokens.text.<slot>?.` / `tokens.text.<slot>` → `tokens.ink`
- `AppThemeHost.of(context).text.<slot>` → `AppThemeHost.of(context).ink`
- 覆盖 63 个文件，约 241 处；`tokens.ink` 当前共 245 处 / 64 文件。
- 清理替换后产生的冗余：
  - `tokens.ink ?? const TextStyle()` → `tokens.ink`
  - `tokens.ink?.copyWith` → `tokens.ink.copyWith`
  - `tokens.ink?.fontSize` → `tokens.ink.fontSize`（保持 null 语义）

### 3.3 删除文本样式面

- 删除 `AppTextStyles` 类（10 槽位 + light/dark/fallback/forBrightness）。
- `AppTokens` 从 3 字段收敛为 **2 字段**：
  `brightness` + `colors`；`text` 字段删除。
- `tokensFor` 只装配明暗与调色板。
- `app_dialog_shell` / `app_chip` / `app_transparent_host` 中指向
  `AppTextStyles` 的注释同步改为 `tokens.ink`。

### 3.4 验收

`stage4d` 新增：
- 「文本槽位零残留（统一 tokens.ink）」：扫描
  `.text.titleLarge … .text.headlineSmall`；
- 「AppTokens 仅保留主题相关字段」追加 `AppTextStyles` 零残留断言。

## 四、验证

| 闸门 | 结果 |
|---|---|
| `dart analyze lib test` | 0 issue |
| 定向无头（4D + 3A/3B/3C + shell + palette + adoption） | 71/71 通过 |
| 全量 `flutter test` | **431 通过** |
| `flutter build windows --debug` | 通过（34.5s） |
| `flutter build windows --release` | 通过（81.5s） |
| 实机启动 + 会话日志审计 | Release PID 37956，`Responding=True`；`advancedMaterial=true`、`glass preload loaded=6 error=none`；22:29 后无 `[E]/[F]`、无新增崩溃 |

## 五、指标

| 指标 | 收敛前 | 收敛后 |
|---|---|---|
| 文本槽位引用（`.text.*`） | 241 处 / 63 文件 | **0** |
| `AppTokens` 字段数 | 3 | **2**（brightness/colors） |
| 文本样式面类 | `AppTextStyles`（10 槽位） | **已删除** |
| 统一墨色读取 | — | `tokens.ink` 245 处 / 64 文件 |

> `tokens.ink` 仍由 `AppThemeHost` 提供，因此读取宿主的文件数保持 108；
> 颜色批次完成后可一并删除 `AppThemeHost` / `AppPalette`。

## 六、遗留与踩坑

1. **正则替换的级联陷阱**：把 `?.` 连同槽位一起替换成 `ink.` 后，
   原调用点残留的 `.copyWith` 会形成 `tokens.ink..copyWith`，
   Dart 将其解析为 **cascade**，编译通过但返回值被丢弃、样式不生效。
   本轮全局修复 45 个文件的 `.ink..`，验收时必须以「渲染断言 + analyze」
   双保险，不能只看编译通过。
2. `ink` 非空后，`?? const TextStyle()` 与 `?.` 都成为死代码；
   已按 analyzer 提示清理 13 个文件。
3. `ink.fontSize` 仍为 `null`，与旧槽位一致；依赖该值做图标对齐的
   两处代码行为不变。
4. `AppTokens` 直接构造（非 `tokensFor`）时，旧 `text` 默认空样式、
   新 `ink` 始终有墨色；生产路径始终走 `tokensFor`，仅理论测试差异。
5. 下一批：颜色收敛（`.colors` 414 处 / 104 文件），完成后删除
   `AppPalette` / `AppThemeHost`。

## 七、总结

文本 Token 从「10 个同名墨色槽位」收敛为单一 `tokens.ink`，
删除了误导性的样式面类，`AppTokens` 只剩明暗与调色板两项。
最大风险是正则级联双点，本轮已全量修复并用 4D 闸门锁定槽位零残留。
