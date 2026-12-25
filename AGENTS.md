# KpopIdol-RPG 开发规范与上下文

- 引擎：**Godot 4.7.2 (GL Compatibility, GDScript 严格类型)**，1280×720 自适应布局。
- 架构：纯声明式创意工坊 Mod（`res://mods/` + `user://mods/`，禁止任意脚本执行，命名空间 `mod_id:id`，外部资产一律走 `ModManager.load_texture_any()`）。
- 模块化：单个 `.gd` 控制在 400 行以内；禁止用 `:=` 从返回 `Variant` 的方法直接推断类型。
- 完整设计案见 `docs/kpop-rpg-gdd.md`。
- 验证命令（必须输出 `ALL SMOKE CHECKS PASSED` 且退出码 0）：
  ```powershell
  .\tools\run_smoke.cmd
  ```
