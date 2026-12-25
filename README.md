# KpopIdol-RPG（K-POP 女团演艺人生 RPG）

基于 **Godot 4.7.2（GDScript）** 构建的 4 人草根女团演艺生涯策略养成 RPG，原生采用**纯声明式 JSON + 静态素材（PNG/JPG）创意工坊扩展架构**。

## 当前版本基线（v0.4）
- **核心架构**：
  - `ModManager`（双目录 Mod 加载 + 免导入外部图片加载）
  - `KpopRunState`（统一粉丝指标 + 红黄绿 3 档个人疲劳/信任 + 自动触发「团魂共鸣 +400」+ P5 回归周历）
  - `KpopPrepRules` / `KpopComebackRules`（Q1~Q4 完整循环、三幕打歌剧场、纯整数加法计分、全开麦安可验票、季末座驾与每季限 1 间扩建锁档、11 种结局）
- **2.5D 独立世界空间舞台与镜头调度**：
  - `KpopRoomStage`（独立 `Node2D` 世界空间 + `Camera2D` 聚焦推拉导演 + 像素级 1 点透视梯形 `WalkPoly` + 近大远小景深缩放 + `Y-Sort` + `F3` 实时调试线框）
  - 无框自由剪影拟物底栏 `KpopDockBar`（外出图标随座驾进化、扩建功能间动态长出图标、右下角可掏出智能手机）
  - P5 式交通通勤轻过场（首尔 2 号线地铁 → 二手九座保姆车 → 顶配星空保姆车，含车上打瞌睡微回血）
- **全套声明式资产（`mods/kpop_base/`）**：
  - 4 位首发核心成员双比例透明立绘（4.3 头身独立站姿全身立绘 + 2.8 头身场景 Q 版）
  - 12 位对标 P5 的外部交互 NPC 与 Q1~Q4 宿敌（5 行业合作方 + 3 据点老板 + 4 宿敌 CEO/女团代表）
  - 10 张 2.5D 房间、活动据点、直播舞台与交通工具内景

## 核心文档（唯一真相源 · 仅维护以下 3 份）
- 核心玩法与数值规范：[docs/kpop-rpg-gdd.md](docs/kpop-rpg-gdd.md)
- UI/UX 交互、2.5D 镜头与实机定稿图：[docs/ui-ux-spec.md](docs/ui-ux-spec.md)
- 角色、12 位外部交互 NPC 与 10 张场景清单：[docs/kpop-p5-npc-scene-bible.md](docs/kpop-p5-npc-scene-bible.md)

## 开发与验证
- 无白边二次元自动抠图脚本：`tools/cutout_anime.py`（首次运行自动下载 `isnet-anime.onnx` 至本地 `tools/models/`，已忽略不入库）
- Headless 全链路自动化烟雾验证：
  ```powershell
  .\tools\run_smoke.cmd
  ```
