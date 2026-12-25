# KpopIdol-RPG 角色、12 位外部交互 NPC 与 10 张 2.5D 场景总表（v0.4 定稿）

> **唯一真相文档（SSOT · 3 / 3）**：本表记录当前 v0.4 已全部落地并完成无白边抠图导入的 **4 名主角团成员 + 12 名外部交互 NPC/宿敌 + 10 张 2.5D 暖色赛璐璐场景**。
> - 核心数值与规则见 [kpop-rpg-gdd.md](kpop-rpg-gdd.md)
> - UI/UX 交互、2.5D 镜头与 `WalkPoly` 规范见 [ui-ux-spec.md](ui-ux-spec.md)

---

## 1. 对标 P5R 的角色与场景资产总配比（全部 `[DONE]`）

| 资产类别 | 数量 | 落地规格与路径 |
| :--- | :---: | :--- |
| **首发核心女团成员** | 4 人 × 2 档 = **8 张 PNG** | `assets/portraits/m0..m3.png`（4.3 头身长腿全身立绘，4 人全独立自然站姿）+ `assets/chibi/m0..m3.png`（2.8 头身场景 Q 版） |
| **长期可交互外部 NPC**（5 行业 + 3 据点老板） | 8 人 × 2 档 = **16 张 PNG** | `assets/npcs/portraits/<id>.png`（4.3 头身对话立绘）+ `assets/npcs/chibi/<id>.png`（2.8 头身场景 Q 版） |
| **宿敌 CEO 与 Q2~Q4 竞品代表** | **4 张 PNG** | `assets/npcs/portraits/rival_*.png`（4.3 头身对峙立绘，用于 D-DAY VS 仪式与打歌页） |
| **2.5D 暖色赛璐璐场景**（据点/舞台/通勤过场） | **10 张 JPG** | `assets/bg/*.jpg`（16:9，统一对齐 2.8 头身家具比例，全部无落地大镜子） |

> 所有透明角色 PNG 均通过 [cutout_anime.py](../tools/cutout_anime.py)（`isnet-anime.onnx` + 前景 RGB 去边污染）处理并在纯黑底验收，零白边、零臂弯死角。

---

## 2. 首发 4 人核心女团资产清单（`[DONE]`）

| ID | 姓名与定位 | 全身对话立绘（4.3 头身） | 场景 Q 版（2.8 头身） |
| :--- | :--- | :--- | :--- |
| `kpop_base:m0_captain` | 林叙允（队长 · 玩家） | `assets/portraits/m0.png` | `assets/chibi/m0.png` |
| `kpop_base:m1_vocal` | 韩知夏（大主唱） | `assets/portraits/m1.png` | `assets/chibi/m1.png` |
| `kpop_base:m2_dancer` | 姜世莉（主舞 / Rap） | `assets/portraits/m2.png` | `assets/chibi/m2.png` |
| `kpop_base:m3_visual` | 宫崎南（门面 · Mina 型） | `assets/portraits/m3.png` | `assets/chibi/m3.png` |

---

## 3. 12 位外部交互 NPC 与宿敌清单（`[DONE]`）

### A. 核心行业合作方（5 位 · 手机赴约 + 人脉录 + 对应场景过场）
1. **`npc_composer` · 鬼才作曲人 · 闵PD**（`min_transport: 0` · 弘大地下作曲室）
   - 职能：Rank 2 解锁【暗黑 Trap】，Rank 3 解锁【电子 Hyperpop】，掉落蓄力/逆袭策略卡。
   - 资产：`assets/npcs/portraits/npc_composer.png` + `assets/npcs/chibi/npc_composer.png`
2. **`npc_fansite` · 四季站姐 · 糖霜**（`min_transport: 0` · 弘大应援点）
   - 职能：第 2 幕加开签售会时每级好感额外 `+100` 粉丝宣发分，掉落预售与投票策略卡。
   - 资产：`assets/npcs/portraits/npc_fansite.png` + `assets/npcs/chibi/npc_fansite.png`
3. **`npc_tv_pd` · 三大台 PD · 崔局长**（`min_transport: 1` · 汝矣岛电视台）
   - 职能：二手保姆车解锁；每级永久提供 `+150` 粉丝宣发分，掉落综艺/直拍小卡。
   - 资产：`assets/npcs/portraits/npc_tv_pd.png` + `assets/npcs/chibi/npc_tv_pd.png`
4. **`npc_paparazzi` · D 社狗仔 · K 线人**（`min_transport: 1` · 江南情报网）
   - 职能：二手保姆车解锁；预警舆论危机、掉落撤热搜救火牌与逆风黑料卡。
   - 资产：`assets/npcs/portraits/npc_paparazzi.png` + `assets/npcs/chibi/npc_paparazzi.png`
5. **`npc_editor` · 时尚主编 · 维维安**（`min_transport: 2` · 清潭洞时尚总部）
   - 职能：顶配保姆车解锁；Rank 2 解锁【静谧高奢】概念，提升外务与杂志收益。
   - 资产：`assets/npcs/portraits/npc_editor.png` + `assets/npcs/chibi/npc_editor.png`

### B. 日常据点与消遣场景老板（3 位 · 常驻/固定据点交互）
6. **`npc_landlord` · 地下室大楼房东 · 朴大叔**（首尔外出 · 物业与车行）
   - 职能：已移出队长办公室，常驻「首尔外出 ➔ 物业与车行」，空白期 0 AP 办理工作室扩建施工与保姆车升级。
   - 资产：`assets/npcs/portraits/npc_landlord.png` + `assets/npcs/chibi/npc_landlord.png`
7. **`npc_bbq_owner` · 弘大深夜烤肉店老板娘 · 顺伊姨母**（首尔外出 · 烤肉店）
   - 职能：深夜烤肉团建接待（全员疲劳 `-30`、信任 `+10/+15`、每日首回 `+1 AP`）。
   - 资产：`assets/npcs/portraits/npc_bbq_owner.png` + `assets/npcs/chibi/npc_bbq_owner.png`
8. **`npc_cafe_barista` · 声乐解压咖啡店老板 · 陆哥**（首尔外出 · 手冲咖啡馆）
   - 职能：低成本护嗓特调接待（`₩6,000`，全员疲劳 `-20`、信任 `+5`、最低唱功队友 `Vocal +4`）。
   - 资产：`assets/npcs/portraits/npc_cafe_barista.png` + `assets/npcs/chibi/npc_cafe_barista.png`

### C. 敌对企业 CEO 与 Q2~Q4 竞品女团宿敌（4 位 · D-DAY VS 与打歌宿敌位）
9. **`rival_ceo_b` · B 社冷血娱乐 CEO · 权代表**（Q1 行业资本封锁线 & B 社幕后 Boss）— `assets/npcs/portraits/rival_ceo_b.png`
10. **`rival_q2_ace` · SOLARIS C 位 · 车瑞妍**（Q2 律动娱乐夏日热曲宿敌）— `assets/npcs/portraits/rival_q2_ace.png`
11. **`rival_q3_ace` · APEX-G 队长 · 尹智秀**（Q3 星冕娱乐全能实力派宿敌）— `assets/npcs/portraits/rival_q3_ace.png`
12. **`rival_q4_queen` · CROWN 时代女帝 · 姜慧仁**（Q4 黑曜娱乐年末大赏终极宿敌）— `assets/npcs/portraits/rival_q4_queen.png`

---

## 4. 10 张 2.5D 暖色赛璐璐场景清单（`[DONE]` · 16:9）

### 核心常驻据点（2 张）
1. `assets/bg/office.jpg` — **队长办公室**（老板工作台界面氛围底图，无 Q 版小人与房东，直操作立项/新歌看板/商演派单/卡册）
2. `assets/bg/practice.jpg` — **成员练习室**（唯一活态 2.5D `KpopRoomStage` 与 `WalkPoly` 舞台；无镜暖米色实墙 + 动态团名壁字，空白期练课、制作期给新歌灌分）

### 演出与首尔外勤场景（5 张 · 全部无落地大镜子）
3. `assets/bg/stage.jpg` — **韩国音乐打歌节目霓虹直播舞台**（D-DAY 出征仪式 + 第 1 幕 `ON AIR` 演出 + 第 2/3 幕打歌横幅）
4. `assets/bg/broadcast_hall.jpg` — **汝矣岛电视台后台待机室**（第 1 幕 D-1 选歌定 C 背景 + 崔局长赴约场景）
5. `assets/bg/hongdae_street.jpg` — **弘大街头夜景**（首尔外出总览 + 短视频营业 + 手冲咖啡馆与弘大 NPC 赴约）
6. `assets/bg/bbq_shop.jpg` — **弘大深夜烤肉店室内**（顺伊姨母烤肉团建过场背景）
7. `assets/bg/cheongdam_lounge.jpg` — **清潭洞高奢时尚摄影棚 / 沙龙**（顶配保姆车单人通告 + 时尚主编维维安赴约）

### P5 式交通通勤轻过场（3 张 · 非独立房间，外出行动自动插播 ~1.0 秒）
8. `assets/bg/transport_subway.jpg` — **首尔 2 号线深夜地铁车厢**（已修正为地道 P5 侧壁狭长车厢透视，初期 4 AP，通勤无回血）
9. `assets/bg/transport_used_van.jpg` — **二手九座保姆车内景**（Q1 后 5 AP，每日首次外出播放车内打盹 `Zzz...` 轻过场，全员疲劳 `-3`）
10. `assets/bg/transport_luxury_van.jpg` — **顶配星空保姆车内景**（Q2 后 6 AP，每日首次外出播放航空座椅深度补觉 `Zzz...` 轻过场，全员疲劳 `-6`）
