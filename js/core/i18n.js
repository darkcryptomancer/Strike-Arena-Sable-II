// Internationalisation : anglais par défaut, français en option.
// La traduction se fait par correspondance de textes exacts (DOM + messages
// dynamiques) et par gabarits à clés pour les textes avec variables.

const PAIRS = [
  // Écran de chargement / présentation
  ['OPÉRATION TACTIQUE • SABLE II', 'TACTICAL OPERATION • SABLE II'],
  ['CARTE : SABLE II', 'MAP: SABLE II'],
  ['Initialisation des textures et audio libre de droit...', 'Loading textures and royalty-free audio...'],
  ['FPS TACTIQUE IMMERSIF', 'IMMERSIVE TACTICAL FPS'],
  ['OPÉRATION : SABLE II', 'OPERATION: SABLE II'],
  ['Par Gemma AI', 'By Gemma AI'],
  ['COMMENCER', 'START'],

  // Navigation
  ['JOUER', 'PLAY'],
  ['BOUTIQUE', 'STORE'],
  ['ARMURERIE', 'ARMORY'],
  ['OPÉRATEURS', 'OPERATORS'],
  ['PROFIL', 'PROFILE'],
  ['PASSE DE COMBAT', 'BATTLE PASS'],
  ['DÉFIS', 'CHALLENGES'],
  ['PARAMÈTRES', 'SETTINGS'],

  // Onglet Jouer
  ['DÉPLOIEMENT', 'DEPLOYMENT'],
  ['CHOISISSEZ VOTRE OPÉRATION', 'CHOOSE YOUR OPERATION'],
  ['MODE DE JEU', 'GAME MODE'],
  ['NIVEAU DES BOTS', 'BOT LEVEL'],
  ['Recrue', 'Rookie'],
  ['Vétéran', 'Veteran'],
  ['Élite', 'Elite'],
  ['🎮 Aucune manette détectée (appuyez sur un bouton)', '🎮 No controller detected (press a button)'],
  ['BRIEFING', 'BRIEFING'],
  ['Carte Sable II : ville, plage, aéroport et collines. Les crédits gagnés en jouant servent à la boutique, aux opérateurs et au passe de combat (profil sauvegardé localement).',
    'Sable II map: city, beach, airport and hills. Credits earned by playing are used in the store, for operators and the battle pass (profile saved locally).'],

  // Titres d'onglets
  ['ÉQUIPEZ-VOUS', 'GEAR UP'],
  ['ARSENAL', 'ARSENAL'],
  ['PERSONNALISATION', 'CUSTOMIZATION'],
  ['VOTRE CARRIÈRE', 'YOUR CAREER'],
  ['SAISON 01 — SABLE', 'SEASON 01 — SABLE'],
  ['OBJECTIFS', 'OBJECTIVES'],

  // Paramètres
  ['AUDIO', 'AUDIO'],
  ['LANGUE', 'LANGUAGE'],
  ['Langue', 'Language'],
  ['Musique', 'Music'],
  ['MANETTE & VOIX', 'CONTROLLER & VOICE'],
  ['Sensi. manette', 'Controller sensitivity'],
  ['Aide à la visée (manette)', 'Aim assist (controller)'],
  ['Annonceur vocal', 'Voice announcer'],
  ['Auto (recommandé)', 'Auto (recommended)'],
  ['À PROPOS', 'ABOUT'],
  ['Crédits & assets libres de droit', 'Credits & royalty-free assets'],
  ['Profil, crédits et achats sont sauvegardés dans votre navigateur (localStorage).',
    'Profile, credits and purchases are saved in your browser (localStorage).'],

  // Bandeau de commandes / déploiement
  ['Déplacement', 'Move'],
  ['Visée', 'Aim'],
  ['Tir', 'Fire'],
  ['Viser', 'Aim'],
  ["Plaque d'armure", 'Armor plate'],
  ['Recharger & C4', 'Reload & C4'],
  ['Carte', 'Map'],
  ['DÉPLOYER', 'DEPLOY'],

  // Stand de tir
  ['STAND DE TIR', 'FIRING RANGE'],
  ['TEMPS', 'TIME'],
  ['MUNITIONS', 'AMMO'],
  ['Clic gauche : tirer • R : recharger • Échap : quitter', 'Left click: shoot • R: reload • Esc: quit'],
  ['QUITTER', 'QUIT'],

  // HUD
  ['ALTITUDE', 'ALTITUDE'],
  ['VITESSE', 'SPEED'],
  ['[Espace] Ouvrir le parachute', '[Space] Open parachute'],
  ['Bouger', 'Move'],
  ['Marche', 'Walk'],
  ['Viser/Tirer', 'Aim/Fire'],
  ['Recharger', 'Reload'],
  ['Plaque', 'Plate'],
  ['Armes', 'Weapons'],
  ['Scores', 'Scores'],
  ['Musique', 'Music'],
  ['⚠ C4 AMORCÉE', '⚠ C4 PLANTED'],
  ['🎮 Manette', '🎮 Controller'],

  // Menu pause
  ['PAUSE', 'PAUSED'],
  ['Cliquez sur Reprendre pour verrouiller la souris', 'Click Resume to lock the mouse'],
  ['Volume SFX', 'SFX volume'],
  ['Volume Musique', 'Music volume'],
  ['REPRENDRE', 'RESUME'],
  ['Nouvelle partie', 'New match'],
  ['Menu principal', 'Main menu'],

  // Carte tactique
  ['[M] / [R3] Fermer', '[M] / [R3] Close'],

  // Menu d'achat
  ['MENU D’ACHAT', 'BUY MENU'],
  ['Achetez votre équipement avant la fin du temps de préparation', 'Buy your gear before the preparation time ends'],
  ['SOLDE', 'BALANCE'],
  ['ARMES PRINCIPALES', 'PRIMARY WEAPONS'],
  ['PISTOLETS', 'PISTOLS'],
  ['ÉQUIPEMENT & GRENADES', 'EQUIPMENT & GRENADES'],
  ['Fermer', 'Close'],

  // Tableau des scores
  ['DÉFENSEURS —', 'DEFENDERS —'],
  ['— ASSAILLANTS', '— ATTACKERS'],
  ['Joueur', 'Player'],
  ['Statut', 'Status'],

  // Fin de match
  ['FIN DE MATCH', 'MATCH OVER'],
  ['VICTOIRE', 'VICTORY'],
  ['DÉFAITE', 'DEFEAT'],
  ['OPÉRATION RÉUSSIE', 'OPERATION SUCCESS'],
  ['OPÉRATION ÉCHOUÉE', 'OPERATION FAILED'],
  ['REJOUER', 'PLAY AGAIN'],

  // Crédits
  ['CRÉDITS & ASSETS LIBRES DE DROIT', 'CREDITS & ROYALTY-FREE ASSETS'],
  ['Toutes les textures, effets sonores et musiques proviennent de sources CC0 / Domaine Public',
    'All textures, sound effects and music come from CC0 / public domain sources'],

  // Messages en jeu
  ['Battle Royale : 8 combattants en free-for-all sur Sable II. Le dernier survivant l\'emporte. Aucun achat, pas de respawn.',
    'Battle Royale: free-for-all on Sable II. The last survivor wins. No buying, no respawn.'],
  ['Battle Royale Duo : 15 binômes de 2 (vous + votre coéquipier bot contre 14 binômes adverses). Les coéquipiers ne se tirent pas dessus. Le dernier binôme survivant l\'emporte.',
    'Battle Royale Duo: 15 teams of 2 (you + your bot teammate against 14 enemy teams). Teammates never shoot each other. The last team standing wins.'],
  ['ÉLIMINÉ', 'ELIMINATED'],
  ['LA ZONE SE RÉTRÉCIT', 'THE ZONE IS SHRINKING'],
  ['ACHAT INDISPONIBLE', 'BUY UNAVAILABLE'],
  ['ACHAT IMPOSSIBLE', 'CANNOT BUY'],
  ['Mode Battle Royale : équipement fourni au départ', 'Battle Royale mode: gear provided at start'],
  ['Achetez pendant la phase de préparation, dans votre spawn', 'Buy during the preparation phase, at your spawn'],
  ['Repliez-vous dans le cercle sûr', 'Move into the safe circle'],
  ['Gaz toxique. Repliez-vous.', 'Toxic gas. Move to safety.'],
  ['Ennemi éliminé.', 'Enemy eliminated.'],
  ['Victoire. Dernier survivant.', 'Victory. Last one standing.'],
  ['Victoire. Dernier binôme survivant.', 'Victory. Last duo standing.'],
  ['Éliminé.', 'Eliminated.'],
  ['Manche gagnée.', 'Round won.'],
  ['Manche perdue.', 'Round lost.'],
  ['Vous êtes éliminé.', 'You are eliminated.'],
  ['La zone se referme.', 'The zone is closing.'],
  ['La zone se referme dans dix secondes.', 'The zone closes in ten seconds.'],
  ['Nouveau cercle sécurisé.', 'New safe circle.'],
  ['Cercle final.', 'Final circle.'],
  ['Vous êtes au bord du gaz.', 'You are at the edge of the gas.'],
  ['De retour dans la zone.', 'Back inside the zone.'],
  ['Gaz toxique. Dégâts accrus.', 'Toxic gas. Increased damage.'],
  ['Votre coéquipier est dans le gaz.', 'Your teammate is in the gas.'],
  ['Santé critique.', 'Critical health.'],
  ['Largage imminent.', 'Drop imminent.'],
  ['Bienvenue à Sable II.', 'Welcome to Sable II.'],
  ['Opération Sable II, éliminez tous les hostiles de la zone.', 'Operation Sable II, eliminate all hostiles in the zone.'],
  ["Nouvelle manche. Phase d'achat.", 'New round. Buy phase.'],
  ['C4 amorcée.', 'C4 planted.'],
  ['C4 désamorcée.', 'C4 defused.'],
  ['C4 détruite.', 'C4 destroyed.'],
  ['Victoire.', 'Victory.'],
  ['Défaite.', 'Defeat.'],
  ['Go go go.', 'Go go go.'],
];

const norm = (s) => String(s).replace(/\s+/g, ' ').replace(/[’‘]/g, "'").trim();

// Le français est la langue source de l'interface. Chaque langue est une
// simple table de correspondance FR -> langue : ajouter une langue ne touche
// jamais aux tables existantes.
const LANGUAGE_TABLES = { en: new Map(PAIRS.map(([fr, en]) => [norm(fr), en])) };
const REVERSE_TABLES = { en: new Map([...LANGUAGE_TABLES.en].map(([fr, en]) => [en, fr])) };
const FRENCH_TEXTS = new Set(PAIRS.map(([fr]) => norm(fr)));

// Gabarits avec variables : { key: { en, fr } }
const TEMPLATES = {
  'mode.br.desc': {
    en: 'Battle Royale: free-for-all on Sable II. The last survivor wins. No buying, no respawn.',
    fr: "Battle Royale : 8 combattants en free-for-all sur Sable II. Le dernier survivant l'emporte. Aucun achat, pas de respawn.",
  },
  'mode.duo.desc': {
    en: 'Battle Royale Duo: 15 teams of 2 (you + your bot teammate against 14 enemy teams). Teammates never shoot each other. The last team standing wins.',
    fr: "Battle Royale Duo : 15 binômes de 2 (vous + votre coéquipier bot contre 14 binômes adverses). Les coéquipiers ne se tirent pas dessus. Le dernier binôme survivant l'emporte.",
  },
  'end.br.kicker': { en: 'BATTLE ROYALE — OVER', fr: 'BATTLE ROYALE — TERMINÉ' },
  'end.duo.kicker': { en: 'BATTLE ROYALE DUO — OVER', fr: 'BATTLE ROYALE DUO — TERMINÉ' },
  'end.win': { en: 'VICTORY', fr: 'VICTOIRE' },
  'end.lose': { en: 'ELIMINATED', fr: 'ÉLIMINÉ' },
  'end.stats.br': {
    en: 'Your stats: {kills} elimination(s) • {result} • +{credits} credits • +{xp} XP',
    fr: 'Vos stats : {kills} élimination(s) • {result} • +{credits} crédits • +{xp} XP',
  },
  'end.stats.duo': {
    en: 'Your stats: {kills} elimination(s) • {result} • +{credits} credits • +{xp} XP',
    fr: 'Vos stats : {kills} élimination(s) • {result} • +{credits} crédits • +{xp} XP',
  },
  'end.stats.mp': {
    en: 'Your stats: {kills} kills • {deaths} deaths • ${money} • +{credits} credits • +{xp} XP',
    fr: 'Vos stats : {kills} éliminations • {deaths} morts • ${money} • +{credits} crédits • +{xp} XP',
  },
  'end.lastAlive': { en: 'Last one standing', fr: 'Dernier survivant' },
  'end.duoWon': { en: 'Your team wins the match', fr: 'Votre binôme remporte la partie' },
  'end.enemiesLeft': { en: '{n} opponent(s) still alive', fr: '{n} adversaire(s) encore en vie' },
  'end.duoLeft': { en: '{n} enemy team(s) still alive', fr: '{n} binôme(s) adverse(s) encore en vie' },
};

let current = 'en';
// Ordre d'affichage : français (source) puis les autres langues
export const SUPPORTED_LANGUAGES = ['fr', ...Object.keys(LANGUAGE_TABLES)];

// Données brutes exposées pour l'outillage (export des traductions)
export const I18N_PAIRS = PAIRS;
export const I18N_TEMPLATES = TEMPLATES;

// Répliques prononcées par l'annonceur vocal (clés du dictionnaire)
export const ANNOUNCER_PHRASES = [
  'Gaz toxique. Repliez-vous.',
  'Ennemi éliminé.',
  'Victoire. Dernier survivant.',
  'Victoire. Dernier binôme survivant.',
  'Éliminé.',
  'Manche gagnée.',
  'Manche perdue.',
  'Vous êtes éliminé.',
  'La zone se referme.',
  'La zone se referme dans dix secondes.',
  'Nouveau cercle sécurisé.',
  'Cercle final.',
  'Vous êtes au bord du gaz.',
  'De retour dans la zone.',
  'Gaz toxique. Dégâts accrus.',
  'Votre coéquipier est dans le gaz.',
  'Santé critique.',
  'Opération Sable II, éliminez tous les hostiles de la zone.',
  "Nouvelle manche. Phase d'achat.",
  'C4 amorcée.',
  'C4 désamorcée.',
  'C4 détruite.',
  'Victoire.',
  'Défaite.',
  'Go go go.',
];

// Enregistre une nouvelle langue (table FR -> langue) sans toucher aux autres.
// Exemple : registerLanguage('es', [['JOUER', 'JUGAR'], ...])
export function registerLanguage(code, pairs = []) {
  if (!code || code === 'fr') return false;
  LANGUAGE_TABLES[code] = new Map(pairs.map(([fr, tr]) => [norm(fr), tr]));
  REVERSE_TABLES[code] = new Map([...LANGUAGE_TABLES[code]].map(([fr, tr]) => [tr, fr]));
  if (!SUPPORTED_LANGUAGES.includes(code)) SUPPORTED_LANGUAGES.push(code);
  return true;
}

// Retrouve le texte français d'origine à partir de n'importe quelle langue connue
function canonicalFrench(text) {
  const core = norm(text);
  if (FRENCH_TEXTS.has(core)) return core;
  for (const rev of Object.values(REVERSE_TABLES)) {
    if (rev.has(core)) return rev.get(core);
  }
  return null;
}

// Traduit un texte vers une langue donnée, sans changer la langue courante.
export function textInLanguage(text, lang) {
  const key = canonicalFrench(text);
  if (!key) return text;
  if (lang === 'fr') return key;
  return LANGUAGE_TABLES[lang]?.get(key) ?? key;
}

export const translationOf = textInLanguage;

// Nom de fichier stable pour une réplique générée : en_enemy_eliminated
export function phraseSlug(text, lang = current) {
  const ascii = String(text)
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '')
    .slice(0, 48);
  return `${lang}_${ascii}`;
}

export function getLanguage() {
  return current;
}

export function setLanguage(lang) {
  current = SUPPORTED_LANGUAGES.includes(lang) ? lang : 'en';
  if (typeof document !== 'undefined') document.documentElement.lang = current;
  return current;
}

// Traduit un texte complet (exact) ; renvoie l'original si inconnu.
export function tr(text) {
  if (!text) return text;
  const core = norm(text);
  const key = canonicalFrench(core);
  if (!key) return text;
  if (current === 'fr') return FRENCH_TEXTS.has(core) ? text : key;
  return LANGUAGE_TABLES[current]?.get(key) ?? LANGUAGE_TABLES.en?.get(key) ?? text;
}

// Traduit un gabarit à clé avec variables.
export function t(key, vars) {
  const entry = TEMPLATES[key];
  if (!entry) return key;
  let s = entry[current] ?? entry.en;
  if (vars) for (const [k, v] of Object.entries(vars)) s = s.split(`{${k}}`).join(String(v));
  return s;
}

function isTranslatableTextNode(node) {
  let el = node.parentElement;
  while (el) {
    if (['SCRIPT', 'STYLE', 'TEXTAREA'].includes(el.tagName)) return false;
    el = el.parentElement;
  }
  return true;
}

// Applique la langue courante aux textes connus du DOM (idempotent).
export function applyI18n(root = document.body) {
  if (!root || typeof document === 'undefined' || !document.createTreeWalker) return;
  const walker = document.createTreeWalker(root, 4 /* NodeFilter.SHOW_TEXT */);
  let node;
  while ((node = walker.nextNode())) {
    if (!isTranslatableTextNode(node)) continue;
    const raw = node.nodeValue;
    const lead = raw.match(/^\s*/)[0];
    const trail = raw.match(/\s*$/)[0];
    const core = raw.slice(lead.length, raw.length - trail.length);
    if (!core) continue;
    const out = tr(core);
    if (out !== core) node.nodeValue = lead + out + trail;
  }
  document.documentElement.lang = current;
}
