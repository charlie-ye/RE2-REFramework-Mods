-- RE2 无限生命（RE2 Remake / app.ropeway 命名空间）
-- 每帧重新解析对象链，写后回读验证，带心跳日志
log.info("[HEALTH] 脚本加载")

local resolve_fail = 0
local write_count = 0
local heartbeat = 0
local last_report_hp = -1

local function get_hp_controller()
    local ok, hp = pcall(function()
        local sm = sdk.get_managed_singleton("app.ropeway.SurvivorManager")
        if sm == nil then return nil end
        local pc = sm:call("get_Player")
        if pc == nil then return nil end
        local pobj = sdk.to_managed_object(pc)
        if pobj == nil then return nil end
        local c = pobj:call("get_HitPointController")
        if c == nil then return nil end
        return sdk.to_managed_object(c)
    end)
    if not ok then return nil end
    return hp
end

re.on_frame(function()
    heartbeat = heartbeat + 1

    local hp = get_hp_controller()
    if hp == nil then
        resolve_fail = resolve_fail + 1
        if resolve_fail % 300 == 1 then
            log.info("[HEALTH] 未取到生命控制器（第 " .. resolve_fail .. " 次），可能在菜单/过场")
        end
        return
    end

    -- 免伤 + 无敌标记
    pcall(function() hp:call("set_NoDamage", true) end)
    pcall(function() hp:call("set_Invincible", true) end)

    local cur, max = nil, nil
    pcall(function() cur = tonumber(hp:call("get_CurrentHitPoint")) end)
    pcall(function() max = tonumber(hp:call("get_DefaultHitPoint")) end)

    if cur ~= nil and max ~= nil and cur < max then
        local before = cur
        pcall(function() hp:call("set_CurrentHitPoint", max) end)
        -- 写完立刻回读，验证是否真的写进去了
        local after = nil
        pcall(function() after = tonumber(hp:call("get_CurrentHitPoint")) end)
        write_count = write_count + 1
        if write_count <= 5 or write_count % 50 == 0 then
            log.info("[HEALTH] 回血 #" .. write_count .. " : " .. before .. " -> 写入后回读 " .. tostring(after) .. " / 上限 " .. max)
        end
    end

    -- 每 10 秒记录一次当前血量，用于判断对象是否失效
    if heartbeat % 600 == 0 and cur ~= nil then
        if cur ~= last_report_hp then
            log.info("[HEALTH] 心跳: 当前血量 " .. cur .. " / " .. tostring(max) .. "  累计回血 " .. write_count .. " 次")
            last_report_hp = cur
        end
    end
end)
