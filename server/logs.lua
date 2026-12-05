-- Logs envoyés au site : chat, morts, ressources, explosions, métiers (41 à 47)
local started = false
CreateThread(function() Wait(10000) started = true end)

-- 41. Chat
AddEventHandler('chatMessage', function(src, author, message)
    if not Feature('chat_logs') or type(message) ~= 'string' or message:sub(1, 1) == '/' then return end
    Rpp.log('chat', Rpp.licenseOf(src), ('%s : %s'):format(author or GetPlayerName(src) or '?', message:sub(1, 300)))
end)

-- 42. Morts / kills (signalés par le client, limités à 1 toutes les 3 s par joueur)
local lastDeath = {}
RegisterNetEvent('rppanel_link:died', function(killer, weapon, cause)
    local src = source
    if not Feature('death_logs') then return end
    local now = os.time()
    if lastDeath[src] and now - lastDeath[src] < 3 then return end
    lastDeath[src] = now
    local victim = GetPlayerName(src) or ('#' .. src)
    killer = tonumber(killer)
    local msg
    if killer and killer > 0 and killer ~= src and GetPlayerName(killer) then
        msg = ('%s a été tué par %s (arme %s)'):format(victim, GetPlayerName(killer), tostring(weapon))
    else
        msg = ('%s est mort (%s)'):format(victim, tostring(cause or 'cause inconnue'))
    end
    Rpp.log("death", Rpp.licenseOf(src), msg, { killer = (killer and killer > 0) and Rpp.licenseOf(killer) or nil, weapon = weapon })
end)

AddEventHandler('playerDropped', function()
    lastDeath[source] = nil
end)

-- 44. Ressources démarrées / arrêtées
AddEventHandler('onResourceStart', function(res)
    if Feature('resource_logs') and started and res ~= GetCurrentResourceName() then
        Rpp.log('resource', nil, 'Ressource démarrée : ' .. res)
    end
end)
AddEventHandler('onResourceStop', function(res)
    if Feature('resource_logs') and res ~= GetCurrentResourceName() then
        Rpp.log('resource', nil, 'Ressource arrêtée : ' .. res)
    end
end)

-- 45. Explosions (regroupées par joueur sur 5 s pour éviter le spam)
local burst = {}
AddEventHandler('explosionEvent', function(sender, ev)
    if not Feature('explosion_logs') then return end
    local src = tonumber(sender)
    local b = burst[src]
    if b then b.count = b.count + 1 return end
    burst[src] = { count = 1, type = ev and ev.explosionType, x = ev and ev.posX, y = ev and ev.posY, z = ev and ev.posZ }
    SetTimeout(5000, function()
        local e = burst[src]
        burst[src] = nil
        if not e then return end
        Rpp.log('explosion', Rpp.licenseOf(src), ('%s : %d explosion(s) de type %s vers %.0f, %.0f, %.0f'):format(
            GetPlayerName(src) or ('#' .. tostring(src)), e.count, tostring(e.type), e.x or 0, e.y or 0, e.z or 0),
            { count = e.count, type = e.type })
    end)
end)

-- 46. Changements de métier
AddEventHandler('esx:setJob', function(src, job, lastJob)
    if not Feature('job_logs') or not job then return end
    Rpp.log('job', Rpp.licenseOf(src), ('%s : %s (%s) -> %s (%s)'):format(GetPlayerName(src) or src,
        lastJob and lastJob.name or '?', lastJob and lastJob.grade or '?', job.name, job.grade))
end)
AddEventHandler('QBCore:Server:OnJobUpdate', function(src, job)
    if not Feature('job_logs') or not job then return end
    Rpp.log('job', Rpp.licenseOf(src), ('%s : nouveau métier %s (%s)'):format(GetPlayerName(src) or src, job.name,
        type(job.grade) == 'table' and job.grade.level or job.grade))
end)
