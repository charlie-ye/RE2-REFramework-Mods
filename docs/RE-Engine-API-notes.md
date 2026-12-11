# RE Engine / REFramework API notes for Resident Evil 2 (2019)

Field notes gathered while debugging a silently-failing health mod. Kept in the repo because the
namespace mistake described here affects **every** mod that was copy-pasted from another RE title.

## 1. Namespace

| Game | Managed namespace |
|---|---|
| Resident Evil 2 (2019) | `app.ropeway.*` |
| Resident Evil 3 (2020) | `app.ropeway.*` (shared codebase) |
| Resident Evil 7 | `app.` (different layout) |
| Resident Evil Village | `app.` (different layout) |

`ropeway` is the internal development codename for the RE2/RE3 remake project. Scripts written for
other entries reference singletons that simply do not resolve here — and because they are wrapped in
`pcall`, they fail **without a single log line**.

Rule: never trust a class name you did not see in the type dump. On startup REFramework writes every
type name into `re2_framework_log.txt`; mine it with:

```bash
grep -oE "app\.ropeway\.[A-Za-z0-9_.]*" re2_framework_log.txt | sort -u
```

## 2. Useful singletons

| Singleton | Purpose |
|---|---|
| `app.ropeway.SurvivorManager` | Player access, HP ceiling |
| `app.ropeway.gamemastering.InventoryManager` | Inventory slot sizing |
| `app.ropeway.survivor.player.PlayerCondition` | Player state machine (not a singleton) |
| `app.ropeway.HitPointController` | HP, invincibility, damage routing |

## 3. Managed object rules

1. **Convert before calling.** `singleton:call("get_Player")` returns a wrapper; pass it through
   `sdk.to_managed_object()` to invoke methods on it.
2. **Never cache.** Scene transitions rebuild the objects. A cached handle keeps
   `pcall` returning `true` while every call becomes a no-op. Re-resolve per frame, or validate
   liveness explicitly. Symptom: the mod works right after loading, then silently stops.
3. **Properties are not fields.** `get_fields()` only reports backing fields. Anything reached via a
   `get_*` accessor (`HitPointController`, `Inventory`) must be called, not enumerated.
4. **Per-field `pcall`.** One combined `pcall` around a field walk aborts at the first throw and
   makes the object look empty. This cost a full debugging cycle once.

## 4. Logging

| Channel | Behaviour |
|---|---|
| `log.info()` / `log.error()` | Appends to `re2_framework_log.txt` when `ScriptRunner_LogToDisk=true` |
| `print()` | Not reliably routed to disk |
| `io.open()` | Callable, but writes are silently discarded by the sandbox |

Relevant config keys in `re2_fw_config.txt`:

```ini
ScriptRunner_LogToDisk=true
REFrameworkConfig_MenuKey_V2=45      ; 45 = Insert; -1 means unbound
REFrameworkConfig_MenuOpen=true
```

Hot reload: menu → ScriptRunner → **Reset scripts** (no game restart needed).

## 5. Asset paths (for texture/model mods, not scripts)

RE2 character costume directories:

| Path | Outfit |
|---|---|
| `pl0000/pl0000` | RPD default |
| `pl0000/pl0001` | RPD injured |
| `pl0000/pl0002` | Casual |
| `pl0000/pl0003` | Classic |
| `pl0000/pl0006` | Classic injured |

The numeric suffixes on `.mesh.1808312334`, `.mdf2.10`, `.tex.10` are **format version constants**,
not content hashes — renaming `pl0003.mesh.1808312334` → `pl0000.mesh.1808312334` is safe.
Texture references inside `mdf2` are stored as hashes; the hashing scheme has not been reverse
engineered publicly (murmur3-32 with seed 0 / 0xFFFFFFFF over various path forms all failed to match).

## 6. Tooling

- Fluffy Mod Manager requires archive paths to mirror the game directory tree
  (`reframework/autorun/x.lua`, `natives/x64/...`). A bare file at the archive root is rejected.
  Write the zip with forward slashes (`zipfile` in Python). PowerShell `Compress-Archive` emits
  backslashes and some tools treat the whole path as a single filename.
- Without 7-Zip or unrar, Windows' bundled `C:\Windows\System32\tar.exe` (bsdtar/libarchive) can
  list and extract RAR5 archives.
- Fluffy's `ArchiveList.bin` stores hashes, not plaintext paths — useless for inspecting installed
  game files.
