-- Côté client : notifications, soins, téléportation, gel, annonces, détection des morts
local frozen = false

local function notify(message, kind, title)
    local mode = Config.Notify or 'auto'
    if (mode == 'auto' or mode == 'ox_lib') and GetResourceState('ox_lib') == 'started' then
        local ok = pcall(function()
            exports.ox_lib:notify({ title = title or Config.ServerName, description = message, type = kind or 'inform', duration = 8000 })
        end)
        if ok then return end
    end
    if mode == 'chat' then
        TriggerEvent('chat:addMessage', { color = { 59, 130, 246 }, multiline = true, args = { title or Config.ServerName, message } })
        return
    end
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName((title and ('~p~' .. title .. '~s~\n') or '') .. message)
    EndTextCommandThefeedPostTicker(false, true)
end

RegisterNetEvent('rppanel_link:notify', function(message, kind, title)
    notify(message, kind, title)
end)

-- 21. Annonce globale : bannière + chat
RegisterNetEvent('rppanel_link:announce', function(message)
    TriggerEvent('chat:addMessage', { color = { 34, 211, 238 }, multiline = true, args = { '📢 ANNONCE', message } })
    notify(message, 'warning', '📢 Annonce du staff')
    PlaySoundFrontend(-1, 'CHECKPOINT_PERFECT', 'HUD_MINI_GAME_SOUNDSET', true)
end)

-- 29. Soin
RegisterNetEvent('rppanel_link:heal', function()
    local ped = PlayerPedId()
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    ClearPedBloodDamage(ped)
    SetPlayerSprint(PlayerId(), true)
    notify(Config.Locale.healed, 'success')
end)

-- 28. Réanimation de secours (si aucun script d'ambulance n'est détecté)
RegisterNetEvent('rppanel_link:revive', function()
    local ped = PlayerPedId()
    local c = GetEntityCoords(ped)
    NetworkResurrectLocalPlayer(c.x, c.y, c.z, GetEntityHeading(ped), true, false)
    SetEntityHealth(PlayerPedId(), GetEntityMaxHealth(PlayerPedId()))
    ClearPedTasksImmediately(PlayerPedId())
    ClearPedBloodDamage(PlayerPedId())
end)

-- 30. Téléportation (avec véhicule si le joueur conduit)
RegisterNetEvent('rppanel_link:teleport', function(x, y, z)
    local ped = PlayerPedId()
    local entity = ped
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped then entity = veh end
    DoScreenFadeOut(400)
    while not IsScreenFadedOut() do Wait(10) end
    RequestCollisionAtCoord(x, y, z)
    SetEntityCoords(entity, x, y, z, false, false, false, false)
    local timeout = GetGameTimer() + 3000
    while not HasCollisionLoadedAroundEntity(entity) and GetGameTimer() < timeout do Wait(10) end
    DoScreenFadeIn(400)
end)

-- 31. Gel / dégel
RegisterNetEvent('rppanel_link:freeze', function(state)
    frozen = state and true or false
    local ped = PlayerPedId()
    FreezeEntityPosition(ped, frozen)
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 then FreezeEntityPosition(veh, frozen) end
    notify(frozen and Config.Locale.frozen or Config.Locale.unfrozen, frozen and 'warning' or 'success')
end)

CreateThread(function()
    while true do
        if frozen then
            DisableControlAction(0, 24, true) -- tir
            DisableControlAction(0, 25, true) -- visée
            DisableControlAction(0, 75, true) -- sortir du véhicule
            Wait(0)
        else
            Wait(500)
        end
    end
end)

-- 32-33. Météo / heure (repli si aucun script de synchro)
RegisterNetEvent('rppanel_link:weather', function(weather)
    SetWeatherTypeOverTime(weather, 15.0)
end)
RegisterNetEvent('rppanel_link:time', function(hour, minute)
    NetworkOverrideClockTime(hour, minute, 0)
end)

-- 51. Armure
RegisterNetEvent('rppanel_link:armor', function(amount)
    SetPedArmour(PlayerPedId(), tonumber(amount) or 100)
end)

-- 53. Retrait des armes (natif, en complément de l'inventaire)
RegisterNetEvent('rppanel_link:remove_weapons', function()
    RemoveAllPedWeapons(PlayerPedId(), true)
    notify(Config.Locale.weapons_removed or 'Tes armes ont été retirées par le staff.', 'warning')
end)

-- 54. Apparition d'un véhicule (le joueur est placé au volant)
RegisterNetEvent('rppanel_link:spawn_vehicle', function(model)
    local hash = GetHashKey(model)
    if not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then
        notify((Config.Locale.vehicle_unknown or 'Modèle de véhicule inconnu : %s'):format(model), 'error')
        return
    end
    RequestModel(hash)
    local timeout = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < timeout do Wait(10) end
    if not HasModelLoaded(hash) then return end
    local ped = PlayerPedId()
    local old = GetVehiclePedIsIn(ped, false)
    if old ~= 0 and GetPedInVehicleSeat(old, -1) == ped then
        SetEntityAsMissionEntity(old, true, true)
        DeleteVehicle(old)
    end
    local c = GetEntityCoords(ped)
    local veh = CreateVehicle(hash, c.x, c.y, c.z + 0.5, GetEntityHeading(ped), true, false)
    SetVehicleOnGroundProperly(veh)
    SetVehicleNumberPlateText(veh, 'RPPANEL')
    SetVehicleEngineOn(veh, true, true, false)
    TaskWarpPedIntoVehicle(ped, veh, -1)
    SetModelAsNoLongerNeeded(hash)
    notify((Config.Locale.vehicle_spawned or 'Véhicule livré par le staff : %s'):format(model), 'success')
end)

-- 55. Réparation du véhicule
RegisterNetEvent('rppanel_link:repair_vehicle', function()
    local veh = GetVehiclePedIsIn(PlayerPedId(), false)
    if veh == 0 then return end
    SetVehicleFixed(veh)
    SetVehicleDeformationFixed(veh)
    SetVehicleEngineHealth(veh, 1000.0)
    SetVehicleBodyHealth(veh, 1000.0)
    SetVehiclePetrolTankHealth(veh, 1000.0)
    SetVehicleDirtLevel(veh, 0.0)
    SetVehicleUndriveable(veh, false)
    notify(Config.Locale.vehicle_repaired or 'Ton véhicule a été réparé par le staff.', 'success')
end)

-- 63. Compte à rebours de redémarrage affiché en haut de l'écran
local restartEnd, restartLabel = nil, nil
RegisterNetEvent('rppanel_link:restart_countdown', function(seconds, label)
    seconds = tonumber(seconds) or 0
    if seconds <= 0 then restartEnd = nil return end
    restartEnd = GetGameTimer() + seconds * 1000
    restartLabel = label or 'Redémarrage du serveur'
end)

CreateThread(function()
    while true do
        if restartEnd then
            local left = math.floor((restartEnd - GetGameTimer()) / 1000)
            if left < 0 then
                restartEnd = nil
            else
                SetTextFont(4)
                SetTextScale(0.0, 0.45)
                SetTextColour(34, 211, 238, 230)
                SetTextOutline()
                SetTextCentre(true)
                BeginTextCommandDisplayText('STRING')
                AddTextComponentSubstringPlayerName(('🔮 %s dans %02d:%02d'):format(restartLabel, left // 60, left % 60))
                EndTextCommandDisplayText(0.5, 0.02)
            end
            Wait(0)
        else
            Wait(1000)
        end
    end
end)

-- 42. Détection des morts
CreateThread(function()
    local wasDead = false
    while true do
        Wait(500)
        local ped = PlayerPedId()
        local dead = IsEntityDead(ped) or IsPedFatallyInjured(ped)
        if dead and not wasDead then
            local killerPed = GetPedSourceOfDeath(ped)
            local weapon = GetPedCauseOfDeath(ped)
            local killerId = 0
            if killerPed ~= 0 and IsEntityAPed(killerPed) and IsPedAPlayer(killerPed) then
                killerId = GetPlayerServerId(NetworkGetPlayerIndexFromPed(killerPed))
            end
            TriggerServerEvent('rppanel_link:died', killerId, weapon, killerPed ~= 0 and 'tué' or 'accident')
        end
        wasDead = dead
    end
end)
