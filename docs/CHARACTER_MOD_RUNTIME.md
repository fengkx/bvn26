# 角色 Mod 接入与验证

制作角色从[作者教程](CHARACTER_MODS.md)开始。新角色只需可编辑的源目录和打包得到的 `.bvnchar`。作者通过网页导入即可使用。若要随 Web 版分发，把经授权的包放到 `godot/mods/builtin/`，重新构建并检查列表。内置包和本机文件使用同一个解码器，按 ID 去重。不要在游戏脚本里按角色 ID、显示名、文件名或素材名选择战斗行为。

## 从文件到战斗

| 阶段 | 负责的文件 | 约定 |
| --- | --- | --- |
| 导入 | [character_pack.gd](../godot/mods/character_pack.gd)、[move_validator.gd](../godot/mods/move_validator.gd) | 先验证声明和资源预算，再解码贴图和 PCM。包内资源名只作查找键。拒绝脚本、路径、未知字段和无效引用 |
| 选择 | [mod_picker.gd](../godot/mods/mod_picker.gd)、[web_mods.gd](../godot/mods/web_mods.gd) | Web 管理器维护草稿，应用后发布已勾选列表。原版选人页只使用 id、display_name 和 icon 展示，保留包引用供确认。援助页不添加卡片 |
| 确认 | [local_roster.gd](../godot/mods/local_roster.gd) | 复制双方槽位，下载前把选中项解析为模板资源对应的原版标签。加载页只接收头像。闯关跨关复用，返回菜单或重新选人时清空待加载阵容 |
| 建立对战 | [local_roster.gd](../godot/mods/local_roster.gd)、[super_banner.gd](../godot/mods/super_banner.gd) | 每个槽位独立创建角色。双方可共用只读包，战斗状态归各实例。血条与大招横幅按槽位绑定，受击者发出的命中特效信号由攻击方处理。切回原版时清除横幅绑定 |
| 战斗 | [mod_fighter.gd](../godot/mods/mod_fighter.gd)、[move_effects.gd](../godot/mods/move_effects.gd)、[grab.gd](../godot/mods/grab.gd) | 原控制器推进时间轴。在原回调之后解释跳帧、转场和抓取。普通攻击先查模板判定，再应用 window 和 box。演出层只画图，不能自行扣血 |

主流程只负责场景、战斗调度和调用接入接口。原版角色仍使用 FighterRuntime。Mod 沿用单一 minren 模板，禁用跨形态切换。新增模板需要核对控制器、动作、原版资源加载、攻击键和变身规则。只放宽 template 字段会导致动作和判定不匹配。联机、录像和回放均不加载本地包。

## 修改通用能力

1. 先判断现有字段能否表达需求。只调时机、攻击框、伤害、贴图和声音时，在角色源文件里改。[起步配置](../skills/bvn-character/assets/starter/v3.json)展示简单光束，[完整示例](../examples/naiwa/fighter.json)展示多素材组合。
2. 如需新增操作，在 [fields.json](../godot/mods/fields.json) 声明类型和上限。可选键以问号结尾。给旧包保留默认行为。资源、动作关联或时序等跨字段规则同时更新 Godot 和 [Python 校验器](../skills/bvn-character/scripts/character.py)。仅解释预定义数据，不执行外部代码。
3. 在 mods 目录内实现行为。分清动作标签和共享攻击键，分别处理动画、判定和受击反馈。给出与示例角色无关的最小配方，并覆盖同选、切回原版和无效配置。
4. 修改模板数据或字段后，从仓库根目录执行以下命令。生成器从原动作和战斗数据提取帧长、攻击键、有效区间与伤害。游戏导入时读取 `godot/mods/template.json`，独立 Skill 的 `references/catalog.json` 额外包含字段规则。提交两端生成结果，避免手改其中一份。

~~~sh
python3 tools/export_character_catalog.py
python3 -m unittest discover -s tools/tests -p test_character_pack.py
python3 tools/build_character_kit.py
~~~

独立打包测试需要 Pillow。确认测试没有跳过。把两份 ZIP 分别解压到空目录，检查作者步骤不依赖仓库路径。打包脚本只分发起步素材、工具、说明和星豆示例。

## 验证接入

按[验证环境说明](VALIDATION.md)准备 Godot。下列命令从仓库根目录执行。浏览器测试需要 Chrome 和可由 Node 解析的 Playwright。

~~~sh
"$GODOT_BIN" --headless --path godot --script res://tests/character_mod_smoke.gd
node --test tools/tests/web_diagnostics_shell.test.mjs
bash tools/build_web.sh
node tools/test_web_mods.mjs
~~~

检查原生输出中的 CHARACTER_MOD_SMOKE_OK 和脚本错误，浏览器输出应包含 WEB_MODS_OK。手测时从空列表开始，导入独立包，取消一次再应用。依次检查单人闯关跨关、VS COM、VS MODE 和 Training，最后清空列表并确认原版网格和命中特效恢复。验收特定招式时还要检查前后边界帧、朝向、挥空、防御、受击打断和耗气。打包成功只表示文件通过了静态检查。
