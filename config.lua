-- Configuration PARTAGÉE (envoyée aussi aux clients) : n'y mets jamais de secret.
-- La clé API et l'URL du cœur sont dans config.server.lua.
Config = {}

Config.ServerName = 'Mon serveur RP'   -- nom affiché dans les messages en jeu
Config.Debug = false
Config.Notify = 'auto'             -- 'auto' (ox_lib si présent), 'ox_lib', 'native' ou 'chat'

-- ==========================================================================
--  Fonctionnalités (toutes actives par défaut, mets false pour en couper une)
--  La liste numérotée est dans shared/features.lua et dans la documentation.
-- ==========================================================================
Config.Features = {
    -- Connexion & sécurité
    ban_check = true, temp_bans = true, whitelist = true, maintenance = true, reserved_slots = true,
    discord_required = true, blocked_names = true, warns = true, kick = true, fail_open = true,
    -- Synchronisation
    heartbeat = true, online_players = true, playtime = true, sessions = true, jobs_sync = true,
    money_sync = true, ping_sync = true, resources_sync = true, peak_stats = true, account_link = true,
    -- Actions depuis le panel
    announce = true, private_message = true, give_money = true, remove_money = true, give_item = true,
    remove_item = true, set_job = true, revive = true, heal = true, teleport = true,
    freeze = true, weather = true, time = true, restart_resource = true, console_command = true,
    -- Boutique & récompenses
    shop_delivery = true, vote_rewards = true, coins = true, gift_codes = true, playtime_rewards = true,
    -- Logs
    chat_logs = true, death_logs = true, admin_logs = true, resource_logs = true, explosion_logs = true,
    job_logs = true, error_logs = true,
    -- Communauté
    reports = true, report_replies = true, info_commands = true,
    -- Outils supplémentaires
    armor = true, give_weapon = true, remove_weapons = true, spawn_vehicle = true, repair_vehicle = true,
    delete_vehicle = true, start_stop_resource = true, kick_all = true, revive_all = true, heal_all = true,
    scheduled_restart = true, clear_vehicles = true, restart_countdown = true,
    -- Staff en jeu
    admin_menu = true, staff_sync = true,
}

-- ==========================================================================
--  Commandes en jeu
-- ==========================================================================
Config.Commands = {
    report = 'report',     -- /report <message>
    link = 'lier',         -- /lier  -> code à saisir sur le site
    gift = 'code',         -- /code <CODE>
    staff = 'staff',       -- /staff -> staff en ligne
    site = 'site',         -- /site  -> liens utiles
}
Config.ReportCooldown = 60 -- secondes entre deux /report

Config.Links = {
    { label = 'Site', url = 'https://mon-serveur.fr' },
    { label = 'Discord', url = 'https://discord.gg/ton-invitation' },
    { label = 'Documentation', url = 'https://mon-serveur.fr/docs' },
}

-- Textes
Config.Locale = {
    checking = '🔮 Vérification de ton accès au serveur...',
    core_down = 'Le site ne répond pas, connexion autorisée en mode secours.',
    core_refused = 'Connexion impossible : le service de vérification ne répond pas. Réessaie dans une minute.',
    no_license = 'Identifiant Rockstar introuvable. Relance FiveM.',
    report_sent = 'Report #%s envoyé au staff. Tu recevras la réponse ici.',
    report_usage = 'Utilisation : /report <ton message>',
    report_cooldown = 'Patiente encore %d s avant un nouveau report.',
    link_code = 'Ton code de liaison : %s — saisis-le dans « Mon compte » sur le site (valable 10 min).',
    gift_usage = 'Utilisation : /code <CODE>',
    gift_ok = 'Code %s utilisé : %s',
    staff_none = "Aucun membre du staff n'est en ville pour le moment.",
    staff_list = 'Staff en ligne : %s',
    report_reply = 'Réponse du staff à ton report #%s : %s',
    warn = 'Avertissement : %s',
    delivered = 'Livraison reçue : %s',
    frozen = 'Tu as été gelé par le staff.',
    unfrozen = 'Tu as été dégelé.',
    healed = 'Tu as été soigné par le staff.',
    vehicle_spawned = 'Véhicule livré par le staff : %s',
    vehicle_unknown = 'Modèle de véhicule inconnu : %s',
    vehicle_repaired = 'Ton véhicule a été réparé par le staff.',
    weapons_removed = 'Tes armes ont été retirées par le staff.',
    error = 'Une erreur est survenue, réessaie plus tard.',
    menu_denied = "Le menu staff est réservé aux membres du staff : ton compte du site doit avoir un rôle, et être relié à ton Discord ou à ton personnage (/lier).",
    menu_off = "Le menu staff est indisponible : le cœur RP Panel ne répond pas ou doit être mis à jour.",
    spectate_stop = "Observation terminée.",
    no_waypoint = "Place d'abord un marqueur sur la carte.",
}

-- ==========================================================================
--  Menu staff en jeu
--  Qui y a accès, et pour quelles actions, se règle sur le site (Panel > Utilisateurs) :
--  le menu applique les mêmes permissions que le panel.
-- ==========================================================================
Config.AdminMenu = {
    command = 'rpadmin',   -- commande pour ouvrir le menu
    key = 'F10',           -- touche par défaut (chaque joueur peut la changer : Paramètres > Raccourcis clavier > FiveM)
    -- Lieux proposés dans « Téléporter vers un lieu »
    teleports = {
        { label = 'Hôpital Pillbox', x = 298.6, y = -584.5, z = 43.3 },
        { label = 'Commissariat Mission Row', x = 425.1, y = -979.5, z = 30.7 },
        { label = 'Legion Square', x = 195.2, y = -933.8, z = 30.7 },
        { label = 'Aéroport LS', x = -1037.7, y = -2737.8, z = 20.2 },
        { label = 'Garage central', x = 215.8, y = -810.1, z = 30.7 },
        { label = 'Sandy Shores', x = 1853.6, y = 3686.4, z = 34.3 },
        { label = 'Paleto Bay', x = -448.0, y = 6012.0, z = 31.7 },
    },
}
