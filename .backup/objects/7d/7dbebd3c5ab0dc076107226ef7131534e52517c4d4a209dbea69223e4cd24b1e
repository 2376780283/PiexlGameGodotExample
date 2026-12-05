# IsGodotServalGame

Godot 3D 游戏项目，包含移动端摇杆、第一/第三人称相机、玩家动画、体力与姿态、交互系统和怪物 AI。项目配置声明 Godot 4.7、Mobile 渲染、Jolt Physics。

使用兼容版本的 Godot 打开根目录 `project.godot`，等待资源扫描和导入完成，再运行项目。入口为 `src/ui/main_menu/main_menu.tscn`；菜单通过全局 `scene_loader` 加载 `src/levels/main/level.tscn`。

```text
src/
  core/scene_loader/       全局异步场景加载服务及其加载界面
  actors/
    player/               玩家场景、移动与动画组件、相机、准星及专用素材
    monsters/             巡逻与搜索两套怪物 AI
  interactions/           Interactable 交互契约
  levels/main/            主关卡及场景组合
  ui/
    main_menu/            开始菜单与专用 logo
    controls/joystick/    可复用移动摇杆
    transitions/          关卡入场过渡
  debug/                  性能面板
assets/                   共享音频、字体、按钮、环境素材和场景模型
addons/                   第三方编辑器与水面插件
example/                  水面插件示例（当前主关卡实际依赖）
docs/                     架构说明与第三方历史说明
tools/                    迁移及静态检查工具
android/                  Android 构建模板
```

详细的依赖方向、文件命名与新增模块规则见 [架构说明](docs/ARCHITECTURE.md)。动画接口和手动检查步骤见 [玩家动画说明](src/actors/player/ANIMATION.md)。

原根 README 属于 Easy Menus，已连同截图和 logo 保留至 [第三方历史说明](docs/third_party/easy_menus/README.md)。根 `LICENSE` 保留原样；素材及插件使用仍应遵守各自许可。

静态校验命令（需要 Python 3）：

```sh
python3 /storage/emulated/0/IsGodotServalGame/tools/validate_project.py
```

静态校验检查资源路径、场景资源 ID 和入口；不能替代 Godot 导入、脚本解析和运行时验证。当前环境未提供 Godot 可执行文件，整理后的菜单进入关卡、移动、动画、相机、交互和怪物行为仍需在编辑器中回归。
