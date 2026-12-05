-- Connexion des joueurs : bans, liste blanche, maintenance, slots réservés, Discord, pseudos (1 à 10)
local CONNECT_FEATURES = { 'ban_check', 'whitelist', 'maintenance', 'reserved_slots', 'discord_required', 'blocked_names' }

AddEventHandler('playerConnecting', function(name, setKickReason, deferrals)
    local src = source
    deferrals.defer()
    Wait(0)
    deferrals.update(Config.Locale.checking)

    local ids = Rpp.identifiers(src)
    if not ids.license then
        deferrals.done(Config.Locale.no_license)
        return
    end

    local skip = {}
    for _, f in ipairs(CONNECT_FEATURES) do
        if not Feature(f) then skip[#skip + 1] = f end
    end

    local ok, res = RppApi.await('POST', '/fivem/connect', {
        name = name,
        license = ids.license,
        discord = ids.discord,
        steam = ids.steam,
        players = #GetPlayers(),
        max_players = GetConvarInt('sv_maxclients', 48),
        skip = skip,
    }, 8000)

    if not ok then
        if Config.FailOpen and Feature('fail_open') then
            print(('^3[rppanel_link] Cœur injoignable, %s admis en mode secours.^7'):format(name))
            Rpp.log('connect', ids.license, name .. ' admis en mode secours (cœur injoignable)')
            deferrals.done()
        else
            deferrals.done(Config.Locale.core_refused)
        end
        return
    end

    if not res.allow then
        deferrals.done('\n🔮 ' .. Config.ServerName .. '\n\n' .. tostring(res.reason))
        return
    end
    if res.welcome then Rpp.pendingWelcome[ids.license] = res.welcome end
    deferrals.done()
end)

local function register(src)
    local ids = Rpp.identifiers(src)
    if not ids.license then return end
    Rpp.players[src] = {
        license = ids.license, discord = ids.discord, steam = ids.steam,
        name = GetPlayerName(src) or ('Joueur ' .. src), joinedAt = os.time(), minutes = 0,
    }
    return ids
end

AddEventHandler('playerJoining', function()
    local src = source
    local ids = register(src)
    if not ids then return end
    if Feature('sessions') or Feature('online_players') then
        RppApi.post('/fivem/join', { source = src, name = GetPlayerName(src), license = ids.license, discord = ids.discord, steam = ids.steam })
    end
    local welcome = Rpp.pendingWelcome[ids.license]
    Rpp.pendingWelcome[ids.license] = nil
    if welcome then
        SetTimeout(20000, function()
            if Rpp.players[src] then Rpp.notify(src, welcome, 'inform', Config.ServerName) end
        end)
    end
end)

AddEventHandler('playerDropped', function(reason)
    local src = source
    local p = Rpp.players[src]
    Rpp.players[src] = nil
    if p and (Feature('sessions') or Feature('online_players')) then
        RppApi.post('/fivem/leave', { license = p.license, reason = reason })
    end
end)

-- Redémarrage de la ressource : on réenregistre les joueurs déjà connectés
CreateThread(function()
    for _, s in ipairs(GetPlayers()) do register(tonumber(s)) end
end)
