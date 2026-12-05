-- État partagé : joueurs connectés, notifications, file de logs (avec mode secours)
Rpp = {
    players = {},        -- [source] = { license, discord, steam, name, joinedAt, minutes }
    pendingWelcome = {}, -- [license] = message de bienvenue renvoyé par le cœur
    logQueue = {},
}
local MAX_QUEUE = 500

function Rpp.identifiers(src)
    local out = {}
    for _, id in ipairs(GetPlayerIdentifiers(src) or {}) do
        local kind = id:match('^(%w+):')
        if kind == 'license' then out.license = id
        elseif kind == 'discord' then out.discord = id
        elseif kind == 'steam' then out.steam = id
        elseif kind == 'fivem' then out.fivem = id end
    end
    return out
end

function Rpp.findByLicense(license)
    for src, p in pairs(Rpp.players) do
        if p.license == license then return src end
    end
    return nil
end

function Rpp.licenseOf(src)
    local p = Rpp.players[tonumber(src)]
    return p and p.license or Rpp.identifiers(src).license
end

--- Notification joueur (ox_lib / natif / chat selon Config.Notify, géré côté client)
function Rpp.notify(src, message, kind, title)
    TriggerClientEvent('rppanel_link:notify', src, message, kind or 'inform', title)
end

function Rpp.chat(src, message, color)
    TriggerClientEvent('chat:addMessage', src, {
        color = color or { 59, 130, 246 },
        multiline = true,
        args = { Config.ServerName, message },
    })
end

--- Log mis en file puis envoyé par lots (conservé si le cœur est injoignable)
function Rpp.log(kind, license, message, data)
    if #Rpp.logQueue >= MAX_QUEUE then table.remove(Rpp.logQueue, 1) end
    Rpp.logQueue[#Rpp.logQueue + 1] = { type = kind, license = license, message = message, data = data }
end

--- Exécute une fonction protégée ; les erreurs sont remontées au site (fonctionnalité 47)
function Rpp.safe(label, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        print(('^1[rppanel_link] Erreur dans %s : %s^7'):format(label, tostring(err)))
        if Feature('error_logs') then Rpp.log('error', nil, ('Erreur script (%s) : %s'):format(label, tostring(err))) end
    end
    return ok, err
end

-- Envoi groupé des logs
CreateThread(function()
    while true do
        Wait((Config.LogFlushInterval or 5) * 1000)
        if #Rpp.logQueue > 0 then
            local batch = {}
            for i = 1, math.min(#Rpp.logQueue, 200) do batch[i] = Rpp.logQueue[i] end
            local count = #batch
            local ok = RppApi.await('POST', '/fivem/logs', { logs = batch }, 10000)
            if ok then
                for _ = 1, count do table.remove(Rpp.logQueue, 1) end
            end
        end
    end
end)

-- Vérifications au démarrage
CreateThread(function()
    Wait(500)
    if not RppApi.keyIsValid() then
        print('^1[rppanel_link] Clé API invalide : RPPAPI- suivi de 25 caractères (Config.ApiKey ou set rpp_api_key).^7')
        return
    end
    local ok, data = RppApi.await('GET', '/fivem/config', nil, 8000)
    if ok then
        print(('^2[rppanel_link] Connecté au cœur RP Panel (%s).^7'):format(data.server_name or '?'))
    else
        print(('^3[rppanel_link] Cœur RP Panel injoignable pour l\'instant : %s^7'):format(data and data.message or '?'))
    end
end)

exports('getApiStatus', function() return RppApi.online end)
exports('log', function(kind, src, message) Rpp.log(kind, src and Rpp.licenseOf(src) or nil, message) end)
