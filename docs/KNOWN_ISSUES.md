# Known issues

Last updated: 2026-12-24

This is a beta release. The following are confirmed or high-risk behaviours, not
hypotheticals.

## 1. Late resume of a short track can stick a proxy active

Symptom:

```text
target NPC animates the instrument
no audio
no bh_jam_proxy_ended
stopAll never runs
```

Cause: a member track is parked while the member covers it, then resumed after
the ABC has already passed its final note. `songbook.play()` returns success, but
the proxy has no notes left to play and `songbook.active()` can remain true.

Current mitigation: the release path checks `allProxiesEnded()` and
`captainSongbookActive()` before resuming. This reduces the bug but does not know
the track duration.

Planned fix: parse `L:`/`Q:` from the ABC and compare the current band elapsed
time against the track duration, or use a late-start probe that marks the track
ended when no note starts within a bounded grace period.

## 2. Team offer repetition

`sendTeamOffers()` runs every two seconds while `state.teamKey` exists. If a
session is left alive after the song has ended, the log can fill with:

```text
bh_jam: team offer -> ...
```

This is a lifecycle issue, not normal operation. The session should be stopped
when the performance has ended.

## 3. Do not install beside the original BlackHole test mod

The standalone repo intentionally reuses the original asset ids and the
`bh_jam` player script context. Installing both copies produces duplicate item
ids, duplicate `player.config.patch` entries, and two versions of the same
scripts. Remove or disable the original jam feature first.

## 4. Global NPC compatibility patch

`npcs/base.npctype.patch` appends `/npcs/bh_npc_react.lua` to every NPC. The guard
exists because client-master proxy NPCs can make vanilla NPC scripts call
`sendNotification` / `chooseReaction` on an entity that is not a local master
scripted entity. The patch is intentionally broad; a mod that fully replaces the
NPC script list can conflict with it.

## 5. Proxy audio is client-local

The NPC proxy sound is played by the client that owns the session. Other clients
see the target animation but do not own the same proxy audio. This is expected
with the client-master proxy design; do not try to run a second proxy audio source
on a listener client.

## 6. Conductor aim line can jump during scene changes

`activeItemAnimation.ownerAimPosition()` can return a different coordinate space
for a frame when the player enters a new scene or crosses a camera/teleport
boundary. If the right mouse button is held, the previous stroke point and the
new point can be far apart, producing a line across the screen.

Current mitigation: the drawing script clears the stroke when the next aim point
is more than 40 tiles away. A proper fix would validate aim against
`ownerPosition()` and discard bad samples without clearing the stroke.

## 7. No automated gameplay test

The repository has validation for JSON references and Lua syntax, but no
in-engine regression suite. Use the scenarios in the development notes:

1. Single track: start, stop, rejoin the same ABC, switch ABC, stop.
2. Multi track: 14 tracks, 9 tracks, 2 tracks, 1 track.
3. Party member joins/leaves repeatedly.
4. Captain holds the conductor while the band is still playing.
5. Same song with a different ABC.
