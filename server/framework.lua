-- Abstraction ESX / QBCore / standalone (+ ox_inventory pour les items)
Fw = { name = 'standalone', obj = nil }

local function detect()
    local wanted = Config.Framework or 'auto'
    if (wanted == 'auto' or wanted == 'esx') and GetResourceState('es_extended') == 'started' then
        local ok, esx = pcall(function() return exports['es_extended']:getSharedObject() end)
        if ok and esx then Fw.name, Fw.obj = 'esx', esx return end
    end
    if (wanted == 'auto' or wanted == 'qbcore') and GetResourceState('qb-core') == 'started' then
        local ok, qb = pcall(function() return exports['qb-core']:GetCoreObject() end)
        if ok and qb then Fw.name, Fw.obj = 'qbcore', qb return end
    end
    Fw.name, Fw.obj = 'standalone', nil
end

local function oxInventory()
    return GetResourceState('ox_inventory') == 'started'
end

local function player(src)
    if Fw.name == 'esx' then return Fw.obj.GetPlayerFromId(src) end
    if Fw.name == 'qbcore' then return Fw.obj.Functions.GetPlayer(src) end
    return nil
end

local QB_ACCOUNTS = { money = 'cash', bank = 'bank', black_money = 'crypto' }

--- Données synchronisées avec le site (métier, argent)
function Fw.playerData(src)
    local p = player(src)
    if not p then return {} end
    if Fw.name == 'esx' then
        local cash, bank = 0, 0
        if p.getAccount then
            local a = p.getAccount('money'); cash = a and a.money or 0
            local b = p.getAccount('bank'); bank = b and b.money or 0
        end
        return { job = p.job and p.job.name, grade = p.job and p.job.grade, cash = cash, bank = bank }
    end
    local pd = p.PlayerData or {}
    return {
        job = pd.job and pd.job.name,
        grade = pd.job and pd.job.grade and (pd.job.grade.level or pd.job.grade) or 0,
        cash = pd.money and pd.money.cash or 0,
        bank = pd.money and pd.money.bank or 0,
    }
end

function Fw.addMoney(src, account, amount)
    local p = player(src)
    if not p then return false, 'Joueur non chargé ou framework absent' end
    if Fw.name == 'esx' then
        p.addAccountMoney(account, amount, Config.ServerName)
        return true, ('%d $ ajoutés (%s)'):format(amount, account)
    end
    local acc = QB_ACCOUNTS[account]
    p.Functions.AddMoney(acc, amount, 'rppanel-panel')
    return true, ('%d $ ajoutés (%s)'):format(amount, acc)
end

function Fw.removeMoney(src, account, amount)
    local p = player(src)
    if not p then return false, 'Joueur non chargé ou framework absent' end
    if Fw.name == 'esx' then
        local a = p.getAccount(account)
        if not a then return false, 'Compte inconnu : ' .. account end
        local take = math.min(a.money, amount)
        p.removeAccountMoney(account, take, Config.ServerName)
        return true, ('%d $ retirés (%s)'):format(take, account)
    end
    local acc = QB_ACCOUNTS[account]
    local ok = p.Functions.RemoveMoney(acc, amount, 'rppanel-panel')
    return ok ~= false, ok ~= false and ('%d $ retirés (%s)'):format(amount, acc) or 'Fonds insuffisants'
end

function Fw.addItem(src, item, count)
    if oxInventory() then
        if not exports.ox_inventory:Items(item) then return false, 'Item inconnu : ' .. item end
        if not exports.ox_inventory:CanCarryItem(src, item, count) then return false, 'Inventaire plein' end
        local ok, resp = exports.ox_inventory:AddItem(src, item, count)
        return ok and true or false, ok and ('%dx %s donné(s)'):format(count, item) or ('Échec ox_inventory : ' .. tostring(resp))
    end
    local p = player(src)
    if not p then return false, 'Joueur non chargé ou framework absent' end
    if Fw.name == 'esx' then
        if p.canCarryItem and not p.canCarryItem(item, count) then return false, 'Inventaire plein' end
        p.addInventoryItem(item, count)
        return true, ('%dx %s donné(s)'):format(count, item)
    end
    local ok = p.Functions.AddItem(item, count)
    return ok and true or false, ok and ('%dx %s donné(s)'):format(count, item) or 'Item inconnu ou inventaire plein'
end

function Fw.removeItem(src, item, count)
    if oxInventory() then
        local has = exports.ox_inventory:GetItemCount(src, item) or 0
        if has <= 0 then return false, 'Le joueur ne possède pas ' .. item end
        local take = math.min(has, count)
        exports.ox_inventory:RemoveItem(src, item, take)
        return true, ('%dx %s retiré(s)'):format(take, item)
    end
    local p = player(src)
    if not p then return false, 'Joueur non chargé ou framework absent' end
    if Fw.name == 'esx' then
        local it = p.getInventoryItem(item)
        if not it or it.count <= 0 then return false, 'Le joueur ne possède pas ' .. item end
        local take = math.min(it.count, count)
        p.removeInventoryItem(item, take)
        return true, ('%dx %s retiré(s)'):format(take, item)
    end
    local ok = p.Functions.RemoveItem(item, count)
    return ok and true or false, ok and ('%dx %s retiré(s)'):format(count, item) or "Item absent de l'inventaire"
end

function Fw.setJob(src, job, grade)
    local p = player(src)
    if not p then return false, 'Joueur non chargé ou framework absent' end
    if Fw.name == 'esx' then
        if Fw.obj.DoesJobExist and not Fw.obj.DoesJobExist(job, grade) then return false, ('Métier/grade inexistant : %s %d'):format(job, grade) end
        p.setJob(job, grade)
        return true, ('Métier défini : %s (%d)'):format(job, grade)
    end
    local ok = p.Functions.SetJob(job, grade)
    return ok ~= false, ok ~= false and ('Métier défini : %s (%d)'):format(job, grade) or 'Métier inexistant'
end

--- Armes : item ox_inventory / QBCore (weapon_xxx), loadout ESX, sinon native
function Fw.addWeapon(src, weapon, ammo)
    local item = weapon:lower()
    if oxInventory() then
        if not exports.ox_inventory:Items(item) and not exports.ox_inventory:Items(weapon) then return false, 'Arme inconnue pour ox_inventory : ' .. weapon end
        local name = exports.ox_inventory:Items(weapon) and weapon or item
        local ok, resp = exports.ox_inventory:AddItem(src, name, 1)
        if ok and ammo > 0 then
            local data = exports.ox_inventory:Items(name)
            local ammoName = data and data.ammoname
            if ammoName then exports.ox_inventory:AddItem(src, ammoName, ammo) end
        end
        return ok and true or false, ok and (weapon .. ' donnée') or ('Échec ox_inventory : ' .. tostring(resp))
    end
    local p = player(src)
    if Fw.name == 'esx' and p then
        if p.hasWeapon and p.hasWeapon(weapon) then return false, 'Le joueur possède déjà ' .. weapon end
        p.addWeapon(weapon, ammo)
        return true, ('%s donnée (%d munitions)'):format(weapon, ammo)
    end
    if Fw.name == 'qbcore' and p then
        local ok = p.Functions.AddItem(item, 1)
        return ok and true or false, ok and (weapon .. ' donnée') or 'Arme inconnue ou inventaire plein'
    end
    GiveWeaponToPed(GetPlayerPed(src), GetHashKey(weapon), ammo, false, true)
    return true, ('%s donnée (%d munitions)'):format(weapon, ammo)
end

function Fw.removeWeapons(src)
    local p = player(src)
    if oxInventory() then
        local removed = 0
        for _, it in pairs(exports.ox_inventory:GetInventoryItems(src) or {}) do
            if type(it) == 'table' and it.name and it.name:upper():find('^WEAPON_') then
                exports.ox_inventory:RemoveItem(src, it.name, it.count or 1, nil, it.slot)
                removed = removed + 1
            end
        end
        return true, removed .. ' arme(s) retirée(s)'
    end
    if Fw.name == 'esx' and p and p.getLoadout then
        local n = 0
        for _, w in ipairs(p.getLoadout() or {}) do p.removeWeapon(w.name); n = n + 1 end
        return true, n .. ' arme(s) retirée(s)'
    end
    RemoveAllPedWeapons(GetPlayerPed(src), true)
    return true, 'Armes retirées'
end

CreateThread(function()
    detect()
    print(('^5[rppanel_link]^7 Framework détecté : ^3%s^7%s'):format(Fw.name, oxInventory() and ' + ox_inventory' or ''))
end)

AddEventHandler('onResourceStart', function(res)
    if res == 'es_extended' or res == 'qb-core' then SetTimeout(1000, detect) end
end)
