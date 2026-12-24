# BH Jam 使用说明

BH Jam 让放置在地上的 **Jam Box** 召唤一支 NPC 乐队，跟随玩家 Songbook 中播放的 ABC 曲子演奏。多人队伍中，队员可以拿自己的乐器加入对应轨道。

> 当前是 `0.1.0-beta`。核心流程可用，但仍有已知边界情况，详见
> [KNOWN_ISSUES.md](KNOWN_ISSUES.md)。

## 1. 前置条件

- Starbound 1.4.4
- OpenStarbound 0.1.14（客户端和服务端）
- 多人游戏时客户端和服务端都要安装本 mod

`clientEntityMode = "ClientMasterAllowed"` 是原版 Starbound 也有的能力（例如原版 modularmech 和 mechdrone）。但 BHJam 还依赖 OpenStarbound 的 `_metadata.scripts.postLoad` 生成 `/bh_jam_species.json` 等索引；原版 Starbound 1.4.4 不执行这个 postLoad。实测原版能放 Jam Box 并生成 NPC，但缺索引且没有代理音频，因此目前必须使用 OpenStarbound。proxy 音频只在拥有 session 的客户端本地播放；其他玩家看到 NPC 动作，但不会获得第二份本地音源。

**不要**和原来的 BlackHole 测试 mod 同时安装：两者使用相同的 `bh_jam` 脚本上下文和物品/对象 ID。

## 2. 安装

把 `starbound-bh-jam` 文件夹放到：

```text
<OpenStarbound>\mods\starbound-bh-jam\
```

ABC 曲目可以直接放到：

```text
<OpenStarbound>\assets\user\songs\
```

这是原版 Songbook 的用户曲库目录。按专辑建立子目录是否会被扫描取决于运行环境；如果 Songbook 看不到曲目，先把 `.abc` 直接放在 `assets/user/songs` 根目录。

启动一次游戏，在 `starbound.log` 中确认：

```text
BH ABC index: N tracks
BH species index: N species
```

没有 `BH ABC index` 说明 mod 没加载。`postLoad` 可能运行两轮，第一轮 `BH species index` 可能是较小的数量，第二轮才是包含已加载 mod 的最终结果。

## 3. 第一次演奏

1. 制作 **Jam Box** 并放在地上。
2. 在**没有演奏**时交互一次。
3. 周围生成 4 个 `bh_jammin` NPC。
4. 打开 Songbook，开始播放一首曲子。
5. NPC 会加入玩家的 band，填充其他乐器轨道。

队长玩家的 Songbook 是时间基准，NPC 跟随。

## 4. 暂停、停止、恢复

### 用盒子暂停

在**乐队正在演奏**时交互 Jam Box：

- 玩家本地 proxy 停止
- NPC 留在场上
- 盒子进入 paused 状态

### 恢复

重新开始演奏即可。**不要**对 paused 盒子再次交互：再次交互会清空整组。

### 停止但保留盒子

演奏中交互 Jam Box 会暂停 session，盒子里的 NPC 仍留在场上。再次交互 paused 盒子会清空整组，但不会删除盒子本身。

当前版本没有 `/bhjamstop` 聊天命令。

### 自然结束

正常情况下，所有轨道结束后 proxy 会上报结束，owner 等待乐队收尾，然后 NPC 会传送离开。拆掉或拾取 Jam Box 会同时刷走这组 NPC，且不会掉落乐器。

短曲在晚位置恢复是已知例外，详情见 [KNOWN_ISSUES.md](KNOWN_ISSUES.md)。

## 5. 队伍演奏

1. 队长放下并激活 Jam Box。
2. 队长开始演奏。
3. 队员拿着匹配的乐器，会收到 offer。
4. 队员用自己的乐器和动作加入一条空闲轨道。

队员不需要共享本地 ABC，队长 band 是权威。

### 队员停手

队员停止演奏约 5 秒后，队长会启动该轨道的 NPC cover，轨道不会静音。

### 队员重新拿起乐器

队员重新装备队伍指定乐器时，会向队长发送 `bh_team_resume`。队长会：

```text
park cover
→ 重新发送 bh_team_join
→ 队员接回当前 band
```

如果队员换成**没有对应轨道**的乐器，原轨道的 cover 会继续演奏。

### 队长切走

队长在演奏中切到指挥棒或其他物品时，备用 NPC 可以接替队长轨道，这是 captain backup。

## 6. Mod 种族和 dance

Jam Box 会从交互玩家、原版种族和已加载的 `/species/*.species` 构建生成池，并随机选择。如果某个种族没有可用的 humanoid 身体，会自动尝试其他种族并回退。

待机 dance 会依次尝试：

```text
<species>dance
hylotldance
armswingdance / wiggledance / posedance / titanic
```

全部不存在时退回 `happy` emote。

空间站里已经存在的 NPC 由它们自己的 NPC 脚本控制。只有当它们的 npctype 包含 `bh_npc_react` 时，BHJam 才能让它们做演奏/舞蹈动画；完全重写这些 NPC 脚本的 mod 不会响应。要稳定使用 mod 种族，请用 Jam Box 刷一组新的 `bh_jammin`。

## 7. 指挥棒

指挥棒是单独制作的工具。

| 操作 | 效果 |
|---|---|
| 左键 | 静音 / 解除静音瞄准的 `bh_jammin` |
| 右键 | 按住绘制持续金色瞄准线 |
| 瞄准 | 高亮目标 jam NPC |

静音是按 target 生效的，适合单独检查某条轨，不用停整支乐队。

## 8. 常见问题

### 盒子没反应

- 确认盒子没有归其他玩家所有
- 在 idle 状态交互一次
- 确认玩家在范围内，世界没有暂停

### 盒子处于 paused

重新开始演奏即可恢复。再次点击 paused 盒子会清空整组，这是设计行为。

### 队员不加入

- 队员必须拿着乐器
- 乐器 kind 必须匹配一条空闲的已分配轨道
- 队长日志看 `team offer` / `team member`
- 队员日志看 `team offer received` / `team join received`

### 队员轨道没声音

- 如果队员停手，约 5 秒后应出现 NPC cover
- 重新装备指定乐器，会发送 resume
- 日志检查 `team cover member` 和 `team resume member`

### 曲子结束后 NPC 没走

检查：

```text
bh_jam proxy natural end
bh_jam: ended owner performance
bh_jam box: cleared owner session
```

如果某个 target 一直没有 `natural end`，把最后 100 行日志一起反馈。

## 9. 常用日志

```text
BH ABC index: N tracks
bh_jam: performance proxies N assignments M
bh_jam proxy play target=... kind=... abcLen=... band=...
bh_jam proxy natural end owner=... target=...
bh_jam: team reserve ...
bh_jam: team member ... joined ...
bh_jam: team cover member ...
bh_jam: team resume member ...
bh_jam: ended owner performance ...
bh_jam box: cleared owner session ...
```

## 10. 已知限制

见 [KNOWN_ISSUES.md](KNOWN_ISSUES.md)，主要包括：

- 已结束的短轨在晚位置恢复时可能没有音符
- team offer 在 session 存活时可能每 2 秒重复
- `npcs/base.npctype.patch` 会给所有 NPC 追加兼容脚本，可能和其他重写 NPC 脚本的 mod 冲突
