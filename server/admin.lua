-- Menu staff en jeu et rôles du site appliqués en jeu.
--
-- Le rôle de chaque joueur vient du cœur (compte du site retrouvé par Discord ou par personnage lié).
-- Chaque action du menu est renvoyée au cœur, qui relit le rôle, vérifie la permission, exécute et journalise :
-- cette ressource ne décide jamais seule de ce qu'un staff a le droit de faire.

RppStaff = {}                 -- [source] = { username, role, label, level, rank, perms = { [permission] = true } }
local granted = {}            -- [source] = { principal ACE accordé par la ressource, ... }
local lastAction = {}         -- [source] = horodatage de la dernière action (anti-rafale)
local available = true        -- false si le cœur est trop ancien pour le menu
local warnedOld = false
local maxWarns = 3

local Sync = Config.StaffSync or {}
local TOOLS = { noclip = true, godmode = true, invisible = true, spectate = true, tp_waypoint = true, names = true }

local function can(src, perm)
    local s = RppStaff[src]
    return s ~= nil and s.perms[perm] == true
end

local function who(src)
    local p = Rpp.players[src]
    local ids = p or Rpp.identifiers(src)
    return { license = ids.license, discord = ids.discord, name = (p and p.name) or GetPlayerName(src) }
end

-- ------------------------------------------------------------------ groupes ACE
local function principal(src) local l = Rpp.licenseOf(src) return l and ('identifier.' .. l) or nil end

local function revokeAce(src)
    local list = granted[src]
    granted[src] = nil
    if not list then return end
    for _, entry in ipairs(list) do ExecuteCommand(('remove_principal %s %s'):format(entry[1], entry[2])) end
end

local function grantAce(src, staff)
    if Sync.ace == false then return end
    local id = principal(src)
    if not id then return end
    local wanted = { 'group.rpp_' .. staff.role }
    if staff.perms.menu then wanted[#wanted + 1] = 'group.rpp_staff' end
    local mapped = Sync.aceGroups and Sync.aceGroups[staff.role]
    if mapped and mapped ~= '' then wanted[#wanted + 1] = 'group.' .. mapped end
    -- Rien à faire si la liste n'a pas changé depuis la dernière relecture
    local current = granted[src]
    if current and #current == #wanted then
        local same = true
        for i, g in ipairs(wanted) do if current[i][1] ~= id or current[i][2] ~= g then same = false break end end
        if same then return end
    end
    revokeAce(src)
    local list = {}
    for _, group in ipairs(wanted) do
        ExecuteCommand(('add_principal %s %s'):format(id, group))
        list[#list + 1] = { id, group }
    end
    granted[src] = list
end

-- ------------------------------------------------------------------ groupe ESX / QBCore
-- La ressource retient (KVP) le groupe qu'elle a donné à chaque joueur : elle ne retire jamais un groupe posé à la main.
local function kvpKey(license) return 'rpp_groupe:' .. license end

local function setFrameworkGroup(src, role)
    if Sync.framework == false or Fw.name == 'standalone' then return end
    local license = Rpp.licenseOf(src)
    if not license then return end
    local wanted = role and ((Fw.name == 'esx' and Sync.esxGroups or Sync.qbGroups) or {})[role] or nil
    local given = GetResourceKvpString(kvpKey(license))
    if wanted == given then
        if not wanted then return end
    end
    if Fw.name == 'esx' then
        local xPlayer = Fw.obj.GetPlayerFromId(src)
        if not xPlayer then return end                      -- personnage pas encore chargé : la prochaine relecture s'en charge
        if wanted then
            if xPlayer.getGroup() ~= wanted then xPlayer.setGroup(wanted) end
            SetResourceKvp(kvpKey(license), wanted)
        elseif given and Sync.demote ~= false then
            if xPlayer.getGroup() == given then xPlayer.setGroup('user') end
            DeleteResourceKvp(kvpKey(license))
        end
    elseif Fw.name == 'qbcore' then
        if not Fw.obj.Functions.GetPlayer(src) then return end
        if given and given ~= wanted and (wanted or Sync.demote ~= false) then
            Fw.obj.Functions.RemovePermission(src, given)
            DeleteResourceKvp(kvpKey(license))
        end
        if wanted then
            if not Fw.obj.Functions.HasPermission(src, wanted) then Fw.obj.Functions.AddPermission(src, wanted) end
            SetResourceKvp(kvpKey(license), wanted)
        end
    end
end

-- ------------------------------------------------------------------ relecture des rôles
local function apply(src, entry)
    local before = RppStaff[src]
    if entry then
        local perms = {}
        for _, p in ipairs(entry.perms or {}) do perms[p] = true end
        local staff = { username = entry.username, role = entry.role, label = entry.label, level = entry.level, rank = entry.rank, perms = perms }
        RppStaff[src] = staff
        Rpp.safe('ACE staff', grantAce, src, staff)
        Rpp.safe('Groupe staff', setFrameworkGroup, src, entry.role)
    else
        RppStaff[src] = nil
        revokeAce(src)
        Rpp.safe('Groupe staff', setFrameworkGroup, src, nil)
    end
    local now = RppStaff[src]
    if (before and before.role) ~= (now and now.role) then
        TriggerClientEvent('rppanel_link:admin:staff', src, now and now.perms.menu == true or false)
    end
end

--- Relit les rôles auprès du cœur. `only` limite la relecture à un joueur (à son arrivée, ou à l'ouverture du menu).
local function sync(only)
    if not Feature('staff_sync') or not RppApi.keyIsValid() then return false end
    local list, sources = {}, {}
    for src, p in pairs(Rpp.players) do
        if not only or src == only then
            list[#list + 1] = { source = src, license = p.license, discord = p.discord }
            sources[#sources + 1] = src
        end
    end
    if #list == 0 then return true end
    local ok, data, status = RppApi.await('POST', '/fivem/staff/sync', { players = list }, 8000)
    if not ok then
        if status == 404 then
            available = false
            if not warnedOld then
                warnedOld = true
                print('^3[rppanel_link] Menu staff indisponible : le cœur RP Panel doit être en version 1.3.0 ou plus récente.^7')
            end
        end
        return false
    end
    available = true
    maxWarns = tonumber(data.max_warns) or maxWarns
    local bySource = {}
    for _, e in ipairs(data.staff or {}) do bySource[tonumber(e.source)] = e end
    for _, src in ipairs(sources) do
        if Rpp.players[src] then apply(src, bySource[src]) end
    end
    return true
end

CreateThread(function()
    Wait(5000)
    while true do
        Rpp.safe('Rôles du site', sync)
        -- Cœur trop ancien : inutile d'insister, on réessaie de temps en temps au cas où il serait mis à jour
        Wait((available and math.max(15, tonumber(Sync.interval) or 60) or 600) * 1000)
    end
end)

AddEventHandler('playerJoining', function()
    local src = source
    CreateThread(function()
        Wait(4000)
        if Rpp.players[src] then Rpp.safe('Rôles du site', sync, src) end
    end)
end)

-- Personnage chargé par le framework : le groupe peut maintenant être posé
AddEventHandler('esx:playerLoaded', function(src) CreateThread(function() Wait(1500) if Rpp.players[src] then Rpp.safe('Rôles du site', sync, src) end end) end)
AddEventHandler('QBCore:Server:PlayerLoaded', function(player)
    local src = player and player.PlayerData and player.PlayerData.source
    if src then CreateThread(function() Wait(1500) if Rpp.players[src] then Rpp.safe('Rôles du site', sync, src) end end) end
end)

AddEventHandler('playerDropped', function()
    local src = source
    revokeAce(src)
    RppStaff[src] = nil
    lastAction[src] = nil
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for src in pairs(granted) do revokeAce(src) end
end)

-- ------------------------------------------------------------------ menu
local function reply(src, req, ok, message, data)
    TriggerClientEvent('rppanel_link:admin:result', src, req, ok and true or false, message, data)
end

local function errorText(err)
    return type(err) == 'table' and err.message or 'Le cœur RP Panel ne répond pas.'
end

local function playerList()
    local out = {}
    for src, p in pairs(Rpp.players) do
        local staff = RppStaff[src]
        local data = Fw.playerData(src) or {}
        out[#out + 1] = { id = src, name = p.name or GetPlayerName(src) or ('Joueur ' .. src), ping = GetPlayerPing(src),
            job = data.job, staff = staff and staff.label or nil }
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end

RegisterNetEvent('rppanel_link:admin:open', function()
    local src = source
    if not Feature('admin_menu') then return end
    CreateThread(function()
        -- Relecture au moment d'ouvrir : un rôle donné à l'instant sur le site est pris en compte tout de suite
        sync(src)
        if not available then Rpp.notify(src, Config.Locale.menu_off, 'error') return end
        if not can(src, 'menu') then Rpp.notify(src, Config.Locale.menu_denied, 'error') return end
        local s = RppStaff[src]
        local perms = {}
        for p in pairs(s.perms) do perms[#perms + 1] = p end
        TriggerClientEvent('rppanel_link:admin:show', src, {
            me = { id = src, name = s.username, role = s.label, perms = perms },
            players = playerList(), max_warns = maxWarns, server = Config.ServerName,
            teleports = (Config.AdminMenu or {}).teleports or {},
        })
    end)
end)

RegisterNetEvent('rppanel_link:admin:players', function(req)
    local src = source
    if not can(src, 'menu') then return end
    reply(src, req, true, nil, playerList())
end)

RegisterNetEvent('rppanel_link:admin:player', function(req, target)
    local src = source
    target = tonumber(target)
    if not can(src, 'menu') or not target or not Rpp.players[target] then return reply(src, req, false, 'Joueur déconnecté.') end
    CreateThread(function()
        local ok, data = RppApi.await('POST', '/fivem/admin/player', { actor = who(src), license = Rpp.players[target].license }, 8000)
        local live = Fw.playerData(target) or {}
        local out = ok and data or {}
        out.id, out.ping, out.job, out.grade, out.cash, out.bank = target, GetPlayerPing(target), live.job, live.grade, live.cash, live.bank
        out.name = Rpp.players[target].name
        out.known = ok
        reply(src, req, true, nil, out)
    end)
end)

local function coordsOf(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local c = GetEntityCoords(ped)
    return { x = c.x + 0.0, y = c.y + 0.0, z = c.z + 0.0 }
end

RegisterNetEvent('rppanel_link:admin:action', function(req, kind, target, payload)
    local src = source
    if not Feature('admin_menu') or not can(src, 'menu') then return reply(src, req, false, Config.Locale.menu_denied) end
    if type(kind) ~= 'string' or #kind > 40 then return end
    if type(payload) ~= 'table' then payload = {} end
    local now = GetGameTimer()
    if lastAction[src] and now - lastAction[src] < 350 then return reply(src, req, false, 'Doucement : une action à la fois.') end
    lastAction[src] = now
    target = tonumber(target)
    if target and not Rpp.players[target] then return reply(src, req, false, 'Ce joueur vient de se déconnecter.') end

    CreateThread(function()
        local actor = who(src)

        -- Outils du staff sur lui-même : autorisés et tracés par le cœur, appliqués côté client
        if TOOLS[kind] then
            local detail = payload.state ~= nil and (payload.state and 'activé' or 'désactivé') or nil
            local extra
            if kind == 'spectate' then
                if not target then
                    TriggerClientEvent('rppanel_link:admin:tool', src, 'spectate', { stop = true })
                    return reply(src, req, true, Config.Locale.spectate_stop)
                end
                if target == src then return reply(src, req, false, "Tu ne peux pas t'observer toi-même.") end
                detail = 'observe ' .. (Rpp.players[target].name or target)
                extra = { target = target, coords = coordsOf(target) }
            end
            local ok, err = RppApi.await('POST', '/fivem/admin/tool', { actor = actor, tool = kind, detail = detail }, 8000)
            if not ok then return reply(src, req, false, errorText(err)) end
            TriggerClientEvent('rppanel_link:admin:tool', src, kind, extra or { state = payload.state == true })
            return reply(src, req, true)
        end

        local kindToSend, targetSrc = kind, target
        -- « Aller à lui » et « L'amener » sont des téléportations dont les coordonnées sont lues par le serveur
        if kind == 'goto' or kind == 'bring' then
            if not target then return reply(src, req, false, 'Choisis un joueur.') end
            local at = coordsOf(kind == 'goto' and target or src)
            if not at then return reply(src, req, false, 'Position introuvable.') end
            kindToSend, payload, targetSrc = 'teleport', at, (kind == 'goto' and src or target)
        end
        local body = { actor = actor, type = kindToSend, payload = payload }
        if targetSrc then body.target = who(targetSrc) end
        local ok, data = RppApi.await('POST', '/fivem/admin/action', body, 8000)
        if not ok then return reply(src, req, false, errorText(data)) end
        RppPollNow()   -- exécution immédiate, sans attendre le prochain passage
        reply(src, req, true)
    end)
end)

RegisterNetEvent('rppanel_link:admin:reports', function(req)
    local src = source
    if not can(src, 'reports') then return reply(src, req, false, Config.Locale.menu_denied) end
    CreateThread(function()
        local ok, data = RppApi.await('POST', '/fivem/admin/reports', { actor = who(src) }, 8000)
        if not ok then return reply(src, req, false, errorText(data)) end
        reply(src, req, true, nil, data.reports or {})
    end)
end)

RegisterNetEvent('rppanel_link:admin:report', function(req, id, message, close)
    local src = source
    if not can(src, 'reports') then return reply(src, req, false, Config.Locale.menu_denied) end
    id = tonumber(id)
    if not id then return end
    CreateThread(function()
        local ok, data = RppApi.await('POST', '/fivem/admin/report', { actor = who(src), id = id,
            message = type(message) == 'string' and message:sub(1, 1000) or '', close = close ~= false }, 8000)
        if not ok then return reply(src, req, false, errorText(data)) end
        RppPollNow()
        reply(src, req, true)
    end)
end)

--- Pour les autres ressources : exports.rppanel_link:isStaff(source) et exports.rppanel_link:staffCan(source, 'players.moderate')
exports('isStaff', function(src) return can(tonumber(src), 'menu') end)
exports('staffCan', function(src, perm) return can(tonumber(src), perm) end)
exports('staffRole', function(src) local s = RppStaff[tonumber(src)] return s and s.role or nil end)
