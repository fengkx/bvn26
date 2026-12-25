# 奶蛙实现笔记与 v1 旧包参考

新角色请看[角色 Mod 制作指南](CHARACTER_MODS.md)。以下 4 × 4 图集、预设开关和 0–15 编号仅适用于 v1。

新版加载器支持在所有本地模式使用第一版角色包。你可以替换整套角色图像、编排动作姿势，为已有攻击设置伤害、向前延伸的距离和特效。编辑时只用图片工具和文本编辑器，打包需要 Python 3。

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

[侧眼动作](../godot/mods/naiwa/glance.png)依次显示朝前、正脸、转头和斜眼，神态参考[惊鸿一瞥](https://naiwahub.com/zh/memes/ghn-naiwa-universe-e220304e1312)。下 U 在判定有效时从瞳孔闪出绿色激光，光晕覆盖判定高度，光束止于最远攻击距离。上 I 保留角标和地面标记。只有命中后才在对手身上显示闪光和惊叹号。

[身体动作](../godot/mods/naiwa/brace.png)依次为站立、后仰、前倾和屈膝，按同一脚底高度绘制，遮住远侧肩膀的连接处。[巨手](../godot/mods/naiwa/hand.png)按掌心定位。调手型时同时检查 [手腕锚点](../godot/mods/naiwa/palm.gd) 和 [抓取区域](../godot/mods/giant_hand.gd)。

### 独立配音和必杀

在 fighter.json 中加上 `"style": "naiwa"`，奶蛙会关闭模板主时间轴、嵌套片段和控制器请求的角色声音，使用[配音表](../godot/mods/naiwa/voice.gd)。每个角色有独立声道，表中的帧号从当前动作的第 0 帧开始。对手、援助、场景音乐和公共命中音效仍由游戏播放。

三句梗音取自 [NaiWaChatPet 社区桌宠的录音目录](https://github.com/SbongeBobybl/NaiWaChatPet/tree/008eb12636f517aedecee6f1a1fc773c2f0df6c4/Source/NaiWaChatPet/source/cmd/codexpet/audio/user)，保留原始 22050 Hz 单声道 16 位 PCM 数据，只添加 WAV 容器。请在公开发布前核对[项目声明](https://github.com/SbongeBobybl/NaiWaChatPet/blob/008eb12636f517aedecee6f1a1fc773c2f0df6c4/NOTICE.md)及素材授权。

| 原文件 | 听感 | 触发 |
| --- | --- | --- |
| fan.pcm | 嘎嘎滴辣虾 | 开场、下 U |
| power.pcm | 花蝶扇 | 上 J、I 起手、上 I 出招 |
| roll.pcm | 吼啦，刚把得 | U、上 I 起手 |

[必杀与特效](../godot/mods/naiwa/techniques.gd)使用角色本地坐标，随朝向翻转。下 I 保留原版按键、耗气和必杀横幅。起手播放短笑，第 80 帧切入长笑和下落段，跳过模板的两次瞬移和空中连击。下落段第 28 帧前排触地，第 36 帧回到站立。远景翻滚只作预告，不独立结算伤害。[八帧空翻图集](../godot/mods/naiwa/tumble.png)参考了[奶蛙空中翻滚大笑](https://raw.githubusercontent.com/lin-alg/NaiLoong/ab974a47c2a5e731a22ff9f5a7f23f60e62c3fd9/assets/memes/naiwa_0017.gif)的捧腹、前翻和扑脸动作。调整模板版本时要复核这两个切换点和有效攻击帧。

### 原版出招与立绘规则

[控制器](../godot/generated/fighters/minren/player_controller/controller.gd)负责判断按键，角色包只接收已经选好的动作。要做新招式，请替换已有动作位，保留原来的方向键规则、空中条件和耗气。不要在游戏主循环添加专属按键。

普通招式、空中技、援助均无立绘。仅在[原版战斗表](../godot/generated/fighters/minren/combat.json)的 super_events 请求 face_label 时，[横幅](../godot/mods/super_banner.gd)替换原有 face 节点中的图像。位置、镜像和持续时间由原时间轴管理。[立绘映射表](../godot/mods/naiwa/portraits.gd)从[必杀图集](../godot/mods/naiwa/supers.png)读取左上格用于 I。下 I 使用[天降奶蛙](../godot/mods/naiwa/sky.png)。上 I 使用[回望特写](../godot/mods/naiwa/stare.png)。

[命中特效](../godot/mods/naiwa/impact.gd)在攻击结算后出现。侧眼技命中时，对手头边出现惊讶符号。天降奶蛙命中时地面展开冲击。防御、援助和对手的攻击沿用原有反馈。

必杀图集、巨手动作图和配音均内置在游戏中。角色包只携带配置和身体图集。v2 支持直接在图集中指定必杀立绘和叠加特效。

## 维护 v1 旧包

1. 复制 [奶蛙源文件夹](../godot/mods/naiwa/) 中的 [fighter.json](../godot/mods/naiwa/fighter.json) 和 [atlas.png](../godot/mods/naiwa/atlas.png) 到自己的目录。无需复制 Godot 的 .import 文件。
2. 将 id 改成独有值，例如 studio.mochi，name 改成想显示的名字。先把 attacks.k1.damage 从 38 改成 55，便于观察是否加载成功。
3. 替换图集。保留透明背景，角色面向右方，脚底贴近每格底边中央。建议用 1024 × 1024 的正方形 PNG，每格 256 × 256。格子等分成四行四列，编号从左到右、从上到下，自 0 起算。角色换向时引擎会镜像。
4. 在仓库根目录执行以下命令。打包器会检查字段与图片头，游戏导入时会解码图像。

```sh
mkdir -p my-character
cp godot/mods/naiwa/{fighter.json,atlas.png} my-character/
# Edit my-character/fighter.json and atlas.png before packing.
python3 tools/pack_character.py my-character dist/mochi.bvnchar
```

5. 在本地选人页点「导入 .bvnchar」，选择打包文件。将光标移到右上角的新角色头像，按确认键。用同一对手、不防御、单次 J 验证伤害。分享时只发送打包文件。

导入只在当前游戏会话有效。刷新网页或重启游戏会清掉外部包。最多同时加载 8 个角色包，含内置奶蛙。相同 ID 拒绝重复加载，调试新版请刷新后重新导入。[示例包](../examples/naiwa.bvnchar) 与内置奶蛙 ID 一致，可用来测试重复提示。联机、录像、单人和练习不开放该入口。

## 图集和动作

![奶蛙图集](../godot/mods/naiwa/atlas.png)

| 行 | 第一格 | 第二格 | 第三格 | 第四格 |
| --- | --- | --- | --- | --- |
| 1 | 0 待机 | 1 迈步 | 2 奔跑 | 3 跳跃 |
| 2 | 4 防御 | 5 受击 | 6 倒地 | 7 下蹲 |
| 3 | 8 挺肚 | 9 趴滑 | 10 起飞 | 11 凝视 |
| 4 | 12 打滚 | 13 仰笑 | 14 弯腰笑 | 15 出拳 |

poses 的键取自[模板动作表](../godot/generated/fighters/minren/fighter.json)的 actions 各组。数组里的每个数字是一张图，每项均分该动作的源帧区间。重复编号能延长姿势。待机首格同时用作选人图和头像。以下为可用的最小配置。

```json
{
  "format": "bvn26.character.v1",
  "id": "studio.mochi",
  "name": "麻薯",
  "template": "minren",
  "size": 58,
  "poses": {"站立": [0], "砍1": [7, 8, 8, 8, 0]},
  "attacks": {"k1": {"damage": 55, "reach": 8, "effect": "spark"}}
}
```

例如「砍1」覆盖源帧 170–186。第 174 帧开始判定，此时播放第二项，即第 8 格。动作中途被打断会立刻切换到新动作。模板决定何时离开动作，图集播放完毕不触发额外跳转。

| 字段 | 规则 |
| --- | --- |
| format、template | 固定为 bvn26.character.v1 和 minren |
| id、name | id 以小写英文字母开头，只含小写字母、数字、点、下划线或短横线，最多 48 字符。name 为 1–16 字符单行名称 |
| size | 32–128 的整数，表示战斗中整格的显示边长。受击框仍取模板，建议和模板身高接近 |
| poses | 必须包含站立。每个标签 1–64 项，每项为 0–15 的整数。省略的动作显示待机姿势 |
| style | 可选。填 `"naiwa"` 启用奶蛙的独立语音、必杀判定与特效，省略时沿用模板音轨和判定 |
| cutin | 可选。填 `"naiwa"` 启用三张必杀立绘，省略时必杀使用角色头像 |
| giant_hand | 可选。填 `true` 用巨手抓取替换地面 U，默认关闭 |
| laugh_actions | 可选的动作标签数组，必须在 poses 中定义。这些动作会绘制文字与声波。默认播放一次内置笑声，启用奶蛙风格时改由配音表决定播放内容。实际攻击范围仍由攻击配置控制 |
| attacks | 可用空对象。键见[模板战斗表](../godot/generated/fighters/minren/combat.json)的 attacks。用 hitbox_windows 找动作对应的实例名，去掉末尾 atm 后核对 attacks。多个动作可能共用同一个键 |
| damage | 0–500 的整数，单次攻击基础伤害。防御等结算仍由游戏处理 |
| reach | 0–80 的整数，沿面向向前扩展已有攻击框的距离，不延长判定时间 |
| effect | spark 为火花，beam 为绿光，ring 为金环，none 关闭该层特效。未配置的攻击沿用模板伤害和距离，显示默认火花。奶蛙风格另由专属脚本绘制命中反馈 |

## 引擎如何加载

- [打包器](../tools/pack_character.py) 依次写入 4 字节小端无符号 JSON 长度、UTF-8 JSON（最多 64 KiB）、PNG 原始数据（最多 4 MiB，每边 4–2048 像素）。这是单文件格式，无需解压。请勿把 ZIP 或 Godot 资源包改后缀。
- [读取器](../godot/mods/character_pack.gd) 在解码前检查尺寸和字段，只允许指定模板和已有攻击，包里不能指定脚本、资源路径或 URL。[选人组件](../godot/mods/mod_picker.gd) 从浏览器文件选择器或桌面文件对话框读取，不上传文件。
- [对局入口](../godot/main.gd) 在本地确认时给对应的槽位创建 [ModFighter](../godot/mods/mod_fighter.gd)。每名角色有独立的战斗数据，双方共享只读图集。原版角色继续实例化 FighterRuntime。模板目录只绑定游戏内置的控制器、音效和时间轴，原始生成文件保持不变。
- 新增模板需要开发者先核对选人 ID、动作标签、命中实例、入场、援助和控制器的兼容性，再扩展读取器的模板白名单。不要直接接受包提供的目录。新增自定义出招时序或特殊实体需要新的契约版本。

## 验证与排错

从仓库根目录运行。Godot 版本为 4.7.2，首次运行先导入资源。内置图集或配置修改后请重新生成示例包。

```sh
python3 tools/pack_character.py godot/mods/naiwa examples/naiwa.bvnchar
godot --headless --editor --path godot --import
godot --headless --max-fps 30 --path godot -s res://tests/character_mod_smoke.gd
```

成功标志是 CHARACTER_MOD_SMOKE_OK，同时检查日志没有脚本错误。测试覆盖截断包、异常尺寸、越界姿势、非法模板、重复 ID、鼠标选择、真实入场、J 键伤害、独立配音、对空判定、必杀立绘与原版事件一致、地面 U 拉近与甩投、P2 加载、镜像实例隔离及切回原版后的参数和特效。新增招式时还应实测朝向、挥空、防御、击飞和再战。
