## Infinite Health for RE2 (2019) — v1.0.0

A version of the infinite-health script that actually works.

### The problem it fixes

The commonly circulated script calls `sdk.get_managed_singleton("app.CharacterManager")`.
That class belongs to a **different RE Engine title** — RE2's managed namespace is `app.ropeway.*`.
The singleton resolves to `nil`, the next call throws, and because everything sits inside `pcall`
the error is swallowed. Net result: the mod installs cleanly, logs nothing, and does nothing.

### What this version does

```
app.ropeway.SurvivorManager
  └─ get_Player()                 → PlayerCondition
       └─ get_HitPointController() → HitPointController
            set_NoDamage(true)
            set_Invincible(true)
            set_CurrentHitPoint(max)  + read-back verification
```

- Re-resolves the whole chain every frame — managed objects are never cached, because scene
  transitions rebuild them and a stale handle turns every write into a silent no-op.
- Every write is read back and logged, so a failed write is visible instead of invisible.
- Enemies also use `HitPointController`; the player is reached strictly through
  `SurvivorManager.get_Player()`, so enemy damage is untouched.

### Install

**Manual** — drop `reframework/autorun/infinite_health.lua` into
`<RE2 install>\reframework\autorun\`. Requires [REFramework](https://github.com/praydog/REFramework).

**Fluffy Mod Manager** — download `InfiniteHealth_RE2_Fixed-1.0.zip` below, put it in
`<Fluffy>\Games\RE2R\Mods\`, enable it, then restart the game.

### Verify it is running

Set `ScriptRunner_LogToDisk=true` in `re2_fw_config.txt`, then check `re2_framework_log.txt`:

```
[HEALTH] 脚本加载
[HEALTH] 回血 #1 : 780 -> 写入后回读 1200 / 上限 1200
```

### Compatibility

RE2 (2019) Steam, DX12, current patch, REFramework nightly (tested on nightly 639).
RT and non-RT builds share the same `app.ropeway` API.

Full technical write-up: [`docs/RE-Engine-API-notes.md`](https://github.com/charlie-ye/RE2-REFramework-Mods/blob/main/docs/RE-Engine-API-notes.md)
