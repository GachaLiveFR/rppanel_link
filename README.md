# rppanel_link

Ressource FiveM gratuite qui relie ton serveur de jeu à ton site **RP Panel** : joueurs en ligne, bans, liste blanche, reports, actions à distance, livraisons, logs. 65 fonctionnalités, chacune désactivable dans `config.lua`. Compatible ESX, QBCore, ox_inventory et standalone.

Elle a besoin d'un site RP Panel installé (logiciel vendu séparément).

## Installation

1. Copie le dossier `rppanel_link` dans `resources/`.
2. Crée une clé API dans le panel (Panel → Clés API, permission `fivem`) ou dans la console du cœur : `cle creer fivem Serveur FiveM`.
3. Dans `server.cfg` :

```cfg
set rpp_api_url "https://ton-domaine/api/v1"
set rpp_api_key "RPPAPI-xxxxxxxxxxxxxxxxxxxxxxxxx"
add_ace resource.rppanel_link command allow
ensure rppanel_link
```

4. Adapte `config.lua` (fonctionnalités, textes, liens) et `config.server.lua` (ressources protégées, commandes console autorisées).

## Menu staff en jeu

`/rpadmin` ou **F10** ouvre un menu réservé aux membres du staff. Il applique les rôles et les permissions de ton site RP Panel : chaque action est vérifiée et journalisée par le cœur. Les rôles du site donnent aussi des groupes ACE et le groupe ESX / QBCore, réglables dans `Config.StaffSync` (`config.server.lua`). Il faut un cœur RP Panel 1.3.0 ou plus récent.

Ne publie jamais ta clé API ni ta version remplie de `config.server.lua`.

Licence : voir `LICENSE.md`.
