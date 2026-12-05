-- Remise des récompenses : boutique (36), votes (37), Coins (38), codes (39), temps de jeu (40)
Rewards = {}

local function describe(r)
    if r.type == 'money' then return ('%d $ (%s)'):format(r.amount, r.account == 'bank' and 'banque' or r.account) end
    if r.type == 'item' then return ('%dx %s'):format(r.count, r.name) end
    if r.type == 'coins' then return ('%d Coins'):format(r.amount) end
    if r.type == 'vehicle' then return 'véhicule ' .. tostring(r.model) end
    if r.type == 'event' then return 'bonus' end
    return '?'
end

--- Donne une liste de récompenses ; renvoie ok (au moins une réussie), résumé, détail des échecs
function Rewards.give(src, list)
    local given, failed = {}, {}
    for _, r in ipairs(list or {}) do
        local ok, msg
        if r.type == 'money' then
            ok, msg = Fw.addMoney(src, r.account or 'money', tonumber(r.amount) or 0)
        elseif r.type == 'item' then
            ok, msg = Fw.addItem(src, r.name, tonumber(r.count) or 1)
        elseif r.type == 'coins' then
            if not Feature('coins') then ok, msg = false, 'Coins désactivés'
            else ok, msg = Config.GiveCoins(src, tonumber(r.amount) or 0) end
        elseif r.type == 'vehicle' then
            ok, msg = Config.GiveVehicle(src, r.model)
        elseif r.type == 'event' then
            TriggerEvent(r.name, src)
            ok = true
        else
            ok, msg = false, 'type inconnu ' .. tostring(r.type)
        end
        if ok then given[#given + 1] = describe(r) else failed[#failed + 1] = describe(r) .. ' : ' .. tostring(msg) end
    end
    local summary = #given > 0 and table.concat(given, ', ') or 'rien'
    return #given > 0 or #list == 0, summary, failed
end

-- Récompense de temps de jeu (40)
CreateThread(function()
    while true do
        Wait(60000)
        local cfg = Config.PlaytimeReward
        if Feature('playtime_rewards') and cfg and (cfg.minutes or 0) > 0 then
            for src, p in pairs(Rpp.players) do
                p.minutes = (p.minutes or 0) + 1
                if p.minutes % cfg.minutes == 0 then
                    Rpp.safe('playtime_reward', function()
                        local ok, summary = Rewards.give(src, cfg.rewards)
                        if ok then
                            Rpp.notify(src, cfg.message or ('Récompense de temps de jeu : ' .. summary), 'success')
                            Rpp.log('gift', p.license, ('%s : récompense de temps de jeu (%s)'):format(p.name, summary))
                        end
                    end)
                end
            end
        end
    end
end)
