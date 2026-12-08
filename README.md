# 守卫光之城 · WarDefender (Godot 复刻版)

把 `~/AIProjects/WarDefender`（网页版 3D 塔防《守卫光之城》）用 **Godot 4.7（GDScript）** 完整复刻：
浮空棋盘、程序化地形/道路/台座、低多边形塔与怪物、五套生态、波次与压力系统、AI 托管指挥官、中文 HUD、击败/转场流程。

全部模型都由代码在运行时用顶点色三角面拼出来，仓库里没有外部美术资源（只有中文字体与一首 BGM）。

![建造阶段](docs/shot_build.png)

## 界面（对照原作 72-ui.js 复刻）

原作 HUD 是一套 canvas 像素面板，这里用 `Control._draw()` 按同一套几何重画：棕色描边 + 深色底 + 顶部高光条，琥珀色标题、暗色说明文字。

- **左上**：🔥 生命 / ◈ 金币 / ☠ 击杀（生命受伤时描边转红、金币不足闪红）
- **上中**：波次面板「第 N 波 / 下一波 X」，底部有倒计时进度条；准备阶段点它**提前召唤**
- **右上**：「AI 指挥 / 点一座塔接管」与「你指挥 / 点击台座放下塔」，点击切换托管
- **左下**：暂停、倍速（1×/2×/3×）、静音；**右下**：缩放 −/+
- **台座上下文菜单**（贴着台座弹在 3D 里）：空台座 → 4 张塔卡（图标 + 造价 + 热键 1-4）+ 名称与说明；已有塔 → 名称、★★★ 等级、当前/下一级数值、升级与出售（带返还金额）
- **横幅 / 提示**：波次播报、生态名、金币不足、完美防守，都是同一套像素面板
- **怪物血条**：受伤的怪头顶 2D 血条，首领额外显示名字
- **开场标题卡**「守卫光之城 · 生态名 · 第 N 层」，7 秒后淡出，第 16 秒后操作提示也淡出
- **失败界面**：暗场 + 余烬色边框面板「防线失守」+ 重开按钮

![台座菜单](docs/shot_menu.png)


## 运行

```bash
godot --path .                 # 或：/opt/homebrew/bin/godot --path .
```

主场景 `scenes/main.tscn` → `src/main.gd`。窗口 1440×900（canvas_items 拉伸，可任意缩放）。

## 操作

| 输入 | 作用 |
| --- | --- |
| 点石台座 | 弹出建造菜单（贴着台座） |
| 点菜单里的塔卡 / `1` `2` `3` `4` | 直接在该台座建造（弓箭塔 / 轰击炮 / 风暴尖塔 / 守卫哨站） |
| 再点一次空台座 | 用上次选的塔种快速建造 |
| 点已建的塔 | 弹出信息面板：等级、当前/下一级数值、升级、出售 |
| `U` / 面板「升级」 | 升级（三级，外观与数值都变） |
| `X` / 面板「出售」 | 出售，返还 60% 已投入金币 |
| `空格` | 暂停 |
| `1×` `2×` `3×` 按钮 | 战斗倍速 |
| `TAB` / 面板「托管」 | 开关 AI 指挥官（默认开） |
| 滚轮 | 缩放（28–72），右键拖动平移 |
| `M` | 静音 |
| `R` | 重开一局 |

## 玩法系统

- **塔**（`src/towers_data.gd` + `src/rigs_towers.gd` / `src/tower_view.gd`）
  - 弓箭塔：单体·对空，带提前量射击
  - 轰击炮：抛物线炮弹 + 范围溅射（近身有最小射程盲区）
  - 风暴尖塔：闪电连锁（每跳衰减）+ 减速
  - 守卫哨站：生成枪兵在路上拦截，按等级补兵
  - 每座塔都有 `build` 动画（零件依次落位、`ease_out_back` 弹入），目标朝向阻尼跟随
- **怪物**（`src/monsters_data.gd` 27 种 + `src/rigs_monsters.gd` 骨架）
  - 人形/四足/史莱姆/蝙蝠/蜘蛛/蟾蜍/幽魂/鬼火八套骨架，按 `top` 值等比缩放
  - 飞行、跳跃、分裂（史莱姆 / 木乃伊 / 蛛巢）、自爆、隐身、护甲、再生、光环加速、召唤、跺地晕塔、狂暴
  - 6 个首领（骨巨像 / 食人魔 / 霜巨人 / 蛛后 / 熔岩巨像 / 地底之王），每 5 波一个，顶部有血条
- **波次与压力**（`src/game_state.gd`）
  - 预算 `(44 + 34·(k-1)) · 生态 · 压力`，血量随波次与生态层数增长，第 5 波首领
  - 结算：无漏怪压力 ×1.17，漏 ≥6 压力 ×0.8；金币 `24 + 9k + 10·层`
  - 五波打完 → 棋盘下沉（crumble）→ 新生态升起（rise）→ 层数 +1，生命回满、补金币
- **AI 指挥官**：每 0.5s 打分（覆盖 / 需求 / 协同），维持 0.36 / 0.22 / 0.20 / 0.22 的塔型配比，会自动升级
- **生态**（`src/biomes.gd`）：灰烬隘口 / 霜落原 / 腐泥沼泽 / 余烬裂谷 / 暮色台地，各自调色板、雾、光照、地形浮雕、植被、天气粒子、怪物权重
- **植被与景物**（对照原作 `32-props.js` / `33-flora.js` 重写）：
  - 树木：`tree` 递归裸枝（depth 0→4，子枝长 ×0.55-0.8、半径 ×0.58，细枝带风权重）、`charred` 同骨架 + 深色树皮与枝梢余烬、`pine` 按 `round(4+h*0.55)` 分层（压扁、±0.07rad 歪斜、`vnoise` 轮廓凹凸、底暗顶亮）、`willow` 4 段折线树干 + 5 个枝端各 2 个压扁冠 + 每冠 7 条双面垂叶 + 4 条根、`palm` 4 段 + 6 片叶
  - 地被：`log` 倒木（含年轮封口与断枝）、`reeds` 芦苇（两段式 + 45% 结穗，带风）、`lily` 睡莲（浮叶 + 30% 花）、`shroom` 蘑菇（发光菌盖，走 teal 自发光层）、`cactus` 仙人掌（可长 0-3 条手臂 + 40% 开花）、`drift` 雪堆、`crystal` 冰晶簇（双锥）、`basalt` 玄武岩柱群（六边形柱 + 亮顶）、`spire` 尖岩柱（叠球递减）、`vent` 喷气口（石环 + 熔岩口 + 点光）、`jar` 陶罐（颈腹口三节，常成组摆放）、`icicles` 冰锥
  - 摆放按 `BIOME_DRESS`：灰烬 3 倒木；霜落 28 雪堆 + 2 倒木 + 5 冰晶 + 水边冰晶；腐泥 46 丛路边芦苇 + 每水塘 9 芦苇 / 4 睡莲 + 16 蘑菇 + 5 倒木；余烬 9 柱群 + 6 尖岩 + 4 喷气口（带闪烁点光）；台地 11 仙人掌 + 6 尖岩 + 水边芦苇 + 台座旁成组陶罐
- **风**（`WIND_SHADER`）：每顶点风权重烘进 UV2.x，顶点着色器用 `TIME*1.6 + x*0.9 + z*0.7` 三个频率的正弦做 x/z/y 位移，强度取生态 `wind` 字段 —— 树冠、细枝、芦苇、草丛都会摆，建筑和地形不动
- **表现层**：`src/render_stack.gd` + `src/post_fx.gd`（3D 低分辨率渲染 → 28 级 Bayer8 抖动调色 → 最近邻放大 + 边缘 AA + 颗粒，HUD 独立全分辨率）、`src/fx.gd`（火花/烟尘/扩散环/飘字/箭矢/炮弹/闪电）、`src/audio_synth.gd`（运行时合成音效 + 循环 BGM）

![战斗中](docs/shot_wave.png)
![首领](docs/shot_boss.png)
![第二生态](docs/shot_biome.png)

## 目录结构

```
project.godot            自动加载 G(game_state) / AU(audio_synth)
scenes/main.tscn         唯一场景：Main(Node3D) → src/main.gd
src/
  main.gd                组装世界、输入、相机、HUD
  game_state.gd          全局状态机：波次、怪物、塔、AI、结算（自动加载 G）
  layout.gd              程序化道路 / 台座 / 溪流 / 高度场
  board.gd               地形网格、悬崖、道具、台座、城门城墙、信标、天气
  mesh_lib.gd            顶点色几何构建器（box/cyl/sphere/cone/blade/disc/ring，sRGB 修正）
  rigs_towers.gd         四种塔的三级模型
  rigs_monsters.gd       怪物与枪兵骨架
  tower_view.gd          建塔/瞄准/动画
  monster_view.gd        走跑、攻击、受击、飞行、死亡姿态
  fx.gd                  特效池
  biomes.gd              五套生态数据
  towers_data.gd         塔数值
  monsters_data.gd       27 种怪物数值 + 波次权重
  monster.gd / tower.gd / footman.gd   运行时实体
  hud.gd                 像素面板 HUD（数值条/波次/指挥/台座菜单/横幅/血条/失败界面）
  ui_theme.gd            CJK 字体
  camera_rig.gd          等距相机（38°、跟随重心、震屏、缩放）
  render_stack.gd        低分辨率 3D 子视口 + 量化调色（移植 20-post.js）
  post_fx.gd             放大后的颗粒与轮廓 AA
  audio_synth.gd         合成音效（自动加载 AU）
  util.gd / rng.gd       数学与噪声、mulberry32 随机
tools/
  shot.gd                无头截图：godot --path . --fixed-fps 60 --script tools/shot.gd -- --frames 1400 --out /tmp/a.png
  probe.gd               时间线探针（波次/金币/生命/塔数/怪物数/漏怪），支持 --noai
  tower_shot.gd          满级四塔 + 全怪物展示图
  trans_shot.gd          强制进入转场并连拍
docs/                    截图
assets/fonts/cjk.ttc     中文字体（Hiragino Sans GB，SystemFont 在本机 Godot 上加载失败）
assets/happy1.mp3        BGM（来自原项目 media/）
```

## 技术要点 / 踩过的坑

1. **顶点色必须声明为 sRGB**：`vertex_color_is_srgb = true`，否则整体发灰发白。
2. **三角面绕序与法线**：`(c-a).cross(b-a)` 才朝向摄像机一侧；用 `(b-a).cross(c-a)` 会让整个地面只吃环境光。
3. **Node3D 的 `scale` 别用** `Node3D.scale`（旧 `Spatial` 习惯）；直接改 `transform.basis` 或 `scale` 属性。
4. **CanvasLayer 没有 `theme`**：主题要挂在 HUD 的 `Control` 上。
5. **GDScript 字典禁止重复键**：`Key "boss" was already used` 是硬错误。
6. **`FontFile.load_dynamic_font()`** 是加载 .ttc 的可用接口，`SystemFont` 在本机 4.7 上报 FreeType 错误。
7. 自动截图/探针脚本要走 `--fixed-fps`，否则无头渲染的帧率极高，游戏时间几乎不前进。

## 已知可继续打磨

- 生态转场期间 HUD 仍显示上一生态的 `第 5 / 5 波`，直到 `rise` 结束才回到 1
- 原作 HUD 用的是自制 8×8 像素字体，这里用系统 CJK 字体（Hiragino），字形更清楚但不是像素风；想完全一致可以移植 `70-pixelfont.js` 的字模
- 原作的触屏/手柄专用提示（双指缩放、手柄选塔）没有做，只保留了桌面鼠标键盘
- 远景地平线目前只有星空与雾，原版还有剪影山脉（试过两版都像悬浮碎片，已移除）

## 渲染管线（移植自 `src/20-post.js`）

原作的"像素化但立体"观感由三段组成，这里按同样顺序实现：

1. **3D 场景渲到低分辨率目标**（`src/render_stack.gd`）：`texel = max(2, sqrt(w*h/690000), min(w,h)/620)`、`ih = clamp(round(h/texel), min(h,240), 620)`、`iw = round(w*ih/h)`。1440×900 时内部为 720×450，正好 2× 放大。
2. **量化调色**（同名文件内 `GRADE_SHADER`，渲在第二个同尺寸子视口里）：`u_gain` → 暗角 `u_vig` → 饱和度 `u_sat` → 底部冷色 lift → **Bayer8×8 抖动后量化到 28 级**。原作的 `filmic()` 曲线没有复刻，改用 Godot 的 tonemap + 手动 `u_gain` 找齐亮度。
3. **最近邻放大 + 轮廓 AA + 颗粒**（`src/post_fx.gd`，全分辨率 CanvasLayer）：同一张屏幕纹理分别用 `filter_nearest` / `filter_linear` 采样，`edge > 0.05~0.15` 处按 `uAA` 混向模糊版，把像素阶梯变成一像素斜坡；再叠 0.035 颗粒。

每个生态还带自己的调色（`sat` / `expo` / `lift`）与 `lava` 标记：余烬裂谷的岩浆河用自发光材质 + 沿河 OmniLight 照亮地面，城墙与门楼上有火盆（自发光焰锥 + 暖色点光），台座边缘有一圈琥珀色发光标记。

HUD 走的是完全不同的分辨率：它是 `CanvasLayer` 下的普通 Control，按窗口尺寸绘制的矢量文字与矩形，因此文字始终锐利——和原作"3D 像素化 + HUD 全分辨率"的混合观感一致。

![战斗](docs/shot_wave.png)

## 运行模式（默认 = 度量世界）

游戏**默认就用度量工程那套世界**（参考口径的地形/道具/城墙/灯光/后处理），
在 Godot 里直接「运行」即可，不需要任何环境变量。

| 想要 | 做法 |
|---|---|
| 度量世界（默认） | 直接运行，或 `godot --path .` |
| 旧的程序化棋盘（回退） | `godot --path . -- --procedural`，或 `WD_CXWORLD=0` |
| 显式打开 | `godot --path . -- --cxworld` |

开关在 `src/cx_mode.gd::CxMode.measured()`；棋盘 seed 由 `CxMode.board_seed(level)` 给出
（固定 1234 = 参考帧录制用的 seed，`CxField.build` 自己会 `*9176+11`）。

注意：`class_name CxMode` 新增后需要刷新类索引 ——
`godot --headless --editor --quit`，否则运行时报 `Identifier "CxMode" not declared`。
