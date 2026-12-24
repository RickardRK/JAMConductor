# BH Jam — User Guide

BH Jam turns a placed **Jam Box** into a small NPC band that follows the ABC song
you play from the Starbound Songbook. In multiplayer, party members can join the
band with their own instruments.

> Current build: `0.1.0-beta`. The core paths work, but there are known edge
> cases documented in [KNOWN_ISSUES.md](KNOWN_ISSUES.md).

## 1. Requirements

- Starbound 1.4.4
- OpenStarbound 0.1.14 on both client and server
- The mod installed on both sides for multiplayer

`clientEntityMode = "ClientMasterAllowed"` is a vanilla Starbound capability
(used by the vanilla modularmech and mech drones), but BHJam also depends on
OpenStarbound's `_metadata.scripts.postLoad` to generate `/bh_jam_species.json`
and the other indexes; vanilla Starbound 1.4.4 does not run that postLoad.
In vanilla testing the Jam Box spawned NPCs, but the index asset was missing and
there was no proxy audio, so OpenStarbound is currently required.
Proxy audio is client-local: the session owner's client plays the proxy sound;
other clients see the NPC animation but do not get a second audio source.

Do not install this standalone mod together with the original BlackHole test mod:
they use the same `bh_jam` script context and item/object ids.

## 2. Install

Copy the `starbound-bh-jam` folder into:

```text
<OpenStarbound>\mods\starbound-bh-jam\
```

ABC songs can be placed directly in:

```text
<OpenStarbound>\assets\user\songs\
```

This is the vanilla Songbook user-song directory. Whether album subfolders are
scanned depends on the runtime; if Songbook does not show a song, put the `.abc`
file directly in `assets/user/songs`.

Start the game once and check `starbound.log`:

```text
BH ABC index: N tracks
BH species index: N species
```

If `BH ABC index` is missing, the mod did not load. `postLoad` may run twice; the
first `BH species index` can be smaller, and the second is the final count that
includes loaded mod species.

## 3. First performance

1. Craft a **Jam Box** and place it on the ground.
2. Interact with it once while not performing.
3. Four `bh_jammin` NPCs spawn around the box.
4. Open a song in the Songbook and start playing.
5. The NPCs join the player's band and fill the other instrument tracks.

The captain's player Songbook is the timing lead. NPCs are followers.

## 4. Pause, stop, resume

### Pause with the box

Interact with the box **while the band is performing**.

- The player's local proxies are stopped.
- The NPCs stay in the world.
- The box enters the paused state.

### Resume

Start playing again. Do not interact with the paused box: interacting with a
paused box clears the group.

### Stop while keeping the box

Interact with the Jam Box while performing to pause the session. The box and NPCs
remain placed. Interact with the paused box again to clear the group; the box
itself is not deleted.

There is no `/bhjamstop` chat command in this build.

### Natural end

In the normal case, after the last track ends the proxies report their end, the
owner waits for the band to finish, and the NPCs teleport away. Removing or
picking up the box also despawns that box's band; the NPCs do not drop their
instruments.

Late-position resume of a short track is a known exception; see
[KNOWN_ISSUES.md](KNOWN_ISSUES.md).

## 5. Party play

1. The captain places and activates the box.
2. The captain starts a song.
3. A party member holding a matching instrument receives an offer.
4. The member joins one free track using their own instrument and body animation.

The member's local ABC is not shared. The captain's band is authoritative.

### Member stops playing

After roughly five seconds without activity, the captain starts the NPC cover for
that member's track. The track does not go silent.

### Member re-equips the instrument

When the member equips the assigned instrument again, the member sends a resume
request. The captain parks the cover and sends a fresh join message so the member
rejoins the current band.

If the member equips an instrument with no matching track, the existing cover
continues playing.

### Captain switches away

If the captain switches to the conductor or another item during a song, a spare
NPC can take over the captain's track. This is the captain backup.

## 6. Custom species and dances

The Jam Box builds its spawn pool from the interacting player, vanilla species,
and loaded `/species/*.species` assets. Selection is random. A species with no
usable humanoid body is skipped and replaced by a fallback roll.

Idle dance selection tries:

```text
<species>dance
hylotldance
armswingdance / wiggledance / posedance / titanic
```

If none exists for that species, the NPC uses a happy emote.

Known instrument-incompatible species are excluded by the Jam Box blacklist:

```text
fuphotonpoptop
cat
spiderdroid
```

`neko` is intentionally allowed.

Existing outpost/space-station NPCs are controlled by their own NPC scripts. BHJam
can only animate them if their npctype includes `bh_npc_react`; a mod that fully
replaces those NPC scripts will not respond. Spawning a fresh `bh_jammin` band
from a Jam Box is the reliable path for custom races.

## 7. Conductor's Baton

The baton is a separate craftable tool.

| Input | Action |
|---|---|
| Primary fire | mute / unmute the aimed `bh_jammin` |
| Secondary fire | hold to draw a persistent gold aim line |
| Aim | highlight the targeted jam NPC |

Mute is per target. It is useful for checking one track without stopping the whole
band.

## 8. Troubleshooting

### The box does nothing

- Make sure the box has no other owner.
- Interact once while idle.
- Check that the world is not paused and the player is in range.

### The box is paused

Start playing to resume. Clicking the paused box clears the group by design.

### A party member does not join

- The member must hold an instrument.
- The instrument kind must match a free assigned track.
- Check the captain log for `team offer` and `team member`.
- Check the member log for `team offer received` and `team join received`.

### A member's track is silent

- Check whether the member stopped playing; an NPC cover should start after
  about five seconds.
- Re-equip the assigned instrument to request a resume.
- Check for `team cover member` and `team resume member` in the log.

### NPCs remain after the song

Look for these lines:

```text
bh_jam proxy natural end
bh_jam: ended owner performance
bh_jam box: cleared owner session
```

If `natural end` is missing for a target, include the last 100 log lines in a bug
report.

## 9. Useful log lines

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

## 10. Known limitations

See [KNOWN_ISSUES.md](KNOWN_ISSUES.md). The most important:

- A short track already past its end can be resumed at a late band position.
- Team offer messages can repeat while a team session is alive.
- `npcs/base.npctype.patch` appends a guard to every NPC and can conflict with
  mods that fully replace NPC scripts.
