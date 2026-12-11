# RE2 无限生命（REFramework）— 中文说明

适用于 Steam 版《生化危机2 重制版 / BIOHAZARD RE2》，DX12 下实测可用。

网上流传的「Infinite Health」脚本绝大多数是**假死**状态：装进去、日志零报错、游戏里完全没有效果。
本仓库说明原因，并给出真正可用的版本。

---

## 一、为什么常见脚本会失效

流传最广的写法：

```lua
local cm = sdk.get_managed_singleton("app.CharacterManager")  -- RE2 里根本不存在
local player = cm:get_Player()
player:set_Health(...)
```

`app.CharacterManager` 是**别的 RE 引擎游戏**的类名。RE2 的内部命名空间是 **`app.ropeway.*`**
（`ropeway` 是本作的开发代号）。

于是 `get_managed_singleton` 返回 `nil`，下一行抛错，而整段被 `pcall` 包住 → **错误被静默吞掉**。
每帧照常执行、什么都不做、什么都不写日志。表现就是「装得上、无报错、无效果」。

## 二、正确的对象链路（已实测）

```
sdk.get_managed_singleton("app.ropeway.SurvivorManager")
  └─ :call("get_Player")                     → app.ropeway.survivor.player.PlayerCondition
       └─ :call("get_HitPointController")    → app.ropeway.HitPointController
            ├ get_CurrentHitPoint  / set_CurrentHitPoint   当前血量
            ├ get_DefaultHitPoint  / set_DefaultHitPoint   血量上限
            ├ get_HitPointRatio                             血量比例
            ├ get_Invincible       / set_Invincible         无敌标记
            ├ get_NoDamage         / set_NoDamage           免伤标记
            ├ get_IsDead / checkDead
            └ addDamage / recovery / resetHitPoint / appendHitPoint
```

三个必须注意的点：

1. `get_Player()` 返回的是托管对象包装，必须经 `sdk.to_managed_object()` 转换后才能调方法。
2. `PlayerCondition.HitPointController` 是**属性（accessor）**，不是字段。
   遍历 `get_fields()` 永远找不到它，必须调 `get_HitPointController()`。
3. `SurvivorManager.get_HitPointMax()` 在默认难度下返回 `1200`。

## 三、脚本每帧做什么

1. 每帧从头重新解析整条对象链（**绝不缓存**托管对象）
2. 置 `NoDamage` + `Invincible`
3. 当前血量 < 上限时，把上限写回去
4. **写完立刻回读**，把 before / after 写进日志 —— 静默写失败会立刻暴露
5. 每约 10 秒游戏时间输出一次心跳行

## 四、五条设计铁律

| 规则 | 原因 |
|---|---|
| 绝不缓存托管对象 | 引擎切场景会重建对象，失效的句柄会让 `pcall` 返回 `true` 却什么都没改 —— 表现就是「改一次之后再无效果」 |
| 绝不无脑 `pcall` 不输出 | 原版脚本正是死在这里 |
| 每次写入必须回读验证 | 只有「写入 → 读回 → 值确实变了」才算成功 |
| 每个字段单独 `pcall` | 整体 `pcall` 会在第一个报错字段处中断，让你误判整个对象是空的 |
| 用 `log.info()` 而非 `print` | Lua 沙箱里 `io.open` 能调用但写盘静默失败；日志统一落到 `re2_framework_log.txt` |

## 五、安装

### 方式 A：手工（最快）

把 `reframework/autorun/infinite_health.lua` 放到游戏目录同名路径下。前置需要
[REFramework](https://github.com/praydog/REFramework)（夜版，DX12 正常注入）。

### 方式 B：Fluffy Mod Manager

把 `fluffy/InfiniteHealth_RE2_Fixed-1.0.zip` 扔进 `<Fluffy>\Games\RE2R\Mods\`，在列表里勾选。

包内结构必须是 `reframework/autorun/infinite_health.lua`，**且用正斜杠**。
裸的 `.lua` 放在压缩包根目录会被 Fluffy 判为无法识别（列表灰掉）。

Fluffy 里取消勾选只是删除文件，所以切换后**必须重启游戏**，或在 REFramework 菜单
→ ScriptRunner → *Reset scripts* 热重载。

## 六、验证是否真的生效

先在 `re2_fw_config.txt` 里打开落盘日志：

```ini
ScriptRunner_LogToDisk=true
```

读档进入游戏后，`re2_framework_log.txt` 中应出现：

```
[HEALTH] 脚本加载
[HEALTH] 回血 #1 : 780 -> 写入后回读 1200 / 上限 1200
[HEALTH] 心跳: 当前血量 1200 / 1200  累计回血 3 次
```

如果只有 `脚本加载` 和 `未取到生命控制器`，说明当前在菜单/过场，或者脚本根本没跑起来。

## 七、兼容性

- 游戏：RE2 (2019) Steam 版，DX12，当前补丁
- 加载器：REFramework 夜版（实测 nightly 639）
- RT 与非 RT 版本共用同一套 `app.ropeway` API

## 八、边界说明

- 仅单机使用，不涉及联网、存档、成就
- `HitPointController` 敌人也在用。本脚本刻意通过 `SurvivorManager.get_Player()` 定位玩家，
  **不遍历全部实例**，所以敌人照常受伤，不会被误改成无敌

## 九、许可

MIT，详见 [LICENSE](LICENSE)。
