// Menu staff en jeu : interface. Elle n'affiche que ce que le rôle permet ; le cœur revérifie chaque action.
(() => {
  'use strict';
  const RES = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'rppanel_link';
  const $ = (id) => document.getElementById(id);
  const el = (tag, cls, text) => { const n = document.createElement(tag); if (cls) n.className = cls; if (text !== undefined && text !== null) n.textContent = text; return n; };
  const state = { perms: new Set(), players: [], selected: null, tab: 'players', tools: {}, spectating: false, teleports: [], maxWarns: 3, me: null };

  const post = (name, body) => fetch(`https://${RES}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body || {}) })
    .then((r) => r.json()).catch(() => ({ ok: false, message: 'Le jeu ne répond pas.' }));
  const can = (perm) => state.perms.has(perm);

  let toastTimer = 0;
  const say = (text, bad) => {
    const t = $('toast'); t.textContent = text; t.className = 'toast' + (bad ? ' bad' : ''); t.hidden = false;
    clearTimeout(toastTimer); toastTimer = setTimeout(() => { t.hidden = true; }, bad ? 5000 : 2200);
  };
  const minutes = (m) => { m = Number(m) || 0; const h = Math.floor(m / 60); return h >= 1 ? h + ' h ' + String(m % 60).padStart(2, '0') : m + ' min'; };
  const day = (ms) => (ms ? new Date(Number(ms)).toLocaleDateString('fr-FR') : '—');
  const money = (n) => (n === undefined || n === null ? '—' : Number(n).toLocaleString('fr-FR') + ' $');

  // ---------- fenêtre de saisie ----------
  let formDone = null;
  const ask = (opts) => new Promise((resolve) => {
    $('f-title').textContent = opts.title;
    $('f-text').textContent = opts.text || ''; $('f-text').hidden = !opts.text;
    const box = $('f-fields'); box.textContent = '';
    (opts.fields || []).forEach((f) => {
      if (f.type === 'check') {
        const l = el('label', 'check'); const i = el('input'); i.type = 'checkbox'; i.name = f.name; i.checked = f.value !== false; l.append(i, document.createTextNode(f.label)); box.append(l);
        return;
      }
      const l = el('label', '', f.label); l.htmlFor = 'f-' + f.name; box.append(l);
      let i;
      if (f.type === 'select') { i = el('select'); f.options.forEach((o) => { const op = el('option', '', o[1]); op.value = o[0]; i.append(op); }); }
      else if (f.type === 'area') { i = el('textarea'); i.maxLength = f.max || 500; }
      else { i = el('input'); i.type = f.type === 'number' ? 'number' : 'text'; if (f.type === 'number') { i.min = f.min ?? 0; i.max = f.max ?? 999999999; } else i.maxLength = f.max || 120; }
      i.id = 'f-' + f.name; i.name = f.name; i.required = f.required !== false && f.type !== 'select';
      if (f.value !== undefined) i.value = f.value;
      if (f.placeholder) i.placeholder = f.placeholder;
      box.append(i);
    });
    const ok = $('f-ok'); ok.textContent = opts.ok || 'Valider'; ok.className = 'btn ' + (opts.danger ? 'danger' : 'primary');
    formDone = resolve;
    $('modal').hidden = false;
    const first = box.querySelector('input:not([type=checkbox]),textarea,select'); if (first) first.focus(); else ok.focus();
  });
  const closeForm = (value) => { $('modal').hidden = true; const d = formDone; formDone = null; if (d) d(value); };
  $('form').addEventListener('submit', (ev) => {
    ev.preventDefault();
    const out = {};
    $('f-fields').querySelectorAll('input,select,textarea').forEach((i) => { out[i.name] = i.type === 'checkbox' ? i.checked : i.type === 'number' ? Number(i.value) : i.value.trim(); });
    closeForm(out);
  });
  $('f-cancel').addEventListener('click', () => closeForm(null));

  // ---------- envoi d'une action ----------
  const send = async (type, target, payload, done) => {
    const r = await post('action', { type, target, payload: payload || {} });
    if (!r.ok) { say(r.message || 'Action refusée.', true); return false; }
    say(r.message || done || 'Fait.');
    return true;
  };

  const WEATHERS = ['EXTRASUNNY', 'CLEAR', 'CLOUDS', 'OVERCAST', 'RAIN', 'THUNDER', 'FOGGY', 'SMOG', 'SNOW', 'XMAS'];
  const ACCOUNTS = [['money', 'Liquide'], ['bank', 'Banque'], ['black_money', 'Argent sale']];
  const reason = (label) => ({ name: 'reason', label: label || 'Raison', type: 'text', max: 200 });

  // Actions sur un joueur : [permission, libellé, type, formulaire éventuel, options]
  const PLAYER_ACTIONS = [
    ['Modération', [
      ['players.moderate', 'Message privé', 'message', { fields: [{ name: 'message', label: 'Message', type: 'area', max: 500 }] }],
      ['players.moderate', 'Avertir', 'warn', { fields: [reason()], ok: 'Avertir' }],
      ['players.moderate', 'Expulser', 'kick', { fields: [reason()], ok: 'Expulser', danger: true }],
      ['bans.create', 'Bannir', 'ban', { ban: true }],
      ['players.moderate', 'Geler', 'freeze'], ['players.moderate', 'Dégeler', 'unfreeze'],
      ['tools.self', 'Observer', 'spectate'],
    ]],
    ['Déplacement', [
      ['players.moderate', 'Aller à lui', 'goto'], ['players.moderate', "L'amener à moi", 'bring'],
      ['players.moderate', 'Téléporter vers un lieu', 'teleport', { place: true }],
    ]],
    ['Soins et équipement', [
      ['players.moderate', 'Soigner', 'heal'], ['players.moderate', 'Réanimer', 'revive'],
      ['players.moderate', 'Armure', 'armor', { fields: [{ name: 'amount', label: 'Armure (0 à 100)', type: 'number', min: 0, max: 100, value: 100 }] }],
      ['players.moderate', 'Réparer son véhicule', 'repair_vehicle'],
      ['players.moderate', 'Supprimer son véhicule', 'delete_vehicle', { confirm: 'Le véhicule dans lequel il se trouve sera supprimé.', danger: true }],
      ['players.moderate', 'Retirer ses armes', 'remove_weapons', { confirm: 'Toutes ses armes seront retirées.', danger: true }],
    ]],
    ['Économie', [
      ['players.economy', "Donner de l'argent", 'give_money', { fields: [{ name: 'account', label: 'Compte', type: 'select', options: ACCOUNTS }, { name: 'amount', label: 'Montant', type: 'number', min: 1, max: 100000000 }] }],
      ['players.economy', "Retirer de l'argent", 'remove_money', { fields: [{ name: 'account', label: 'Compte', type: 'select', options: ACCOUNTS }, { name: 'amount', label: 'Montant', type: 'number', min: 1, max: 100000000 }], danger: true }],
      ['players.economy', 'Donner un item', 'give_item', { fields: [{ name: 'item', label: "Nom de l'item", type: 'text', max: 60 }, { name: 'count', label: 'Quantité', type: 'number', min: 1, max: 100000, value: 1 }] }],
      ['players.economy', 'Retirer un item', 'remove_item', { fields: [{ name: 'item', label: "Nom de l'item", type: 'text', max: 60 }, { name: 'count', label: 'Quantité', type: 'number', min: 1, max: 100000, value: 1 }], danger: true }],
      ['players.economy', 'Définir le métier', 'set_job', { fields: [{ name: 'job', label: 'Métier', type: 'text', max: 60 }, { name: 'grade', label: 'Grade', type: 'number', min: 0, max: 100, value: 0 }] }],
      ['players.economy', 'Donner une arme', 'give_weapon', { fields: [{ name: 'weapon', label: 'Arme', type: 'text', max: 60, placeholder: 'WEAPON_PISTOL' }, { name: 'ammo', label: 'Munitions', type: 'number', min: 0, max: 1000, value: 100 }] }],
      ['players.economy', 'Donner un véhicule', 'spawn_vehicle', { fields: [{ name: 'model', label: 'Modèle', type: 'text', max: 40, placeholder: 'sultan' }] }],
    ]],
  ];

  const BAN_DURATIONS = [[1, '1 heure'], [6, '6 heures'], [24, '24 heures'], [72, '3 jours'], [168, '7 jours'], [720, '30 jours']];

  const runPlayerAction = async (a, p) => {
    const [, label, type, form] = a;
    let payload = {};
    if (form && form.ban) {
      const durations = BAN_DURATIONS.slice(); if (can('bans.permanent')) durations.push([0, 'Définitif']);
      const v = await ask({ title: 'Bannir ' + p.name, text: 'Le joueur sera expulsé et ne pourra plus se connecter pendant la durée choisie.', ok: 'Bannir', danger: true,
        fields: [reason(), { name: 'hours', label: 'Durée', type: 'select', options: durations }] });
      if (!v) return; payload = { reason: v.reason, hours: Number(v.hours) };
    } else if (form && form.place) {
      if (!state.teleports.length) { say('Aucun lieu configuré (Config.AdminMenu.teleports).', true); return; }
      const v = await ask({ title: 'Téléporter ' + p.name, fields: [{ name: 'place', label: 'Lieu', type: 'select', options: state.teleports.map((t, i) => [i, t.label]) }], ok: 'Téléporter' });
      if (!v) return; const t = state.teleports[Number(v.place)]; payload = { x: t.x, y: t.y, z: t.z };
    } else if (form && form.fields) {
      const v = await ask({ title: label + ' · ' + p.name, fields: form.fields, ok: form.ok || label, danger: form.danger });
      if (!v) return; payload = v;
    } else if (form && form.confirm) {
      const v = await ask({ title: label + ' · ' + p.name, text: form.confirm, ok: label, danger: form.danger });
      if (!v) return;
    }
    const ok = await send(type, p.id, payload, label + ' : fait.');
    if (ok && type === 'spectate') { state.spectating = true; post('close'); }
    if (ok && (type === 'kick' || type === 'ban')) { state.selected = null; setTimeout(refreshPlayers, 900); }
    else if (ok && (type === 'warn' || type.includes('money') || type === 'set_job')) setTimeout(() => showPlayer(p.id), 900);
  };

  // ---------- onglet Joueurs ----------
  const renderPlayers = () => {
    const q = $('search').value.trim().toLowerCase();
    const box = $('players'); box.textContent = '';
    const list = state.players.filter((p) => !q || p.name.toLowerCase().includes(q) || String(p.id) === q);
    if (!list.length) { box.append(el('p', 'empty', q ? 'Aucun joueur ne correspond.' : 'Aucun joueur en ligne.')); return; }
    list.forEach((p) => {
      const b = el('button', 'row' + (state.selected === p.id ? ' on' : '')); b.type = 'button';
      b.append(el('span', 'id', p.id), el('span', 'nm', p.name));
      if (p.staff) b.append(el('span', 'st', p.staff));
      b.append(el('span', 'pg', p.ping + ' ms'));
      b.addEventListener('click', () => showPlayer(p.id));
      box.append(b);
    });
  };
  const refreshPlayers = async () => {
    const r = await post('players');
    if (r.ok && Array.isArray(r.data)) { state.players = r.data; if (state.selected && !state.players.some((p) => p.id === state.selected)) { state.selected = null; $('detail').textContent = ''; $('detail').append(el('p', 'empty', 'Choisis un joueur dans la liste.')); } renderPlayers(); }
  };
  const fact = (label, value, alert) => { const f = el('div', 'fact' + (alert ? ' alert' : '')); f.append(el('small', '', label), el('b', '', value)); return f; };
  const showPlayer = async (id) => {
    state.selected = id; renderPlayers();
    const d = $('detail'); d.textContent = ''; d.append(el('p', 'empty', 'Chargement…'));
    const r = await post('player', { id });
    if (state.selected !== id) return;
    d.textContent = '';
    if (!r.ok) { d.append(el('p', 'empty', r.message || 'Joueur indisponible.')); return; }
    const p = r.data;
    d.append(el('h2', '', p.name), el('p', 'muted', 'Numéro ' + p.id + (p.role ? ' · ' + p.role : '') + ' · ' + p.ping + ' ms'));
    const facts = el('div', 'facts');
    if (p.job) facts.append(fact('Métier', p.job + (p.grade !== undefined && p.grade !== null ? ' (' + p.grade + ')' : '')));
    if (can('players.economy')) facts.append(fact('Liquide', money(p.cash)), fact('Banque', money(p.bank)));
    if (p.known) {
      facts.append(fact('Temps de jeu', minutes(p.playtime)), fact('Connexions', String(p.sessions ?? '—')), fact('Première venue', day(p.first_seen)),
        fact('Avertissements', p.warns + ' / ' + (p.max_warns || state.maxWarns), p.warns > 0), fact('Bans passés', String(p.bans), p.bans > 0));
    }
    d.append(facts);
    if (p.known && p.last_warns && p.last_warns.length) {
      d.append(el('h3', '', 'Derniers avertissements'));
      p.last_warns.forEach((w) => d.append(el('p', 'muted', day(w.at) + ' · ' + w.reason + ' (' + String(w.by || '').replace(/^jeu:/, '') + ')')));
    }
    PLAYER_ACTIONS.forEach(([title, actions]) => {
      const allowed = actions.filter((a) => can(a[0]));
      if (!allowed.length) return;
      d.append(el('h3', '', title));
      const g = el('div', 'grid');
      allowed.forEach((a) => { const b = el('button', 'btn' + (a[3] && a[3].danger ? ' danger' : ''), a[1]); b.type = 'button'; b.addEventListener('click', () => runPlayerAction(a, p)); g.append(b); });
      d.append(g);
    });
  };
  $('search').addEventListener('input', renderPlayers);

  // ---------- onglet Moi ----------
  const TOOLS = [['noclip', 'Noclip'], ['godmode', 'Invincible'], ['invisible', 'Invisible'], ['names', 'Noms des joueurs']];
  const renderMe = () => {
    const pane = $('pane-me'); pane.textContent = '';
    if (can('tools.self')) {
      pane.append(el('h3', '', 'Outils'));
      const g = el('div', 'grid');
      TOOLS.forEach(([key, label]) => {
        const b = el('button', 'btn' + (state.tools[key] ? ' active' : ''), label + (state.tools[key] ? ' : activé' : '')); b.type = 'button';
        b.addEventListener('click', async () => { if (await send(key, null, { state: !state.tools[key] }, label + (state.tools[key] ? ' désactivé.' : ' activé.'))) { state.tools[key] = !state.tools[key]; renderMe(); } });
        g.append(b);
      });
      const tp = el('button', 'btn', 'Aller au marqueur'); tp.type = 'button'; tp.addEventListener('click', async () => { if (await send('tp_waypoint', null, {}, 'Téléportation au marqueur.')) post('close'); });
      g.append(tp);
      if (state.spectating) { const s = el('button', 'btn active', "Arrêter l'observation"); s.type = 'button'; s.addEventListener('click', async () => { if (await send('spectate', null, {})) { state.spectating = false; renderMe(); } }); g.append(s); }
      pane.append(g);
      pane.append(el('p', 'muted', 'Noclip : Z, Q, S, D pour avancer dans la direction de la caméra, Espace pour monter, Ctrl pour descendre, Maj pour accélérer, Alt pour ralentir.'));
    }
    if (can('players.moderate') && state.me) {
      pane.append(el('h3', '', 'Sur moi'));
      const g = el('div', 'grid');
      [['heal', 'Me soigner'], ['revive', 'Me réanimer'], ['repair_vehicle', 'Réparer mon véhicule']].forEach(([type, label]) => {
        const b = el('button', 'btn', label); b.type = 'button'; b.addEventListener('click', () => send(type, state.me.id, {}, label + ' : fait.')); g.append(b);
      });
      pane.append(g);
    }
  };

  // ---------- onglet Serveur ----------
  const SERVER_ACTIONS = [
    ['Monde', [
      ['actions.global', 'Annonce', 'announce', { fields: [{ name: 'message', label: 'Message affiché à tous', type: 'area', max: 500 }], ok: 'Annoncer' }],
      ['actions.global', 'Météo', 'weather', { fields: [{ name: 'weather', label: 'Météo', type: 'select', options: WEATHERS.map((w) => [w, w]) }] }],
      ['actions.global', 'Heure', 'time', { fields: [{ name: 'hour', label: 'Heure (0 à 23)', type: 'number', min: 0, max: 23, value: 12 }, { name: 'minute', label: 'Minute', type: 'number', min: 0, max: 59, value: 0 }] }],
      ['actions.global', 'Nettoyer les véhicules vides', 'clear_vehicles', { fields: [{ name: 'delay', label: "Délai d'avertissement (secondes)", type: 'number', min: 0, max: 600, value: 30 }] }],
    ]],
    ['Ressources', [
      ['actions.global', 'Redémarrer une ressource', 'restart_resource', { fields: [{ name: 'resource', label: 'Nom de la ressource', type: 'text', max: 60 }] }],
      ['actions.global', 'Démarrer une ressource', 'start_resource', { fields: [{ name: 'resource', label: 'Nom de la ressource', type: 'text', max: 60 }] }],
      ['actions.global', 'Arrêter une ressource', 'stop_resource', { fields: [{ name: 'resource', label: 'Nom de la ressource', type: 'text', max: 60 }], danger: true }],
    ]],
    ['Tous les joueurs', [
      ['actions.mass', 'Soigner tout le monde', 'heal_all', { confirm: 'Tous les joueurs connectés seront soignés.' }],
      ['actions.mass', 'Réanimer tout le monde', 'revive_all', { confirm: 'Tous les joueurs connectés seront réanimés.' }],
      ['actions.mass', 'Expulser tout le monde', 'kick_all', { fields: [reason('Raison affichée aux joueurs')], danger: true, ok: 'Expulser tout le monde' }],
      ['actions.mass', 'Redémarrage planifié', 'scheduled_restart', { fields: [{ name: 'minutes', label: 'Dans combien de minutes', type: 'number', min: 1, max: 120, value: 10 }, { name: 'reason', label: 'Raison', type: 'text', max: 200, required: false }], danger: true, ok: 'Planifier' }],
      ['actions.mass', 'Annuler le redémarrage', 'cancel_restart'],
    ]],
  ];
  const renderServer = () => {
    const pane = $('pane-server'); pane.textContent = '';
    SERVER_ACTIONS.forEach(([title, actions]) => {
      const allowed = actions.filter((a) => can(a[0]));
      if (!allowed.length) return;
      pane.append(el('h3', '', title));
      const g = el('div', 'grid');
      allowed.forEach(([, label, type, form]) => {
        const b = el('button', 'btn' + (form && form.danger ? ' danger' : ''), label); b.type = 'button';
        b.addEventListener('click', async () => {
          let payload = {};
          if (form) { const v = await ask({ title: label, text: form.confirm, fields: form.fields, ok: form.ok || label, danger: form.danger }); if (!v) return; payload = v === true ? {} : v; }
          send(type, null, payload, label + ' : envoyé.');
        });
        g.append(b);
      });
      pane.append(g);
    });
  };

  // ---------- onglet Reports ----------
  const renderReports = async () => {
    const pane = $('pane-reports'); pane.textContent = ''; pane.append(el('p', 'empty', 'Chargement…'));
    const r = await post('reports');
    pane.textContent = '';
    if (!r.ok) { pane.append(el('p', 'empty', r.message || 'Reports indisponibles.')); return; }
    const badge = document.querySelector('[data-tab=reports] .count'); if (badge) { badge.textContent = r.data.length; badge.hidden = !r.data.length; }
    if (!r.data.length) { pane.append(el('p', 'empty', 'Aucun report ouvert.')); return; }
    r.data.forEach((rep) => {
      const box = el('div', 'report');
      box.append(el('div', 'meta', '#' + rep.id + ' · ' + (rep.name || 'Inconnu') + (rep.source ? ' (numéro ' + rep.source + ', en ligne)' : ' (hors ligne)') + ' · ' + new Date(Number(rep.created_at)).toLocaleString('fr-FR')));
      box.append(el('p', '', rep.message));
      const g = el('div', 'grid');
      if (rep.source && can('players.moderate')) { const b = el('button', 'btn', 'Aller à lui'); b.type = 'button'; b.addEventListener('click', async () => { if (await send('goto', rep.source, {}, 'Téléportation.')) post('close'); }); g.append(b); }
      const answer = el('button', 'btn primary', 'Répondre'); answer.type = 'button';
      answer.addEventListener('click', async () => {
        const v = await ask({ title: 'Répondre au report #' + rep.id, text: 'Le joueur reçoit la réponse en jeu, tout de suite ou à sa prochaine connexion.', ok: 'Envoyer',
          fields: [{ name: 'message', label: 'Réponse', type: 'area', max: 1000 }, { name: 'close', label: 'Clore le report', type: 'check', value: true }] });
        if (!v) return;
        const res = await post('report', { id: rep.id, message: v.message, close: v.close });
        if (!res.ok) { say(res.message || 'Réponse refusée.', true); return; }
        say('Réponse envoyée.'); renderReports();
      });
      const close = el('button', 'btn', 'Clore sans répondre'); close.type = 'button';
      close.addEventListener('click', async () => { const res = await post('report', { id: rep.id, message: '', close: true }); if (!res.ok) { say(res.message || 'Refusé.', true); return; } say('Report clos.'); renderReports(); });
      g.append(answer, close); box.append(g); pane.append(box);
    });
  };

  // ---------- onglets ----------
  const TABS = [['players', 'Joueurs', 'menu'], ['me', 'Moi', 'tools.self'], ['server', 'Serveur', 'actions.global'], ['reports', 'Reports', 'reports']];
  const showTab = (tab) => {
    state.tab = tab;
    document.querySelectorAll('#tabs button').forEach((b) => b.classList.toggle('on', b.dataset.tab === tab));
    ['players', 'me', 'server', 'reports'].forEach((t) => { $('pane-' + t).hidden = t !== tab; });
    if (tab === 'players') refreshPlayers();
    if (tab === 'me') renderMe();
    if (tab === 'server') renderServer();
    if (tab === 'reports') renderReports();
  };
  const buildTabs = () => {
    const nav = $('tabs'); nav.textContent = '';
    TABS.filter((t) => can(t[2]) || (t[0] === 'me' && can('players.moderate'))).forEach(([id, label]) => {
      const b = el('button', '', label); b.type = 'button'; b.dataset.tab = id;
      if (id === 'reports') { const c = el('span', 'count'); c.hidden = true; b.append(c); }
      b.addEventListener('click', () => showTab(id));
      nav.append(b);
    });
  };

  // ---------- messages du jeu ----------
  window.addEventListener('message', (ev) => {
    const m = ev.data || {};
    if (m.type === 'open') {
      const d = m.data;
      state.perms = new Set(d.me.perms); state.me = d.me; state.players = d.players || []; state.tools = d.tools || {}; state.spectating = !!d.spectating;
      state.teleports = Array.isArray(d.teleports) ? d.teleports : []; state.maxWarns = d.max_warns || 3; state.selected = null;
      $('server').textContent = d.server || 'RP Panel'; $('me-name').textContent = d.me.name; $('me-role').textContent = d.me.role;
      $('detail').textContent = ''; $('detail').append(el('p', 'empty', 'Choisis un joueur dans la liste.')); $('search').value = '';
      buildTabs(); $('menu').hidden = false; showTab('players');
      if (can('reports')) post('reports').then((r) => { const badge = document.querySelector('[data-tab=reports] .count'); if (badge && r.ok) { badge.textContent = r.data.length; badge.hidden = !r.data.length; } });
    } else if (m.type === 'close') {
      $('menu').hidden = true; closeForm(null);
    } else if (m.type === 'state') {
      if (m.tools) state.tools = m.tools;
      if (m.spectating !== undefined) state.spectating = m.spectating;
      if (state.tab === 'me' && !$('menu').hidden) renderMe();
    }
  });
  $('close').addEventListener('click', () => post('close'));
  window.addEventListener('keydown', (ev) => {
    if (ev.key !== 'Escape') return;
    if (!$('modal').hidden) closeForm(null); else if (!$('menu').hidden) post('close');
  });
})();
