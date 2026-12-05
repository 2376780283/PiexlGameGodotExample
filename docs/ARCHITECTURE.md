# 项目架构

## 模块与依赖

入口 `src/ui/main_menu/main_menu.tscn` 的 UID 保持不变。`project.godot` 注册 `scene_loader` 单例，指向 `src/core/scene_loader/scene_loader.tscn`。菜单调用其 `load_scene()` 接口加载主关卡。

主关卡 `src/levels/main/level.tscn` 负责组合玩家、相机、怪物、交互物、环境和过渡界面。玩家与 CameraRig 仍为兄弟节点，原有 `../Player`、`../CameraRig` 和场景内 NodePath 保持不变。

- `src/core`：跨场景服务。加载器的脚本、场景与加载界面放在一起；现有单例名称保留，避免调用端失效。
- `src/actors/player`：玩家专属功能与资源。`scripts/player.gd` 负责移动、体力、姿态、输入与交互协调；`scripts/player_animation_controller.gd` 解算并播放动画；`camera/` 管理相机；`ui/crosshair.gd` 负责准星表现。动画、模型和贴图为玩家专用，随模块存放。
- `src/actors/monsters`：`patrol_monster.gd/.tscn` 为原 monsterA，保留全局类 `Monster`；`search_monster.gd` 为原 monsterB。两者均被主关卡引用，分别保留各自状态逻辑。
- `src/interactions/interactable.gd`：保留全局类 `Interactable`、提示、交互方法和信号。
- `src/ui`：菜单、可复用摇杆与过渡表现。功能专用图片随功能存放；共享按钮图片和字体位于 `assets`。
- `src/debug`：性能仪表盘。
- `assets`：跨功能共享的音频、字体、按钮、环境材质/纹理和 SCP 模型。模型与其贴图保持同目录，保留导入文件和资源 UID。

目前保留玩家脚本内的体力、音效与交互协调逻辑。本次主要建立文件与模块边界，没有改写玩法状态、怪物算法或场景节点树。后续拆分玩家组件应以可运行的引擎回归为前提，按输入、体力、音效、交互逐项迁移，避免一次改变多个运行时契约。

## 第三方与构建内容

`addons` 保持原路径，插件可能在脚本和图标中使用固定路径。`example/boujie_water_shader` 被主关卡实例化，属于当前运行依赖，不能直接删除。若要替换，应先制作项目自己的环境场景并验证视觉效果。

原 Easy Menus README、Screenshots 和 logo 位于 `docs/third_party/easy_menus`。该说明是历史插件说明，不代表当前游戏具有完整选项或暂停菜单。根许可证和 Android 构建模板保留。

## 文件与引用规则

1. 文件和新目录使用 `snake_case`；不为改名而修改节点名、全局类名和单例名。
2. 功能专用脚本、场景与素材随模块放置；多个功能共享的素材放入 `assets`。
3. 新关卡放入 `src/levels/<level_name>`。由关卡组合角色；避免角色脚本硬编码关卡资源路径。
4. 移动资源时同时维护 `.uid`、`.import`、`res://` 引用和模型相邻纹理，优先在 Godot 文件系统面板移动。
5. `.godot` 为生成缓存，不作为项目源码维护；重新打开编辑器后由 Godot 扫描和导入。

## 迁移与验证

本轮移动 243 个文件并更新 116 个文本文件的资源引用，保留用户现有配置和场景内容。修改前文件与 `manifest.json` 位于 `.backup/architecture_20261204_185441/`，其中有旧到新路径映射和原始 SHA-256。备份恢复只应按清单在确认后进行，避免覆盖之后的编辑。

`tools/reorganize_project.py` 是本次一次性迁移记录，不应用于已整理的工程；重复运行会拒绝执行。`tools/validate_project.py` 可重复执行，检查项目资源引用、入口、外部/内部资源 ID，并报告遗留导入元数据问题。

已修复水面示例中两处 `roughness/src_normal` 中的 `ck_water_shader` 遗留路径。还有三份原有 `.import` 指向缺失源文件：插件的 `Ocean_Avatar.svg`、`another_avatar.png`，以及玩家模型 `MineZzh.glb`；未发现当前场景引用这些缺失源文件。没有凭空替换素材，校验工具将它们列为警告。

当前终端无 Godot 可执行文件。静态检查不能证明脚本编译、导入结果和运行行为；需要在编辑器中验证菜单进入关卡、摇杆与跳跃、姿态及动画、相机切换、交互提示、怪物追踪、过渡与音效。

本轮静态校验结果：430 个文件、647 条资源引用、207 个 UID，0 个错误、3 个上述遗留导入警告。迁移核查覆盖 243 个目标路径；309 个无需改写的文件 SHA-256 保持一致，9 个场景的节点声明及场景头部与备份一致。`.backup/.gdignore` 阻止 Godot 扫描备份中的重复资源。

复核迁移完整性（后续有意修改原文件后，哈希差异需要人工判断）：

```sh
python3 /storage/emulated/0/IsGodotServalGame/tools/validate_project.py --migration /storage/emulated/0/IsGodotServalGame/.backup/architecture_20261204_185441/manifest.json
```
