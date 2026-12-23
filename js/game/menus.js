// Menus et interface de navigation (pause, achat, difficulté, mode)
import { StrikeArenaGame } from './StrikeArenaGame.js';
import { $ } from '../ui/dom.js';
import { ASSETS_CREDITS } from '../core/assets.js';
import { GP } from '../core/gamepad.js';
import { UTILITY_ITEMS, WEAPONS } from '../core/config.js';
import { t } from '../core/i18n.js';

// Markup des menus injecté au chargement : index.html ne garde que l'essentiel.
const MENUS_MARKUP = `
  <!-- Menu Pause -->
  <div id="pause-menu" class="overlay hidden">
    <div class="pause-card">
      <h2>PAUSE</h2>
      <p class="pause-hint">Cliquez sur Reprendre pour verrouiller la souris</p>
      <div class="audio-controls pause-audio">
        <label class="vol-row"><span>Volume SFX</span><input id="pause-sfx-volume" type="range" min="0" max="1"
            step="0.05" value="0.75" /></label>
        <label class="vol-row"><span>Volume Musique</span><input id="pause-music-volume" type="range" min="0" max="1"
            step="0.05" value="0.32" /></label>
        <label class="vol-row"><span>Sensi. manette</span><input id="pause-gp-sens" type="range" min="0.5" max="4.5"
            step="0.1" value="2.2" /></label>
        <label class="vol-row check-row"><span>Aide à la visée (manette)</span><input id="pause-gp-aim-assist"
            type="checkbox" checked /></label>
        <label class="vol-row check-row"><span>Annonceur vocal</span><input id="pause-voice-enabled"
            type="checkbox" checked /></label>
        <label class="vol-row"><span>Langue</span><select id="pause-lang" class="wz-select"><option value="en">English</option><option value="fr">Français</option></select></label>
      </div>
      <div class="pause-actions">
        <button id="btn-resume" class="btn-primary">REPRENDRE</button>
        <button id="btn-restart" class="btn-secondary">Nouvelle partie</button>
        <button id="btn-to-menu" class="btn-secondary">Menu principal</button>
      </div>
    </div>
  </div>

  <!-- Menu d'achat (touche B) -->
  <div id="buy-menu" class="overlay hidden">
    <div class="buy-card">
      <div class="buy-header">
        <div>
          <h2>MENU D’ACHAT</h2>
          <div id="buy-phase-note" class="buy-note">Achetez votre équipement avant la fin du temps de préparation</div>
        </div>
        <div class="buy-wallet">
          <span class="wallet-label">SOLDE</span>
          <span id="buy-money" class="wallet-val">$800</span>
        </div>
      </div>

      <div class="buy-grid">
        <div class="buy-col">
          <h3>ARMES PRINCIPALES</h3>
          <div id="buy-primary-list" class="buy-list"></div>
        </div>
        <div class="buy-col">
          <h3>PISTOLETS</h3>
          <div id="buy-pistol-list" class="buy-list"></div>
        </div>
        <div class="buy-col">
          <h3>ÉQUIPEMENT &amp; GRENADES</h3>
          <div id="buy-util-list" class="buy-list"></div>
        </div>
      </div>

      <div class="buy-footer">
        <span class="buy-tip">Clavier : <b>B</b> / <b>Échap</b> • Manette : <b>D-Pad</b> choisir, <b>A</b> acheter, <b>B
            / Y</b> fermer</span>
        <button id="btn-close-buy" class="btn-secondary small">Fermer</button>
      </div>
    </div>
  </div>

  <!-- Modale Crédits / Licences -->
  <div id="credits-modal" class="overlay hidden">
    <div class="buy-card credits-card">
      <div class="buy-header">
        <div>
          <h2>CRÉDITS &amp; ASSETS LIBRES DE DROIT</h2>
          <div class="buy-note">Toutes les textures, effets sonores et musiques proviennent de sources CC0 / Domaine
            Public</div>
        </div>
        <button id="btn-close-credits" class="btn-secondary small">Fermer</button>
      </div>
      <div id="credits-content" class="credits-content"></div>
    </div>
  </div>
`;
document.body.insertAdjacentHTML('beforeend', MENUS_MARKUP);

StrikeArenaGame.prototype._bindUI = function () {
    // Difficulté
    for (const btn of document.querySelectorAll('#diff-group .seg-btn')) {
      btn.addEventListener('click', () => this._setDifficulty(btn.dataset.diff));
    }

    // Mode de jeu
    for (const btn of document.querySelectorAll('#mode-group .seg-btn')) {
      btn.addEventListener('click', () => this._selectMode(btn.dataset.mode));
    }
    this._selectMode(this.mode);

    // Volumes
    const syncSfx = (val) => {
      this.audio.setSfxVolume(parseFloat(val));
      $('sfx-volume').value = val;
      $('pause-sfx-volume').value = val;
    };
    const syncMusic = (val) => {
      this.audio.setMusicVolume(parseFloat(val));
      $('music-volume').value = val;
      $('pause-music-volume').value = val;
    };
    $('sfx-volume').addEventListener('input', (e) => syncSfx(e.target.value));
    $('pause-sfx-volume').addEventListener('input', (e) => syncSfx(e.target.value));
    $('music-volume').addEventListener('input', (e) => syncMusic(e.target.value));
    $('pause-music-volume').addEventListener('input', (e) => syncMusic(e.target.value));

    const syncGpSens = (val) => {
      this.gpSens = parseFloat(val);
      $('gp-sens').value = val;
      $('pause-gp-sens').value = val;
    };
    const syncGpAssist = (checked) => {
      this.gpAimAssist = !!checked;
      $('gp-aim-assist').checked = this.gpAimAssist;
      $('pause-gp-aim-assist').checked = this.gpAimAssist;
    };
    $('gp-sens').addEventListener('input', (e) => syncGpSens(e.target.value));
    $('pause-gp-sens').addEventListener('input', (e) => syncGpSens(e.target.value));
    $('gp-aim-assist').addEventListener('change', (e) => syncGpAssist(e.target.checked));
    $('pause-gp-aim-assist').addEventListener('change', (e) => syncGpAssist(e.target.checked));

    const syncVoice = (checked) => {
      this.announcer.enabled = !!checked;
      $('voice-enabled').checked = this.announcer.enabled;
      $('pause-voice-enabled').checked = this.announcer.enabled;
      if (!this.announcer.enabled) this.announcer.stop();
    };
    $('voice-enabled').addEventListener('change', (e) => syncVoice(e.target.checked));
    $('pause-voice-enabled').addEventListener('change', (e) => syncVoice(e.target.checked));

    // Boutons menus
    $('btn-start').addEventListener('click', () => {
      this.audio.ensureContext();
      this.audio.setMusicMode('menu');
      $('splash-screen').classList.add('hidden');
      $('main-menu').classList.remove('hidden');
      this.screen = 'menu';
    });
    $('btn-play').addEventListener('click', () => {
      this.audio.ensureContext();
      this.audio.setMusicMode('game');
      this.startNewMatch();
    });
    $('btn-credits').addEventListener('click', () => $('credits-modal').classList.remove('hidden'));
    $('btn-close-credits').addEventListener('click', () => $('credits-modal').classList.add('hidden'));

    $('btn-resume').addEventListener('click', () => this._resumePlay());
    $('btn-restart').addEventListener('click', () => this.startNewMatch());
    $('btn-to-menu').addEventListener('click', () => this._returnToMenu());
    $('btn-rematch').addEventListener('click', () => this.startNewMatch());
    $('btn-end-menu').addEventListener('click', () => this._returnToMenu());
    $('btn-close-buy').addEventListener('click', () => this._closeBuyMenu());

    // Contrôles clavier
    window.addEventListener('keydown', (e) => this._onKeyDown(e));
    window.addEventListener('keyup', (e) => {
      this.keys.delete(e.code);
      if (e.code === 'Tab') $('scoreboard-overlay').classList.add('hidden');
    });

    // Contrôles souris
    window.addEventListener('mousemove', (e) => this._onMouseMove(e));
    window.addEventListener('mousedown', (e) => this._onMouseDown(e));
    window.addEventListener('mouseup', (e) => {
      if (e.button === 0) this.mouseDown = false;
      if (e.button === 2) this.aimHeld = false;
    });
    window.addEventListener('blur', () => {
      this.mouseDown = false;
      this.aimHeld = false;
    });
    window.addEventListener('wheel', (e) => {
      if (this._mouseDisabled()) return;
      if (this.screen !== 'playing' || !this.player.alive) return;
      this._cycleWeapon(e.deltaY > 0 ? 1 : -1);
    });
    window.addEventListener('contextmenu', (e) => e.preventDefault());

    // Pointer lock
    document.addEventListener('pointerlockchange', () => {
      this.pointerLocked = document.pointerLockElement === this.renderer.domElement;
      if (!this.pointerLocked && this.screen === 'playing') {
        this._openPause();
      }
    });

    // Caserne (boutique, profil, armurerie…)
    this._initLobby();
  };

StrikeArenaGame.prototype._renderCredits = function () {
    const html = `
      <h4>Modèles 3D (Personnages &amp; Armes)</h4>
      <ul>${(ASSETS_CREDITS.models || []).map((x) => `<li><b>${x.name}</b> — ${x.source} <i>[${x.license}]</i></li>`).join('')}</ul>
      <h4>Textures 3D (Environnement)</h4>
      <ul>${ASSETS_CREDITS.textures.map((x) => `<li><b>${x.name}</b> — ${x.source} <i>[${x.license}]</i></li>`).join('')}</ul>
      <h4>Effets Sonores (SFX)</h4>
      <ul>${ASSETS_CREDITS.sfx.map((x) => `<li><b>${x.name}</b> — ${x.source} <i>[${x.license}]</i></li>`).join('')}</ul>
      <h4>Musiques</h4>
      <ul>${ASSETS_CREDITS.music.map((x) => `<li><b>${x.name}</b> — ${x.source} <i>[${x.license}]</i></li>`).join('')}</ul>
      <h4>Moteur 3D</h4>
      <ul>${ASSETS_CREDITS.engine.map((x) => `<li><b>${x.name}</b> — ${x.source} <i>[${x.license}]</i></li>`).join('')}</ul>
    `;
    $('credits-content').innerHTML = html;
  };

StrikeArenaGame.prototype._setDifficulty = function (diff) {
    if (!['easy', 'normal', 'hard'].includes(diff)) return;
    this.difficulty = diff;
    document.querySelectorAll('#diff-group .seg-btn').forEach((b) => {
      b.classList.toggle('active', b.dataset.diff === diff);
    });
  };

StrikeArenaGame.prototype._selectMode = function (mode) {
    this.mode = mode === 'duo' ? 'duo' : 'br';
    document.querySelectorAll('#mode-group .seg-btn').forEach((b) => {
      b.classList.toggle('active', b.dataset.mode === this.mode);
    });
    const desc = $('mode-desc');
    if (desc) {
      desc.textContent = this.mode === 'br' ? t('mode.br.desc') : t('mode.duo.desc');
    }
  };

StrikeArenaGame.prototype._onGamepadStatus = function (connected, name) {
    const badge = $('gp-status-badge');
    const hudBadge = $('gp-hud-badge');
    if (connected) {
      badge.textContent = `🎮 Manette connectée : ${name}`;
      badge.classList.add('connected');
      hudBadge.textContent = '🎮 Manette active';
      hudBadge.classList.remove('hidden');
    } else {
      badge.textContent = '🎮 Aucune manette détectée (appuyez sur un bouton)';
      badge.classList.remove('connected');
      hudBadge.classList.add('hidden');
    }
  };

StrikeArenaGame.prototype._returnToMenu = function () {
    this._exitLock();
    this._hideGasZone();
    this.screen = 'menu';
    this.aimHeld = false;
    this.mouseDown = false;
    this.audio.setMusicMode('menu');
    this._clearPlaneRide();
    this._clearBots();
    this._clearTempFX();
    this._clearLoot();
    this.allActors = [this.player];
    this.spectateBot = null;
    this.killCamMode = false;
    this.killCamTimer = 0;
    this._disposeKillCamCorpse();
    if (this.playerShadow) this.playerShadow.visible = false;
    this.bombState.mesh.visible = false;
    $('hud').classList.add('hidden');
    $('action-prompt').classList.add('hidden');
    $('scoreboard-overlay').classList.add('hidden');
    $('round-banner').classList.add('hidden');
    $('crosshair').classList.add('hidden');
    $('scope-overlay').classList.add('hidden');
    $('pause-menu').classList.add('hidden');
    $('buy-menu').classList.add('hidden');
    $('match-end').classList.add('hidden');
    $('main-menu').classList.remove('hidden');
    this.viewModel.setVisible(false);
    // Rafraîchit la caserne (crédits, statistiques…) au retour au menu
    if (this.profile) this._showLobbyTab(this._lobbyTab || 'play');
  };

StrikeArenaGame.prototype._openPause = function () {
    if (this.screen !== 'playing') return;
    this.screen = 'paused';
    this.mouseDown = false;
    this.aimHeld = false;
    this.player.ads = false;
    this._exitLock();
    $('pause-menu').classList.remove('hidden');
    $('crosshair').classList.add('hidden');
    $('scope-overlay').classList.add('hidden');
  };

StrikeArenaGame.prototype._resumePlay = function (fromGamepad = false) {
    $('pause-menu').classList.add('hidden');
    $('buy-menu').classList.add('hidden');
    this.screen = 'playing';
    $('crosshair').classList.toggle('hidden', this.player.scoped || !!this.player.dropState);
    if (!fromGamepad) {
      this.lastStartedWithGamepad = false;
      this._requestLock();
    }
  };

StrikeArenaGame.prototype._openBuyMenu = function (fromGamepad = false) {
    if (!this.player.alive || this.screen !== 'playing') return;
    if (this._isBRMode()) {
      this._showBanner('ACHAT INDISPONIBLE', 'Mode Battle Royale : équipement fourni au départ', 1.8);
      return;
    }
    const spawnZone = this.player.team === 'CT' ? 'Spawn CT' : 'Spawn T';
    if (this.phase !== 'buy' || this.map.getZoneName(this.player.pos) !== spawnZone) {
      this._showBanner('ACHAT IMPOSSIBLE', 'Achetez pendant la phase de préparation, dans votre spawn', 1.8);
      return;
    }
    this.screen = 'buy';
    this.mouseDown = false;
    this.aimHeld = false;
    this.player.ads = false;
    this.gpBuyIndex = 0;
    this._exitLock();
    this._renderBuyMenu();
    if (fromGamepad || this.gamepad.isRecentlyActive()) {
      this._updateBuyFocus();
    }
    $('buy-menu').classList.remove('hidden');
    $('crosshair').classList.add('hidden');
  };

StrikeArenaGame.prototype._closeBuyMenu = function (fromGamepad = false) {
    if (this.screen !== 'buy') return;
    $('buy-menu').classList.add('hidden');
    this.screen = 'playing';
    $('crosshair').classList.toggle('hidden', this.player.scoped);
    if (!fromGamepad) this._requestLock();
  };

StrikeArenaGame.prototype._updateBuyFocus = function () {
    const items = Array.from(document.querySelectorAll('#buy-menu .buy-item'));
    if (!items.length) return;
    this.gpBuyIndex = Math.max(0, Math.min(items.length - 1, this.gpBuyIndex));
    items.forEach((el, idx) => el.classList.toggle('gp-focus', idx === this.gpBuyIndex));
  };

StrikeArenaGame.prototype._renderBuyMenu = function () {
    $('buy-money').textContent = `$${this.player.money}`;
    const makeBtn = (title, price, desc, owned, canBuy, onClick) => {
      const btn = document.createElement('button');
      btn.className = `buy-item${owned ? ' owned' : ''}${!canBuy && !owned ? ' disabled' : ''}`;
      btn.innerHTML = `<div class="bi-top"><span>${title}</span><span class="bi-price">${owned ? 'POSSÉDÉ' : `$${price}`}</span></div><div class="bi-desc">${desc}</div>`;
      if (!owned && canBuy) {
        btn.addEventListener('click', () => {
          onClick();
          this.audio.playBuy();
          this._renderBuyMenu();
          this._updateHUD();
        });
      }
      return btn;
    };

    const primaries = $('buy-primary-list');
    primaries.innerHTML = '';
    for (const id of ['uzi', 'mp5', 'shotgun', 'ak47', 'awp']) {
      const w = WEAPONS[id];
      if (!w.teams.includes(this.player.team)) continue;
      const owned = this.player.primaryId === id;
      const desc = `Dégâts ${w.damage} • Chargeur ${w.magSize}/${w.reserveAmmo}${w.hasScope ? ' • Lunette' : ''}`;
      primaries.appendChild(
        makeBtn(w.name, w.price, desc, owned, this.player.money >= w.price, () => {
          this.player.money -= w.price;
          this.player.primaryId = id;
          this.player.ammo[id] = { mag: w.magSize, res: w.reserveAmmo };
          this._equipWeapon(id);
        })
      );
    }

    const pistols = $('buy-pistol-list');
    pistols.innerHTML = '';
    for (const id of ['usp', 'glock', 'deagle']) {
      const w = WEAPONS[id];
      const owned = this.player.pistolId === id;
      const desc = `Dégâts ${w.damage} • Chargeur ${w.magSize}/${w.reserveAmmo}`;
      pistols.appendChild(
        makeBtn(w.name, w.price, desc, owned, this.player.money >= w.price, () => {
          this.player.money -= w.price;
          this.player.pistolId = id;
          this.player.ammo[id] = { mag: w.magSize, res: w.reserveAmmo };
          this._equipWeapon(id);
        })
      );
    }

    const utils = $('buy-util-list');
    utils.innerHTML = '';
    const armor = UTILITY_ITEMS.armor;
    const armorOwned = this.player.armor >= 100 && this.player.hasHelmet;
    utils.appendChild(
      makeBtn(armor.name, armor.price, armor.desc, armorOwned, this.player.money >= armor.price, () => {
        this.player.money -= armor.price;
        this.player.armor = 100;
        this.player.hasHelmet = true;
      })
    );
    const he = UTILITY_ITEMS.he;
    utils.appendChild(
      makeBtn(he.name, he.price, `${he.desc} (Stock: ${this.player.heCount}/1)`, this.player.heCount >= 1, this.player.money >= he.price, () => {
        this.player.money -= he.price;
        this.player.heCount = 1;
      })
    );
    const fl = UTILITY_ITEMS.flash;
    utils.appendChild(
      makeBtn(fl.name, fl.price, `${fl.desc} (Stock: ${this.player.flashCount}/2)`, this.player.flashCount >= 2, this.player.money >= fl.price, () => {
        this.player.money -= fl.price;
        this.player.flashCount = Math.min(2, this.player.flashCount + 1);
      })
    );
    if (utils.children.length > 0 && this.gamepad.isRecentlyActive()) {
      this._updateBuyFocus();
    }
  };

StrikeArenaGame.prototype._handleGamepadMenus = function (dt) {
    if (!this.gamepad.connected) return;
    if (this.gpNavCooldown > 0) this.gpNavCooldown -= dt;

    if (this.screen === 'menu') {
      const diffs = ['easy', 'normal', 'hard'];
      const curIdx = Math.max(0, diffs.indexOf(this.difficulty));
      if (this.gamepad.pressed(GP.DPAD_LEFT)) {
        this._setDifficulty(diffs[(curIdx + diffs.length - 1) % diffs.length]);
      } else if (this.gamepad.pressed(GP.DPAD_RIGHT)) {
        this._setDifficulty(diffs[(curIdx + 1) % diffs.length]);
      }
      if (this.gamepad.pressed(GP.DPAD_UP) || this.gamepad.pressed(GP.DPAD_DOWN)) {
        this._selectMode(this.mode === 'br' ? 'duo' : 'br');
      }
      if (this.gamepad.pressed(GP.START) || this.gamepad.pressed(GP.A)) {
        this.startNewMatch(true);
      }
    } else if (this.screen === 'paused') {
      if (this.gamepad.pressed(GP.START) || this.gamepad.pressed(GP.A) || this.gamepad.pressed(GP.B)) {
        this._resumePlay(true);
      }
    } else if (this.screen === 'end') {
      if (this.gamepad.pressed(GP.START) || this.gamepad.pressed(GP.A)) {
        this.startNewMatch(true);
      } else if (this.gamepad.pressed(GP.B)) {
        this._returnToMenu();
      }
    } else if (this.screen === 'buy') {
      if (this.gamepad.pressed(GP.B) || this.gamepad.pressed(GP.Y) || this.gamepad.pressed(GP.START)) {
        this._closeBuyMenu(true);
        return;
      }
      const items = Array.from(document.querySelectorAll('#buy-menu .buy-item'));
      if (!items.length) return;
      let move = 0;
      if (this.gamepad.pressed(GP.DPAD_DOWN) || this.gamepad.pressed(GP.DPAD_RIGHT)) move = 1;
      else if (this.gamepad.pressed(GP.DPAD_UP) || this.gamepad.pressed(GP.DPAD_LEFT)) move = -1;
      else if (this.gpNavCooldown <= 0 && this.gamepad.move.mag > 0.55) {
        move = this.gamepad.move.y > 0.4 || this.gamepad.move.x > 0.4 ? 1 : -1;
        this.gpNavCooldown = 0.22;
      }
      if (move !== 0) {
        this.gpBuyIndex = (this.gpBuyIndex + move + items.length) % items.length;
        this._updateBuyFocus();
      }
      if (this.gamepad.pressed(GP.A)) {
        const el = items[this.gpBuyIndex];
        if (el && !el.classList.contains('disabled') && !el.classList.contains('owned')) {
          el.click();
          this.gamepad.rumble(55, 0.2, 0.35);
          this._updateBuyFocus();
        }
      }
    }
  };
