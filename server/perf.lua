-- Mesures de performance pour le monitoring du panel (envoyées avec le heartbeat)
--  - temps de tick du thread serveur : intervalle entre deux reprises d'un Wait(0)
--  - « hitch » : tick ≥ 150 ms (seuil des avertissements « server thread hitch » de FXServer)
--  - uptime du serveur, ressources démarrées, entités (OneSync), ping, mémoire Lua de cette ressource

RppPerf = {}

local HITCH_MS = 150
local win = { sum = 0, n = 0, max = 0, hitches = 0 }

CreateThread(function()
    local last = GetGameTimer()
    while true do
        Wait(0)
        local now = GetGameTimer()
        local dt = now - last
        last = now
        win.sum = win.sum + dt
        win.n = win.n + 1
        if dt > win.max then win.max = dt end
        if dt >= HITCH_MS then win.hitches = win.hitches + 1 end
    end
end)

local function countPool(fn)
    local ok, list = pcall(fn)
    if ok and type(list) == 'table' then return #list end
    return nil
end

--- Instantané des mesures depuis le dernier appel (remet la fenêtre de tick à zéro).
function RppPerf.collect(players)
    local out = {
        tick_avg = win.n > 0 and math.floor(win.sum / win.n * 100 + 0.5) / 100 or nil,
        tick_max = win.max,
        tick_samples = win.n,
        hitches = win.hitches,
        server_uptime_ms = GetGameTimer(),
        artifact = GetConvar('version', ''),
        onesync = GetConvar('onesync', 'off'),
        lua_mem_kb = math.floor(collectgarbage('count')),
    }
    win.sum, win.n, win.max, win.hitches = 0, 0, 0, 0

    local started, total = 0, GetNumResources()
    for i = 0, total - 1 do
        local name = GetResourceByFindIndex(i)
        if name and GetResourceState(name) == 'started' then started = started + 1 end
    end
    out.resources_started, out.resources_total = started, total

    local veh, peds, objs = countPool(GetAllVehicles), countPool(GetAllPeds), countPool(GetAllObjects)
    if veh or peds or objs then
        out.entities = { vehicles = veh, peds = peds, objects = objs, total = (veh or 0) + (peds or 0) + (objs or 0) }
    end

    local sum, n, max = 0, 0, 0
    for _, p in ipairs(players or {}) do
        local ping = p.ping or GetPlayerPing(p.source)
        if ping and ping > 0 then
            sum, n = sum + ping, n + 1
            if ping > max then max = ping end
        end
    end
    if n > 0 then out.ping_avg, out.ping_max = math.floor(sum / n + 0.5), max end
    return out
end
