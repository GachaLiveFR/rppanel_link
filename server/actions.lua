-- Exécution des actions envoyées depuis le panel / l'API (9, 21 à 37, 43, 49, 51 à 63)
local Handlers = {}

local function inList(list, value)
    for _, v in ipairs(list or {}) do if v == value then return true end end
    return false
end

local function needFeature(key)
    if not Feature(key) then error(('Fonctionnalité « %s » désactivée dans config.lua'):format(key), 0) end
end

Handlers.announce = function(_, p)
    needFeature('announce')
    TriggerClientEvent('rppanel_link:announce', -1, p.message)
    return true, 'Annonce diffusée à ' .. #GetPlayers() .. ' joueur(s)'
end

Handlers.message = function(src, p)
    needFeature('private_message')
    Rpp.notify(src, p.message, 'inform', 'Message du staff')
    Rpp.chat(src, '[Staff] ' .. p.message)
    return true, 'Message remis'
end

Handlers.kick = function(src, p)
    needFeature('kick')
    DropPlayer(src, '🔮 ' .. Config.ServerName .. '\n' .. (p.reason or 'Expulsé par le staff'))
    return true, 'Joueur expulsé'
end

Handlers.warn_notice = function(src, p)
    needFeature('warns')
    Rpp.notify(src, Config.Locale.warn:format(p.reason or ''), 'warning', 'Avertissement')
    Rpp.chat(src, Config.Locale.warn:format(p.reason or ''), { 255, 181, 71 })
    return true, 'Avertissement affiché'
end

Handlers.give_money = function(src, p) needFeature('give_money') return Fw.addMoney(src, p.account, tonumber(p.amount)) end
Handlers.remove_money = function(src, p) needFeature('remove_money') return Fw.removeMoney(src, p.account, tonumber(p.amount)) end
Handlers.give_item = function(src, p) needFeature('give_item') return Fw.addItem(src, p.item, tonumber(p.count)) end
Handlers.remove_item = function(src, p) needFeature('remove_item') return Fw.removeItem(src, p.item, tonumber(p.count)) end
Handlers.set_job = function(src, p) needFeature('set_job') return Fw.setJob(src, p.job, tonumber(p.grade)) end

Handlers.revive = function(src)
    needFeature('revive')
    local ok, msg = Config.Revive(src)
    return ok ~= false, msg or 'Joueur réanimé'
end

Handlers.heal = function(src)
    needFeature('heal')
    TriggerClientEvent('rppanel_link:heal', src)
    return true, 'Joueur soigné'
end

Handlers.teleport = function(src, p)
    needFeature('teleport')
    local x, y, z = tonumber(p.x), tonumber(p.y), tonumber(p.z)
    if not (x and y and z) then return false, 'Coordonnées invalides' end
    TriggerClientEvent('rppanel_link:teleport', src, x, y, z)
    return true, ('Téléporté en %.1f, %.1f, %.1f'):format(x, y, z)
end

Handlers.freeze = function(src)
    needFeature('freeze')
    TriggerClientEvent('rppanel_link:freeze', src, true)
    return true, 'Joueur gelé'
end

Handlers.unfreeze = function(src)
    needFeature('freeze')
    TriggerClientEvent('rppanel_link:freeze', src, false)
    return true, 'Joueur dégelé'
end

Handlers.weather = function(_, p)
    needFeature('weather')
    local ok, msg = Config.SetWeather(p.weather)
    return ok ~= false, msg or ('Météo : ' .. p.weather)
end

Handlers.time = function(_, p)
    needFeature('time')
    local ok, msg = Config.SetTime(tonumber(p.hour), tonumber(p.minute))
    return ok ~= false, msg or ('Heure : %02d:%02d'):format(tonumber(p.hour), tonumber(p.minute))
end

Handlers.restart_resource = function(_, p)
    needFeature('restart_resource')
    local res = tostring(p.resource)
    if inList(Config.ProtectedResources, res) or res == GetCurrentResourceName() then return false, 'Ressource protégée : ' .. res end
    local state = GetResourceState(res)
    if state == 'missing' or state == 'unknown' then return false, 'Ressource introuvable : ' .. res end
    if state == 'started' or state == 'starting' then StopResource(res) end
    SetTimeout(500, function() StartResource(res) end)
    Rpp.log('resource', nil, 'Redémarrage de ' .. res .. ' demandé depuis le panel')
    return true, res .. ' redémarrée'
end

Handlers.console = function(_, p)
    needFeature('console_command')
    local cmd = tostring(p.command or '')
    local first = (cmd:match('^(%S+)') or ''):lower()
    if not inList(Config.AllowedConsoleCommands, first) then
        return false, ('Commande « %s » absente de Config.AllowedConsoleCommands'):format(first)
    end
    ExecuteCommand(cmd)
    return true, 'Commande exécutée : ' .. cmd
end

Handlers.deliver = function(src, p)
    needFeature('shop_delivery')
    local ok, summary, failed = Rewards.give(src, p.rewards)
    Rpp.notify(src, Config.Locale.delivered:format(summary), ok and 'success' or 'error', p.label or 'Livraison')
    if #failed > 0 then
        return ok, summary .. ' | échecs : ' .. table.concat(failed, ' ; ')
    end
    return ok, summary
end

Handlers.report_reply = function(src, p)
    needFeature('report_replies')
    local text = Config.Locale.report_reply:format(tostring(p.report_id), p.message)
    Rpp.notify(src, text, 'inform', 'Report #' .. tostring(p.report_id))
    Rpp.chat(src, text)
    return true, 'Réponse remise au joueur'
end

-- ==========================================================================
--  51-63. Outils joueur & serveur supplémentaires
-- ==========================================================================
Handlers.armor = function(src, p)
    needFeature('armor')
    local amount = math.max(0, math.min(100, tonumber(p.amount) or 100))
    SetPedArmour(GetPlayerPed(src), amount)
    TriggerClientEvent('rppanel_link:armor', src, amount)
    return true, ('Armure à %d %%'):format(amount)
end

Handlers.give_weapon = function(src, p)
    needFeature('give_weapon')
    return Fw.addWeapon(src, tostring(p.weapon), tonumber(p.ammo) or 0)
end

Handlers.remove_weapons = function(src)
    needFeature('remove_weapons')
    local ok, msg = Fw.removeWeapons(src)
    TriggerClientEvent('rppanel_link:remove_weapons', src)
    return ok, msg
end

Handlers.spawn_vehicle = function(src, p)
    needFeature('spawn_vehicle')
    TriggerClientEvent('rppanel_link:spawn_vehicle', src, tostring(p.model))
    return true, 'Apparition de « ' .. tostring(p.model) .. ' » demandée'
end

Handlers.repair_vehicle = function(src)
    needFeature('repair_vehicle')
    local veh = GetVehiclePedIsIn(GetPlayerPed(src), false)
    if veh == 0 then return false, "Le joueur n'est pas dans un véhicule" end
    TriggerClientEvent('rppanel_link:repair_vehicle', src)
    return true, 'Véhicule réparé'
end

Handlers.delete_vehicle = function(src)
    needFeature('delete_vehicle')
    local ped = GetPlayerPed(src)
    local veh = GetVehiclePedIsIn(ped, false)
    if veh == 0 then veh = GetVehiclePedIsIn(ped, true) end
    if veh == 0 or not DoesEntityExist(veh) then return false, 'Aucun véhicule à supprimer' end
    DeleteEntity(veh)
    return true, 'Véhicule supprimé'
end

local function resourceAllowed(res)
    if inList(Config.ProtectedResources, res) or res == GetCurrentResourceName() then return false, 'Ressource protégée : ' .. res end
    local state = GetResourceState(res)
    if state == 'missing' or state == 'unknown' then return false, 'Ressource introuvable : ' .. res end
    return true, state
end

Handlers.start_resource = function(_, p)
    needFeature('start_stop_resource')
    local res = tostring(p.resource)
    local ok, state = resourceAllowed(res)
    if not ok then return false, state end
    if state == 'started' then return true, res .. ' déjà démarrée' end
    StartResource(res)
    Rpp.log('resource', nil, 'Démarrage de ' .. res .. ' demandé depuis le panel')
    return true, res .. ' démarrée'
end

Handlers.stop_resource = function(_, p)
    needFeature('start_stop_resource')
    local res = tostring(p.resource)
    local ok, state = resourceAllowed(res)
    if not ok then return false, state end
    if state == 'stopped' then return true, res .. ' déjà arrêtée' end
    StopResource(res)
    Rpp.log('resource', nil, 'Arrêt de ' .. res .. ' demandé depuis le panel')
    return true, res .. ' arrêtée'
end

local function eachPlayer(fn)
    local n = 0
    for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        if src then fn(src); n = n + 1 end
    end
    return n
end

Handlers.kick_all = function(_, p)
    needFeature('kick_all')
    local reason = '🔮 ' .. Config.ServerName .. '\n' .. (p.reason or 'Le serveur va redémarrer')
    local n = eachPlayer(function(src) DropPlayer(src, reason) end)
    return true, n .. ' joueur(s) expulsé(s)'
end

Handlers.revive_all = function()
    needFeature('revive_all')
    local n = eachPlayer(function(src) pcall(Config.Revive, src) end)
    return true, n .. ' joueur(s) réanimé(s)'
end

Handlers.heal_all = function()
    needFeature('heal_all')
    local n = eachPlayer(function(src) TriggerClientEvent('rppanel_link:heal', src) end)
    return true, n .. ' joueur(s) soigné(s)'
end

--- 62. Nettoyage des véhicules vides (avec annonce préalable)
local function clearVehicles()
    local removed = 0
    for _, veh in ipairs(GetAllVehicles()) do
        if DoesEntityExist(veh) then
            local occupied = false
            for seat = -1, 6 do
                if GetPedInVehicleSeat(veh, seat) ~= 0 then occupied = true break end
            end
            if not occupied then DeleteEntity(veh); removed = removed + 1 end
        end
    end
    return removed
end
RppClearVehicles = clearVehicles

Handlers.clear_vehicles = function(_, p)
    needFeature('clear_vehicles')
    local delay = math.max(0, math.min(600, tonumber(p.delay) or 0))
    if delay <= 0 then
        return true, clearVehicles() .. ' véhicule(s) vide(s) supprimé(s)'
    end
    TriggerClientEvent('rppanel_link:announce', -1, ('Nettoyage des véhicules vides dans %d secondes : remonte dans ton véhicule pour le garder.'):format(delay))
    SetTimeout(delay * 1000, function()
        local n = clearVehicles()
        Rpp.log('admin', nil, ('Nettoyage planifié : %d véhicule(s) supprimé(s)'):format(n))
        TriggerClientEvent('rppanel_link:notify', -1, n .. ' véhicule(s) abandonné(s) ont été retirés.', 'inform', 'Nettoyage')
    end)
    return true, ('Nettoyage programmé dans %d s'):format(delay)
end

--- 63. Redémarrage planifié avec compte à rebours
local restartToken = 0
local restartReason = nil

-- Un joueur qui se connecte pendant le compte à rebours le voit aussi
AddEventHandler('playerJoining', function()
    local src = source
    if RppRestartAt and Feature('restart_countdown') then
        TriggerClientEvent('rppanel_link:restart_countdown', src, math.max(0, RppRestartAt - os.time()), restartReason)
    end
end)
local MARKS = { 60, 30, 15, 10, 5, 3, 2, 1 }

Handlers.scheduled_restart = function(_, p)
    needFeature('scheduled_restart')
    local minutes = math.max(1, math.min(120, tonumber(p.minutes) or 5))
    local reason = p.reason or 'Redémarrage du serveur'
    restartReason = reason
    local quit = p.quit == true and Config.RestartQuit == true
    restartToken = restartToken + 1
    local token = restartToken
    local deadline = os.time() + minutes * 60
    RppRestartAt = deadline
    if Feature('restart_countdown') then TriggerClientEvent('rppanel_link:restart_countdown', -1, minutes * 60, reason) end
    CreateThread(function()
        local announced = {}
        local function say(text) TriggerClientEvent('rppanel_link:announce', -1, text) end
        say(('%s dans %d minute(s).'):format(reason, minutes))
        announced[minutes] = true
        while token == restartToken do
            local left = deadline - os.time()
            if left <= 0 then break end
            local m = math.ceil(left / 60)
            for _, mark in ipairs(MARKS) do
                if m == mark and left <= mark * 60 and not announced[mark] then
                    announced[mark] = true
                    say(('%s dans %d minute(s).'):format(reason, mark))
                end
            end
            if left <= 30 and not announced['30s'] then announced['30s'] = true say(reason .. ' dans 30 secondes !') end
            if left <= 10 and not announced['10s'] then announced['10s'] = true say(reason .. ' dans 10 secondes !') end
            Wait(1000)
        end
        if token ~= restartToken then return end
        RppRestartAt = nil
        Rpp.log('admin', nil, 'Redémarrage planifié exécuté : ' .. reason)
        eachPlayer(function(src) DropPlayer(src, '🔮 ' .. Config.ServerName .. '\n' .. reason .. ' — reviens dans quelques minutes !') end)
        if quit then
            SetTimeout(3000, function() ExecuteCommand('quit') end)
        end
    end)
    local extra = p.quit == true and not quit and ' (arrêt du processus ignoré : Config.RestartQuit = false)' or (quit and ' puis arrêt du processus' or '')
    return true, ('Redémarrage dans %d min%s'):format(minutes, extra)
end

Handlers.cancel_restart = function()
    needFeature('scheduled_restart')
    if not RppRestartAt then return false, 'Aucun redémarrage planifié en cours' end
    restartToken = restartToken + 1
    RppRestartAt = nil
    TriggerClientEvent('rppanel_link:restart_countdown', -1, 0)
    TriggerClientEvent('rppanel_link:announce', -1, 'Le redémarrage prévu est annulé.')
    return true, 'Redémarrage annulé'
end

--- Résout la cible : l'id envoyé par le cœur est vérifié avec la license
local function resolve(action)
    if not action.target then return nil, true end
    local src = tonumber(action.source)
    if src and Rpp.players[src] and Rpp.players[src].license == action.target then return src, true end
    src = Rpp.findByLicense(action.target)
    return src, src ~= nil
end

local function execute(action)
    local handler = Handlers[action.type]
    if not handler then return false, 'Type non géré par rppanel_link : ' .. tostring(action.type) end
    local src, found = resolve(action)
    if not found then return false, 'Joueur plus connecté' end
    local ok, a, b = pcall(handler, src, action.payload or {})
    if not ok then
        if Feature('error_logs') and not tostring(a):find('désactivée') then
            Rpp.log('error', action.target, ('Action #%s (%s) en erreur : %s'):format(action.id, action.type, tostring(a)))
        end
        return false, tostring(a)
    end
    return a and true or false, b
end

local polling = false

--- Récupère et exécute les actions en attente. Appelée toutes les Config.PollInterval secondes, et tout de suite
--- après une action du menu staff pour qu'elle s'applique sans délai. À appeler depuis un thread.
function RppPollNow()
    if polling or not RppApi.keyIsValid() then return end
    polling = true
    local ok, actions = RppApi.await('GET', '/fivem/poll', nil, 8000)
    if ok and type(actions) == 'table' and #actions > 0 then
        local results = {}
        for _, action in ipairs(actions) do
            local success, result = execute(action)
            RppDebug('Action', action.id, action.type, success, result)
            results[#results + 1] = { id = action.id, ok = success, result = result and tostring(result):sub(1, 250) or nil }
        end
        RppApi.post('/fivem/ack', { results = results })
    end
    polling = false
end

CreateThread(function()
    Wait(2000)
    while true do
        RppPollNow()
        Wait((Config.PollInterval or 4) * 1000)
    end
end)

RppHandlers = Handlers
