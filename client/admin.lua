-- Menu staff en jeu, côté joueur : affichage du menu et outils du staff (noclip, invincibilité, observation…).
-- Rien ne s'active ici sans un événement du serveur, qui a lui-même demandé l'accord du cœur.

local open = false
local isStaff = false
local pending = {}        -- [n° de requête] = fonction de retour
local nextReq = 0
local tools = { noclip = false, godmode = false, invisible = false, names = false }
local spectating = nil    -- { target, back = position de départ }

local function notify(message, kind) TriggerEvent('rppanel_link:notify', message, kind or 'inform') end

local function request(event, cb, ...)
    nextReq = nextReq + 1
    local req = nextReq
    pending[req] = cb
    TriggerServerEvent(event, req, ...)
    -- L'interface attend toujours une réponse : sans nouvelle du serveur, on lui répond nous-mêmes
    SetTimeout(12000, function()
        if pending[req] then
            pending[req] = nil
            cb({ ok = false, message = 'Le serveur ne répond pas.' })
        end
    end)
end

local function setOpen(state)
    open = state
    SetNuiFocus(state, state)
    if not state then SendNUIMessage({ type = 'close' }) end
end

-- ------------------------------------------------------------------ ouverture
local menu = Config.AdminMenu or {}
RegisterCommand(menu.command or 'rpadmin', function()
    if open then setOpen(false) return end
    TriggerServerEvent('rppanel_link:admin:open')
end, false)
if menu.key and menu.key ~= '' then
    RegisterKeyMapping(menu.command or 'rpadmin', 'Menu staff RP Panel', 'keyboard', menu.key)
end

RegisterNetEvent('rppanel_link:admin:staff', function(state) isStaff = state and true or false
    if not isStaff then
        if open then setOpen(false) end
        -- Rôle retiré : tout ce qui était actif s'arrête
        for name, on in pairs(tools) do if on then TriggerEvent('rppanel_link:admin:tool', name, { state = false }) end end
        if spectating then TriggerEvent('rppanel_link:admin:tool', 'spectate', { stop = true }) end
    end
end)

RegisterNetEvent('rppanel_link:admin:show', function(data)
    isStaff = true
    data.tools = tools
    data.spectating = spectating ~= nil
    setOpen(true)
    SendNUIMessage({ type = 'open', data = data })
end)

RegisterNetEvent('rppanel_link:admin:result', function(req, ok, message, data)
    local cb = pending[req]
    pending[req] = nil
    if cb then cb({ ok = ok, message = message, data = data }) end
end)

-- ------------------------------------------------------------------ échanges avec l'interface
RegisterNUICallback('close', function(_, cb) setOpen(false) cb({}) end)

RegisterNUICallback('action', function(body, cb)
    request('rppanel_link:admin:action', cb, body.type, body.target, body.payload or {})
end)
RegisterNUICallback('players', function(_, cb) request('rppanel_link:admin:players', cb) end)
RegisterNUICallback('player', function(body, cb) request('rppanel_link:admin:player', cb, body.id) end)
RegisterNUICallback('reports', function(_, cb) request('rppanel_link:admin:reports', cb) end)
RegisterNUICallback('report', function(body, cb) request('rppanel_link:admin:report', cb, body.id, body.message, body.close) end)

-- ------------------------------------------------------------------ outils
local function groundAt(x, y)
    for z = 1000.0, 0.0, -25.0 do
        RequestCollisionAtCoord(x, y, z)
        Wait(20)
        local found, gz = GetGroundZFor_3dCoord(x, y, z, false)
        if found then return gz + 1.0 end
    end
    return nil
end

local function moveTo(x, y, z)
    local ped = PlayerPedId()
    local entity = ped
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped then entity = veh end
    SetEntityCoords(entity, x, y, z, false, false, false, false)
end

local function stopSpectate()
    if not spectating then return end
    local s = spectating
    spectating = nil
    NetworkSetInSpectatorMode(false, PlayerPedId())
    local ped = PlayerPedId()
    SetEntityCoords(ped, s.back.x, s.back.y, s.back.z, false, false, false, false)
    FreezeEntityPosition(ped, false)
    SetEntityCollision(ped, true, true)
    if not tools.invisible then SetEntityVisible(ped, true, false) end
    if not tools.godmode then SetEntityInvincible(ped, false) end
    SendNUIMessage({ type = 'state', spectating = false })
    notify(Config.Locale.spectate_stop)
end

local function startSpectate(target, coords)
    if spectating then stopSpectate() end
    local ped = PlayerPedId()
    local back = GetEntityCoords(ped)
    spectating = { target = target, back = back }
    SetEntityVisible(ped, false, false)
    SetEntityInvincible(ped, true)
    SetEntityCollision(ped, false, false)
    FreezeEntityPosition(ped, true)
    -- On se place sous le joueur observé pour que le jeu charge sa zone
    if coords then SetEntityCoords(ped, coords.x, coords.y, coords.z - 30.0, false, false, false, false) end
    CreateThread(function()
        local player, limit = -1, GetGameTimer() + 6000
        while spectating and spectating.target == target and GetGameTimer() < limit do
            player = GetPlayerFromServerId(target)
            if player ~= -1 and DoesEntityExist(GetPlayerPed(player)) then break end
            Wait(100)
        end
        if not spectating or spectating.target ~= target then return end
        if player == -1 or not DoesEntityExist(GetPlayerPed(player)) then
            stopSpectate()
            notify('Joueur introuvable autour de sa position.', 'error')
            return
        end
        NetworkSetInSpectatorMode(true, GetPlayerPed(player))
        SendNUIMessage({ type = 'state', spectating = true })
        -- Le joueur observé s'est déconnecté ou a changé de zone : on revient
        while spectating and spectating.target == target do
            local p = GetPlayerFromServerId(target)
            if p == -1 then stopSpectate() break end
            Wait(1000)
        end
    end)
end

RegisterNetEvent('rppanel_link:admin:tool', function(name, data)
    data = data or {}
    if name == 'spectate' then
        if data.stop then stopSpectate() else startSpectate(tonumber(data.target), data.coords) end
        return
    end
    if name == 'tp_waypoint' then
        local blip = GetFirstBlipInfoId(8)
        if not DoesBlipExist(blip) then notify(Config.Locale.no_waypoint, 'error') return end
        local c = GetBlipInfoIdCoord(blip)
        CreateThread(function()
            DoScreenFadeOut(300)
            while not IsScreenFadedOut() do Wait(10) end
            moveTo(c.x, c.y, 800.0)
            local z = groundAt(c.x, c.y)
            moveTo(c.x, c.y, z or 100.0)
            DoScreenFadeIn(300)
        end)
        return
    end
    if tools[name] == nil then return end
    tools[name] = data.state == true
    local ped = PlayerPedId()
    if name == 'godmode' then SetEntityInvincible(ped, tools.godmode)
    elseif name == 'invisible' then SetEntityVisible(ped, not tools.invisible, false)
    elseif name == 'noclip' then
        FreezeEntityPosition(ped, tools.noclip)
        SetEntityCollision(ped, not tools.noclip, not tools.noclip)
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 then
            FreezeEntityPosition(veh, tools.noclip)
            SetEntityCollision(veh, not tools.noclip, not tools.noclip)
        end
        if not tools.noclip and not tools.godmode then SetEntityInvincible(ped, false) end
    end
    SendNUIMessage({ type = 'state', tools = tools })
end)

-- Noclip : Z/Q/S/D (ou W/A/S/D) pour se déplacer dans la direction de la caméra, Espace / Ctrl pour monter / descendre, Maj pour accélérer
CreateThread(function()
    while true do
        if tools.noclip and not open then
            local ped = PlayerPedId()
            local entity = ped
            local veh = GetVehiclePedIsIn(ped, false)
            if veh ~= 0 then entity = veh end
            FreezeEntityPosition(entity, true)
            SetEntityCollision(entity, false, false)
            SetEntityInvincible(ped, true)
            local rot = GetGameplayCamRot(2)
            local rz, rx = math.rad(rot.z), math.rad(rot.x)
            local fwd = vector3(-math.sin(rz) * math.cos(rx), math.cos(rz) * math.cos(rx), math.sin(rx))
            local right = vector3(math.cos(rz), math.sin(rz), 0.0)
            local speed = IsControlPressed(0, 21) and 4.0 or (IsControlPressed(0, 19) and 0.25 or 1.2)
            local pos = GetEntityCoords(entity)
            local move = vector3(0.0, 0.0, 0.0)
            if IsControlPressed(0, 32) then move = move + fwd end
            if IsControlPressed(0, 33) then move = move - fwd end
            if IsControlPressed(0, 35) then move = move + right end
            if IsControlPressed(0, 34) then move = move - right end
            if IsControlPressed(0, 22) then move = move + vector3(0.0, 0.0, 1.0) end
            if IsControlPressed(0, 36) then move = move - vector3(0.0, 0.0, 1.0) end
            pos = pos + move * speed
            SetEntityCoordsNoOffset(entity, pos.x, pos.y, pos.z, true, true, true)
            SetEntityHeading(entity, rot.z)
            Wait(0)
        else
            Wait(300)
        end
    end
end)

-- Invincibilité et invisibilité : réappliquées, car le jeu les remet à zéro (réapparition, changement de tenue)
CreateThread(function()
    while true do
        if tools.godmode or tools.invisible then
            local ped = PlayerPedId()
            if tools.godmode then SetEntityInvincible(ped, true) end
            if tools.invisible then SetEntityVisible(ped, false, false) end
            Wait(500)
        else
            Wait(1500)
        end
    end
end)

-- Noms et numéros au-dessus des joueurs proches
CreateThread(function()
    while true do
        if tools.names then
            local me = GetEntityCoords(PlayerPedId())
            for _, player in ipairs(GetActivePlayers()) do
                local ped = GetPlayerPed(player)
                local c = GetEntityCoords(ped)
                if #(me - c) < 150.0 then
                    local onScreen, sx, sy = World3dToScreen2d(c.x, c.y, c.z + 1.05)
                    if onScreen then
                        SetTextScale(0.0, 0.32)
                        SetTextFont(4)
                        SetTextColour(255, 255, 255, 230)
                        SetTextOutline()
                        SetTextCentre(true)
                        BeginTextCommandDisplayText('STRING')
                        AddTextComponentSubstringPlayerName(('[%d] %s'):format(GetPlayerServerId(player), GetPlayerName(player)))
                        EndTextCommandDisplayText(sx, sy)
                    end
                end
            end
            Wait(0)
        else
            Wait(800)
        end
    end
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if open then SetNuiFocus(false, false) end
    local ped = PlayerPedId()
    if spectating then NetworkSetInSpectatorMode(false, ped) SetEntityCoords(ped, spectating.back.x, spectating.back.y, spectating.back.z, false, false, false, false) end
    FreezeEntityPosition(ped, false)
    SetEntityCollision(ped, true, true)
    SetEntityVisible(ped, true, false)
    SetEntityInvincible(ped, false)
end)
