<div align="center">

# 死神 vs 火影 2.6

**不用 Flash，打开桌面浏览器就能开打的原生 Web 复刻版**

### [立即在浏览器游玩 → bvn26.keeplink.cc](https://bvn26.keeplink.cc/)

[阵容与战场](#阵容与战场) · [游玩模式](#游玩模式) · [操作与设置](#操作与设置) · [参与开发](#参与开发)

</div>

<p align="center">
  <img src="docs/assets/readme/hero-banner.png" alt="死神 vs 火影 2.6 视觉概念插画（AI 生成装饰图，非实机画面）" width="100%">
</p>
<p align="center">
  <sub>概念插画（AI 生成装饰图，非实机画面）</sub>
</p>

把当年在网页里打过无数局的普通版《死神 vs 火影 2.6》（600×400，30 FPS）用原生 Godot Web 重做了一遍——不用安装 Flash Player，也不靠 Ruffle 模拟，点开桌面浏览器就能直接开战。

项目以尽量忠实还原普通 2.6 为方向，仍在持续打磨中；开发进度与已知差异见 [状态页](docs/STATUS.md)。

遇到闪退时，可以用游玩时的浏览器打开[历史日志](https://bvn26.keeplink.cc/diagnostics.html)，按发生时间下载 JSON 并附在问题反馈中。这个页面独立于游戏，即使无法再次进入加载界面也可以打开。

---

## 阵容与战场

- **40 个可选人物与形态**：覆盖普通 2.6 全部 **35 位基础角色**与 **5 张独立形态卡片**（日番谷万解、露其雅始解、一护万解、鸣人九尾、佐助咒怨），其中一护、鸣人、日番谷、佐助、白哉、剑心等 11 位角色支持战中变身或万解。
- **26 位原版援助**：普通 2.6 全部 26 名辅助角色均可在选人阶段自由搭配。
- **10 张经典战场**：现世、流魂街、双极、静涎亭、尸魂界通道、木叶村、温泉、终结之谷、楼顶、宇智波一族，配有原版选图界面与场景配乐。

<p align="center">
  <img src="docs/assets/readme/arena-atmosphere.png" alt="死神 vs 火影 2.6 复刻版实机对战画面：一护在现世地图向鸣人释放月牙斩击" width="85%">
</p>
<p align="center">
  <sub>复刻版实机画面：一护与鸣人在现世地图对战</sub>
</p>

---

## 游玩模式

主菜单直接提供五种玩法入口：

- **单人闯关（`SINGLE PLAY`）**：选定角色与援助，沿着该角色的 8 关专属路线一路打到底。
- **人机对战（`VS COM`）**：自选双方阵容与战场，随时和电脑来一局。
- **本地双人（`VS MODE`）**：一台电脑同键盘双人对战，支持改键适配无小键盘设备。
- **格斗练习（`TRAINING`）**：自由练招试连段，血量与气槽会自动回复。
- **好友房联机（`联机对战` · 实验性）**：建房分享邀请码或链接，好友入房后可实时同步选人光标，由房主确认地图开局（详见 [联机说明](docs/online-multiplayer/README.md)）。

<p align="center">
  <img src="docs/assets/readme/versus-online-banner.png" alt="死神 vs 火影 2.6 复刻版联机对战好友房间实机界面（等待朋友加入）" width="85%">
</p>
<p align="center">
  <sub>复刻版实机画面：好友联机房间界面（邀请码与等待朋友加入状态）</sub>
</p>

---

## 操作与设置

沿用普通 2.6 原版默认键位：

| 动作 | P1 默认键位 | P2 默认键位 |
| --- | --- | --- |
| 移动 / 方向 | `W` `S` `A` `D` | `↑` `↓` `←` `→` |
| 近战攻击 / 确认 | `J` | 小键盘 `1` |
| 跳跃 | `K` | 小键盘 `2` |
| 冲刺 / 瞬步 | `L` | 小键盘 `3` |
| 远程攻击 | `U` | 小键盘 `4` |
| 必杀技 | `I` | 小键盘 `5` |
| 召唤援助 | `O` | 小键盘 `6` |

- **手机横屏**：点击网页上的「进入全屏」。点按或滑动左侧摇杆控制八个方向；菜单用右侧 J 确认、K 返回，战斗时展开六个动作键，可一手按方向、一手出招。
- 游玩前请切换为**英文输入法**（按物理键位采样，避免输入法吞键）；没有小键盘可在主菜单 **`SETTING`** 随时改键。
- **`SETTING`** 还支持调整电脑难度、画质、局时与生命倍率；对战中按 **`Enter`** 可暂停查看招式说明或返回主菜单。
- 网页端首次点击画面后解锁音效，切出窗口会自动暂停，支持全屏游玩。手机点击「进入全屏」并横屏后，会显示虚拟方向键和动作键。

---

## 自制角色

单人闯关、VS COM、VS MODE 和 Training 都支持[角色 Mod](docs/CHARACTER_MODS.md)。在网页工具栏打开「角色 Mod」，勾选奶蛙或导入[星豆示例](examples/starbot.bvnchar)。作者可从 [v3 招式教程](docs/CHARACTER_MODS.md#v3-自定义招式) 起步，或把 [bvn-character Skill](skills/bvn-character/SKILL.md) 整个目录交给 AI。无需修改游戏代码。

运行 `python3 tools/build_character_kit.py` 可生成独立制作包 `dist/bvn-mod-kit.zip` 和 Skill `dist/bvn-character.zip`。维护加载器、更新动作数据或增加通用能力时，参阅[角色 Mod 接入与验证](docs/CHARACTER_MOD_RUNTIME.md)。

## 参与开发

本项目基于原生 **Godot 4.7.2 + WebAssembly** 构建，本地运行、Web 导出、资料校验、联机房间服务与普通 2.6 基准等技术文档均收录在独立目录：

- **[开发者指南（docs/DEVELOPMENT.md）](docs/DEVELOPMENT.md)** — 环境准备、本地构建与校验命令、联机服务端运行与仓库结构
- **[接手与贡献约定（AGENTS.md）](AGENTS.md)** · **[技术规格（SPEC.md）](SPEC.md)** · **[实施计划（IMPLEMENTATION_PLAN.md）](IMPLEMENTATION_PLAN.md)** · **[操作手册（docs/OPERATIONS.md）](docs/OPERATIONS.md)**
