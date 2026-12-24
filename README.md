# BH Jam


> **Asterbound 兼容性声明（实验性）**
> 本 mod 主要针对 Starbound 1.4.4 + OpenStarbound 0.1.14 开发和测试。
> 我们预期它可以在 Asterbound 上运行，但只在 Asterbound v0.1.7.5 做了有限的烟雾测试（资源加载、NoirBD 存档进入、Jam Box/代理基础流程）。
> 尚未完成充分的单人、多人、长曲目、高并发音频代理测试，因此 ASB 支持尚未经过足够测试，不保证完整体验；遇到问题请附带 ASB 日志反馈。

> **Asterbound compatibility notice (experimental)**
> This mod is developed and tested for Starbound 1.4.4 + OpenStarbound 0.1.14. It is expected to run on Asterbound, but only limited smoke testing has been done on Asterbound v0.1.7.5. It has not been sufficiently tested for single-player, multiplayer, long songs, or high-concurrency audio proxies; ASB support is experimental and not guaranteed. Please include the ASB log when reporting issues.

一个独立的 Starbound / OpenStarbound 合奏 mod。放下 **Jam Box**，用 Songbook 播放 ABC 曲子，NPC 乐队会跟着演奏其他轨道；队友可以拿自己的乐器加入指定轨道，**指挥棒**可以单独静音某个演奏者。

**版本：** `0.1.0-beta`  
**游戏：** Starbound 1.4.4  
**运行环境：** OpenStarbound 0.1.14（客户端和服务端）

> **Beta 状态。** 核心 session、proxy 和队伍逻辑已经可用，但仍有已知边界情况：短曲结束后恢复、队伍 offer 重复、指挥棒在场景坐标切换时可能跳线。提交 bug 前请先看
> [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md)。

- [功能](#功能)
- [前置要求](#前置要求)
- [安装](#安装)
- [快速开始](#快速开始)
- [操作](#操作)
- [多人/队伍](#多人队伍)
- [自定义种族](#自定义种族)
- [故障排查](#故障排查)
- [已知问题](#已知问题)
- [中文完整说明](docs/USER_GUIDE.zh-CN.md)
- [English user guide](docs/USER_GUIDE.md)
- [Workshop 中文简介](docs/WORKSHOP_DESCRIPTION.zh-CN.md)
- [Workshop English description](docs/WORKSHOP_DESCRIPTION.en.md)
- [宣传视频脚本](docs/WORKSHOP_VIDEO_SCRIPT.md)
- [Workshop 发布清单](docs/WORKSHOP_RELEASE_CHECKLIST.md)

## 功能

- 在放置的 **Jam Box** 周围生成随机 NPC 乐队。
- 跟随玩家 Songbook 中当前打开的 ABC 曲子。
- 支持单轨和多轨 ABC。
- NPC 跟随玩家 band，自动分配乐器轨道。
- 队友可以拿自己的乐器接管指定轨道，使用自己的音色和身体动画，不需要共享本地 ABC。
- 队友停手后，NPC cover 会接回该轨道。
- Captain backup：队长切到指挥棒或其他物品时，备用 NPC 可以接替队长轨道。
- 拆掉或拾取 Jam Box 会刷走这组 NPC。
- 乐队 NPC 传送离开时不会掉落乐器/物品。
- 指挥棒：
  - 左键：静音/解除静音瞄准的 jam NPC
  - 右键：按住绘制持续金色瞄准线
  - 瞄准的 jam NPC 会高亮

## 前置要求

- Starbound 1.4.4
- OpenStarbound 0.1.14
- 多人游戏时，客户端和服务端都要安装

客户端音频代理使用 OpenStarbound 的：

```lua
clientEntityMode = "ClientMasterAllowed"
```

原版 Starbound 没有这个扩展，proxy 音频无法正常工作。

## 安装

### 文件夹安装

把仓库文件夹放到 OpenStarbound 的 mods 目录：

```text
<OpenStarbound>\mods\starbound-bh-jam\
```

目录里必须直接包含 `_metadata`、`scripts/`、`items/` 等，不要再套一层文件夹。

### 打包安装

```text
<OpenStarbound>\win\asset_packer.exe <starbound-bh-jam> <OpenStarbound>\mods\BHJam.pak
```

**不要**和原来的 BlackHoleTest 同时安装。两者使用相同的 `bh_jam` 脚本上下文和 `bh_jambox`、`bh_conductor`、`bh_jammin` 资源 ID。

ABC 曲目可以直接放到原版用户曲库：

```text
<OpenStarbound>\assets\user\songs\
```

如果 Songbook 看不到按专辑分目录的曲目，就把 `.abc` 直接放在 `assets/user/songs` 根目录。

启动后检查 `starbound.log`：

```text
BH ABC index: N tracks
BH species index: N species
```

`postLoad` 可能运行两轮，`BH species index` 以第二轮最终结果为准。

## 快速开始

1. 制作并放置 **Jam Box**。
2. 在 idle 状态交互一次，生成 4 个 NPC。
3. 打开 Songbook，开始播放一首曲子。
4. NPC 乐队会跟随玩家 band，填充其他轨道。
5. **演奏中**交互 Jam Box 可以暂停；重新开始演奏即可恢复。
6. 曲子结束后等待 NPC 收尾并传送离开。

> 对 **paused** 状态的盒子再次交互会清空整组，而不是恢复。  
> 恢复请直接开始演奏。

## 操作

| 对象 | 输入 | 效果 |
|---|---|---|
| Jam Box | idle 时交互 | 生成 NPC 乐队 |
| Jam Box | 演奏中交互 | 暂停并保留 NPC |
| Jam Box | paused 时交互 | 清空整组，不会恢复 |
| Jam Box | 破坏 / 拾取 | 刷走这组 NPC |
| Songbook | 暂停后重新演奏 | 恢复 session |
| 指挥棒 | 左键 | 静音 / 解除静音瞄准的 jam NPC |
| 指挥棒 | 右键按住 | 绘制持续金色瞄准线 |

## 多人/队伍

只有交互 Jam Box 的玩家拥有 session。其他玩家是听众或队员，不会为同一个 target 再生成一个音频 proxy。

队长的玩家 Songbook 是时间基准，NPC proxy 跟随同一个 band。队员可以接管一条已分配轨道，该轨道的 NPC cover 会被 park 并隐藏。

### 队伍流程

- 队长放 box、交互、开始演奏。
- 队员拿着匹配空闲轨道的乐器，会自动收到 offer 并加入。
- 队员停手约 5 秒后，NPC cover 接回该轨道。
- 队员重新装备指定乐器，会发送 `bh_team_resume`，队长 park cover 后重新 `bh_team_join`。
- 队员换成没有对应轨道的乐器时，原轨道的 cover 继续演奏。
- 队长切走时，备用 NPC 可以接管队长轨道。

## 自定义种族

Jam Box 的种族池来自：

```text
交互玩家当前 species
原版种族
已加载的 /species/*.species
```

选择是随机的。某个种族没有可用 humanoid 身体时会自动重试并回退。

待机 dance 会依次尝试：

```text
<species>dance
hylotldance
armswingdance / wiggledance / posedance / titanic
```

全部不存在时退回 `happy` emote。

无法使用乐器手部帧的种族会被黑名单排除：

```lua
fuphotonpoptop
cat
spiderdroid
```

`neko` 有意保留，不加入黑名单。

空间站/前哨站里已经存在的 NPC 由它们自己的 npctype 脚本控制。只有脚本包含 `bh_npc_react` 时，BHJam 才能让它们做演奏/舞蹈动画；完全重写这些 NPC 的 outpost overhaul 不会响应。要稳定使用 mod 种族，请用 Jam Box 刷一组新的 `bh_jammin`。

## 故障排查

- **没有 NPC 乐队**：在 idle 状态交互盒子；只有交互者能拥有 session。
- **盒子 paused**：重新开始演奏恢复；再次交互会清空。
- **队员不加入**：乐器 kind 必须匹配空闲轨道；检查日志里的 `team offer` / `team member`。
- **曲子结束后 NPC 没走**：检查 `proxy natural end` 和 `ended owner performance`。
- **指挥棒画线跳变**：已知场景坐标切换问题；当前版本在相邻点超过 40 格时断开当前笔画。
- **Lua 报错**：把包含 `LuaException` 的日志、曲子和复现步骤一起反馈。

## 已知问题

详见 [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md)。主要问题：

- 已结束的短轨在晚位置恢复时可能没有音符，proxy 可能保持 active。
- team offer 在 session 存活时可能重复发送。
- `npcs/base.npctype.patch` 会给所有 NPC 追加兼容脚本，可能和其他重写 NPC 脚本的 mod 冲突。
- 指挥棒在场景/相机坐标切换时可能产生跨屏长线。

## 仓库结构

```text
_metadata
README.md
CHANGELOG.md
LICENSE
player.config.patch
docs/
scripts/       bh_jam_player.lua, bh_jam_proxy.lua, bh_jam_index.lua
npcs/          bh_jammin, bh_npc_react, base.npctype.patch
objects/       bh_jambox
items/         bh_conductor, bh_jamaudioproxy
recipes/       bh_jambox, bh_conductor
animations/    conductor marker/highlight 资源
effects/       conductor marker
particles/     conductor marker
projectiles/   conductor marker
stats/         conductor highlight
```

这个仓库本身就是 asset root，打包时不要再套一层父目录。

## 开发/发布

发布前用安装目录里的 `assets/packed.pak` 做 JSON 和 Lua 校验。目前没有自动化游戏内回归测试。

常用日志：

```text
bh_jam: performance proxies N assignments M
bh_jam proxy play target=... kind=... abcLen=... band=...
bh_jam: rebuilt N proxies for new abc
bh_jam: activated N parked proxies, active=M
bh_jam proxy natural end owner=... target=... entity=...
bh_jam: ended owner performance ...
bh_jam box: spawn <id> species=<name>
bh_conductor aim target=...
```

发布流程：

1. 更新 `_metadata` 和 `CHANGELOG.md`
2. 用 `assets/packed.pak` 校验
3. 用 `asset_packer.exe` 打包
4. 在干净的 `mods` 目录测试
5. 打 tag，例如 `v0.1.0-beta`
6. 在 GitHub Release 上传 `.pak` 或源码 zip

## 许可证

**Source-available，非商业：** PolyForm Noncommercial License 1.0.0。  
详见 [LICENSE](LICENSE)。

允许个人、研究、教育、非营利使用、修改和分发。  
商业使用需要版权所有者事先书面授权；请在 GitHub Issues 里联系。

这不是 OSI 定义的开源许可证，因为禁止商业使用。请不要把它描述为 OSI open source。

原始 BlackHole 署名已保留。如果复用了其他 MIT 代码，那部分仍保留原 MIT 许可。

## 致谢

原 BlackHole mod 作者：BlackHole。
