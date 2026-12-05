-- Synchronisation vers le site : statut, joueurs, métiers, argent, ping, ressources (11 à 19)
local lastResources = 0

local function resources()
    local out = {}
    for i = 0, GetNumResources() - 1 do
        local name = GetResourceByFindIndex(i)
        if name then out[#out + 1] = { name = name, state = GetResourceState(name) } end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

local function snapshot()
    local list = {}
    for src, p in pairs(Rpp.players) do
        if GetPlayerName(src) then
            local entry = { source = src, name = GetPlayerName(src), license = p.license, discord = p.discord, steam = p.steam }
            if Feature('ping_sync') then entry.ping = GetPlayerPing(src) end
            if Feature('jobs_sync') or Feature('money_sync') then
                local ok, data = pcall(Fw.playerData, src)
                if ok and data then
                    if Feature('jobs_sync') then entry.job, entry.grade = data.job, data.grade end
                    if Feature('money_sync') then entry.cash, entry.bank = data.cash, data.bank end
                end
            end
            list[#list + 1] = entry
        else
            Rpp.players[src] = nil -- joueur fantôme
        end
    end
    return list
end

CreateThread(function()
    Wait(3000)
    while true do
        if Feature('heartbeat') then
            Rpp.safe('heartbeat', function()
                local players = Feature('online_players') and snapshot() or {}
                local body = {
                    hostname = GetConvar('sv_projectName', GetConvar('sv_hostname', 'FiveM')),
                    max_players = GetConvarInt('sv_maxclients', 48),
                    players = players,
                    perf = RppPerf and RppPerf.collect(players) or nil,
                }
                if Feature('resources_sync') and os.time() - lastResources >= (Config.ResourcesInterval or 300) then
                    body.resources = resources()
                    lastResources = os.time()
                end
                RppApi.post('/fivem/heartbeat', body, function(ok)
                    if not ok then lastResources = 0 end
                end)
            end)
        end
        Wait((Config.HeartbeatInterval or 30) * 1000)
    end
end)
