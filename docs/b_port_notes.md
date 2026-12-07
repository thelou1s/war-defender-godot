# B：把度量世界搬进 deepseek 版本（进度与已知差）

参考工程 `~/AIProjects/WarDefender` 全程只读；这里的每一步都只动世界层，玩法层（`game_state.gd` /
`hud.gd` / `rigs_*.gd`）零改动。开关：`WD_CXWORLD=1`。

| 段 | 内容 | 提交 |
|---|---|---|
| B1 | `CxWorld` 适配器把 `CxField` 包成 `layout` 接口（road/pads/height/pad_at/…） | `b64de01` |
| B2 | `board.gd` 走 `_build_measured()`：CxTerrain / world_soup / struct_soup / CxWater / CxGfx 材质 / CxScene 灯光；`camera_rig` 改正交、KEEP_WIDTH=48 | `c171e9c` |
| B3 | `render_stack.gd` 接参考后处理链：640×360 HDR → CxPost 泛光 → grade → 最近邻上采样；补 `CxScene.fires`；关掉旧 `PostFx` | `a2209d1` |

## 实测

- 顶点：terrain 261405 / props 382275 / struct 31824 / water 2187
- 灯光组：dir 2 + omni（beacon + 火盆）+ env 1（与 codex 的 `CxScene.build` 同源）
- 调色（ashen f1，取世界带、去掉 HUD 与黑边）：
  - 本版 `(0.254, 0.275, 0.345)` luma 0.276
  - 参考 `(0.276, 0.229, 0.262)` luma 0.241
  - ⇒ 亮度 +14%，**色相偏蓝（B +0.083 / R −0.022）**

## 已知差的定性

这条偏蓝**不是 B3 引入的**：codex 版本自己 under 同一 seed 的成图均值是 `(0.104,0.118,0.122)`（中性偏暗），
与参考的暖色差同样是它 L3 阶段未闭合的那条（报告 §E143–E225「keep/fires/spatial 分布」）。
本版的后处理链与 codex 是**同一份代码、同一组参数、同一内部分辨率**，所以 B3 的验收是"代码同源"而非"A/B 数字"。

## 待办

1. 塔/怪配色：塔仍是本项目自己的蓝灰，参考是暖棕 + 暗铁（属世界层之外，需单独一轮）
2. 性能：~680k 顶点 + bloom 链，尚未测帧率
3. `CxScene` 的 `LIGHTS.ashen.mc`（0.663,0.753,0.965 冷蓝）是否与参考 `src/29-biome.js` 一致 —— 若不一致，这是暖色缺口的一个候选单变量

## 性能（tools/perf_probe.gd，窗口 1440×822，9 s 暖机后测 6 s）

| | 顶点/图元 | draw calls | vsync 60 时 | 关 vsync |
|---|---|---|---|---|
| 度量世界（B3） | 609,360 prims | 59 | 60.0 fps | **94.9 fps / 15.2 ms** |
| 基线（原程序化棋盘） | 52,470 prims | 201 | 60.0 fps | **109.0 fps / 12.6 ms** |

- 度量世界一次性构建 **1320 ms**（terrain 261k + props 382k + struct 32k + water 2.2k 顶点）
- 结论：640×360 内部渲染 + bloom 链下，度量世界每帧只比基线多 **2.6 ms**，60 fps 有余量；
  draw call 反而从 201 降到 59（合并成 4 个 soup 网格）。
