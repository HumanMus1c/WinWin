# 设置页 Preference 行与 Slider 内化复盘（2026-12-21）

> 阶段：HyperOS 迁移 5C 收尾（Preference 行本体 + Slider）
> 回滚点：`f5ce8e1`（本轮改动前工作区干净，`git reset --hard f5ce8e1` 可整体还原）

## 一、现象

- 设置页所有行（`NormalItem` / `SetSwitchItem` 非 split 分支 / 单选弹窗选项行 /
  字体选择行 / 全局 `AppListItem`）仍由 flutter_miuix 的
  `MiuixBasicComponent` 渲染：标题取 `headline1`（17sp）、摘要取 `body2`，
  与 HyperOS 4 的 16 / 13 双行口径不一致。
- 数值项（字体大小 / 界面缩放 / 缓冲大小 / 缓冲时长）弹窗内滑块仍是
  `MiuixSlider`，操作区仍是 `MiuixTextButton`（无底色文字按钮），与
  「行 → 滑块弹窗」的 HyperOS 4 观感（胶囊滑块 + 实体按钮）不符。
- 组件闸门计数上，设置页是 `flutter_miuix` 行/滑块的最后一处集中消费面。

## 二、定因

- 阶段 5C 完成的是 `TeakSwitch` / `TeakDropdown`，**行本体与滑块仍在
  flutter_miuix**（5C 遗留项明列在进度表第 298 行）。
- `MiuixBasicComponent` 的 2:5:3 自绘测量（start 先测、end 最多占剩余 60%、
  center 自适应）是行布局不溢出的关键，不能简单换成 `Row + Expanded`；
  同理 `MiuixSlider` 的 thumb 弹簧放大与步进量化需要原样保留。
- 因此本批是**移植**而非重设计：算法照搬，颜色/字号改 Teak 口径。

## 三、方案

### 3.1 新增 `packages/teak_ui/lib/src/components/teak_basic_component.dart`

- 完整移植 `MiuixBasicComponent` 的自定义 `RenderBox`（`_BasicComponentRow`
  + `_BasicSlot` parentData + 2:5:3 测量：start 先布局、end 取
  `getMaxIntrinsicWidth` 且硬上限为「剩余宽度 - 8」的 60%、center 吃掉余量，
  slot 间距 8；LTR/RTL 双分支摆位）。
- 外壳保留 `ConstrainedBox(minHeight: 56)` + `insideMargin`（默认 16）、
  `holdDownState` 按压叠加 `onSurface@10%`、`bottomAction` 8dp 间距、
  Semantics（button / checked 角色映射）。
- 交互改写：`MiuixPressable`（含水波/下沉等库内反馈）→ `MouseRegion`
  （手型光标）+ `GestureDetector(onTap)`，与原行「无缩放」观感一致。
- 配色/字号改 Teak：`titleColor = onSurface`、`summaryColor =
  onSurfaceVariant`、禁用态 `onSurfaceVariant@38%`；
  `TeakBasicComponentDefaults.titleFontSize = 16`、`summaryFontSize = 13`。

### 3.2 新增 `packages/teak_ui/lib/src/components/teak_slider.dart`

- 移植 `MiuixSlider` **水平**规格（垂直/范围变体本轮不消费，不引入）：
  - 轨道 = 全高 28dp 胶囊，`clipRRect` 裁进胶囊（防端点圆头溢出）；
  - 前景线 `strokeWidth = height`、`StrokeCap.round`，从起点铺到 thumb；
  - thumb 半径 = 轨道半径 × 0.72；按/拖/悬停时 `spring(ratio 0.6,
    stiffness 987)` 放大到 1.127；拖拽时轨道叠 4.4% 黑压暗；
  - 值动画双弹簧：拖拽中 `1755/0.9`、非拖拽 `322/0.96`；拖拽期间直接赋值
    跟手（不逐帧分配 `SpringSimulation`），`didUpdateWidget` 在拖拽中忽略
    外部回灌，避免双重动画掉帧；
  - 手势用**指针绝对本地坐标**（非累加 `delta`），单击直接跳值；
  - `steps > 0` 时按 `min + (max-min) × round(f×(steps+1))/(steps+1)`
    量化，并绘制 `i/(steps+1)`（i = 0..steps+1，含两端）关键点。
- 配色改 Teak：轨道 `onSurface@15%(深)/6%(浅)`、前景 `primary`、thumb
  `onPrimary`、关键点未选 `onSurfaceVariant@35%` / 已选 `onPrimary@90%`、
  禁用前景 `primary@35%`、禁用 thumb `onPrimary@60%`。
- 宽度策略：`CustomPaint` 在有界宽度下显式取 `constraints.maxWidth`，
  修掉宽松语境（`Column` 默认对齐）下坍缩为 0 宽而「看不到滑块」的老坑。

### 3.3 消费点替换（6 处）

| 文件 | 改动 |
| --- | --- |
| `lib/pages/setting/widgets/normal_item.dart` | 行 → `TeakBasicComponent`；自绘 content 内 `MiuixText` → `Text`（取 Defaults 字号） |
| `lib/pages/setting/widgets/set_switch_item.dart` | 非 split 分支 → `TeakBasicComponent`（`role: switchControl`）；split 分支 `MiuixPressable` 本轮不动 |
| `lib/pages/setting/widgets/select_dialog.dart` | 选项行 → `TeakBasicComponent`（`MiuixRadioButton` 保留） |
| `lib/pages/setting/models/style_settings.dart` | 字体行 → `TeakBasicComponent`（`MiuixRadioButton` 保留） |
| `lib/ui/components/app_components.dart` | `AppListItem` → `TeakBasicComponent`（侧栏/关于页/插件页共用） |
| `lib/pages/setting/widgets/slider_dialog.dart` | `MiuixSlider` → `TeakSlider`；取消/确定 → `TeakButton`（确定用 `primaryColors`） |

- 图标尺寸口径同步：上述行标题从 17sp 收到 16sp，`appRowIconSize` 三处调用
  显式传 `TeakBasicComponentDefaults.titleFontSize`，避免图标比标题大一号。

### 3.4 测试

- `test/ui/components/miuix_adoption_test.dart`：行组件断言改
  `TeakBasicComponent`（并新增 `MiuixBasicComponent` 归零断言）；
  `AppSliderDialog` 用例改断言 `TeakSlider`。
- 保留 `MiuixSlider` 直测用例与 `player_slider_test.dart`——播放器音量/
  弹幕面板仍用 `MiuixSlider`（5E 范围）。

## 四、验证

1. `dart analyze`：根工程与 `packages/teak_ui` 均 **0 issue**。
2. 无头全量：`flutter test` **462 项全部通过**。
3. `flutter build windows --debug` → `Debug\winwin.exe` 52.0s 成功。
4. `flutter build windows --release` → `Release\winwin.exe` 101.3s 成功。
5. Release 启动（PID 24428，`00:40:29` 起始会话）：`runtime.log` 仅
   `[W]` 级启动探针（StallWatchdog / PluginManager / miuixAdopt 玻璃预载
   loaded=6 error=none），无 `[E]/[F]`；`.winwin_logs.json` 无增量
   （仍是 12-17 的 2396493 字节）。

## 五、提交与回滚

- 提交：`52fcb5c`（本批代码 + 本文档 + 进度表同批）。
- 回滚：`git reset --hard f5ce8e1`（本批改动前的干净状态）。

## 六、遗留与踩坑

- **2:5:3 测量不可简化**：行尾开关/箭头 + 长标题并存时，`Row + Expanded`
  会让尾部被挤压或标题溢出；必须保留先测 start、再按 60% 上限测 end、
  余量给 center 的自定义 RenderBox。
- **`prefer_initializing_formals` 误报**：私有字段无法用命名形参初始化，
  按上游写法保留 `// ignore: prefer_initializing_formals`。
- **滑块坍缩老坑**：`CustomPaint` 无 `size` 时在宽松宽度语境为 0 宽；
  本实现只在 `hasBoundedWidth` 时显式撑满，无界语境回退 `Size.zero`
  （与原行为一致，不引入图片/无限宽崩溃）。
- **图标与标题差一号**：`appRowIconSize` 默认按 Miuix `headline1`(17) 取，
  行标题改 16 后必须显式传参，否则图标视觉上大于标题。
- **未迁移面**：其余页面仍有 `MiuixBasicComponent` 消费（消息中心列表、
  搜索历史/建议、弹幕屏蔽、字幕设置、图片查看器、直播间等），属后续
  页面批量；`MiuixTextButton` 仍广泛使用（按钮类别统一批次再收）。
- **数值项形态**：维持「点行 → 滑块弹窗」，不跟随 bdFun 的行内滑块。

## 七、总结

本批把设置页最后两处 flutter_miuix 依赖（行本体 + 滑块）内化为 teak_ui 原生
实现，且是**行为等价移植**：2:5:3 测量、minHeight 56、滑块弹簧与步进量化
全部照搬，仅把配色/字号换成 HyperOS 4 口径。设置页至此零 `MiuixBasicComponent`
/ 零 `MiuixSlider`，静态分析、462 项无头测试、Windows debug/release 双编译
与实机日志审计全部通过。
