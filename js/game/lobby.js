// Caserne style Warzone : navigation, boutique, armurerie (aperçu 3D + stand de tir),
// opérateurs, profil, passe de combat et défis.
import * as THREE from 'three';
import { clone as cloneSkinned } from 'three/examples/jsm/utils/SkeletonUtils.js';
import { StrikeArenaGame } from './StrikeArenaGame.js';
import { $ } from '../ui/dom.js';
import { WEAPONS, WEAPON_IDS, ATTACHMENTS, ATTACHMENT_SLOTS, ATTACHMENTS_BY_CATEGORY, applyAttachmentLoadout } from '../core/config.js';
import { applyI18n, getLanguage, setLanguage } from '../core/i18n.js';
import {
  RARITIES, SHOP_ITEMS, ITEM_BY_ID, CHALLENGES, PASS_TIERS,
  OPERATOR_ITEMS,
} from '../core/profile.js';

// Markup de la caserne injecté au chargement (index.html reste minimal).
const MAIN_MENU_MARKUP = `
  <!-- Menu principal / caserne (style Warzone) -->
  <div id="main-menu" class="overlay hidden">
    <div class="wz-shell">
      <header class="wz-topbar">
        <div class="wz-brand">
          <span class="wz-brand-main">STRIKE ARENA</span>
          <span class="wz-brand-sub">SABLE II</span>
        </div>
        <div class="wz-playerchip">
          <div id="wz-avatar" class="wz-avatar">OP</div>
          <div class="wz-playerinfo">
            <div id="wz-playername" class="wz-playername">Opérateur</div>
            <div class="wz-levelrow">
              <span id="wz-level" class="wz-level">NIV. 1</span>
              <div class="wz-xpbar"><div id="wz-xpfill" class="wz-xpfill"></div></div>
            </div>
          </div>
        </div>
        <div class="wz-wallet">
          <span class="wz-coin"></span>
          <span id="wz-coins" class="wz-coins">1 500</span>
        </div>
      </header>

      <div class="wz-body">
        <nav id="wz-nav" class="wz-nav">
          <button class="wz-nav-btn active" data-tab="play"><span class="wz-nav-ico">▶</span><span>JOUER</span></button>
          <button class="wz-nav-btn" data-tab="shop"><span class="wz-nav-ico">◈</span><span>BOUTIQUE</span></button>
          <button class="wz-nav-btn" data-tab="armory"><span class="wz-nav-ico">⌖</span><span>ARMURERIE</span></button>
          <button class="wz-nav-btn" data-tab="operators"><span class="wz-nav-ico">☗</span><span>OPÉRATEURS</span></button>
          <button class="wz-nav-btn" data-tab="profile"><span class="wz-nav-ico">▣</span><span>PROFIL</span></button>
          <button class="wz-nav-btn" data-tab="pass"><span class="wz-nav-ico">✦</span><span>PASSE DE COMBAT</span></button>
          <button class="wz-nav-btn" data-tab="challenges"><span class="wz-nav-ico">⚑</span><span>DÉFIS</span></button>
          <button class="wz-nav-btn" data-tab="settings"><span class="wz-nav-ico">⚙</span><span>PARAMÈTRES</span></button>
        </nav>

        <main class="wz-content">
          <!-- JOUER -->
          <section id="wz-tab-play" class="wz-tab">
            <div class="wz-tab-head">
              <span class="wz-tab-kicker">DÉPLOIEMENT</span>
              <h2 class="wz-tab-title">CHOISISSEZ VOTRE OPÉRATION</h2>
            </div>
            <div class="wz-play-grid">
              <div class="wz-panel">
                <div class="wz-panel-label">MODE DE JEU</div>
                <div class="seg-group wz-seg" id="mode-group">
                  <button class="seg-btn active" data-mode="br">Battle Royale (FFA)</button>
                  <button class="seg-btn" data-mode="duo">Battle Royale Duo</button>
                </div>
                <p id="mode-desc" class="wz-muted"></p>
              </div>
              <div class="wz-panel">
                <div class="wz-panel-label">NIVEAU DES BOTS</div>
                <div class="seg-group wz-seg" id="diff-group">
                  <button class="seg-btn active" data-diff="easy">Recrue</button>
                  <button class="seg-btn" data-diff="normal">Vétéran</button>
                  <button class="seg-btn" data-diff="hard">Élite</button>
                </div>
                <div id="gp-status-badge" class="gp-status-badge">🎮 Aucune manette détectée (appuyez sur un bouton)</div>
              </div>
            </div>
            <div class="wz-panel wz-briefing">
              <div class="wz-panel-label">BRIEFING</div>
              <p class="wz-muted">Carte <b>Sable II</b> : ville, plage, aéroport et collines. Les crédits gagnés en jouant servent à la boutique, aux opérateurs et au passe de combat (profil sauvegardé localement).</p>
            </div>
          </section>

          <!-- BOUTIQUE -->
          <section id="wz-tab-shop" class="wz-tab hidden">
            <div class="wz-tab-head">
              <span class="wz-tab-kicker">BOUTIQUE</span>
              <h2 class="wz-tab-title">ÉQUIPEZ-VOUS</h2>
            </div>
            <div id="wz-shop-filters" class="wz-filters"></div>
            <div id="wz-shop-grid" class="wz-card-grid"></div>
          </section>

          <!-- ARMURERIE -->
          <section id="wz-tab-armory" class="wz-tab hidden">
            <div class="wz-tab-head">
              <span class="wz-tab-kicker">ARMURERIE</span>
              <h2 class="wz-tab-title">ARSENAL</h2>
            </div>
            <div class="wz-armory">
              <div id="wz-armory-list" class="wz-armory-list"></div>
              <div id="wz-armory-detail" class="wz-armory-detail"></div>
            </div>
          </section>

          <!-- OPÉRATEURS -->
          <section id="wz-tab-operators" class="wz-tab hidden">
            <div class="wz-tab-head">
              <span class="wz-tab-kicker">OPÉRATEURS</span>
              <h2 class="wz-tab-title">PERSONNALISATION</h2>
            </div>
            <div id="wz-operators" class="wz-card-grid wz-op-grid"></div>
          </section>

          <!-- PROFIL -->
          <section id="wz-tab-profile" class="wz-tab hidden">
            <div class="wz-tab-head">
              <span class="wz-tab-kicker">PROFIL</span>
              <h2 class="wz-tab-title">VOTRE CARRIÈRE</h2>
            </div>
            <div id="wz-profile" class="wz-profile"></div>
          </section>

          <!-- PASSE DE COMBAT -->
          <section id="wz-tab-pass" class="wz-tab hidden">
            <div class="wz-tab-head">
              <span class="wz-tab-kicker">PASSE DE COMBAT</span>
              <h2 class="wz-tab-title">SAISON 01 — SABLE</h2>
            </div>
            <div id="wz-pass" class="wz-pass-track"></div>
          </section>

          <!-- DÉFIS -->
          <section id="wz-tab-challenges" class="wz-tab hidden">
            <div class="wz-tab-head">
              <span class="wz-tab-kicker">DÉFIS</span>
              <h2 class="wz-tab-title">OBJECTIFS</h2>
            </div>
            <div id="wz-challenges" class="wz-challenge-list"></div>
          </section>

          <!-- PARAMÈTRES -->
          <section id="wz-tab-settings" class="wz-tab hidden">
            <div class="wz-tab-head">
              <span class="wz-tab-kicker">PARAMÈTRES</span>
              <h2 class="wz-tab-title">RÉGLAGES</h2>
            </div>
            <div class="wz-play-grid">
              <div class="wz-panel">
                <div class="wz-panel-label">LANGUE</div>
                <div class="seg-group wz-seg" id="lang-group">
                  <button class="seg-btn" data-lang="en">English</button>
                  <button class="seg-btn" data-lang="fr">Français</button>
                </div>
              </div>
              <div class="wz-panel">
                <div class="wz-panel-label">AUDIO</div>
                <div class="audio-controls">
                  <label class="vol-row"><span>SFX</span><input id="sfx-volume" type="range" min="0" max="1" step="0.05" value="0.75" /></label>
                  <label class="vol-row"><span>Musique</span><input id="music-volume" type="range" min="0" max="1" step="0.05" value="0.32" /></label>
                </div>
              </div>
              <div class="wz-panel">
                <div class="wz-panel-label">MANETTE &amp; VOIX</div>
                <div class="audio-controls">
                  <label class="vol-row"><span>Sensi. manette</span><input id="gp-sens" type="range" min="0.5" max="4.5" step="0.1" value="2.2" /></label>
                  <label class="vol-row check-row"><span>Aide à la visée (manette)</span><input id="gp-aim-assist" type="checkbox" checked /></label>
                  <label class="vol-row check-row"><span>Annonceur vocal</span><input id="voice-enabled" type="checkbox" checked /></label>
                </div>
              </div>
            </div>
            <div class="wz-panel wz-briefing">
              <div class="wz-panel-label">À PROPOS</div>
              <button id="btn-credits" class="btn-secondary">Crédits &amp; assets libres de droit</button>
              <p class="wz-muted">Profil, crédits et achats sont sauvegardés dans votre navigateur (localStorage).</p>
            </div>
          </section>
        </main>
      </div>

      <footer class="wz-footer">
        <div class="controls-strip wz-controls">
          <span><b>ZQSD / Stick G</b> Déplacement</span>
          <span><b>Shift / L3</b> Sprint</span>
          <span><b>Souris / Stick D</b> Visée</span>
          <span><b>RT / Clic G</b> Tir</span>
          <span><b>LT / Clic D</b> Viser</span>
          <span><b>V</b> Plaque d'armure</span>
          <span><b>X / R,E</b> Recharger &amp; C4</span>
          <span><b>M / R3</b> Carte</span>
        </div>
        <button id="btn-play" class="wz-deploy">DÉPLOYER</button>
      </footer>

      <!-- Stand de tir (armurerie) -->
      <div id="wz-range-overlay" class="wz-range-overlay hidden">
        <div class="wz-range-head">
          <div id="wz-range-title" class="wz-range-title">STAND DE TIR</div>
          <div class="wz-range-stats">
            <span>TEMPS <b id="wz-range-time">30</b></span>
            <span>SCORE <b id="wz-range-score">0</b></span>
            <span>MUNITIONS <b id="wz-range-ammo">30</b></span>
          </div>
        </div>
        <canvas id="wz-range-canvas" width="920" height="460"></canvas>
        <div class="wz-range-foot">
          <span id="wz-range-hint" class="wz-muted">Clic gauche : tirer • R : recharger • Échap : quitter</span>
          <button id="wz-range-close" class="wz-mini-btn ghost">QUITTER</button>
        </div>
      </div>
    </div>
  </div>
`;
document.body.insertAdjacentHTML('beforeend', MAIN_MENU_MARKUP);

const ARMORY_IDS = [...WEAPON_IDS, 'knife'];
const fmtCoins = (n) => Math.round(n).toLocaleString('fr-FR');
const barPct = (v, max) => `${Math.max(5, Math.min(100, (v / max) * 100))}%`;
const TYPE_LABEL = { finish: 'FINITION D’ARME', card: 'CARTE DE VISITE', operator: 'OPÉRATEUR' };
const TYPE_GLYPH = { finish: '⌖', card: '▤', operator: '☗' };

StrikeArenaGame.prototype._initLobby = function () {
  this._lobbyTab = 'play';
  this._shopFilter = 'all';
  this._armorySelected = 'ak47';

  for (const btn of document.querySelectorAll('#wz-nav .wz-nav-btn')) {
    btn.addEventListener('click', () => this._showLobbyTab(btn.dataset.tab));
  }
  $('wz-range-close')?.addEventListener('click', () => this._closeRange());
  this._bindLanguageUI();
  this._showLobbyTab('play');
  this._refreshLobbyHeader();
};

// Sélecteur de langue (Paramètres + menu pause)
StrikeArenaGame.prototype._bindLanguageUI = function () {
  const sync = () => {
    for (const b of document.querySelectorAll('[data-lang]')) {
      b.classList.toggle('active', b.dataset.lang === getLanguage());
    }
    const sel = document.getElementById('pause-lang');
    if (sel) sel.value = getLanguage();
  };
  const change = (lang) => {
    setLanguage(lang);
    this.profile.data.language = getLanguage();
    this.profile.save();
    applyI18n();
    sync();
    if (this.screen === 'menu') this._showLobbyTab(this._lobbyTab || 'play');
  };
  for (const b of document.querySelectorAll('[data-lang]')) {
    b.addEventListener('click', () => change(b.dataset.lang));
  }
  document.getElementById('pause-lang')?.addEventListener('change', (e) => change(e.target.value));
  sync();
};

StrikeArenaGame.prototype._refreshLobbyHeader = function () {
  const prof = this.profile;
  if (!prof) return;
  $('wz-coins').textContent = fmtCoins(prof.coins);
  $('wz-level').textContent = `NIV. ${prof.level}`;
  $('wz-xpfill').style.width = `${Math.round(prof.levelProgress().ratio * 100)}%`;
  $('wz-playername').textContent = prof.data.name;
  $('wz-avatar').textContent = prof.data.name.slice(0, 2).toUpperCase();
};

StrikeArenaGame.prototype._showLobbyTab = function (tab) {
  this._lobbyTab = tab;
  for (const b of document.querySelectorAll('#wz-nav .wz-nav-btn')) {
    b.classList.toggle('active', b.dataset.tab === tab);
  }
  for (const s of document.querySelectorAll('.wz-tab')) {
    s.classList.toggle('hidden', s.id !== `wz-tab-${tab}`);
  }
  if (tab === 'shop') this._renderShop();
  else if (tab === 'armory') this._renderArmory();
  else if (tab === 'operators') this._renderOperators();
  else if (tab === 'profile') this._renderProfile();
  else if (tab === 'pass') this._renderPass();
  else if (tab === 'challenges') this._renderChallenges();
  this._refreshLobbyHeader();
  applyI18n();
};

// ---------------------------------------------------------------------------
// Boutique
// ---------------------------------------------------------------------------

StrikeArenaGame.prototype._renderShop = function () {
  const filters = $('wz-shop-filters');
  const cats = [['all', 'TOUT'], ['operator', 'OPÉRATEURS'], ['card', 'CARTES'], ['owned', 'POSSÉDÉS']];
  filters.innerHTML = cats
    .map(([id, label]) => `<button class="wz-filter${this._shopFilter === id ? ' active' : ''}" data-filter="${id}">${label}</button>`)
    .join('');
  for (const b of filters.querySelectorAll('.wz-filter')) {
    b.addEventListener('click', () => { this._shopFilter = b.dataset.filter; this._renderShop(); });
  }

  let list = SHOP_ITEMS;
  if (this._shopFilter === 'owned') list = list.filter((it) => this.profile.owns(it.id));
  else if (this._shopFilter !== 'all') list = list.filter((it) => it.type === this._shopFilter);

  const grid = $('wz-shop-grid');
  grid.innerHTML = '';
  for (const item of list) grid.appendChild(this._makeItemCard(item));
};

StrikeArenaGame.prototype._equippedSlotFor = function (item) {
  const eq = this.profile.data.equipped;
  const slot = item.type === 'finish' ? 'finish' : item.type === 'card' ? 'card' : 'operator';
  return eq[slot] === item.id;
};

// ---------------------------------------------------------------------------
// Vignettes dessinées (canvas 2D) : portrait d'opérateur, arme teintée, carte
// ---------------------------------------------------------------------------

const SKIN_HEXES = ['#f2c9a0', '#e0ac69', '#c68642', '#9c6b3f', '#6f4a2f', '#f5d5b8'];

StrikeArenaGame.prototype._operatorPalette = function (variant) {
  const idx = OPERATOR_ITEMS.findIndex((o) => o.variant === variant);
  const pal = { skin: SKIN_HEXES[idx >= 0 ? idx % SKIN_HEXES.length : 0], hair: '#221a16', cloth: '#41524a', hat: '#c3d94e' };
  const model = this.models?.[variant];
  model?.traverse((o) => {
    if (!o.isMesh || !o.material?.color) return;
    const hex = '#' + o.material.color.clone().convertLinearToSRGB().getHexString();
    const n = o.material.name;
    if (n === 'Hair' || n === 'Black_Head') pal.hair = hex;
    else if (['Shirt', 'Main', 'Clothes', 'Top', 'Jacket', 'Vest', 'Pants', 'Armor', 'DarkClothes'].includes(n)) pal.cloth = hex;
    else if (n === 'Hat' || n === 'Helmet' || n === 'Band' || n === 'Moustache') pal.hat = hex;
  });
  return pal;
};

StrikeArenaGame.prototype._getItemArt = function (item) {
  this._itemArtCache = this._itemArtCache || new Map();
  if (this._itemArtCache.has(item.id)) return this._itemArtCache.get(item.id);
  // Vraies maquettes 3D quand c'est possible, sinon dessin 2D de secours
  let url = null;
  if (item.type === 'operator') url = this._renderCharacterThumb(item.variant);
  else if (item.type === 'finish') url = this._renderFinishThumb(item);
  if (!url) url = this._drawFallbackArt(item);
  this._itemArtCache.set(item.id, url);
  return url;
};

StrikeArenaGame.prototype._drawFallbackArt = function (item) {
  const canvas = document.createElement('canvas');
  canvas.width = 320;
  canvas.height = 180;
  const ctx = canvas.getContext('2d');
  if (!ctx) return null;
  if (item.type === 'operator') this._drawOperatorArt(ctx, item);
  else if (item.type === 'finish') this._drawFinishArt(ctx, item);
  else this._drawCardArt(ctx, item);
  return canvas.toDataURL('image/png');
};

// ---------------------------------------------------------------------------
// Rendu hors écran des maquettes 3D (vignettes de la caserne)
// ---------------------------------------------------------------------------

StrikeArenaGame.prototype._getThumbContext = function () {
  if (this._thumbCtx !== undefined) return this._thumbCtx;
  try {
    const canvas = document.createElement('canvas');
    canvas.width = 512;
    canvas.height = 288;
    const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, alpha: true, preserveDrawingBuffer: true });
    renderer.setPixelRatio(1);
    renderer.setSize(canvas.width, canvas.height, false);
    renderer.outputColorSpace = THREE.SRGBColorSpace;
    renderer.toneMapping = THREE.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.05;

    const scene = new THREE.Scene();
    scene.add(new THREE.HemisphereLight(0xffffff, 0x40453f, 1.7));
    const key = new THREE.DirectionalLight(0xfff2d8, 2.0);
    key.position.set(1.6, 2.4, 1.8);
    scene.add(key);
    const rim = new THREE.DirectionalLight(0x8fb8ff, 1.3);
    rim.position.set(-1.8, 0.8, -1.4);
    scene.add(rim);

    const camera = new THREE.PerspectiveCamera(30, canvas.width / canvas.height, 0.01, 40);
    this._thumbCtx = { renderer, scene, camera, canvas };
  } catch (err) {
    console.warn('Vignettes 3D indisponibles :', err);
    this._thumbCtx = null;
  }
  return this._thumbCtx;
};

StrikeArenaGame.prototype._renderModelThumb = function (object, opts = {}) {
  const ctx = this._getThumbContext();
  if (!ctx || !object) return null;
  const { renderer, scene, camera, canvas } = ctx;

  const holder = new THREE.Group();
  holder.add(object);
  holder.updateMatrixWorld(true);
  let box = new THREE.Box3().setFromObject(holder);
  if (box.isEmpty()) return null;
  const center = box.getCenter(new THREE.Vector3());
  const rawSize = box.getSize(new THREE.Vector3());
  const maxDim = Math.max(rawSize.x, rawSize.y, rawSize.z) || 1;
  object.position.sub(center);
  holder.scale.setScalar(1 / maxDim);
  holder.rotation.y = opts.rotY ?? 0.55;
  if (opts.tilt) holder.rotation.x = opts.tilt;
  scene.add(holder);
  holder.updateMatrixWorld(true);

  // Cadre l'objet une fois orienté, en tenant compte des deux axes de l'image
  box = new THREE.Box3().setFromObject(holder);
  const size = box.getSize(new THREE.Vector3());
  const halfTan = Math.tan((30 * Math.PI / 180) / 2);
  const aspect = canvas.width / canvas.height;
  const depth = Math.max(size.x / (2 * halfTan * aspect), size.y / (2 * halfTan)) * 1.12;
  camera.position.set(0, 0.02, Math.max(0.6, depth));
  camera.lookAt(0, 0, 0);
  renderer.render(scene, camera);
  const url = canvas.toDataURL('image/png');
  scene.remove(holder);
  return url;
};

StrikeArenaGame.prototype._getCharacterClips = function () {
  if (this._charClipsCache) return this._charClipsCache;
  this._charClipsCache = Object.values(this.modelAnimations || {}).find((clips) => clips && clips.length) || [];
  return this._charClipsCache;
};

StrikeArenaGame.prototype._renderCharacterThumb = function (variant) {
  const src = this.models?.[variant];
  if (!src) return null;
  try {
    const clone = cloneSkinned(src);
    // Pose d'attente pour un rendu vivant
    const clips = this._getCharacterClips();
    const idle = clips.find((c) => c.name === 'Idle');
    let mixer = null;
    if (idle) {
      mixer = new THREE.AnimationMixer(clone);
      mixer.clipAction(idle).play();
      mixer.setTime(0.4);
    }
    clone.updateMatrixWorld(true);
    const url = this._renderModelThumb(clone, { rotY: 0.45 });
    mixer?.uncacheRoot(clone);
    return url;
  } catch (err) {
    return null;
  }
};

StrikeArenaGame.prototype._renderFinishThumb = function (item) {
  return this._renderWeaponThumb('ak47', item.color);
};

StrikeArenaGame.prototype._renderWeaponThumb = function (weaponId, colorHex = null) {
  const src = this.viewModel?.models?.[weaponId];
  if (!src) return null;
  try {
    const clone = src.clone(true);
    const color = colorHex != null ? new THREE.Color(colorHex) : null;
    clone.traverse((o) => {
      o.visible = true;
      if (!o.isMesh || !o.material || o.userData.handPart) return;
      o.material = o.material.clone();
      if (color) {
        o.material.color.lerp(color, 0.6);
        if (o.material.emissive) {
          o.material.emissive.copy(color);
          o.material.emissiveIntensity = 0.3;
        }
      }
    });
    return this._renderModelThumb(clone, { rotY: Math.PI / 2 + 0.35 });
  } catch (err) {
    return null;
  }
};

StrikeArenaGame.prototype._drawOperatorArt = function (ctx, item) {
  const pal = this._operatorPalette(item.variant);
  // Fond
  const bg = ctx.createRadialGradient(160, 70, 8, 160, 90, 210);
  bg.addColorStop(0, 'rgba(195,217,78,0.16)');
  bg.addColorStop(0.45, 'rgba(30,38,34,0.9)');
  bg.addColorStop(1, '#0a0d0b');
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, 320, 180);
  // Halo
  ctx.fillStyle = 'rgba(195,217,78,0.06)';
  ctx.beginPath();
  ctx.arc(160, 96, 92, 0, Math.PI * 2);
  ctx.fill();
  // Épaules
  ctx.fillStyle = pal.cloth;
  ctx.beginPath();
  ctx.moveTo(48, 180);
  ctx.quadraticCurveTo(160, 92, 272, 180);
  ctx.closePath();
  ctx.fill();
  ctx.fillStyle = 'rgba(0,0,0,0.25)';
  ctx.beginPath();
  ctx.moveTo(48, 180);
  ctx.quadraticCurveTo(160, 92, 272, 180);
  ctx.lineTo(272, 180);
  ctx.quadraticCurveTo(160, 120, 48, 180);
  ctx.closePath();
  ctx.fill();
  // Cou
  ctx.fillStyle = pal.skin;
  ctx.fillRect(144, 96, 32, 30);
  // Tête
  ctx.beginPath();
  ctx.ellipse(160, 74, 40, 46, 0, 0, Math.PI * 2);
  ctx.fill();
  // Oreilles
  ctx.beginPath();
  ctx.ellipse(120, 76, 7, 11, 0, 0, Math.PI * 2);
  ctx.ellipse(200, 76, 7, 11, 0, 0, Math.PI * 2);
  ctx.fill();
  // Cheveux / chapeau
  ctx.fillStyle = pal.hat !== '#c3d94e' ? pal.hat : pal.hair;
  ctx.beginPath();
  ctx.ellipse(160, 46, 44, 28, 0, Math.PI, Math.PI * 2);
  ctx.fill();
  ctx.fillRect(116, 40, 88, 10);
  // Yeux
  ctx.fillStyle = '#141414';
  ctx.beginPath();
  ctx.ellipse(144, 74, 6, 8, 0, 0, Math.PI * 2);
  ctx.ellipse(176, 74, 6, 8, 0, 0, Math.PI * 2);
  ctx.fill();
  // Bouche
  ctx.fillStyle = 'rgba(20,20,20,0.85)';
  ctx.fillRect(148, 98, 24, 4);
  // Liseré de sol
  const floor = ctx.createLinearGradient(0, 150, 0, 180);
  floor.addColorStop(0, 'rgba(0,0,0,0)');
  floor.addColorStop(1, 'rgba(0,0,0,0.7)');
  ctx.fillStyle = floor;
  ctx.fillRect(0, 150, 320, 30);
};

StrikeArenaGame.prototype._drawFinishArt = function (ctx, item) {
  const color = item.color != null ? '#' + new THREE.Color(item.color).getHexString() : '#9aa3ab';
  const bg = ctx.createLinearGradient(0, 0, 320, 180);
  bg.addColorStop(0, '#1d2320');
  bg.addColorStop(1, '#0a0d0b');
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, 320, 180);
  // Halo teinté
  const glow = ctx.createRadialGradient(160, 96, 6, 160, 96, 150);
  glow.addColorStop(0, color + '66');
  glow.addColorStop(1, 'transparent');
  ctx.fillStyle = glow;
  ctx.fillRect(0, 0, 320, 180);
  // Ligne de sol
  ctx.strokeStyle = 'rgba(255,255,255,0.08)';
  ctx.beginPath();
  ctx.moveTo(30, 140);
  ctx.lineTo(290, 140);
  ctx.stroke();

  // Fusil stylisé (vue de profil)
  ctx.save();
  ctx.translate(38, 86);
  ctx.fillStyle = color;
  ctx.shadowColor = color;
  ctx.shadowBlur = 16;
  ctx.fillRect(62, 10, 118, 13);          // corps
  ctx.fillRect(180, 13, 84, 6);           // canon
  ctx.fillRect(196, 19, 10, 12);          // guidon
  ctx.beginPath();                        // chargeur
  ctx.moveTo(112, 23);
  ctx.lineTo(136, 23);
  ctx.lineTo(128, 52);
  ctx.lineTo(110, 48);
  ctx.closePath();
  ctx.fill();
  ctx.fillRect(70, 23, 20, 26);           // poignée
  ctx.beginPath();                        // crosse
  ctx.moveTo(62, 8);
  ctx.lineTo(22, 20);
  ctx.lineTo(22, 44);
  ctx.lineTo(62, 24);
  ctx.closePath();
  ctx.fill();
  ctx.restore();
};

StrikeArenaGame.prototype._drawCardArt = function (ctx, item) {
  const bg = ctx.createLinearGradient(0, 0, 320, 180);
  const stops = (item.gradient || 'linear-gradient(135deg,#2c3438,#4a5a5f)').match(/#[0-9a-fA-F]{6}/g) || ['#2c3438', '#4a5a5f'];
  bg.addColorStop(0, stops[0]);
  bg.addColorStop(1, stops[stops.length - 1]);
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, 320, 180);
  // Hachures
  ctx.strokeStyle = 'rgba(255,255,255,0.07)';
  ctx.lineWidth = 1;
  for (let x = -180; x < 340; x += 14) {
    ctx.beginPath();
    ctx.moveTo(x, 180);
    ctx.lineTo(x + 180, 0);
    ctx.stroke();
  }
  // Emblème
  ctx.strokeStyle = 'rgba(255,255,255,0.85)';
  ctx.lineWidth = 3;
  ctx.beginPath();
  ctx.arc(160, 90, 34, 0, Math.PI * 2);
  ctx.stroke();
  ctx.beginPath();
  ctx.moveTo(160, 62);
  ctx.lineTo(174, 102);
  ctx.lineTo(146, 102);
  ctx.closePath();
  ctx.stroke();
};

StrikeArenaGame.prototype._makeItemCard = function (item) {
  const card = document.createElement('div');
  const owned = this.profile.owns(item.id);
  const equipped = owned && this._equippedSlotFor(item);
  const rarity = RARITIES[item.rarity] || RARITIES.common;
  card.className = `wz-item-card${owned ? ' owned' : ''}${equipped ? ' equipped' : ''}`;
  card.style.setProperty('--rarity', rarity.color);

  const canAfford = this.profile.coins >= item.price;
  const art = this._getItemArt(item);
  const footer = owned
    ? (equipped
      ? '<span class="wz-tag">ÉQUIPÉ</span>'
      : '<button class="wz-mini-btn ghost" data-act="equip">ÉQUIPER</button>')
    : `<span class="wz-price"><span class="wz-coin"></span>${fmtCoins(item.price)}</span>
       <button class="wz-mini-btn" data-act="buy" ${canAfford ? '' : 'disabled'}>${canAfford ? 'ACHETER' : 'CRÉDITS'}</button>`;

  card.innerHTML = `
    <div class="wz-item-art"${art ? ` style="background-image:url(${art})"` : ''}>${art ? '' : TYPE_GLYPH[item.type] || '◈'}</div>
    <div class="wz-item-rarity"></div>
    <div class="wz-item-body">
      <div class="wz-item-type">${TYPE_LABEL[item.type] || ''} • ${rarity.label}</div>
      <div class="wz-item-name">${item.name}</div>
      <div class="wz-item-footer">${footer}</div>
    </div>`;

  card.querySelector('[data-act="buy"]')?.addEventListener('click', (e) => {
    e.stopPropagation();
    if (!this.profile.buy(item.id)) return;
    this.profile.equip(item.id);
    this._afterCosmeticChange();
  });
  card.querySelector('[data-act="equip"]')?.addEventListener('click', (e) => {
    e.stopPropagation();
    if (this.profile.equip(item.id)) this._afterCosmeticChange();
  });
  return card;
};

StrikeArenaGame.prototype._afterCosmeticChange = function () {
  this._applyEquippedCosmetics();
  this._showLobbyTab(this._lobbyTab);
};

StrikeArenaGame.prototype._applyEquippedCosmetics = function () {
  // Les armes gardent leur couleur d'origine (plus de finitions en boutique)
  if (this.viewModel?.applyFinish) this.viewModel.applyFinish(null);
  // Accessoires montés sur les armes (armurerie)
  const loadout = this.profile?.data?.attachments || {};
  applyAttachmentLoadout(loadout);
  this.viewModel?.setAttachmentLoadout?.(loadout);
};

// ---------------------------------------------------------------------------
// Armurerie (+ aperçu 3D et stand de tir)
// ---------------------------------------------------------------------------

StrikeArenaGame.prototype._renderArmory = function () {
  const list = $('wz-armory-list');
  list.innerHTML = '';
  for (const id of ARMORY_IDS) {
    const w = WEAPONS[id];
    if (!w) continue;
    const btn = document.createElement('button');
    btn.className = `wz-armory-item${this._armorySelected === id ? ' active' : ''}`;
    const lvl = this.profile?.weaponLevel(id) || 1;
    btn.innerHTML = `<span>${w.name}</span><span class="slot">${w.slot === 1 ? 'PRINC.' : 'SEC.'} · N${lvl}</span>`;
    btn.addEventListener('click', () => { this._armorySelected = id; this._renderArmory(); });
    list.appendChild(btn);
  }

  const w = WEAPONS[this._armorySelected];
  if (!w) return;
  const rpm = w.fireRate > 0 ? Math.round(60 / w.fireRate) : 0;
  const weaponLevel = this.profile?.weaponLevel(w.id) || 1;
  const wlp = this.profile?.weaponLevelProgress(w.id) || { level: 1, from: 0, to: 120, current: 0, ratio: 0 };
  const statRow = (label, val, max, display) => `
    <div class="wz-stat">
      <span>${label}</span>
      <div class="wz-stat-bar"><div class="wz-stat-fill" style="width:${barPct(val, max)}"></div></div>
      <span class="wz-stat-val">${display ?? Math.round(val)}</span>
    </div>`;

  // Accessoires montables sur cette arme
  const slots = ATTACHMENTS_BY_CATEGORY[w.category] || [];
  const loadout = this.profile?.data?.attachments?.[w.id] || [];
  const attachHtml = slots.length ? `
    <div class="wz-attachments">
      ${slots.map((slot) => `
        <div class="wz-attach-row">
          <span class="wz-attach-slot">${ATTACHMENT_SLOTS[slot]}</span>
          <div class="wz-attach-list">
            ${Object.values(ATTACHMENTS).filter((a) => a.slot === slot).map((a) => {
              const locked = weaponLevel < (a.unlockLevel || 1);
              return `
              <button class="wz-mini-btn ghost wz-attach-btn${loadout.includes(a.id) ? ' active' : ''}" data-att="${a.id}"${locked ? ' disabled' : ''}>${a.name}${locked ? ` · Niv. ${a.unlockLevel}` : ''}</button>`;
            }).join('')}
          </div>
        </div>`).join('')}
    </div>` : '';

  $('wz-armory-detail').innerHTML = `
    <div class="wz-armory-sub">${w.category ? w.category.toUpperCase() : 'ARME'} • EMPLACEMENT ${w.slot}</div>
    <div class="wz-armory-name">${w.name}</div>
    <div class="wz-weapon-level">
      <span>NIV. ${wlp.level}</span>
      <div class="wz-xpbar"><div class="wz-xpfill" style="width:${Math.round(wlp.ratio * 100)}%"></div></div>
      <span>${wlp.current - wlp.from} / ${wlp.to - wlp.from} XP</span>
    </div>
    <div id="wz-weapon-preview"></div>
    <div>
      ${statRow('DÉGÂTS', w.damage || 0, 100)}
      ${statRow('CADENCE', rpm, 700, `${rpm} c/min`)}
      ${statRow('CHARGEUR', w.magSize || 0, 30)}
      ${statRow('RÉSERVE', w.reserveAmmo || 0, 120)}
      ${statRow('MOBILITÉ', w.moveSpeedMult || 1, 1.2, `${Math.round((w.moveSpeedMult || 1) * 100)}%`)}
    </div>
    ${attachHtml}
    <button id="wz-open-range" class="wz-range-btn">▸ STAND DE TIR</button>`;

  $('wz-open-range').addEventListener('click', () => this._openRange());
  for (const btn of document.querySelectorAll('#wz-armory-detail .wz-attach-btn')) {
    btn.addEventListener('click', () => this._toggleAttachment(w.id, btn.dataset.att));
  }

  // Aperçu 3D de l'arme sélectionnée
  const preview = $('wz-weapon-preview');
  if (preview) {
    const url = this._renderWeaponThumb(this._armorySelected);
    if (url) preview.style.backgroundImage = `url(${url})`;
  }
};

// Monte / démonte un accessoire sur l'arme sélectionnée (un seul par emplacement)
StrikeArenaGame.prototype._toggleAttachment = function (weaponId, attId) {
  const prof = this.profile;
  const att = ATTACHMENTS[attId];
  if (!prof || !att) return;
  if (prof.weaponLevel(weaponId) < (att.unlockLevel || 1)) return;
  prof.data.attachments = prof.data.attachments || {};
  const list = prof.data.attachments[weaponId] || [];
  const sameSlot = list.find((id) => ATTACHMENTS[id]?.slot === att.slot);
  let next = list.filter((id) => id !== attId && id !== sameSlot);
  if (!list.includes(attId)) next.push(attId);
  prof.data.attachments[weaponId] = next;
  prof.save();
  applyAttachmentLoadout(prof.data.attachments);
  this.viewModel?.setAttachmentLoadout?.(prof.data.attachments);
  this._renderArmory();
};

// ---------------------------------------------------------------------------
// Opérateurs
// ---------------------------------------------------------------------------

StrikeArenaGame.prototype._renderOperators = function () {
  const grid = $('wz-operators');
  grid.innerHTML = '';
  for (const item of OPERATOR_ITEMS) grid.appendChild(this._makeItemCard(item));
};

// ---------------------------------------------------------------------------
// Profil
// ---------------------------------------------------------------------------

StrikeArenaGame.prototype._renderProfile = function () {
  const prof = this.profile;
  const st = prof.stats;
  const kd = st.deaths > 0 ? (st.kills / st.deaths).toFixed(2) : st.kills.toFixed(2);
  const winRate = st.matches > 0 ? Math.round((st.wins / st.matches) * 100) : 0;
  const card = ITEM_BY_ID.get(prof.equippedOf('card'));
  const op = ITEM_BY_ID.get(prof.equippedOf('operator'));
  const lp = prof.levelProgress();

  $('wz-profile').innerHTML = `
    <div class="wz-profile-card">
      <div class="wz-profile-banner" style="background:${card?.gradient || '#39423c'}"></div>
      <div class="wz-profile-name">${prof.data.name}</div>
      <div class="wz-profile-level">NIVEAU ${lp.level} • ${fmtCoins(prof.coins)} CRÉDITS • ${fmtCoins(prof.xp)} XP</div>
      <div class="wz-levelrow" style="margin-top:14px">
        <span class="wz-level">XP</span>
        <div class="wz-xpbar"><div class="wz-xpfill" style="width:${Math.round(lp.ratio * 100)}%"></div></div>
        <span class="wz-level">${fmtCoins(lp.current - lp.from)} / ${fmtCoins(lp.to - lp.from)}</span>
      </div>
      <p class="wz-muted">Opérateur : <b>${op?.name || '—'}</b><br>Carte de visite : <b>${card?.name || '—'}</b></p>
      <div class="wz-item-footer" style="margin-top:10px">
        <input id="wz-name-input" class="wz-name-input" maxlength="16" value="${prof.data.name}" />
        <button id="wz-name-save" class="wz-mini-btn ghost">RENOMMER</button>
      </div>
    </div>
    <div class="wz-stat-grid">
      ${this._statCard('PARTIES', st.matches)}
      ${this._statCard('VICTOIRES', st.wins)}
      ${this._statCard('ÉLIMINATIONS', st.kills)}
      ${this._statCard('TIRS À LA TÊTE', st.headshots)}
      ${this._statCard('MORTS', st.deaths)}
      ${this._statCard('K/D', kd)}
      ${this._statCard('TAUX DE VICTOIRE', `${winRate}%`)}
      ${this._statCard('CRÉDITS GAGNÉS', fmtCoins(st.coinsEarned))}
    </div>`;

  $('wz-name-save').addEventListener('click', () => {
    const v = $('wz-name-input').value.trim();
    if (!v) return;
    prof.data.name = v.slice(0, 16);
    prof.save();
    this._refreshLobbyHeader();
    this._renderProfile();
  });
};

StrikeArenaGame.prototype._statCard = function (label, value) {
  return `<div class="wz-stat-card"><div class="k">${label}</div><div class="v">${value}</div></div>`;
};

// ---------------------------------------------------------------------------
// Passe de combat
// ---------------------------------------------------------------------------

StrikeArenaGame.prototype._renderPass = function () {
  const prof = this.profile;
  const track = $('wz-pass');
  track.innerHTML = '';
  for (const tier of PASS_TIERS) {
    const unlocked = prof.passUnlocked(tier);
    const claimed = prof.data.claimedPass.includes(tier.tier);
    const item = tier.type === 'item' ? ITEM_BY_ID.get(tier.itemId) : null;
    const el = document.createElement('div');
    el.className = `wz-pass-tier${unlocked ? '' : ' locked'}${claimed ? ' claimed' : ''}`;
    el.innerHTML = `
      <div class="num">PALIER ${tier.tier}</div>
      <div class="reward">${tier.type === 'coins' ? '<span class="wz-coin" style="width:30px;height:30px"></span>' : TYPE_GLYPH[item?.type] || '◈'}</div>
      <div class="desc">${tier.type === 'coins' ? `${fmtCoins(tier.amount)} crédits` : item?.name || 'Récompense'}</div>
      <div class="req">${fmtCoins(tier.xp)} XP</div>
      <button class="wz-mini-btn${claimed ? '' : ' ghost'}" ${!unlocked || claimed ? 'disabled' : ''}>${claimed ? 'RÉCLAMÉ' : unlocked ? 'RÉCLAMER' : 'VERROUILLÉ'}</button>`;
    el.querySelector('button').addEventListener('click', () => {
      if (prof.claimPass(tier)) {
        this._refreshLobbyHeader();
        this._renderPass();
      }
    });
    track.appendChild(el);
  }
};

// ---------------------------------------------------------------------------
// Défis
// ---------------------------------------------------------------------------

StrikeArenaGame.prototype._renderChallenges = function () {
  const prof = this.profile;
  const list = $('wz-challenges');
  list.innerHTML = '';
  for (const ch of CHALLENGES) {
    const prog = prof.challengeProgress(ch);
    const claimed = prof.data.claimedChallenges.includes(ch.id);
    const ready = prof.canClaimChallenge(ch);
    const el = document.createElement('div');
    el.className = 'wz-challenge';
    el.innerHTML = `
      <div>
        <div class="t">${ch.name}</div>
        <div class="d">${ch.desc}</div>
        <div class="bar"><i style="width:${Math.round((prog / ch.goal) * 100)}%"></i></div>
        <div class="prog">${prog} / ${ch.goal}</div>
      </div>
      <div class="rw"><span class="wz-price"><span class="wz-coin"></span>${fmtCoins(ch.reward)}</span></div>
      <button class="wz-mini-btn${ready ? '' : ' ghost'}" ${ready ? '' : 'disabled'}>${claimed ? 'RÉCLAMÉ' : ready ? 'RÉCLAMER' : 'EN COURS'}</button>`;
    el.querySelector('button').addEventListener('click', () => {
      if (prof.claimChallenge(ch)) {
        this._refreshLobbyHeader();
        this._renderChallenges();
      }
    });
    list.appendChild(el);
  }
};

// ---------------------------------------------------------------------------
// Stand de tir (mini-jeu canvas 2D)
// ---------------------------------------------------------------------------

StrikeArenaGame.prototype._openRange = function () {
  const w = WEAPONS[this._armorySelected];
  const canvas = $('wz-range-canvas');
  if (!w || !canvas) return;
  $('wz-range-overlay').classList.remove('hidden');
  $('wz-range-title').textContent = `STAND DE TIR — ${w.name.toUpperCase()}`;

  this._range = {
    active: true, finished: false, w, weaponId: this._armorySelected,
    score: 0, time: 30, shots: 0, hits: 0, headshots: 0,
    ammo: w.magSize > 0 ? w.magSize : 999,
    cooldown: 0, reload: 0, shake: 0, flash: 0,
    targets: [], texts: [], ctx: canvas.getContext('2d'), canvas,
    mouse: { x: canvas.width / 2, y: canvas.height / 2 },
    last: performance.now(),
  };
  this._spawnRangeTarget();
  this._spawnRangeTarget();

  canvas.onmousemove = (e) => {
    const r = canvas.getBoundingClientRect();
    this._range.mouse.x = ((e.clientX - r.left) / r.width) * canvas.width;
    this._range.mouse.y = ((e.clientY - r.top) / r.height) * canvas.height;
  };
  canvas.onmousedown = (e) => { if (e.button === 0) this._rangeShoot(); };
  this._rangeKeyHandler = (e) => {
    if (!this._range?.active) return;
    if (e.code === 'KeyR') this._rangeReload();
    if (e.code === 'Escape') this._closeRange();
  };
  window.addEventListener('keydown', this._rangeKeyHandler);
  this.audio.ensureContext();
  this._updateRange();
};

StrikeArenaGame.prototype._spawnRangeTarget = function () {
  const r = this._range;
  if (!r) return;
  const x = 150 + Math.random() * (r.canvas.width - 300);
  const y = 330 + Math.random() * 60;
  r.targets.push({
    x, y,
    vx: (Math.random() < 0.5 ? -1 : 1) * (25 + Math.random() * 55),
    hp: 100, age: 0, dead: false,
  });
};

StrikeArenaGame.prototype._rangeReload = function () {
  const r = this._range;
  if (!r || r.reload > 0 || r.ammo >= r.w.magSize) return;
  r.reload = Math.max(0.6, r.w.reloadTime || 1.4);
};

StrikeArenaGame.prototype._rangeShoot = function () {
  const r = this._range;
  if (!r || !r.active || r.finished) return;
  if (r.cooldown > 0 || r.reload > 0) return;
  if (r.ammo <= 0) { this._rangeReload(); return; }
  r.ammo--;
  r.shots++;
  r.cooldown = r.w.fireRate || 0.1;
  r.flash = 1;
  r.shake = 1;
  this.audio.playGunshot(r.w.sound || 'rifle_t');

  // Zone touchée : tête (cercle) puis corps
  const mx = r.mouse.x;
  const my = r.mouse.y;
  let hit = null;
  let head = false;
  for (const t of r.targets) {
    if (t.dead) continue;
    const headD = Math.hypot(mx - t.x, my - (t.y - 96));
    if (headD < 22) { hit = t; head = true; break; }
    if (mx > t.x - 34 && mx < t.x + 34 && my > t.y - 78 && my < t.y) { hit = t; break; }
  }
  if (hit) {
    r.hits++;
    hit.hp -= head ? 200 : (r.w.damage || 30);
    const gained = head ? 25 : 10;
    r.score += gained;
    if (head) r.headshots++;
    r.texts.push({ x: mx, y: my, age: 0, label: `+${gained}${head ? ' TÊTE' : ''}`, color: head ? '#f2c14e' : '#c3d94e' });
    if (hit.hp <= 0) {
      hit.dead = true;
      r.score += 15;
      r.texts.push({ x: hit.x, y: hit.y - 120, age: 0, label: '+15', color: '#7ee787' });
      this._spawnRangeTarget();
    }
  } else {
    r.texts.push({ x: mx, y: my, age: 0, label: 'RATÉ', color: '#8f9a93' });
  }
  if (r.ammo <= 0) this._rangeReload();
};

StrikeArenaGame.prototype._updateRange = function () {
  const r = this._range;
  if (!r || !r.active) return;
  const now = performance.now();
  const dt = Math.min(0.05, (now - r.last) / 1000);
  r.last = now;

  if (!r.finished) r.time -= dt;
  r.cooldown = Math.max(0, r.cooldown - dt);
  r.shake = Math.max(0, r.shake - dt * 7);
  r.flash = Math.max(0, r.flash - dt * 12);
  if (r.reload > 0) {
    r.reload -= dt;
    if (r.reload <= 0) r.ammo = r.w.magSize || 999;
  }
  for (const t of r.targets) {
    t.age += dt;
    t.x += t.vx * dt;
    if (t.x < 90 || t.x > r.canvas.width - 90) t.vx *= -1;
    if (t.age > 8) t.dead = true;
  }
  r.targets = r.targets.filter((t) => !t.dead);
  if (r.targets.length < 2) this._spawnRangeTarget();
  for (const tx of r.texts) { tx.age += dt; tx.y -= dt * 46; }
  r.texts = r.texts.filter((tx) => tx.age < 1);

  this._drawRange();
  $('wz-range-time').textContent = Math.max(0, Math.ceil(r.time));
  $('wz-range-score').textContent = r.score;
  $('wz-range-ammo').textContent = r.reload > 0 ? 'RECHARGE…' : r.ammo;

  if (r.time <= 0 && !r.finished) {
    r.finished = true;
    const reward = Math.min(200, Math.round(r.score / 4));
    this.profile.addCoins(reward);
    this.profile.addXp(Math.round(reward / 2));
    this._refreshLobbyHeader();
    $('wz-range-hint').textContent = `Session terminée : ${r.score} pts, ${r.hits}/${r.shots} tirs au but, ${r.headshots} tête(s) — +${reward} crédits`;
  }
  requestAnimationFrame(() => this._updateRange());
};

StrikeArenaGame.prototype._drawRange = function () {
  const r = this._range;
  if (!r) return;
  const { ctx, canvas } = r;
  const W = canvas.width;
  const H = canvas.height;
  const shakeX = (Math.random() - 0.5) * r.shake * 10;
  const shakeY = (Math.random() - 0.5) * r.shake * 10;

  ctx.save();
  ctx.clearRect(0, 0, W, H);
  ctx.translate(shakeX, shakeY);

  // Fond du stand
  const bg = ctx.createLinearGradient(0, 0, 0, H);
  bg.addColorStop(0, '#151a18');
  bg.addColorStop(0.55, '#0f1311');
  bg.addColorStop(1, '#090b0a');
  ctx.fillStyle = bg;
  ctx.fillRect(-20, -20, W + 40, H + 40);

  // Mur du fond + structure
  ctx.fillStyle = '#1b211e';
  ctx.fillRect(0, 120, W, 240);
  ctx.strokeStyle = 'rgba(195,217,78,0.12)';
  ctx.lineWidth = 2;
  for (let x = 40; x < W; x += 80) {
    ctx.beginPath();
    ctx.moveTo(x, 120);
    ctx.lineTo(x, 360);
    ctx.stroke();
  }
  // Sol
  const floor = ctx.createLinearGradient(0, 360, 0, H);
  floor.addColorStop(0, '#20261f');
  floor.addColorStop(1, '#0b0d0b');
  ctx.fillStyle = floor;
  ctx.fillRect(0, 360, W, H - 360);
  ctx.strokeStyle = 'rgba(255,255,255,0.06)';
  for (let i = 0; i < 8; i++) {
    ctx.beginPath();
    ctx.moveTo(W / 2 + (i - 4) * 30, 360);
    ctx.lineTo(W / 2 + (i - 4) * 130, H);
    ctx.stroke();
  }

  // Cibles
  for (const t of r.targets) {
    ctx.save();
    ctx.translate(t.x, t.y);
    ctx.fillStyle = 'rgba(0,0,0,0.45)';
    ctx.beginPath();
    ctx.ellipse(0, 6, 46, 10, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = t.hp < 100 ? '#b8ae8e' : '#cfc6a8';
    ctx.fillRect(-16, -52, 13, 52);
    ctx.fillRect(3, -52, 13, 52);
    ctx.beginPath();
    ctx.moveTo(-32, -52);
    ctx.lineTo(32, -52);
    ctx.lineTo(24, -88);
    ctx.lineTo(-24, -88);
    ctx.closePath();
    ctx.fill();
    ctx.beginPath();
    ctx.arc(0, -96, 20, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = 'rgba(190,64,48,0.85)';
    ctx.beginPath();
    ctx.arc(0, -70, 8, 0, Math.PI * 2);
    ctx.fill();
    ctx.restore();
  }

  // Flash de bouche en bas
  if (r.flash > 0.01) {
    const grd = ctx.createRadialGradient(W / 2, H - 30, 4, W / 2, H - 30, 120 * r.flash);
    grd.addColorStop(0, `rgba(255,246,200,${0.9 * r.flash})`);
    grd.addColorStop(0.4, `rgba(255,180,60,${0.5 * r.flash})`);
    grd.addColorStop(1, 'rgba(255,120,20,0)');
    ctx.fillStyle = grd;
    ctx.fillRect(W / 2 - 140, H - 150, 280, 160);
  }

  // Réticule
  const { x, y } = r.mouse;
  ctx.strokeStyle = 'rgba(236,255,180,0.9)';
  ctx.lineWidth = 1.6;
  ctx.beginPath();
  ctx.moveTo(x - 16, y); ctx.lineTo(x - 6, y);
  ctx.moveTo(x + 6, y); ctx.lineTo(x + 16, y);
  ctx.moveTo(x, y - 16); ctx.lineTo(x, y - 6);
  ctx.moveTo(x, y + 6); ctx.lineTo(x, y + 16);
  ctx.stroke();
  ctx.fillStyle = 'rgba(236,255,180,0.9)';
  ctx.fillRect(x - 1, y - 1, 2, 2);

  // Textes flottants
  for (const tx of r.texts) {
    ctx.globalAlpha = Math.max(0, 1 - tx.age);
    ctx.fillStyle = tx.color;
    ctx.font = 'bold 15px Segoe UI, sans-serif';
    ctx.fillText(tx.label, tx.x + 10, tx.y);
    ctx.globalAlpha = 1;
  }

  ctx.restore();

  if (r.finished) {
    ctx.fillStyle = 'rgba(5,7,6,0.72)';
    ctx.fillRect(0, 0, W, H);
    ctx.textAlign = 'center';
    ctx.fillStyle = '#c3d94e';
    ctx.font = 'italic 900 40px Segoe UI, sans-serif';
    ctx.fillText('SESSION TERMINÉE', W / 2, H / 2 - 30);
    ctx.fillStyle = '#e8ece7';
    ctx.font = 'bold 20px Segoe UI, sans-serif';
    ctx.fillText(`${r.score} points • ${r.hits}/${r.shots} tirs au but • ${r.headshots} tête(s)`, W / 2, H / 2 + 14);
    ctx.fillStyle = '#8f9a93';
    ctx.font = '14px Segoe UI, sans-serif';
    ctx.fillText('Fermez pour revenir à l’armurerie', W / 2, H / 2 + 48);
    ctx.textAlign = 'left';
  }
};

StrikeArenaGame.prototype._closeRange = function () {
  if (this._range) this._range.active = false;
  this._range = null;
  const canvas = $('wz-range-canvas');
  if (canvas) { canvas.onmousedown = null; canvas.onmousemove = null; }
  if (this._rangeKeyHandler) {
    window.removeEventListener('keydown', this._rangeKeyHandler);
    this._rangeKeyHandler = null;
  }
  $('wz-range-overlay')?.classList.add('hidden');
  $('wz-range-hint').textContent = 'Clic gauche : tirer • R : recharger • Échap : quitter';
};
