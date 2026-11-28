# BH Jam

A standalone Starbound / OpenStarbound ensemble mod. Place a **Jam Box**, play an
ABC song from the Songbook, and a band of NPCs performs the other tracks with you.
Party members can join assigned tracks with their own instruments, and the
**Conductor's Baton** can mute individual performers.

**Version:** `0.1.0-beta`  
**Game:** Starbound 1.4.4  
**Runtime:** OpenStarbound 0.1.14 (client and server)

> **Beta status.** The session, proxy, and team paths are working, but there are
> known edge cases around resuming a short track after it has ended, and the
> conductor's aim line can jump when a scene changes coordinate space. See
> [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md) before reporting a bug.

- [Install](#install)
- [Quick start](#quick-start)
- [Controls](#controls)
- [Team play](#team-play)
- [Custom species](#custom-species)
- [Troubleshooting](#troubleshooting)
- [User guide](docs/USER_GUIDE.md)
- [中文操作说明](docs/USER_GUIDE.zh-CN.md)

## Features

- Spawns a random NPC band around a placed **Jam Box**.
- Uses the ABC song currently open in the player's Songbook.
- Supports single-track and multi-track ABC files.
- NPCs follow the player's band and play their assigned instrument tracks.
- Party members can take over assigned tracks with their own instrument and body
  animation, without sharing their local ABC.
- If a member stops playing, an NPC cover resumes that track.
- Captain backup: when the captain switches to the conductor or another item, a
  spare NPC can take over the captain's track.
- Breaking or picking up the box despawns that box's entire band.
- Jam band NPCs do not drop items when they teleport away.
- Conductor's Baton:
  - primary fire: mute / unmute the aimed jam NPC
  - secondary fire: hold to draw a persistent gold aim line
  - aimed jam NPCs are highlighted
- `/bhjamstop` stops the local session without deleting the placed box.

## Requirements

- Starbound 1.4.4
- OpenStarbound 0.1.14
- The mod must be installed on both client and server for multiplayer.

The client-master audio proxy uses OpenStarbound's `clientEntityMode =
"ClientMasterAllowed"`. Vanilla Starbound cannot play the proxy audio correctly.

## Install

### Folder install

Copy the repository folder into the OpenStarbound mods directory:

```text
<OpenStarbound>\mods\starbound-bh-jam\
```

The folder must contain `_metadata`, `scripts/`, `items/`, etc. directly.

### Packed install

```text
<OpenStarbound>\win\asset_packer.exe <starbound-bh-jam> <OpenStarbound>\mods\BHJam.pak
```

Do **not** install this next to the original BlackHole test mod. Both copies use
the same `bh_jam` player script context and the same `bh_jambox`,
`bh_conductor`, and `bh_jammin` asset ids.

Start the game and check `starbound.log` for:

```text
BH ABC index: N tracks
BH species index: N species
```

## Quick start

1. Craft and place a **Jam Box**.
2. Interact with it once to spawn four NPC band members.
3. Open a song in the Songbook and start playing.
4. The box band follows the player's band and fills the other tracks.
5. Interact with the box **while performing** to pause; start playing again to
   resume.
6. After the song ends, wait for the NPCs to finish and teleport away.

> Interacting with a **paused** box clears the group. To resume a paused box,
> start playing instead of interacting again.

## Controls

| Item | Input | Action |
|---|---|---|
| Jam Box | interact while idle | spawn the NPC band |
| Jam Box | interact while performing | pause the session and keep the NPCs |
| Jam Box | interact while paused | clear the group instead of resuming |
| Jam Box | break / pick up | despawn that box's band |
| Player Songbook | start playing after pause | resume the session |
| Conductor's Baton | primary fire | mute / unmute aimed jam NPC |
| Conductor's Baton | secondary fire | hold to draw a persistent gold aim line |
| Chat | `/bhjamstop` | stop the local session, keep the box |

## Multiplayer model

Only the player who interacted with the Jam Box owns the session. Other players
are listeners or team members; they never spawn a second audio proxy for the same
target.

The captain's player Songbook is the timing lead. NPC proxies are followers on
the same band. A party member can take over one assigned track; the NPC cover for
that track is parked and hidden while the member is active.

### Team play

- The captain places and interacts with the box, then starts the song.
- A party member holding an instrument whose kind matches a free track receives
  an offer and joins automatically.
- If a member stops playing, the NPC cover for that track resumes after about
  five seconds.
- If the member re-equips the assigned instrument, they rejoin on the current
  band. If they switch to an instrument with no matching track, the original
  cover keeps playing.
- If the captain switches away from the assigned instrument, a spare NPC can
  take over the captain's track.

## Custom species

The Jam Box builds its species pool from:

```text
the interacting player
vanilla species
loaded /species/*.species assets
```

Selection is random. A species without a usable humanoid body falls back to
another roll. Idle dances try `<species>dance`, `hylotldance`, and the vanilla
dance set, then fall back to a happy emote.

Species that cannot use instrument body frames are excluded by a small
blacklist:

```lua
fuphotonpoptop
cat
spiderdroid
```

`neko` is intentionally allowed.

Existing outpost / space-station NPCs are controlled by their own npctype
scripts. BHJam can only animate them if their script includes `bh_npc_react`;
outpost overhaul mods that replace those scripts will not respond. Use a fresh
Jam Box band for custom races.

## Troubleshooting

- **No NPC band:** interact with the box once while idle; the box owner must be
  the player interacting with it.
- **Box paused:** start playing to resume. Interacting with a paused box clears
  the group.
- **Member not joining:** the held instrument must match a free assigned track;
  check the log for `team offer` / `team member`.
- **NPCs remain after a song:** check the log for `proxy natural end` and
  `ended owner performance`.
- **Conductor line jumps:** known issue when a scene changes coordinate space;
  the current build breaks the stroke after a 40-tile jump.
- **Lua errors:** report log lines containing `LuaException` with the song and
  scenario.

## Repository layout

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
animations/    conductor marker/highlight assets
effects/       conductor marker
particles/     conductor marker
projectiles/   conductor marker
stats/         conductor highlight
```

This repository is the asset-root layout: do not add an extra parent folder when
packing.

## Development

Validate the JSON references and Lua syntax against the installed vanilla
`packed.pak` before releasing. There is no automated in-engine gameplay test.

Useful log markers:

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

## Release checklist

1. Update `_metadata` and `CHANGELOG.md`.
2. Validate against `assets/packed.pak`.
3. Pack with `asset_packer.exe`.
4. Test from a clean `mods` directory.
5. Tag the repository, e.g. `v0.1.0-beta`.
6. Attach the `.pak` or folder zip to the GitHub release.

## License

MIT. See [LICENSE](LICENSE).

## Credits

Original BlackHole mod author: BlackHole.
