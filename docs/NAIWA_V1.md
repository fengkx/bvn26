# 奶蛙角色包与招式配置

[奶蛙源文件](../examples/naiwa/)包括 [fighter.json](../examples/naiwa/fighter.json)、身体图集、特效图、立绘和配音。网页自带的[示例包](../godot/mods/builtin/naiwa.bvnchar)与从本机导入的角色都走 v3 解码器。制作自己的角色请看[通用指南](CHARACTER_MODS.md)。

## 先试玩奶蛙

网页版在「角色 Mod」勾选奶蛙，点「应用」后从主菜单选择本地模式。桌面原生版进入本地模式的选人画面，点击「+ 导入 .bvnchar」导入示例包。已加载的角色在选人画面右上角的「MOD」一行，从右往左排列。用方向键移到对应头像，按原来的确认键（默认 P1 为 J，P2 为数字小键盘 1），按模式提示继续。

| 默认 P1 输入 | 示范动作 | 模板标签 | 主要攻击键 |
| --- | --- | --- | --- |
| 按住 J | 肚皮四连击 | 砍1、砍2、砍3、砍4 | k1、k2 |
| 空中 J | 空中重击 | 跳砍 | tk |
| 空中 U | 肚皮飞扑 | 跳招 | tz |
| O | 呼叫援助 | 招换 | 已选援助 |
| 下 + J | 贴地滑 | 砍技1、砍技12 | kj1 |
| 上 + J | 蛙弹起飞 | 砍技2 | kj21、kj2 |
| U | 一赞擒拿 | 招1 | grip、throw |
| 上 + U | 捧腹大笑 | 招3 | zh3、zh32 |
| 下 + U | 惊鸿一瞥 | 招2 | zh2 |
| I | 仰天狂笑 | 必杀、必杀1 | bs1、bs3、bs |
| 上 + I | 死亡凝视 | 上必杀 | sbs、sbs2 |
| 下 + I | 天降奶蛙 | 超必杀、超必杀2 | cbs |

上 + U 会弯腰蓄力，仰头大笑，第一段挑起，第二段击飞。按键和动作切换由内置控制器处理。金色声波只在前方的有效区域内产生伤害。短笑和长笑分别截自[奶蛙桌宠项目](https://github.com/yugh6/Naiwa)的《原版笑声.wav》。对外分发前请核对音频授权。

### 从动作判断范围

下表按动作开始后的实际播放帧计时，从 0 开始，每秒 30 帧。奶蛙的普通连击、上下 J、地面 U 系列和空中 U 会跳过部分起手姿势。擒拿和下 U 也缩短了收招。以下距离以奶蛙脚下为原点，顺着朝向计算。地面两端的标记提示水平范围，命中仍需与对手的受击框相交。角色身体中心在范围外时，伸进来的手脚也可能被打到。

| 输入 | 起手与生效 | 躲避方法 |
| --- | --- | --- |
| U | 竖拇指、张手、抓住、拉回、甩出。第 4–11 帧检查随手掌前移的 50 × 39 区域，最远到 112。抓中伤害 24，第 21 帧甩出追加 88 | 后撤到指尖以外，或越过手掌。防住和挥空都不会追加甩投 |
| 下 U | 惊鸿一瞥。头转开后眼珠突然回看，第 6–9 帧打前方 14–180、高度 27–52 的区域，伤害 105 | 后撤或提前跳过视线 |
| 上 I | 死亡凝视。先转头蓄势，眼珠回看后沿前方 14–308、高度 29–49 的窄带连续命中，末段水平击退 | 观察地面端点，拉远、绕后或跳过该高度 |
| 下 I | 天降奶蛙。18 只奶蛙分四层翻滚下落。前排落地时判定前方 21–133、高度 0–60 的区域，单次基础伤害 460 | 蓄力阶段走出落点，或跳过地面冲击 |

[侧眼动作](../examples/naiwa/glance.png)依次显示朝前、正脸、转头和斜眼，神态参考[惊鸿一瞥](https://naiwahub.com/zh/memes/ghn-naiwa-universe-e220304e1312)。下 U 在判定有效时从瞳孔闪出绿色激光，光晕覆盖判定高度，光束止于最远攻击距离。上 I 保留角标和地面标记。只有命中后才在对手身上显示闪光和惊叹号。

[身体动作](../examples/naiwa/brace.png)依次为站立、后仰、前倾和屈膝，按同一脚底高度绘制，遮住远侧肩膀的连接处。[巨手](../examples/naiwa/hand.png)按掌心定位。调手型时同时检查 [手腕锚点](../examples/naiwa/fighter.json) 和 [抓取区域](../godot/mods/grab.gd)。

### 独立配音和必杀

配置 `"mute_template": true` 后，奶蛙会关闭模板主时间轴、嵌套片段和控制器请求的角色声音，使用[配音表](../examples/naiwa/fighter.json)。每个角色有独立声道，表中的帧号从当前动作的第 0 帧开始。对手、援助、场景音乐和公共命中音效仍由游戏播放。

三句梗音取自 [NaiWaChatPet 社区桌宠的录音目录](https://github.com/SbongeBobybl/NaiWaChatPet/tree/008eb12636f517aedecee6f1a1fc773c2f0df6c4/Source/NaiWaChatPet/source/cmd/codexpet/audio/user)，保留原始 22050 Hz 单声道 16 位 PCM 数据，只添加 WAV 容器。请在公开发布前核对[项目声明](https://github.com/SbongeBobybl/NaiWaChatPet/blob/008eb12636f517aedecee6f1a1fc773c2f0df6c4/NOTICE.md)及素材授权。

| 原文件 | 听感 | 触发 |
| --- | --- | --- |
| fan.pcm | 嘎嘎滴辣虾 | 开场、下 U |
| power.pcm | 花蝶扇 | 上 J、I 起手、上 I 出招 |
| roll.pcm | 吼啦，刚把得 | U、上 I 起手 |

[必杀与特效](../godot/mods/move_effects.gd)使用角色本地坐标，随朝向翻转。下 I 保留原版按键、耗气和必杀横幅。起手播放短笑，第 80 帧切入长笑和下落段，跳过模板的两次瞬移和空中连击。下落段第 28 帧前排触地，第 36 帧回到站立。远景翻滚只作预告，不独立结算伤害。[八帧空翻图集](../examples/naiwa/tumble.png)参考了[奶蛙空中翻滚大笑](https://raw.githubusercontent.com/lin-alg/NaiLoong/ab974a47c2a5e731a22ff9f5a7f23f60e62c3fd9/assets/memes/naiwa_0017.gif)的捧腹、前翻和扑脸动作。调整模板版本时要复核这两个切换点和有效攻击帧。

### 原版出招与立绘规则

[控制器](../godot/generated/fighters/minren/player_controller/controller.gd)负责判断按键，角色包只接收已经选好的动作。要做新招式，请替换已有动作位，保留原来的方向键规则、空中条件和耗气。不要在游戏主循环添加专属按键。

普通招式、空中技、援助均无立绘。仅在[原版战斗表](../godot/generated/fighters/minren/combat.json)的 super_events 请求 face_label 时，[横幅](../godot/mods/super_banner.gd)替换原有 face 节点中的图像。位置、镜像和持续时间由原时间轴管理。[立绘映射表](../examples/naiwa/fighter.json)从[必杀图集](../examples/naiwa/supers.png)读取左上格用于 I。下 I 使用[天降奶蛙](../examples/naiwa/sky.png)。上 I 使用[回望特写](../examples/naiwa/stare.png)。

[命中特效](../godot/mods/mod_impact.gd)在攻击结算后出现。侧眼技命中时，对手头边出现惊讶符号。天降奶蛙命中时地面展开冲击。防御、援助和对手的攻击沿用原有反馈。

## 调整后试玩

复制整个源目录，改动配置后执行以下命令。要同时比较两个版本，先把副本的 id 和 name 换成新值。保留原 ID 时，网页版会在这次会话中用本地包替换随游戏提供的版本，移除本地包即可恢复。

~~~sh
cp -R examples/naiwa my-fighter
python3 skills/bvn-character/scripts/character.py check my-fighter
python3 skills/bvn-character/scripts/character.py pack my-fighter my-fighter.bvnchar
~~~

- 下 U 的源帧窗口为 `[11, 15)`。`moves.招2.skip` 中的 `[3, 8]` 跳过 5 帧，因此实际播放第 6 帧开始有效。改 `hits.zh2.box` 的宽和高会同时改变命中区域和激光光晕。
- U 的 `grab` 控制抓取时段、移动距离、拉回位置、两段伤害和击飞力度。删除 `tether` 后仍可抓取，身体改用常规图集。
- 下 I 的 `transition` 和 `shower` 分别控制动作跳转和下落演出。变更落地时刻时一起核对模板的有效帧。

## 仓库验证

~~~sh
python3 tools/pack_character.py examples/naiwa godot/mods/builtin/naiwa.bvnchar
python3 -m unittest discover -s tools/tests -p test_character_pack.py
godot --headless --path godot -s res://tests/character_mod_smoke.gd
~~~

回归测试会比较重新打包的结果，并检查不同角色包的帧序、配音和判定是否独立。成功标志为 CHARACTER_MOD_SMOKE_OK，日志中也不应有脚本错误。
