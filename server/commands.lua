-- Commandes joueurs : /report (48), /lier (20), /code (39), /staff et /site (50) + console
local lastReport = {}

local function reply(src, msg, kind)
    if src == 0 then print('[rppanel_link] ' .. msg) return end
    Rpp.notify(src, msg, kind or 'inform')
    Rpp.chat(src, msg)
end

local function player(src)
    local p = Rpp.players[src]
    if p then return p end
    local ids = Rpp.identifiers(src)
    return ids.license and { license = ids.license, name = GetPlayerName(src) } or nil
end

RegisterCommand(Config.Commands.report, function(src, args)
    if src == 0 or not Feature('reports') then return end
    local message = table.concat(args, ' ')
    if #message < 3 then return reply(src, Config.Locale.report_usage, 'error') end
    local now = os.time()
    if lastReport[src] and now - lastReport[src] < Config.ReportCooldown then
        return reply(src, Config.Locale.report_cooldown:format(Config.ReportCooldown - (now - lastReport[src])), 'error')
    end
    lastReport[src] = now
    local p = player(src)
    RppApi.post('/fivem/report', { license = p and p.license, name = GetPlayerName(src), message = message:sub(1, 1000) }, function(ok, data)
        if ok then reply(src, Config.Locale.report_sent:format(data.id), 'success')
        else lastReport[src] = nil reply(src, data.message or Config.Locale.error, 'error') end
    end)
end, false)

RegisterCommand(Config.Commands.link, function(src)
    if src == 0 or not Feature('account_link') then return end
    local p = player(src)
    if not p then return reply(src, Config.Locale.no_license, 'error') end
    RppApi.post('/fivem/link', { license = p.license, name = GetPlayerName(src) }, function(ok, data)
        if ok then reply(src, Config.Locale.link_code:format(data.code), 'success')
        else reply(src, data.message or Config.Locale.error, 'error') end
    end)
end, false)

RegisterCommand(Config.Commands.gift, function(src, args)
    if src == 0 or not Feature('gift_codes') then return end
    local code = args[1]
    if not code or #code < 3 then return reply(src, Config.Locale.gift_usage, 'error') end
    local p = player(src)
    if not p then return reply(src, Config.Locale.no_license, 'error') end
    RppApi.post('/fivem/redeem', { code = code, license = p.license, name = GetPlayerName(src) }, function(ok, data)
        if not ok then return reply(src, data.message or Config.Locale.error, 'error') end
        Rpp.safe('gift_code', function()
            local given, summary, failed = Rewards.give(src, data.rewards)
            reply(src, Config.Locale.gift_ok:format(data.code, summary), given and 'success' or 'error')
            if #failed > 0 then Rpp.log('error', p.license, 'Code ' .. data.code .. ' : ' .. table.concat(failed, ' ; ')) end
        end)
    end)
end, false)

RegisterCommand(Config.Commands.staff, function(src)
    if not Feature('info_commands') then return end
    RppApi.get('/fivem/staff', function(ok, list)
        if not ok then return reply(src, Config.Locale.error, 'error') end
        if #list == 0 then return reply(src, Config.Locale.staff_none) end
        local names = {}
        for _, s in ipairs(list) do names[#names + 1] = ('%s (#%s)'):format(s.name, s.source) end
        reply(src, Config.Locale.staff_list:format(table.concat(names, ', ')))
    end)
end, false)

RegisterCommand(Config.Commands.site, function(src)
    if not Feature('info_commands') then return end
    for _, l in ipairs(Config.Links) do reply(src, ('%s : %s'):format(l.label, l.url)) end
end, false)

-- Console serveur : état de la liaison et liste des 65 fonctionnalités
RegisterCommand('rppstatus', function(src)
    if src ~= 0 then return end
    print(('[rppanel_link] Cœur : %s · framework : %s · joueurs suivis : %d · logs en attente : %d%s'):format(
        RppApi.online and '^2en ligne^7' or '^1injoignable^7', Fw.name, (function() local n = 0 for _ in pairs(Rpp.players) do n = n + 1 end return n end)(),
        #Rpp.logQueue, RppApi.lastError and (' · dernière erreur : ' .. tostring(RppApi.lastError.message)) or ''))
end, true)

RegisterCommand('rppfeatures', function(src)
    if src ~= 0 then return end
    local on = 0
    for _, f in ipairs(RppFeatures) do
        local enabled = Feature(f[2])
        if enabled then on = on + 1 end
        print(('%s%2d. %-18s %s^7'):format(enabled and '^2' or '^1', f[1], f[2], f[3]))
    end
    print(('[rppanel_link] %d / %d fonctionnalités actives'):format(on, #RppFeatures))
end, true)
