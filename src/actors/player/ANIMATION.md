# 玩家动画组件

`AnimationController` 节点的脚本是 `scripts/player_animation_controller.gd`。玩家在 `move_and_slide()` 后调用：

```gdscript
animation_controller.update_locomotion(
    is_on_floor(), get_real_velocity(), is_crouching, is_sneaking,
    is_running and not is_exhausted
)
```

组件只决定动画，不处理输入、体力、碰撞或移动。`current_state` 表示目标状态；实际播放/混合进度可在 AnimationTree 中查看。状态变化通过 `state_changed(previous_state, next_state)` 信号通知。

优先级：空中 > 下蹲 > 潜行 > 站立走跑。移动判定使用实际水平速度，起步阈值默认为 0.15，停步阈值为 0.08，可在 Inspector 调整。顶墙时没有实际位移会回到待机。

| 状态 | 动画片段 |
| --- | --- |
| idle | idle |
| walk | walk |
| run | run |
| crouch_idle / sneak_idle | sneaking |
| crouch_walk / sneak_walk | sneak |
| jump | jump |

下蹲与潜行沿用原有的共享片段。如需视觉上区别两种姿态，可在 AnimationTree 中为对应状态替换动画。空中维持 jump；原有 fly 和 attack 节点保留，但不自动触发，当前未实现飞行或攻击行为。

状态图只有 Start → idle 自动启动。八个移动状态两两直接连接，地面切换混合为 0.15 秒，涉及跳跃为 0.08 秒，不等待片段播放结束。原先的 idie、attact、duck、w_duck、shift、w_shift 已改为语义明确的名称。

手动回归检查：

1. 静止出生后保持 idle；走动、松开摇杆后平滑回待机。
2. 持续顶墙停止移动动画，沿墙移动仍播放走/跑。
3. 行走、跑步、下蹲、潜行之间快速切换，不经过无关姿态。
4. 从站立、走路、跑步、潜行跳起，再落地到不同姿态；低矮通道中保持碰撞允许的姿态。
5. 体力耗尽后使用走路动画；下蹲或潜行时同时按跑步仍使用对应姿态动画。
6. 跳起或走下平台后落地播放一次落地音效。

当前修改环境无 Godot 可执行文件；静态校验不能替代引擎内的播放和混合效果验证。
