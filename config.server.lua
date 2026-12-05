-- Configuration SERVEUR uniquement (jamais envoyée aux joueurs)

-- ==========================================================================
--  Connexion au cœur Java (RP Panel Core)
-- ==========================================================================
Config.ApiUrl = 'http://127.0.0.1:8090/api/v1'   -- URL du cœur Java + /api/v1
-- Clé avec la permission "fivem" (Panel admin -> Clés API). Format : RPPAPI- + 25 caractères.
-- Conseillé : la mettre dans server.cfg avec  set rpp_api_key "RPPAPI-..."  (prioritaire sur cette valeur)
Config.ApiKey = 'RPPAPI-XXXXXXXXXXXXXXXXXXXXXXXXX'

Config.Framework = 'auto'          -- 'auto', 'esx', 'qbcore' ou 'standalone'

-- Intervalles (secondes)
Config.HeartbeatInterval = 30      -- statut + joueurs vers le site
Config.ResourcesInterval = 300     -- liste des ressources
Config.PollInterval = 4            -- récupération des actions du panel
Config.LogFlushInterval = 5        -- envoi groupé des logs

-- Si le cœur Java ne répond pas à la connexion d'un joueur : true = on laisse entrer (recommandé)
Config.FailOpen = true

-- Redémarrage planifié depuis le panel : autoriser l'arrêt du processus (« quit ») à la fin du compte à rebours.
-- À n'activer que si ton hébergeur (Pterodactyl, txAdmin…) relance automatiquement le serveur.
Config.RestartQuit = false

-- Commandes console autorisées depuis le panel (2e contrôle, en plus du paramètre du site)
Config.AllowedConsoleCommands = { 'say', 'ensure', 'restart', 'refresh' }
-- Ressources qu'on ne peut jamais redémarrer depuis le panel
Config.ProtectedResources = { 'rppanel_link', 'sessionmanager', 'spawnmanager', 'mapmanager', 'oxmysql', 'es_extended', 'qb-core', 'ox_lib' }

-- Récompense de temps de jeu (fonctionnalité 40)
Config.PlaytimeReward = {
    minutes = 60,
    rewards = { { type = 'money', account = 'bank', amount = 1000 } },
    message = 'Merci pour cette heure passée en ville : +1 000 $ en banque !',
}

-- ==========================================================================
--  Points d'intégration (adapte-les à tes scripts)
-- ==========================================================================

-- Réanimation (fonctionnalité 28)
Config.Revive = function(src)
    if GetResourceState('esx_ambulancejob') == 'started' then
        TriggerClientEvent('esx_ambulancejob:revive', src)
    elseif GetResourceState('qb-ambulancejob') == 'started' then
        TriggerClientEvent('hospital:client:Revive', src)
    else
        TriggerClientEvent('rppanel_link:revive', src)
    end
    return true
end

-- Coins (fonctionnalité 38) : branche ici ta boutique (ex : ma_boutique)
Config.GiveCoins = function(src, amount)
    if GetResourceState('ma_boutique') == 'started' then
        TriggerEvent('ma_boutique:addCoins', src, amount)
        return true
    end
    return false, 'Config.GiveCoins à configurer (aucune ressource de Coins détectée)'
end

-- Véhicule offert (boutique) : exemple ESX + oxmysql en commentaire
Config.GiveVehicle = function(src, model)
    -- local xPlayer = ESX.GetPlayerFromId(src)
    -- local plate = ('RPP%05d'):format(math.random(0, 99999))
    -- MySQL.insert.await('INSERT INTO owned_vehicles (owner, plate, vehicle) VALUES (?, ?, ?)',
    --     { xPlayer.identifier, plate, json.encode({ model = joaat(model), plate = plate }) })
    -- return true
    return false, 'Config.GiveVehicle à configurer (garage)'
end

-- Météo et heure (fonctionnalités 32-33) : adapte à ton script de synchro (cd_easytime, qb-weathersync, vSync...)
Config.SetWeather = function(weather)
    if GetResourceState('qb-weathersync') == 'started' then
        TriggerEvent('qb-weathersync:server:setWeather', weather)
    else
        ExecuteCommand('weather ' .. weather)
    end
    TriggerClientEvent('rppanel_link:weather', -1, weather)
    return true
end

Config.SetTime = function(hour, minute)
    if GetResourceState('qb-weathersync') == 'started' then
        TriggerEvent('qb-weathersync:server:setTime', hour, minute)
    else
        ExecuteCommand(('time %d %d'):format(hour, minute))
    end
    TriggerClientEvent('rppanel_link:time', -1, hour, minute)
    return true
end

-- ==========================================================================
--  Rôles du site appliqués en jeu
--  Le rôle d'un joueur vient de son compte du site (même Discord, ou personnage relié avec /lier).
--  Clés possibles : staff, admin, owner, superadmin (et events, legal, illegal, staff_manager, academy,
--  qui n'ont aucun droit en jeu par défaut). Retire une ligne pour ne rien donner à ce rôle.
-- ==========================================================================
Config.StaffSync = {
    interval = 60,   -- secondes entre deux relectures des rôles (un changement sur le site s'applique dans ce délai)

    -- Groupes ACE de FiveM. Chaque staff reçoit toujours group.rpp_staff et group.rpp_<rôle> (sans effet tant que
    -- tu ne leur donnes rien), plus le groupe ci-dessous. Attention : dans un server.cfg classique, group.admin
    -- donne accès à toutes les commandes.
    ace = true,
    aceGroups = { staff = 'mod', admin = 'admin', owner = 'admin', superadmin = 'admin' },

    -- Groupe du framework (ESX : user / mod / admin / superadmin ; QBCore : mod / admin / god)
    framework = true,
    esxGroups = { staff = 'mod', admin = 'admin', owner = 'superadmin', superadmin = 'superadmin' },
    qbGroups = { staff = 'mod', admin = 'admin', owner = 'god', superadmin = 'god' },
    -- Retire le groupe du framework à un joueur que la ressource avait promu et qui n'a plus de rôle sur le site.
    -- Un groupe donné à la main (hors ressource) n'est jamais retiré.
    demote = true,
}
