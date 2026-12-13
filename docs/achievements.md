# 安全出口

对局中，小猫从外门走出并掉到楼层地板下方（角色中心低于 y = -2 且正在下落）时，解锁“安全出口”。

掉落时先将当前场景音效静音 0.5 秒，再从原录音第 17.8 秒开始播放莫扎特《Lacrimosa》，0.35 秒后显示成就。音乐以 -8 dB 播放一次。播放期间，大小不同的半透明小猫从画面四周飘过，跟随当前摄像机。曲终时小猫消失，场景音效恢复，对局进入失败结算。点击“返回猫窝”回到猫窝。

暂停游戏时，播放计时、音乐和小猫的移动一起暂停。提前返回猫窝、结算、切换场景、传送或失去操作权时，取消本次演出，移除飘动的小猫，恢复场景音效，已播放的音乐在 0.8 秒内淡出。

右下角显示 Steam 风格的深色横条、左侧方形黑底荧光绿奔跑出门图标、右侧两行标题与说明：“安全出口”“找到了一条意想不到的出路。”。背景带低对比度纹样。卡片滑入后停留 7 秒再收起；基础尺寸为 448 × 126，图标为 88 × 88；根据窗口尺寸调整字号与布局，所有控件透传鼠标，不影响游戏操作。全局 CanvasLayer 保证切场景、暂停时也能完成通知。

解锁保存到 user://achievements.cfg，重启游戏保留。首次解锁写入记录并发出 achievement_unlocked 信号；已经解锁的玩家每局第一次真实掉落仍显示提示。同一局持续下落不会重启动画，提示收起后也不会再次打开。开始下一局时重置本局提示标记，保留永久成就记录。

传送中、抓捕、答题、躲藏、结算和对局开始前均不触发。

实现：
- scripts/systems/achievements.gd：本地记录与成就提示。
- scripts/systems/safe_exit_music.gd：延迟播放、音效静音与恢复、离场淡出及曲终失败结算。
- scripts/systems/safe_exit_cats.gd 和 safe_exit_cat.gdshader：复用 CatVisual 模型，控制飘动轨迹和半透明渐变效果。
- assets/audio/lacrimosa_karajan_1960.ogg：卡拉扬 / 维也纳爱乐 / 维也纳歌唱协会 1960 年《Lacrimosa》录音，来源及权利说明见同目录 .CREDITS.md。
- scripts/systems/prototype_level.gd：对局内掉落检测与每局提示标记。
- assets/ui/achievement_safe_exit.svg：黑底荧光绿奔跑出门矢量图标，人物使用连续填充轮廓，腿根没有描边拼接缝。
- assets/ui/achievement_toast_pattern.svg：通知背景纹样。

验证：
```powershell
Godot --headless --path . --script res://tests/safe_exit_achievement.gd --quit-after 3600
```

测试实际打开外门、用移动按键走出、自由落体，检查半秒静音、音乐播放片段、弹窗延迟、返回淡出、延迟取消、触发、误触发条件、重复掉落、保存后重新加载、已有成就的下一局提示、场景切换与暂停。使用独立临时存档，保留玩家实际记录。
