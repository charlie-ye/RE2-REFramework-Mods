# Infinite Health for Resident Evil 2 (2019) — REFramework

A working infinite-health script for the Steam release of *Resident Evil 2 Remake* / *BIOHAZARD RE2*.

Most "Infinite Health" mods circulating for this game are silently broken: they load without a single
error and simply never do anything. This repository documents why, and ships a version that works
against current game builds.

---

## Why the common script fails

The widely copied snippet looks like this:

```lua
local cm = sdk.get_managed_singleton("app.CharacterManager")  -- does not exist in RE2
local player = cm:get_Player()
player:set_Health(...)
```

`app.CharacterManager` is a class from a **different** RE Engine title. In RE2 the internal namespace
is **`app.ropeway.*`** (`ropeway` is the game's internal development codename).

`sdk.get_managed_singleton` therefore returns `nil`, `cm:get_Player()` throws, and because the whole
body is wrapped in `pcall`, the error is swallowed. The frame callback keeps running, does nothing,
and writes nothing to the log. The result: **mod installs cleanly, zero errors, zero effect.**

## The correct object chain

```
sdk.get_managed_singleton("app.ropeway.SurvivorManager")
  └─ :call("get_Player")                     → app.ropeway.survivor.player.PlayerCondition
       └─ :call("get_HitPointController")    → app.ropeway.HitPointController
            ├ get_CurrentHitPoint  / set_CurrentHitPoint   current HP
            ├ get_DefaultHitPoint  / set_DefaultHitPoint   max HP
            ├ get_HitPointRatio                             HP ratio
            ├ get_Invincible       / set_Invincible         invincibility flag
            ├ get_NoDamage         / set_NoDamage           damage immunity flag
            ├ get_IsDead / checkDead
            └ addDamage / recovery / resetHitPoint / appendHitPoint
```

Notes verified in game:

- `SurvivorManager.get_Player()` returns a **managed object wrapper** — pass it through
  `sdk.to_managed_object()` before calling methods on it.
- `PlayerCondition.HitPointController` is an **accessor method**, not a field. Walking
  `get_fields()` will never find it; you must call `get_HitPointController()`.
- `SurvivorManager.get_HitPointMax()` returns `1200` for the player on the default difficulty.

## What this script does each frame

1. Re-resolves the entire object chain from scratch (never caches managed objects).
2. Sets `NoDamage` and `Invincible`.
3. If current HP < max HP, writes max HP back.
4. **Reads the value back** and logs before/after, so a silent write failure is visible.
5. Emits a heartbeat line every ~10 s of game time.

## Design rules that matter

| Rule | Reason |
|---|---|
| Never cache managed objects | The engine rebuilds them on scene transitions. A stale handle makes `pcall` return `true` while changing nothing — "works once, then stops". |
| Never swallow errors silently | The original broken mod died exactly here. Always log resolution failures, at a throttled rate. |
| Verify every write by reading back | Only "write → read → value actually changed" counts as success. |
| Wrap each field access in its own `pcall` | One combined `pcall` aborts at the first failing field and makes the whole object look empty. |
| Log via `log.info()`, not `print` | The Lua sandbox allows `io.open` but writes are silently discarded. Console output goes to `re2_framework_log.txt`. |

## Installation

### Option A — manual (fastest)

```
<RE2 install>\reframework\autorun\infinite_health.lua
```

Requires [REFramework](https://github.com/praydog/REFramework) (nightly build tested on DX12).

### Option B — Fluffy Mod Manager

Drop `fluffy/InfiniteHealth_RE2_Fixed-1.0.zip` into
`<Fluffy>\Games\RE2R\Mods\`, then enable it in the list. Package layout must be
`reframework/autorun/infinite_health.lua` with **forward slashes** — a bare `.lua` at the
archive root is rejected (greyed out) by Fluffy.

Toggling the mod in Fluffy only adds/removes the file, so **restart the game** after switching,
or use REFramework menu → ScriptRunner → *Reset scripts*.

## Verification

Enable disk logging first — in `re2_fw_config.txt`:

```ini
ScriptRunner_LogToDisk=true
```

Then after loading a save you should see, in `re2_framework_log.txt`:

```
[HEALTH] 脚本加载
[HEALTH] 回血 #1 : 780 -> 写入后回读 1200 / 上限 1200
[HEALTH] 心跳: 当前血量 1200 / 1200  累计回血 3 次
```

If you only ever see `脚本加载` and `未取到生命控制器`, you are in a menu or cutscene, or the
script is not running at all.

## Compatibility

- Game: Resident Evil 2 (2019) Steam, DX12, current patch
- Loader: REFramework nightly (tested on nightly 639)
- Non-RT and RT builds both use the same `app.ropeway` API

## Scope and safety

- Single-player only. Nothing here touches network, saves, or achievements.
- `HitPointController` is also used by **enemies**. This script deliberately resolves the player
  through `SurvivorManager.get_Player()` and never enumerates all instances, so enemies keep
  taking damage normally.

## Credits

The original Infinite Health script for this game was published on Nexus Mods by its respective
author. The API namespace correction, the object chain above, the per-frame re-resolution and the
write-back verification are the work documented here. If you are the original author and want
different attribution, open an issue.

## License

MIT — see [LICENSE](LICENSE).
