import * as THREE from 'three';
import {
  TEAMS,
  GAME_CONFIG,
  WEAPONS,
  UTILITY_ITEMS,
  BOT_NAMES,
} from './config.js';
import { loadAllAssets, ASSETS_CREDITS } from './assets.js';
import { AudioEngine } from './audio.js';
import { TacticalMap } from './map.js';
import { WeaponViewModel } from './weapons.js';
import { BotAgent } from './bots.js';
import { GamepadManager, GP } from './gamepad.js';

const $ = (id) => document.getElementById(id);

class StrikeArenaGame {
  // Helpers
  getEnemies(team, caller) {
    if (this.phase === 'post') return [];

    // In Battle Royale (FFA), everyone except the caller is an enemy
    if (this.player.team === 'BR') {
      return this.allActors.filter(a => a.alive && a.id !== caller?.id);
    }

    return this.allActors.filter((a) => a.team !== team && a.alive);
  }

  constructor() {
    this.container = $('game-container');
    this.audio = new AudioEngine();
    this.raycaster = new THREE.Raycaster();

    // État global
    this.screen = 'loading'; // loading | menu | playing | paused | buy | end
    this.difficulty = 'easy';
    this.mode = 'br'; // 'br' (Battle Royale FFA) | '4v4' (Tactique C4)

    // Match
    this.score = { CT: 0, T: 0 };
    this.lossStreak = { CT: 0, T: 0 };
    this.roundNumber = 1;
    this.phase = 'buy'; // buy | live | post
    this.phaseTimer = GAME_CONFIG.buyTime;
    this.roundSiteTarget = 'A';

    // Bombe C4
    this.bombState = {
      planted: false,
      defused: false,
      exploded: false,
      dropped: false,
      siteId: null,
      pos: new THREE.Vector3(),
      timer: GAME_CONFIG.bombTimer,
      beepAcc: 0,
      mesh: null,
      light: null,
    };

    // Entités
    this.player = this._createPlayerState();
    this.bots = [];
    this.allActors = [];
    this.tracers = [];
    this.particles = [];
    this.bulletHoles = [];
    this.grenades = [];
    this.keys = new Set();
    this.mouseDown = false;
    this.aimHeld = false;
    this.pointerLocked = false;
    this.hitmarkerTimer = 0;
    this.flashIntensity = 0;
    this.damageVignette = 0;
    this.bannerTimer = 0;
    this.stepDist = 0;
    this.spectateBot = null;
    this.killCamMode = false;

    // Butin (caisses d'armes + armes tombées)
    this.lootPickups = [];
    this.lootHitMeshes = [];
    this._lootTime = 0;
    this._lootRay = new THREE.Raycaster();

    // Manette (Web Gamepad API)
    this.gpSens = 2.2;
    this.gpAimAssist = true;
    this.gpCrouchToggle = false;
    this.gpWalkToggle = false;
    this.gpScopedByPad = false;
    this.gpBuyIndex = 0;
    this.gpNavCooldown = 0;
    this.lastStartedWithGamepad = false;
    this._lastSprintTap = -1e9;
    this.gamepad = new GamepadManager((connected, name) => this._onGamepadStatus(connected, name));

    this._initRenderer();
    this._bindUI();
    this._renderCredits();
    this._boot();
  }

  _createPlayerState() {
    return {
      id: -1,
      name: 'Vous',
      isPlayer: true,
      team: 'CT',
      alive: true,
      hp: 100,
      armor: 0,
      hasHelmet: false,
      money: GAME_CONFIG.startMoney,
      kills: 0,
      deaths: 0,
      hasBomb: false,
      pos: new THREE.Vector3(0, 0, -37),
      velY: 0,
      onGround: true,
      yaw: 0,
      pitch: 0,
      recoilPitch: 0,
      recoilYaw: 0,
      scoped: false,
      ads: false,
      crouching: false,
      walking: false, // marche tactique silencieuse (Alt / stick à mi-course)
      sprinting: false,
      tacticalSprint: false,
      tacSprintActive: false,
      tacSprintStamina: GAME_CONFIG.tacSprintDuration,
      tacSprintSource: null,
      primaryId: null,
      pistolId: 'usp',
      activeId: 'usp',
      lastId: 'knife',
      heCount: 0,
      flashCount: 0,
      ammo: {
        usp: { mag: WEAPONS.usp.magSize, res: WEAPONS.usp.reserveAmmo },
      },
      fireCooldown: 0,
      reloadTimer: 0,
      plantProgress: 0,
      defuseProgress: 0,
      spreadExtra: 0,
      timeSinceDamage: 0,
    };
  }

  _initRenderer() {
    this.scene = new THREE.Scene();
    this.camera = new THREE.PerspectiveCamera(72, window.innerWidth / window.innerHeight, 0.08, 800);
    this.scene.add(this.camera);

    this.renderer = new THREE.WebGLRenderer({ antialias: false, powerPreference: 'high-performance', stencil: false });
    this.renderer.setSize(window.innerWidth, window.innerHeight);
    this._maxPixelRatio = Math.min(window.devicePixelRatio || 1, 1);
    this._pixelRatio = this._maxPixelRatio;
    this._perfTime = 0;
    this._perfFrames = 0;
    this.renderer.setPixelRatio(this._pixelRatio);
    this.renderer.shadowMap.enabled = true;
    this.renderer.shadowMap.type = THREE.PCFShadowMap;
    this.renderer.shadowMap.autoUpdate = false;
    this.renderer.shadowMap.needsUpdate = true;
    this.renderer.toneMapping = THREE.ACESFilmicToneMapping;
    this.renderer.toneMappingExposure = 1.05;
    this._hudTimer = 0;
    this._radarTimer = 0;
    this.container.appendChild(this.renderer.domElement);

    this.viewModel = new WeaponViewModel(this.camera);

    // Bombe 3D au sol / plantée
    const bombGroup = new THREE.Group();
    const box = new THREE.Mesh(
      new THREE.BoxGeometry(0.36, 0.14, 0.24),
      new THREE.MeshStandardMaterial({ color: 0x3f4739, roughness: 0.7 })
    );
    box.position.y = 0.07;
    bombGroup.add(box);
    const led = new THREE.Mesh(
      new THREE.SphereGeometry(0.035, 8, 8),
      new THREE.MeshBasicMaterial({ color: 0xff2222 })
    );
    led.position.set(0.08, 0.16, 0.03);
    bombGroup.add(led);
    bombGroup.visible = false;
    this.scene.add(bombGroup);
    this.bombState.mesh = bombGroup;
    this.bombState.led = led;

    window.addEventListener('resize', () => {
      this.camera.aspect = window.innerWidth / window.innerHeight;
      this.camera.updateProjectionMatrix();
      this.renderer.setSize(window.innerWidth, window.innerHeight);
    });

    this.radarCtx = $('radar-canvas').getContext('2d');
  }

  async _boot() {
    const bar = $('loading-bar-fill');
    const status = $('loading-status');

    const assets = await loadAllAssets((p, msg) => {
      bar.style.width = `${Math.round(p * 60)}%`;
      status.textContent = msg;
    });

    this.textures = assets.textures;
    this.models = assets.models;
    this.modelAnimations = assets.modelAnimations;

    this.viewModel.applyLoadedModels(this.models);

    this.map = new TacticalMap(this.scene, this.textures, this.models);

    // Caméra de menu panoramique
    this.camera.position.set(22, 16, 20);
    this.camera.lookAt(0, 1.5, -14);

    // Préchargement audio sans bloquer si navigateur suspend AudioContext
    const audioPromise = this.audio.preload((p, msg) => {
      bar.style.width = `${60 + Math.round(p * 40)}%`;
      status.textContent = msg;
    });
    await Promise.race([audioPromise, new Promise((r) => setTimeout(r, 3200))]);

    bar.style.width = '100%';
    status.textContent = 'Prêt !';
    await new Promise((r) => setTimeout(r, 220));

    $('loading-screen').classList.add('hidden');
    $('splash-screen').classList.remove('hidden');
    this.screen = 'splash';

    this.lastTime = performance.now();
    requestAnimationFrame((t) => this._loop(t));
  }

  _bindUI() {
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
  }

  _renderCredits() {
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
  }

  _setDifficulty(diff) {
    if (!['easy', 'normal', 'hard'].includes(diff)) return;
    this.difficulty = diff;
    document.querySelectorAll('#diff-group .seg-btn').forEach((b) => {
      b.classList.toggle('active', b.dataset.diff === diff);
    });
  }

  _selectMode(mode) {
    this.mode = mode === '4v4' ? '4v4' : 'br';
    document.querySelectorAll('#mode-group .seg-btn').forEach((b) => {
      b.classList.toggle('active', b.dataset.mode === this.mode);
    });
    const desc = $('mode-desc');
    if (desc) {
      desc.textContent = this.mode === 'br'
        ? 'Battle Royale : 8 combattants en free-for-all sur Sable II. Le dernier survivant l\'emporte. Aucun achat, pas de respawn.'
        : '4v4 : Antiterroristes (CT) contre Terroristes (T). Les T doivent poser la bombe C4 sur le site A ou B ; les CT doivent les empêcher ou désamorcer la bombe.';
    }
  }

  _onGamepadStatus(connected, name) {    const badge = $('gp-status-badge');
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
  }

  _requestLock() {
    if (this.renderer.domElement.requestPointerLock) {
      const res = this.renderer.domElement.requestPointerLock();
      if (res && typeof res.catch === 'function') res.catch(() => {});
    }
  }

  _exitLock() {
    if (document.pointerLockElement && document.exitPointerLock) {
      document.exitPointerLock();
    }
  }

  _returnToMenu() {
    this._exitLock();
    this.screen = 'menu';
    this.aimHeld = false;
    this.mouseDown = false;
    this.audio.setMusicMode('menu');
    this._clearBots();
    this._clearTempFX();
    this._clearLoot();
    this.allActors = [this.player];
    this.spectateBot = null;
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
  }

  _openPause() {
    if (this.screen !== 'playing') return;
    this.screen = 'paused';
    this.mouseDown = false;
    this.aimHeld = false;
    this.player.ads = false;
    this._exitLock();
    $('pause-menu').classList.remove('hidden');
    $('crosshair').classList.add('hidden');
    $('scope-overlay').classList.add('hidden');
  }

  _resumePlay(fromGamepad = false) {
    $('pause-menu').classList.add('hidden');
    $('buy-menu').classList.add('hidden');
    this.screen = 'playing';
    $('crosshair').classList.toggle('hidden', this.player.scoped);
    if (!fromGamepad) {
      this.lastStartedWithGamepad = false;
      this._requestLock();
    }
  }

  _openBuyMenu(fromGamepad = false) {
    if (!this.player.alive || this.screen !== 'playing') return;
    if (this.mode === 'br') {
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
  }

  _closeBuyMenu(fromGamepad = false) {
    if (this.screen !== 'buy') return;
    $('buy-menu').classList.add('hidden');
    this.screen = 'playing';
    $('crosshair').classList.toggle('hidden', this.player.scoped);
    if (!fromGamepad) this._requestLock();
  }

  _updateBuyFocus() {
    const items = Array.from(document.querySelectorAll('#buy-menu .buy-item'));
    if (!items.length) return;
    this.gpBuyIndex = Math.max(0, Math.min(items.length - 1, this.gpBuyIndex));
    items.forEach((el, idx) => el.classList.toggle('gp-focus', idx === this.gpBuyIndex));
  }

  _renderBuyMenu() {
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
    for (const id of ['mp5', 'm4a4', 'ak47', 'awp']) {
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
  }

  startNewMatch(fromGamepad = false) {
    this.lastStartedWithGamepad = fromGamepad;
    this.audio.ensureContext();
    this.audio.setMusicMode('game');

    // Nettoyage anciens bots
    this._clearBots();
    this._clearTempFX();

    this.score = { CT: 0, T: 0 };
    this.lossStreak = { CT: 0, T: 0 };
    this.roundNumber = 1;

    const isBR = this.mode === 'br';

    // Reset joueur : tout le monde démarre avec un pistolet de base (USP)
    this.player = this._createPlayerState();
    this.player.team = isBR ? 'BR' : 'CT';
    this.player.pistolId = 'usp';
    this.player.activeId = 'usp';
    this.player.ammo = { usp: { mag: WEAPONS.usp.magSize, res: WEAPONS.usp.reserveAmmo } };

    // Création des bots
    let idCounter = 1;

    if (isBR) {
      // Battle Royale : 7 bots en free-for-all (équipe 'BR')
      const names = [...BOT_NAMES.CT, ...BOT_NAMES.T].sort(() => Math.random() - 0.5);
      for (let i = 0; i < GAME_CONFIG.teamSize * 2 - 1; i++) {
        this.bots.push(
          new BotAgent(
            idCounter++,
            names[i % names.length] || `Bot_${idCounter}`,
            'BR',
            this.scene,
            this.map,
            this.difficulty,
            this.textures,
            this.models,
            this.modelAnimations
          )
        );
      }
    } else {
      // 3 coéquipiers CT (puisque le joueur est CT)
      for (let i = 0; i < GAME_CONFIG.teamSize - 1; i++) {
        const botName = BOT_NAMES.CT[i % BOT_NAMES.CT.length] || `CT_Bot_${idCounter}`;
        this.bots.push(
          new BotAgent(
            idCounter++,
            botName,
            'CT',
            this.scene,
            this.map,
            this.difficulty,
            this.textures,
            this.models,
            this.modelAnimations
          )
        );
      }

      // 4 ennemis T
      for (let i = 0; i < GAME_CONFIG.teamSize; i++) {
        const botName = BOT_NAMES.T[i % BOT_NAMES.T.length] || `T_Bot_${idCounter}`;
        this.bots.push(
          new BotAgent(
            idCounter++,
            botName,
            'T',
            this.scene,
            this.map,
            this.difficulty,
            this.textures,
            this.models,
            this.modelAnimations
          )
        );
      }
    }

    this.allActors = [this.player, ...this.bots];

    // Ajustements HUD selon le mode
    const tagCt = document.querySelector('.sb-ct .sb-tag');
    const tagT = document.querySelector('.sb-t .sb-tag');
    if (tagCt) tagCt.textContent = isBR ? 'VOUS' : 'CT';
    if (tagT) tagT.textContent = isBR ? 'BOTS' : 'T';
    const moneyBlock = document.querySelector('.money-block');
    if (moneyBlock) moneyBlock.style.display = isBR ? 'none' : '';

    $('main-menu').classList.add('hidden');
    $('pause-menu').classList.add('hidden');
    $('match-end').classList.add('hidden');
    $('buy-menu').classList.add('hidden');
    $('hud').classList.remove('hidden');
    $('crosshair').classList.remove('hidden');
    $('killfeed').innerHTML = '';

    this.viewModel.setVisible(true);
    this.screen = 'playing';
    this._startRound();
    if (!fromGamepad) this._requestLock();
  }

  _clearBots() {
    for (const b of this.bots) b.dispose();
    this.bots = [];
    this.spectateBot = null;
  }

  _clearTempFX() {
    for (const h of this.bulletHoles) {
      this.scene.remove(h);
      h.geometry?.dispose();
      h.material?.dispose();
    }
    this.bulletHoles = [];
    for (const t of this.tracers) {
      this.scene.remove(t.mesh);
      t.mesh.geometry?.dispose();
      t.mesh.material?.dispose();
    }
    this.tracers = [];
    for (const p of this.particles) {
      this.scene.remove(p.mesh);
      p.mesh.material?.dispose();
    }
    this.particles = [];
    for (const g of this.grenades) {
      this.scene.remove(g.mesh);
      g.mesh.geometry?.dispose();
      g.mesh.material?.dispose();
    }
    this.grenades = [];
  }

  // -------------------------------------------------------------------------
  // Butin : caisses d'armes (style Warzone) + armes lâchées par les ennemis
  // -------------------------------------------------------------------------

  _getLootAssets() {
    if (this._lootAssets) return this._lootAssets;
    this._lootAssets = {
      crateBodyMat: new THREE.MeshStandardMaterial({ color: 0x4d5a3b, roughness: 0.7, metalness: 0.15 }),
      crateLidMat: new THREE.MeshStandardMaterial({ color: 0x3d4830, roughness: 0.65, metalness: 0.2 }),
      crateTrimMat: new THREE.MeshStandardMaterial({ color: 0x20251a, roughness: 0.8, metalness: 0.1 }),
      crateLatchMat: new THREE.MeshStandardMaterial({ color: 0xd9b24a, roughness: 0.35, metalness: 0.6, emissive: 0x2e2308 }),
      hitMat: new THREE.MeshBasicMaterial(),
      ringGeo: new THREE.TorusGeometry(0.62, 0.032, 6, 26),
      ringGold: new THREE.MeshBasicMaterial({ color: 0xffc857, transparent: true, opacity: 0.85, side: THREE.DoubleSide, depthWrite: false }),
      ringCyan: new THREE.MeshBasicMaterial({ color: 0x6fd3ff, transparent: true, opacity: 0.85, side: THREE.DoubleSide, depthWrite: false }),
    };
    return this._lootAssets;
  }

  _spawnLootCrate(x, z, weaponId, baseY = 0) {
    const w = WEAPONS[weaponId];
    if (!w) return;
    const A = this._getLootAssets();
    const pickup = {
      type: 'crate',
      weaponId,
      mag: w.magSize,
      reserve: w.reserveAmmo,
      opened: false,
      phase: Math.random() * 6,
    };

    const g = new THREE.Group();
    g.position.set(x, baseY, z);
    const addPart = (geo, mat, px, py, pz) => {
      const m = new THREE.Mesh(geo, mat);
      m.position.set(px, py, pz);
      m.castShadow = true;
      m.receiveShadow = true;
      m.userData.lootRef = pickup;
      g.add(m);
      return m;
    };
    const body = addPart(new THREE.BoxGeometry(0.95, 0.5, 0.62), A.crateBodyMat, 0, 0.3, 0);
    const lid = addPart(new THREE.BoxGeometry(1.0, 0.14, 0.67), A.crateLidMat, 0, 0.62, 0);
    const stripL = addPart(new THREE.BoxGeometry(0.07, 0.52, 0.64), A.crateTrimMat, -0.29, 0.3, 0);
    const stripR = addPart(new THREE.BoxGeometry(0.07, 0.52, 0.64), A.crateTrimMat, 0.29, 0.3, 0);
    const latch = addPart(new THREE.BoxGeometry(0.2, 0.13, 0.06), A.crateLatchMat, 0, 0.56, 0.34);

    const ring = new THREE.Mesh(A.ringGeo, A.ringGold.clone());
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.07;
    g.add(ring);
    pickup.ring = ring;
    pickup.ringMat = ring.material;

    const hitbox = new THREE.Mesh(new THREE.BoxGeometry(1.3, 1.2, 1.2), A.hitMat);
    hitbox.position.y = 0.55;
    hitbox.visible = false;
    hitbox.userData.lootRef = pickup;
    g.add(hitbox);
    pickup.hitbox = hitbox;
    pickup.mesh = g;

    this.scene.add(g);
    g.updateMatrixWorld(true);
    this.lootPickups.push(pickup);
    this.lootHitMeshes.push(hitbox);

    // Collision + balistique de la caisse
    this.map.colliders.push({
      minX: x - 0.55, maxX: x + 0.55, minY: baseY, maxY: baseY + 0.7,
      minZ: z - 0.45, maxZ: z + 0.45, tag: 'lootcrate', isCrate: false, loot: true,
    });
    for (const m of [body, lid, stripL, stripR, latch]) {
      m.userData.lootCrate = true;
      this.map.shootMeshes.push(m);
    }
  }

  _spawnLootCrates() {
    // [x, z, hauteur du support (0 par défaut), arme]
    const spots = [
      // Ville
      [41, -22, 0], [21, 27, 0], [-42, -21.5, 0], [54, 36, 0], [-42, 22, 0],
      [62.5, -43, 0], [68, 64, 0], [60, -70, 0], [-54, -70, 0], [-58, 60, 0],
      // Plage / promenade
      [-48, -140.5, 0], [10, -128.5, 0], [108, -140, 0], [-118, -140, 0], [-146, -20, 0],
      // Aéroport
      [124.5, 35.5, 0], [110, -79, 0], [156, -50, 0], [178, 58, 0],
      // Collines (terrasses)
      [8, 132, 2.2], [-105, 180, 4.4], [-55, 181, 6.6],
    ];
    const pool = ['mp5', 'm4a4', 'ak47', 'deagle', 'mp5', 'ak47', 'deagle', 'awp', 'mp5', 'm4a4',
      'mp5', 'm4a4', 'ak47', 'deagle', 'awp', 'mp5', 'm4a4', 'ak47', 'deagle', 'awp', 'm4a4', 'ak47'];
    for (let i = pool.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [pool[i], pool[j]] = [pool[j], pool[i]];
    }
    spots.forEach((s, i) => this._spawnLootCrate(s[0], s[1], pool[i % pool.length], s[2] || 0));
    this.map.rebuildColliderGrid();
  }

  _spawnWeaponLoot(weaponId, mag, reserve, pos) {
    const w = WEAPONS[weaponId];
    if (!w || (w.slot !== 1 && w.slot !== 2)) return null;
    if (!this.viewModel || !this.viewModel.models[weaponId]) return null;
    const A = this._getLootAssets();
    const pickup = {
      type: 'weapon',
      weaponId,
      mag: mag ?? w.magSize,
      reserve: reserve ?? w.reserveAmmo,
      opened: false,
      phase: Math.random() * 6,
      baseY: 0.82,
    };

    const g = new THREE.Group();
    const ox = (Math.random() - 0.5) * 0.35;
    const oz = (Math.random() - 0.5) * 0.35;
    g.position.set(pos.x + ox, pos.y || 0, pos.z + oz);

    // Modèle 3D de l'arme (clone du viewmodel, recentré)
    const clone = this.viewModel.models[weaponId].clone(true);
    clone.visible = true;
    clone.traverse((c) => { if (c.isMesh) c.visible = true; });
    const holder = new THREE.Group();
    holder.add(clone);
    clone.updateMatrixWorld(true);
    const box = new THREE.Box3().setFromObject(clone);
    if (!box.isEmpty()) {
      const c = box.getCenter(new THREE.Vector3());
      clone.position.sub(c);
    }
    holder.position.y = pickup.baseY;
    holder.rotation.y = Math.random() * Math.PI * 2;
    holder.rotation.z = 0.2;
    g.add(holder);
    pickup.visual = holder;

    const ring = new THREE.Mesh(A.ringGeo, A.ringCyan.clone());
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.07;
    g.add(ring);
    pickup.ring = ring;
    pickup.ringMat = ring.material;

    const hitbox = new THREE.Mesh(new THREE.BoxGeometry(1.0, 0.95, 1.0), A.hitMat);
    hitbox.position.y = 0.82;
    hitbox.visible = false;
    hitbox.userData.lootRef = pickup;
    g.add(hitbox);
    pickup.hitbox = hitbox;
    pickup.mesh = g;

    this.scene.add(g);
    g.updateMatrixWorld(true);
    this.lootPickups.push(pickup);
    this.lootHitMeshes.push(hitbox);
    return pickup;
  }

  _clearLoot() {
    for (const l of this.lootPickups) {
      if (l.mesh) this.scene.remove(l.mesh);
      if (l.ringMat) l.ringMat.dispose();
    }
    this.lootPickups = [];
    this.lootHitMeshes = [];
    if (this.map) {
      this.map.colliders = this.map.colliders.filter((c) => !c.loot);
      this.map.shootMeshes = this.map.shootMeshes.filter((m) => !m.userData.lootCrate);
      this.map.rebuildColliderGrid();
    }
  }

  _updateLoot(dt) {
    this._lootTime += dt;
    for (const l of this.lootPickups) {
      if (!l.ring) continue;
      const t = this._lootTime + l.phase;
      const pulse = 1 + Math.sin(t * 3) * 0.07;
      l.ring.scale.set(pulse, pulse, 1);
      if (l.ringMat) l.ringMat.opacity = 0.6 + Math.sin(t * 3) * 0.22;
      if (l.type === 'weapon' && l.visual) {
        l.visual.rotation.y = t * 1.35;
        l.visual.position.y = l.baseY + Math.sin(t * 2.2) * 0.06;
      }
    }
  }

  _getTargetedLoot() {
    if (!this.lootHitMeshes.length) return null;
    const origin = this.camera.position;
    // Optimisation : ne lance le rayon que si un butin est à portée
    let anyNear = false;
    for (const h of this.lootHitMeshes) {
      const lp = h.parent.position;
      const dx = lp.x - origin.x;
      const dz = lp.z - origin.z;
      if (dx * dx + dz * dz < 30) { anyNear = true; break; }
    }
    if (!anyNear) return null;
    const dir = new THREE.Vector3(0, 0, -1).applyQuaternion(this.camera.quaternion).normalize();
    const ray = this._lootRay;
    ray.set(origin, dir);
    ray.far = 4.8;
    const hits = ray.intersectObjects(this.lootHitMeshes, false);
    if (!hits.length) return null;
    // Occlusion rapide par les colliders (grille spatiale)
    const wallDist = this.map.raycastColliders(origin, dir, hits[0].distance);
    if (wallDist < hits[0].distance - 0.05) return null;
    const ref = hits[0].object.userData?.lootRef;
    return ref && !ref.opened ? ref : null;
  }

  _tryLootInteraction() {
    const p = this.player;
    if (!p || !p.alive || this.screen !== 'playing') return false;
    const ref = this._getTargetedLoot();
    if (!ref) return false;
    return this._lootPickup(ref);
  }

  _lootPickup(pickup) {
    if (!pickup || pickup.opened) return false;
    const w = WEAPONS[pickup.weaponId];
    if (!w || (w.slot !== 1 && w.slot !== 2)) return false;
    const p = this.player;
    pickup.opened = true;

    this.scene.remove(pickup.mesh);
    if (pickup.ringMat) pickup.ringMat.dispose();
    this.lootHitMeshes = this.lootHitMeshes.filter((m) => m !== pickup.hitbox);
    this.lootPickups = this.lootPickups.filter((l) => l !== pickup);

    const newAmmo = {
      mag: Math.max(1, Math.min(w.magSize, pickup.mag ?? w.magSize)),
      res: Math.max(0, Math.min(w.reserveAmmo, pickup.reserve ?? w.reserveAmmo)),
    };

    if (w.slot === 1) {
      if (p.primaryId) {
        const old = p.ammo[p.primaryId];
        this._spawnWeaponLoot(p.primaryId, old?.mag ?? 0, old?.res ?? 0, p.pos.clone());
      }
      p.primaryId = w.id;
      p.ammo[w.id] = newAmmo;
    } else {
      if (p.pistolId && p.pistolId !== w.id) {
        const old = p.ammo[p.pistolId];
        this._spawnWeaponLoot(p.pistolId, old?.mag ?? 0, old?.res ?? 0, p.pos.clone());
      }
      p.pistolId = w.id;
      p.ammo[w.id] = newAmmo;
    }

    this._equipWeapon(w.id);
    this.audio.playPickup?.();
    this._showBanner(pickup.type === 'crate' ? 'CAISSE OUVERTE' : 'ARME RÉCUPÉRÉE', w.name, 1.5);
    this._updateHUD();
    return true;
  }

  _startRound() {
    this._clearTempFX();
    this._clearLoot();
    this._spawnLootCrates();
    this.spectateBot = null;
    this.flashIntensity = 0;
    this.damageVignette = 0;

    // Reset bombe
    this.bombState.planted = false;
    this.bombState.defused = false;
    this.bombState.exploded = false;
    this.bombState.dropped = false;
    this.bombState.siteId = null;
    this.bombState.timer = GAME_CONFIG.bombTimer;
    this.bombState.beepAcc = 0;
    this.bombState.mesh.visible = false;

    // Reset flags for all actors
    this.allActors.forEach((a) => { a.hasBomb = false; });

    if (this.mode === 'br') {
      // === BATTLE ROYALE : un seul round, spawns répartis sur toute la carte ===
      this.phase = 'live';
      this.phaseTimer = 0;
      this.roundNumber = 1;

      const brSpawns = this.map.spawns.BR && this.map.spawns.BR.length >= this.allActors.length
        ? this.map.spawns.BR.map((v) => v.clone())
        : [...this.map.spawns.CT, ...this.map.spawns.T].map((v) => v.clone());
      const pool = brSpawns;
      for (let i = pool.length - 1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i + 1));
        [pool[i], pool[j]] = [pool[j], pool[i]];
      }

      const used = [];
      const playerSpawn = pool.pop() || new THREE.Vector3(0, 0, -78);
      used.push(playerSpawn);
      this._respawnPlayer(playerSpawn);

      for (const a of this.allActors) {
        if (a.isPlayer) continue;
        let sp = pool.pop();
        if (!sp) {
          // Fallback : point aléatoire à au moins 30 m des autres combattants
          sp = new THREE.Vector3(0, 0, -78);
          for (let attempt = 0; attempt < 30; attempt++) {
            const candidate = new THREE.Vector3((Math.random() - 0.5) * 136, 0, (Math.random() - 0.5) * 156);
            if (used.every((u) => u.distanceTo(candidate) > 30)) {
              sp = candidate;
              break;
            }
          }
        }
        used.push(sp);
        a.respawn(sp);
      }

      this._showBanner('BATTLE ROYALE', '8 combattants — le dernier survivant l\'emporte !', 3.0);
      this._updateHUD();
      return;
    }

    // === 4v4 TACTIQUE : phase d'achat puis manche ===
    this.phase = 'buy';
    this.phaseTimer = GAME_CONFIG.buyTime;

    // Attribution spawns: Joueur en spawn CT, ennemis en spawn T
    const ctSpawns = [...this.map.spawns.CT];
    const tSpawns = [...this.map.spawns.T];

    // 1. Spawn Player randomly in CT spawn if available
    let playerSpawn;
    if (ctSpawns.length > 0) {
      const spIndex = Math.floor(Math.random() * ctSpawns.length);
      playerSpawn = ctSpawns[spIndex].clone();
      this._respawnPlayer(playerSpawn);
    } else {
      console.error('No CT spawns found on map');
      this._respawnPlayer(new THREE.Vector3(0, 0, -78)); // Fallback
    }

    // 2. Spawn bots
    let EnemyTIndex = 0;
    this.allActors.forEach((a) => {
      if (a.isPlayer) return; // Already spawned

      let sp;
      if (a.team === 'CT') {
        // Teammates -> close to player
        sp = this.player.pos.clone();
        sp.x += (Math.random() - 0.5) * 5;
        sp.z += (Math.random() - 0.5) * 5;
      } else {
        // Enemies -> T spawn
        if (tSpawns.length > 0) {
          sp = tSpawns[EnemyTIndex % tSpawns.length].clone();
          EnemyTIndex++;
        } else {
          sp = new THREE.Vector3(0, 0, 78);
        }
      }

      // Achat des bots à partir de la 2e manche (manche 1 = pistolet de base pour tous)
      if (this.roundNumber > 1) a.buyForRound();
      a.respawn(sp);
    });

    // 3. Attribution de la bombe C4 à un Terroriste (bot)
    const tCarriers = this.allActors.filter((a) => a.team === 'T' && !a.isPlayer);
    if (tCarriers.length > 0) {
      const carrier = tCarriers[Math.floor(Math.random() * tCarriers.length)];
      carrier.hasBomb = true;
      if (carrier.c4Pack) carrier.c4Pack.visible = true;
    }

    this._showBanner(
      'PHASE DE PRÉPARATION',
      'Achetez votre équipement avec [B] avant le début de la manche',
      2.8
    );
    this._updateHUD();
  }

  _respawnPlayer(spawnPos) {
    const p = this.player;
    p.alive = true;
    p.hp = 100;
    p.pos.copy(spawnPos);
    p.velY = 0;
    p.onGround = true;
    p.yaw = Number.isFinite(spawnPos.x) && Number.isFinite(spawnPos.z)
      ? Math.atan2(spawnPos.x, spawnPos.z) // Face au centre de la carte
      : Math.PI;
    p.pitch = 0;
    p.recoilPitch = 0;
    p.recoilYaw = 0;
    p.scoped = false;
    p.ads = false;
    this.aimHeld = false;
    p.sprinting = false;
    p.tacticalSprint = false;
    p.tacSprintActive = false;
    p.tacSprintStamina = GAME_CONFIG.tacSprintDuration;
    p.tacSprintSource = null;
    this._lastSprintTap = -1e9;
    this.gpScopedByPad = false;
    this.gpCrouchToggle = false;
    this.gpWalkToggle = false;
    p.reloadTimer = 0;
    p.fireCooldown = 0.25;
    p.plantProgress = 0;
    p.defuseProgress = 0;
    p.timeSinceDamage = 0;
    this.camera.fov = 72;
    this.camera.updateProjectionMatrix();
    $('scope-overlay').classList.add('hidden');
    if (this.screen === 'playing') $('crosshair').classList.remove('hidden');

    // Recharge munitions
    for (const [wid, st] of Object.entries(p.ammo)) {
      const w = WEAPONS[wid];
      if (w) {
        st.mag = w.magSize;
        st.res = w.reserveAmmo;
      }
    }
    this._equipWeapon(p.primaryId || p.pistolId);
    this.viewModel.setVisible(true);
  }

  _equipWeapon(id) {
    if (id === 'he' && this.player.heCount <= 0) return;
    if (id === 'flash' && this.player.flashCount <= 0) return;
    if (id !== this.player.activeId) this.player.lastId = this.player.activeId;
    this.player.activeId = id;
    this.player.reloadTimer = 0;
    this.player.scoped = false;
    this.player.ads = false;
    this.camera.fov = 72;
    this.camera.updateProjectionMatrix();
    $('scope-overlay').classList.add('hidden');
    if (this.screen === 'playing') $('crosshair').classList.remove('hidden');
    this.viewModel.setWeapon(id);
    this.viewModel.setVisible(true);
    this._updateHUD();
  }

  _cycleWeapon(dir) {
    const slots = this._getAvailableSlots();
    const idx = slots.indexOf(this.player.activeId);
    const next = (idx + dir + slots.length) % slots.length;
    this._equipWeapon(slots[next]);
  }

  _getAvailableSlots() {
    const list = [];
    if (this.player.primaryId) list.push(this.player.primaryId);
    list.push(this.player.pistolId, 'knife');
    if (this.player.heCount > 0) list.push('he');
    if (this.player.flashCount > 0) list.push('flash');
    return list;
  }

  _onKeyDown(e) {
    if (['ArrowUp', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'Space', 'Tab', 'AltLeft', 'AltRight'].includes(e.code)) {
      e.preventDefault();
    }
    this.keys.add(e.code);

    if (e.code === 'KeyM') {
      const muted = this.audio.toggleMusicMute();
      this._showBanner(muted ? 'MUSIQUE COUPÉE' : 'MUSIQUE ACTIVE', '', 1.0);
      return;
    }

    if (this.screen === 'buy') {
      if (e.code === 'KeyB' || e.code === 'Escape') this._closeBuyMenu();
      return;
    }

    if (this.screen === 'paused') {
      if (e.code === 'Escape') this._resumePlay();
      return;
    }

    if (this.screen !== 'playing') return;

    // Double appui sur Shift : sprint tactique (style Warzone)
    if (!e.repeat && (e.code === 'ShiftLeft' || e.code === 'ShiftRight')) {
      const now = performance.now();
      if (now - this._lastSprintTap < 340) this._tryStartTacticalSprint('key');
      this._lastSprintTap = now;
    }

    if (e.code === 'Escape') {
      this._openPause();
      return;
    }

    if (e.code === 'Tab') {
      this._renderScoreboard();
      $('scoreboard-overlay').classList.remove('hidden');
      return;
    }

    if (e.code === 'KeyB') {
      this._openBuyMenu();
      return;
    }

    if (!this.player.alive) return;

    if (e.code === 'Digit1' && this.player.primaryId) this._equipWeapon(this.player.primaryId);
    else if (e.code === 'Digit2') this._equipWeapon(this.player.pistolId);
    else if (e.code === 'Digit3') this._equipWeapon('knife');
    else if (e.code === 'Digit4' && this.player.heCount > 0) this._equipWeapon('he');
    else if (e.code === 'Digit5' && this.player.flashCount > 0) this._equipWeapon('flash');
    if (e.code === 'KeyF') {
      if (this._getAvailableSlots().includes(this.player.lastId)) {
        this._equipWeapon(this.player.lastId);
      }
    } else if (e.code === 'KeyR') {
      this._startReload();
    } else if (e.code === 'Space' && this.player.onGround && this.phase !== 'buy') {
      this.player.velY = GAME_CONFIG.jumpVelocity;
      this.player.onGround = false;
    }
  }

  _onMouseMove(e) {
    if (this.screen !== 'playing' || !this.pointerLocked || !this.player.alive) return;
    this.lastStartedWithGamepad = false;
    // Sensibilité réduite proportionnellement au zoom (ADS / lunette)
    const adsFactor = this.player.ads ? Math.max(0.4, this.camera.fov / 72) : 1;
    const sens = 0.0021 * adsFactor;
    this.player.yaw -= e.movementX * sens;
    this.player.pitch -= e.movementY * sens;
    this.player.pitch = Math.max(-1.42, Math.min(1.42, this.player.pitch));
    this.viewModel.addSway(e.movementX, e.movementY);
  }

  _onMouseDown(e) {
    if (this.screen !== 'playing' || !this.player.alive) return;
    if (!this.pointerLocked) {
      this._requestLock();
      return;
    }
    this.audio.ensureContext();
    if (e.button === 0) {
      // Clic sur une caisse / une arme au sol = ramasser (avant de tirer)
      if (this._tryLootInteraction()) return;
      if (this.player.activeId === 'he' || this.player.activeId === 'flash') {
        this._throwGrenade(this.player.activeId);
        return;
      }
      this.mouseDown = true;
      this._tryPlayerFire();
    } else if (e.button === 2) {
      // Visée (ADS) : maintenir clic droit pour toutes les armes (lunette pour l'AWP)
      this.aimHeld = true;
    }
  }

  _startReload() {
    const w = WEAPONS[this.player.activeId];
    if (!w || w.magSize <= 0 || this.player.reloadTimer > 0) return;
    const st = this.player.ammo[w.id];
    if (!st || st.mag >= w.magSize || st.res <= 0) return;
    this.player.reloadTimer = w.reloadTime;
    this.player.scoped = false;
    this.player.ads = false;
    this.camera.fov = 72;
    this.camera.updateProjectionMatrix();
    $('scope-overlay').classList.add('hidden');
    $('crosshair').classList.remove('hidden');
    this.viewModel.setVisible(true);
    this.viewModel.triggerReload(w.reloadTime);
    this.audio.playReload(w.category);
  }

  _tryStartTacticalSprint(source = 'key') {
    const p = this.player;
    if (!p || !p.alive || this.screen !== 'playing' || this.phase === 'buy') return;
    if (p.tacSprintActive || p.tacSprintStamina < 1.0 || p.crouching || p.walking || p.scoped || p.ads) return;
    if (source === 'pad') {
      if (!this.gamepad.connected || this.gamepad.move.mag < 0.3 || -this.gamepad.move.y < 0.15) return;
    } else {
      const fwdKey = this.keys.has('KeyW') || this.keys.has('KeyZ') || this.keys.has('ArrowUp');
      if (!fwdKey) return;
    }
    p.tacSprintActive = true;
    p.tacSprintSource = source;
  }

  _tryPlayerFire() {
    if (this.phase !== 'live') return;
    const p = this.player;
    const w = WEAPONS[p.activeId];
    if (!w || p.fireCooldown > 0 || p.reloadTimer > 0) return;
    // Tirer interrompt le sprint (tactique)
    p.tacSprintActive = false;
    p.tacticalSprint = false;
    p.sprinting = false;

    if (w.category === 'melee') {
      p.fireCooldown = w.fireRate;
      this.viewModel.triggerFire(true);
      this.audio.playGunshot('knife');
      this._performRaycastShot(w, true);
      return;
    }

    const st = p.ammo[w.id];
    if (!st || st.mag <= 0) {
      this.audio.playEmptyClick();
      p.fireCooldown = 0.25;
      if (st && st.res > 0) this._startReload();
      return;
    }

    st.mag--;
    p.fireCooldown = w.fireRate;
    this.audio.playGunshot(w.sound);
    this.viewModel.triggerFire(false);
    if (this.gamepad.isRecentlyActive()) {
      const heavy = w.category === 'sniper' ? 0.9 : w.id === 'deagle' ? 0.68 : w.category === 'rifle' ? 0.42 : 0.25;
      this.gamepad.rumble(w.category === 'sniper' ? 140 : 65, heavy * 0.6, heavy);
    }

    this._performRaycastShot(w, false);

    // Recul progressif
    p.recoilPitch = Math.min(0.18, p.recoilPitch + w.recoilPitch);
    p.recoilYaw += (Math.random() - 0.5) * w.recoilYaw * 2;
    p.spreadExtra = Math.min(0.06, p.spreadExtra + w.recoilPitch * 0.45);

    if (st.mag === 0 && st.res > 0) {
      this._startReload();
    }
    this._updateHUD();
  }

  _performRaycastShot(w, isMelee) {
    const p = this.player;
    const origin = this.camera.position.clone();
    const dir = new THREE.Vector3(0, 0, -1).applyQuaternion(this.camera.quaternion).normalize();

    if (!isMelee) {
      const moving = this.keys.has('KeyW') || this.keys.has('KeyZ') || this.keys.has('KeyS')
        || this.keys.has('KeyA') || this.keys.has('KeyQ') || this.keys.has('KeyD')
        || this.keys.has('ArrowUp') || this.keys.has('ArrowDown') || this.keys.has('ArrowLeft') || this.keys.has('ArrowRight')
        || (this.gamepad.connected && this.gamepad.move.mag > 0.05);
      let spread = w.baseSpread + p.spreadExtra;
      if (moving && !p.crouching) {
        let movePenalty = w.moveSpread;
        if (p.walking) movePenalty *= 0.35;
        else if (p.tacticalSprint) movePenalty *= 1.9;
        else if (p.sprinting) movePenalty *= 1.35;
        spread += movePenalty;
      }
      if (w.hasScope && !p.scoped) spread += w.unscopedSpread;
      if (!p.onGround) spread += 0.055;
      // Visée (ADS) : précision accrue (la lunette AWP a déjà son propre réglage)
      if (p.ads && !p.scoped) spread *= 0.58;
      dir.x += (Math.random() - 0.5) * spread;
      dir.y += (Math.random() - 0.5) * spread;
      dir.z += (Math.random() - 0.5) * spread;
      dir.normalize();
    }

    this.raycaster.set(origin, dir);
    this.raycaster.far = w.range;

    const enemyMeshes = [];
    for (const b of this.bots) {
      if (!b.alive) continue;
      if (this.mode !== 'br' && b.team === p.team) continue;
      enemyMeshes.push(...b.hitMeshes);
    }

    // En mêlée comme au tir, les murs bloquent le projectile
    const targets = [...this.map.shootMeshes, ...enemyMeshes];
    const hits = this.raycaster.intersectObjects(targets, false);

    let endPt = origin.clone().addScaledVector(dir, isMelee ? 2.4 : 95);

    if (hits.length > 0) {
      const hit = hits[0];
      endPt = hit.point;
      const botId = hit.object.userData?.botId;
      if (botId !== undefined) {
        const bot = this.bots.find((b) => b.id === botId);
        if (bot && bot.alive) {
          const isHead = !!hit.object.userData.isHead;
          const dmg = Math.round(w.damage * (isHead ? w.headshotMult : 1));
          const killed = bot.takeDamage(dmg, isHead);
          this._spawnParticles(hit.point, 0xc93030, 7, 3.2);
          this.audio.playHit(isHead);
          this._triggerHitmarker(isHead);
          if (this.gamepad.isRecentlyActive()) {
            this.gamepad.rumble(isHead ? 105 : 45, isHead ? 0.45 : 0.15, isHead ? 0.72 : 0.22);
          }
          if (killed) {
            this._onKill(p, bot, w, isHead);
          }
        }
      } else if (!isMelee) {
        this._spawnBulletHole(hit.point, hit.face?.normal);
        this._spawnParticles(hit.point, hit.object.userData?.surface === 'wood' ? 0xb0844f : 0xdccaa4, 5, 2.6);
      }
    }

    if (!isMelee) {
      const muzzleWorld = new THREE.Vector3();
      this.viewModel.muzzleFlash.getWorldPosition(muzzleWorld);
      this._spawnTracer(muzzleWorld, endPt, 0xffe49e);
    }
  }

  _throwGrenade(type) {
    if (this.phase !== 'live') return;
    const p = this.player;
    if (type === 'he' && p.heCount <= 0) return;
    if (type === 'flash' && p.flashCount <= 0) return;
    if (type === 'he') p.heCount--;
    else p.flashCount--;

    const mesh = new THREE.Mesh(
      new THREE.SphereGeometry(0.11, 10, 8),
      new THREE.MeshStandardMaterial({ color: type === 'he' ? 0x3b4e32 : 0xc0c8d0, roughness: 0.4, metalness: 0.4 })
    );
    const start = this.camera.position.clone();
    const dir = new THREE.Vector3(0, 0, -1).applyQuaternion(this.camera.quaternion).normalize();
    start.addScaledVector(dir, 0.7);
    mesh.position.copy(start);
    this.scene.add(mesh);

    const vel = dir.multiplyScalar(17.5);
    vel.y += 4.2;

    this.grenades.push({ type, mesh, vel, timer: 1.55, owner: p });
    this._equipWeapon(p.primaryId || p.pistolId);
  }

  _detonateGrenade(g) {
    const pos = g.mesh.position.clone();
    this.scene.remove(g.mesh);
    g.mesh.geometry?.dispose();
    g.mesh.material?.dispose();
    const listener = this._getListenerInfo();

    if (g.type === 'he') {
      this.audio.playExplosion({ pos, ...listener });
      if (this.gamepad.isRecentlyActive() && pos.distanceTo(this.camera.position) < 26) {
        this.gamepad.rumble(260, 0.75, 0.95);
      }
      this._spawnParticles(pos, 0xff8c2b, 26, 10.5);
      this._spawnParticles(pos, 0x444444, 18, 5.5);

      const radius = 9.5;
      for (const a of this.allActors) {
        if (!a.alive) continue;
        const dist = pos.distanceTo(a.pos.clone().add(new THREE.Vector3(0, 1.0, 0)));
        if (dist < radius) {
          const dmg = Math.round(98 * (1 - dist / radius));
          if (a.isPlayer) {
            this._damagePlayer(dmg, g.owner, { name: 'Grenade HE', killReward: 300 }, false);
          } else if (this.mode === 'br' ? a !== g.owner : (a.team !== g.owner.team || a === g.owner)) {
            const killed = a.takeDamage(dmg, false);
            if (killed) this._onKill(g.owner, a, { name: 'Grenade HE', killReward: 300 }, false);
          }
        }
      }
    } else {
      // Flashbang
      const distPlayer = pos.distanceTo(this.camera.position);
      const lookDir = new THREE.Vector3(0, 0, -1).applyQuaternion(this.camera.quaternion);
      const toFlash = pos.clone().sub(this.camera.position).normalize();
      const facing = Math.max(0, lookDir.dot(toFlash));
      const los = this.map.hasLineOfSight(this.camera.position, pos);
      const intensity = los && distPlayer < 32 ? Math.min(1, (1 - distPlayer / 32) * (0.45 + facing * 0.9)) : 0;
      if (intensity > 0.1) {
        this.flashIntensity = Math.max(this.flashIntensity, intensity * 1.15);
      }
      this.audio.playFlashbang(intensity);
      this._spawnParticles(pos, 0xffffff, 18, 6.0);

      for (const b of this.bots) {
        if (!b.alive) continue;
        const d = pos.distanceTo(b.getEyePos());
        if (d < 22 && this.map.hasLineOfSight(b.getEyePos(), pos)) {
          b.blindTimer = Math.max(b.blindTimer, 2.8 * (1 - d / 24));
        }
      }
    }
  }

  _spawnTracer(start, end, color) {
    const geo = new THREE.BufferGeometry().setFromPoints([start, end]);
    const mat = new THREE.LineBasicMaterial({ color, transparent: true, opacity: 0.78 });
    const line = new THREE.Line(geo, mat);
    this.scene.add(line);
    this.tracers.push({ mesh: line, life: 0.065 });
  }

  _spawnBulletHole(pos, normal) {
    if (!normal) return;
    const hole = new THREE.Mesh(
      new THREE.CircleGeometry(0.06, 6),
      new THREE.MeshBasicMaterial({ color: 0x1a1714, depthWrite: false })
    );
    hole.position.copy(pos).addScaledVector(normal, 0.015);
    hole.lookAt(pos.clone().add(normal));
    this.scene.add(hole);
    this.bulletHoles.push(hole);
    if (this.bulletHoles.length > 55) {
      const old = this.bulletHoles.shift();
      this.scene.remove(old);
      old.geometry?.dispose();
      old.material?.dispose();
    }
  }

  _spawnParticles(pos, color, count, speed) {
    const geo = new THREE.BoxGeometry(0.11, 0.11, 0.11);
    for (let i = 0; i < count; i++) {
      const mat = new THREE.MeshBasicMaterial({ color, transparent: true, opacity: 0.95 });
      const mesh = new THREE.Mesh(geo, mat);
      mesh.position.copy(pos);
      const vel = new THREE.Vector3(
        (Math.random() - 0.5) * speed * 2,
        Math.random() * speed * 1.1 + 0.8,
        (Math.random() - 0.5) * speed * 2
      );
      this.scene.add(mesh);
      this.particles.push({ mesh, vel, life: 0.35 + Math.random() * 0.35, maxLife: 0.7 });
    }
  }

  _triggerHitmarker(isHead) {
    const el = $('hitmarker');
    el.classList.remove('hidden');
    el.classList.toggle('headshot', isHead);
    this.hitmarkerTimer = 0.16;
  }

  _showBanner(title, sub, duration = 2.6) {
    $('round-banner-title').textContent = title;
    $('round-banner-sub').textContent = sub || '';
    $('round-banner').classList.remove('hidden');
    this.bannerTimer = duration;
  }

  _addKillFeed(killer, victim, weaponName, isHead) {
    const kf = $('killfeed');
    const div = document.createElement('div');
    const isPlayerInvolved = killer?.isPlayer || victim?.isPlayer;
    div.className = `kf-item${isPlayerInvolved ? ' player-kill' : ''}`;
    const kCls = killer?.team === 'CT' ? 'kf-ct' : 'kf-t';
    const vCls = victim?.team === 'CT' ? 'kf-ct' : 'kf-t';
    div.innerHTML = `<span class="${kCls}">${killer ? killer.name : 'C4'}</span><span class="kf-wpn">[${weaponName}]</span>${isHead ? '<span class="kf-hs">✦HS</span>' : ''}<span class="${vCls}">${victim.name}</span>`;
    kf.prepend(div);
    setTimeout(() => div.remove(), 6500);
    while (kf.children.length > 5) kf.lastChild.remove();
  }

  _onKill(killer, victim, weapon, isHead) {
    if (killer && killer !== victim) {
      killer.kills++;
      killer.money = Math.min(GAME_CONFIG.maxMoney, killer.money + (weapon.killReward || 300));
    }
    this._addKillFeed(killer, victim, weapon.name, isHead);

    // Si le porteur de C4 meurt avant la pose, la bombe tombe au sol ! (mode 4v4 uniquement)
    if (this.mode !== 'br' && victim.team === 'T' && !this.bombState.planted) {
      const anyTHasBomb = this.allActors.some((a) => a.team === 'T' && a.alive && a.hasBomb);
      if (!anyTHasBomb && !this.bombState.dropped) {
        this.bombState.dropped = true;
        this.bombState.pos.set(victim.pos.x, victim.pos.y, victim.pos.z);
        this.bombState.mesh.position.copy(this.bombState.pos);
        this.bombState.mesh.visible = true;
      }
    }

    // L'arme de l'ennemi mort tombe au sol et peut être ramassée (clic dessus)
    if (!victim.isPlayer) {
      const vw = WEAPONS[victim.weaponId];
      if (vw && (vw.slot === 1 || vw.slot === 2)) {
        this._spawnWeaponLoot(victim.weaponId, victim.mag, victim.reserve, victim.pos.clone());
      }
    }

    if (victim.isPlayer) {
      this.viewModel.setVisible(false);
      this.player.scoped = false;
      this.player.ads = false;
      this.aimHeld = false;
      this.damageVignette = 0; // Reset visual damage effect
      $('scope-overlay').classList.add('hidden');
      $('crosshair').classList.add('hidden');

      if (this.mode === 'br') {
        this._showBanner('ÉLIMINÉ', `Éliminé par ${killer ? killer.name : 'la zone'} — ${this.player.kills} élimination(s)`, 2.6);
      } else if (killer && killer !== this.player && killer.alive) {
        this.spectateBot = killer;
        this.killCamMode = true;
        this._showBanner('VICTIME DE', `${killer.name}`, 3.0);
      } else {
        this.spectateBot = this.bots.find((b) => b.team === this.player.team && b.alive)
          || this.bots.find((b) => b.alive) || null;
        this._showBanner('ÉLIMINÉ', this.spectateBot ? `Observation : ${this.spectateBot.name}` : 'En attente de la prochaine manche...', 2.6);
        this.killCamMode = false;
      }
    }

    this._checkRoundEnd();
  }

  _damagePlayer(amount, attacker, weapon, isHead) {
    const p = this.player;
    if (!p.alive) return;
    p.timeSinceDamage = 0;
    let dmg = amount;
    // Style Warzone : l'armure encaisse tout tant qu'elle n'est pas à 0
    if (p.armor > 0) {
      const absorbed = Math.min(p.armor, dmg);
      p.armor -= absorbed;
      dmg -= absorbed;
    }
    if (dmg > 0) p.hp = Math.max(0, p.hp - dmg);
    this.damageVignette = Math.min(1, this.damageVignette + 0.65);
    this.audio.playHurt();
    if (this.gamepad.isRecentlyActive()) {
      this.gamepad.rumble(135, 0.35, 0.78);
    }

    if (p.hp <= 0) {
      p.alive = false;
      p.deaths++;
      p.hasBomb = false;
      p.armor = 0;
      p.hasHelmet = false;
      this._onKill(attacker, p, weapon, isHead);
    }
    this._updateHUD();
  }

  _getListenerInfo() {
    const right = new THREE.Vector3(1, 0, 0).applyQuaternion(this.camera.quaternion);
    right.y = 0;
    if (right.lengthSq() < 1e-6) {
      right.set(1, 0, 0); // Fallback si la caméra regarde au zénith/nadir
    } else {
      right.normalize();
    }
    return { listenerPos: this.camera.position, listenerRight: right };
  }

  // Contexte exposé aux bots
  _botContext() {
    return {
      phase: this.phase,
      mode: this.mode,
      playerPos: this.player.pos,
      poiNodes: this.map.poiNodes,
      bombState: this.bombState,
      roundSiteTarget: this.roundSiteTarget,
      // Pass calling bot as second argument to getEnemies, allowing self-exclusion
      getEnemies: (team, caller) => this.getEnemies(team, caller),
      plantBomb: (bot, siteId) => this._plantBomb(bot, siteId),
      defuseBomb: (bot) => this._defuseBomb(bot),
      pickupBomb: (bot) => {
        if (this.mode === 'br' || this.bombState.planted || !this.bombState.dropped) return;
        this.bombState.dropped = false;
        this.bombState.mesh.visible = false;
        bot.hasBomb = true;
        if (bot.c4Pack) bot.c4Pack.visible = true;
      },
      playBotFootstep: (bot) => {
        const listener = this._getListenerInfo();
        const zone = this.map.getZoneName(bot.pos);
        const surf = zone !== 'Sable II' ? 'stone' : 'sand';
        this.audio.playFootstep(surf, { pos: bot.pos, ...listener });
      },
      handleBotShot: (bot, w, origin, dir) => {
        const listener = this._getListenerInfo();
        this.audio.playGunshot(w.sound, { pos: origin, ...listener });

        const maxDist = this.map.raycastColliders(origin, dir, 110);

        let closestActor = null;
        let closestDist = maxDist;
        let isHeadHit = false;

        for (const a of this.allActors) {
          if (!a.alive) continue;
          if (bot.team === 'BR') {
            if (a.id === bot.id) continue; // Not self
          } else if (a.team === bot.team) {
            continue; // Not ally
          }
          const center = a.isPlayer
            ? new THREE.Vector3(a.pos.x, a.pos.y + 1.05, a.pos.z)
            : new THREE.Vector3(a.pos.x, a.pos.y + 1.05, a.pos.z);
          const toA = center.sub(origin);
          const proj = toA.dot(dir);
          if (proj < 0 || proj > closestDist) continue;
          const perp = toA.clone().addScaledVector(dir, -proj).length();
          if (perp < 0.48) {
            closestDist = proj;
            closestActor = a;
            const headPos = new THREE.Vector3(a.pos.x, a.pos.y + 1.54, a.pos.z);
            const hTo = headPos.sub(origin);
            const hProj = hTo.dot(dir);
            isHeadHit = hTo.addScaledVector(dir, -hProj).length() < 0.24;
          }
        }

        const endPt = origin.clone().addScaledVector(dir, closestDist);
        this._spawnTracer(origin.clone().add(new THREE.Vector3(0, -0.18, 0)), endPt, 0xffd07a);

        if (closestActor) {
          const dmg = Math.round(w.damage * (isHeadHit ? 2.1 : 1) * (bot.difficultyKey === 'easy' ? 0.58 : bot.difficultyKey === 'normal' ? 0.72 : 0.9));
          if (closestActor.isPlayer) {
            this._damagePlayer(dmg, bot, w, isHeadHit);
          } else {
            const killed = closestActor.takeDamage(dmg, isHeadHit);
            if (killed) this._onKill(bot, closestActor, w, isHeadHit);
          }
        }
      },
    };
  }

  _plantBomb(actor, siteId) {
    if (this.bombState.planted) return;
    actor.hasBomb = false;
    this.bombState.planted = true;
    this.bombState.dropped = false;
    this.bombState.siteId = siteId;
    this.bombState.timer = GAME_CONFIG.bombTimer;
    this.bombState.beepAcc = 0;
    this.bombState.pos.set(actor.pos.x, actor.pos.y, actor.pos.z);
    this.bombState.mesh.position.copy(this.bombState.pos);
    this.bombState.mesh.visible = true;
    actor.money = Math.min(GAME_CONFIG.maxMoney, actor.money + GAME_CONFIG.plantReward);
    this.audio.playBombPlant();
    this._showBanner(`BOMBE AMORCÉE — SITE ${siteId}`, '35 secondes avant détonation', 3.0);
  }

  _defuseBomb(actor) {
    if (!this.bombState.planted || this.bombState.defused) return;
    this.bombState.defused = true;
    actor.money = Math.min(GAME_CONFIG.maxMoney, actor.money + GAME_CONFIG.defuseReward);
    this.audio.playBombDefuse();
    this._endRound('CT', 'La bombe C4 a été désamorcée !');
  }

  _checkRoundEnd() {
    if (this.phase === 'post') return;

    if (this.mode === 'br') {
      if (this.screen !== 'playing') return;
      const aliveBots = this.bots.filter((b) => b.alive).length;
      if (!this.player.alive) {
        this._finishBRMatch(false, aliveBots);
      } else if (aliveBots === 0) {
        this._finishBRMatch(true, 0);
      }
      return;
    }

    const ctAlive = this.allActors.filter((a) => a.team === 'CT' && a.alive).length;
    const tAlive = this.allActors.filter((a) => a.team === 'T' && a.alive).length;

    if (ctAlive === 0) {
      this._endRound('T', 'Équipe antiterroriste éliminée');
    } else if (tAlive === 0 && !this.bombState.planted) {
      this._endRound('CT', 'Équipe terroriste éliminée');
    }
  }

  _finishBRMatch(won, aliveBots) {
    if (this.screen === 'end') return;
    this._exitLock();
    this.screen = 'end';
    this.phase = 'post';
    const total = GAME_CONFIG.teamSize * 2;
    const rank = won ? 1 : Math.min(total, aliveBots + 1);
    $('me-kicker').textContent = 'BATTLE ROYALE — TERMINÉ';
    $('me-title').textContent = won ? 'VICTOIRE' : 'ÉLIMINÉ';
    $('me-title').style.color = won ? '#7ee787' : '#ff6b6b';
    $('me-score').textContent = `#${rank} / ${total}`;
    $('me-stats').textContent = `Vos stats : ${this.player.kills} élimination(s) • ${won ? 'Dernier survivant' : `${aliveBots} adversaire(s) encore en vie`}`;
    $('hud').classList.add('hidden');
    $('crosshair').classList.add('hidden');
    $('scope-overlay').classList.add('hidden');
    $('action-prompt').classList.add('hidden');
    $('scoreboard-overlay').classList.add('hidden');
    $('match-end').classList.remove('hidden');
  }

  _endRound(winner, reason) {
    if (this.phase === 'post') return;
    this.phase = 'post';
    this.phaseTimer = GAME_CONFIG.postRoundTime;
    this.score[winner]++;

    const loser = winner === 'CT' ? 'T' : 'CT';
    this.lossStreak[winner] = 0;
    this.lossStreak[loser] = Math.min(4, this.lossStreak[loser] + 1);

    for (const a of this.allActors) {
      if (a.team === winner) {
        a.money = Math.min(GAME_CONFIG.maxMoney, a.money + GAME_CONFIG.winReward);
      } else {
        const reward = GAME_CONFIG.lossRewardBase + (this.lossStreak[loser] - 1) * GAME_CONFIG.lossRewardStep;
        a.money = Math.min(GAME_CONFIG.maxMoney, a.money + reward);
      }
    }

    const playerWon = winner === this.player.team;
    this.audio.playRoundResult(playerWon);
    this._showBanner(
      winner === 'CT' ? 'VICTOIRE ANTITERRORISTE' : 'VICTOIRE TERRORISTE',
      reason,
      3.8
    );
    this._updateHUD();
  }

  _finishMatch() {
    this._exitLock();
    this.screen = 'end';
    const winner = this.score.CT >= GAME_CONFIG.roundsToWin ? 'CT' : 'T';
    const won = winner === this.player.team;
    $('me-kicker').textContent = won ? 'OPÉRATION RÉUSSIE' : 'OPÉRATION ÉCHOUÉE';
    $('me-title').textContent = won ? 'VICTOIRE' : 'DÉFAITE';
    $('me-title').style.color = won ? '#7ee787' : '#ff6b6b';
    $('me-score').textContent = `${this.score.CT} — ${this.score.T}`;
    $('me-stats').textContent = `Vos stats : ${this.player.kills} éliminations • ${this.player.deaths} morts • $${this.player.money}`;
    $('hud').classList.add('hidden');
    $('crosshair').classList.add('hidden');
    $('scope-overlay').classList.add('hidden');
    $('action-prompt').classList.add('hidden');
    $('scoreboard-overlay').classList.add('hidden');
    $('match-end').classList.remove('hidden');
  }

  _updatePlayer(dt) {
    const p = this.player;
    if (this.gamepad.connected && !p.alive) {
      if (this.gamepad.pressed(GP.START)) {
        this._openPause();
        return;
      }
      if (this.gamepad.held(GP.SELECT)) {
        this._renderScoreboard();
        $('scoreboard-overlay').classList.remove('hidden');
      } else if (!this.keys.has('Tab')) {
        $('scoreboard-overlay').classList.add('hidden');
      }
    }
    if (!p.alive) {
      // Caméra spectateur / Killcam
      if (!this.spectateBot || !this.spectateBot.alive) {
        this.spectateBot = this.bots.find((b) => b.team === p.team && b.alive) || this.bots.find((b) => b.alive) || null;
        this.killCamMode = false;
      }
      if (this.spectateBot) {
        if (this.killCamMode) {
          // Killcam perspective (POV)
          const eyePos = this.spectateBot.getEyePos();
          const pitch = this.spectateBot.pitch ?? 0;
          const yaw = this.spectateBot.yaw;

          if (Number.isFinite(eyePos.x) && Number.isFinite(eyePos.y) && Number.isFinite(eyePos.z) &&
            Number.isFinite(pitch) && Number.isFinite(yaw)) {
            this.camera.position.copy(eyePos);
            // Le modèle du bot regarde vers +Z (yaw), la caméra Three.js regarde vers -Z
            this.camera.rotation.set(pitch, yaw + Math.PI, 0, 'YXZ');
          } else {
            // Données du tueur invalides, fallback spectateur 3ème personne
            this.killCamMode = false;
          }
        }

        if (!this.killCamMode) {
          // Troisième personne spectateur
          const back = new THREE.Vector3(-Math.sin(this.spectateBot.yaw), 0.45, -Math.cos(this.spectateBot.yaw));
          this.camera.position.copy(this.spectateBot.pos).addScaledVector(back, 3.6).add(new THREE.Vector3(0, 2.0, 0));
          this.camera.lookAt(this.spectateBot.pos.x, this.spectateBot.pos.y + 1.4, this.spectateBot.pos.z);
        }
      }
      return;
    }

    // Régénération lente de la vie (style Warzone) après un délai sans dégât
    p.timeSinceDamage += dt;
    if (p.hp < 100 && p.timeSinceDamage >= GAME_CONFIG.healthRegenDelay) {
      p.hp = Math.min(100, p.hp + GAME_CONFIG.healthRegenRate * dt);
    }

    // Rechargement / cadences
    if (p.fireCooldown > 0) p.fireCooldown -= dt;
    if (p.reloadTimer > 0) {
      p.reloadTimer -= dt;
      if (p.reloadTimer <= 0) {
        const w = WEAPONS[p.activeId];
        const st = p.ammo[w.id];
        if (w && st) {
          const take = Math.min(w.magSize - st.mag, st.res);
          st.mag += take;
          st.res -= take;
        }
        this._updateHUD();
      }
    }

    // Tir automatique (souris verrouillée ou gâchette droite manette)
    if (this.mouseDown && this.pointerLocked) {
      const w = WEAPONS[p.activeId];
      if (w && w.auto && p.fireCooldown <= 0 && p.reloadTimer <= 0) {
        this._tryPlayerFire();
      }
    }

    // === ENTRÉES MANETTE EN JEU ===
    const gpConnected = this.gamepad.connected;
    let gpMoveFwd = 0;
    let gpMoveStrafe = 0;
    let gpPlantHold = false;

    if (gpConnected) {
      // Aim-assist léger (ralentissement + attraction douce vers ennemi proche du centre)
      let aimSlow = 1.0;
      const lookDir = new THREE.Vector3(0, 0, -1).applyQuaternion(this.camera.quaternion).normalize();
      if (this.gpAimAssist && this.gamepad.isRecentlyActive()) {
        let bestDot = 0.965; // ~15° cône
        let bestTarget = null;
        for (const b of this.bots) {
          if (!b.alive) continue;
          if (this.mode !== 'br' && b.team === p.team) continue;
          const bPos = b.getEyePos().add(new THREE.Vector3(0, -0.22, 0));
          const toB = bPos.clone().sub(this.camera.position);
          const dist = toB.length();
          if (dist > 55) continue;
          toB.divideScalar(dist);
          const dot = lookDir.dot(toB);
          if (dot > bestDot && this.map.hasLineOfSight(this.camera.position, bPos)) {
            bestDot = dot;
            bestTarget = bPos;
          }
        }
        if (bestTarget) {
          aimSlow = 0.56;
          if (this.gamepad.look.mag > 0.05 || this.gamepad.move.mag > 0.1) {
            const desired = bestTarget.clone().sub(this.camera.position).normalize();
            const dYaw = Math.atan2(-desired.x, -desired.z);
            let diffY = dYaw - p.yaw;
            while (diffY > Math.PI) diffY -= Math.PI * 2;
            while (diffY < -Math.PI) diffY += Math.PI * 2;
            const dPitch = Math.asin(Math.max(-1, Math.min(1, desired.y)));
            const assist = Math.min(1, dt * 3.8);
            p.yaw += diffY * assist * 0.5;
            p.pitch += (dPitch - p.pitch) * assist * 0.35;
          }
        }
      }

      // Stick droit : visée
      if (this.gamepad.look.mag > 0) {
        const scopeMult = p.scoped ? 0.38 : p.ads ? Math.max(0.5, (WEAPONS[p.activeId]?.adsFov || 72) / 72) : 1.0;
        const speedRad = this.gpSens * scopeMult * aimSlow;
        p.yaw -= this.gamepad.look.x * speedRad * dt;
        p.pitch -= this.gamepad.look.y * speedRad * 0.78 * dt;
        p.pitch = Math.max(-1.42, Math.min(1.42, p.pitch));
        this.viewModel.addSway(this.gamepad.look.x * 16, this.gamepad.look.y * 16);
      }

      // Stick gauche : déplacement analogique
      gpMoveStrafe = this.gamepad.move.x;
      gpMoveFwd = -this.gamepad.move.y;

      // Gâchette RT (R2) : tirer / lancer grenade / couteau
      if (this.gamepad.pressed(GP.RT)) {
        this.audio.ensureContext();
        if (p.activeId === 'he' || p.activeId === 'flash') {
          this._throwGrenade(p.activeId);
        } else {
          this._tryPlayerFire();
        }
      } else if (this.gamepad.held(GP.RT)) {
        const wNow = WEAPONS[p.activeId];
        if (wNow && wNow.auto && p.fireCooldown <= 0 && p.reloadTimer <= 0) {
          this._tryPlayerFire();
        }
      }

      // RB / LB : changer d'arme
      if (this.gamepad.pressed(GP.RB)) this._cycleWeapon(1);
      if (this.gamepad.pressed(GP.LB)) this._cycleWeapon(-1);

      // Croix directionnelle : accès rapide armes
      if (this.gamepad.pressed(GP.DPAD_UP) && p.primaryId) this._equipWeapon(p.primaryId);
      if (this.gamepad.pressed(GP.DPAD_RIGHT)) this._equipWeapon(p.pistolId);
      if (this.gamepad.pressed(GP.DPAD_DOWN)) this._equipWeapon('knife');
      if (this.gamepad.pressed(GP.DPAD_LEFT)) {
        if (p.activeId !== 'he' && p.heCount > 0) this._equipWeapon('he');
        else if (p.flashCount > 0) this._equipWeapon('flash');
      }

      // A : saut | B : toggle accroupi | L3 : sprint tactique (style Warzone)
      if (this.gamepad.pressed(GP.A) && p.onGround && this.phase !== 'buy') {
        p.velY = GAME_CONFIG.jumpVelocity;
        p.onGround = false;
      }
      if (this.gamepad.pressed(GP.B)) {
        this.gpCrouchToggle = !this.gpCrouchToggle;
      }
      if (this.gamepad.pressed(GP.L3)) {
        this._tryStartTacticalSprint('pad');
      }

      // X : contextuel — maintenir pour planter/désamorcer la C4, sinon recharger
      const canPlant = p.team === 'T' && p.hasBomb && !this.bombState.planted && !!this.map.getBombSiteAt(p.pos) && this.phase === 'live';
      const canDefuse = p.team === 'CT' && this.bombState.planted && !this.bombState.defused && p.pos.distanceTo(this.bombState.pos) < 3.0;
      if (canPlant || canDefuse) {
        gpPlantHold = this.gamepad.held(GP.X);
      } else if (this.gamepad.pressed(GP.X)) {
        if (!this._tryLootInteraction()) this._startReload();
      }

      // Y : Menu d'achat
      if (this.gamepad.pressed(GP.Y)) {
        this._openBuyMenu(true);
        return;
      }

      // Select / Share : tableau des scores
      if (this.gamepad.held(GP.SELECT)) {
        this._renderScoreboard();
        $('scoreboard-overlay').classList.remove('hidden');
      } else if (!this.keys.has('Tab')) {
        $('scoreboard-overlay').classList.add('hidden');
      }

      // Start / Options : Pause
      if (this.gamepad.pressed(GP.START)) {
        this._openPause();
        return;
      }
    }

    // Récupération recul
    p.recoilPitch = THREE.MathUtils.lerp(p.recoilPitch, 0, Math.min(1, dt * 8.5));
    p.recoilYaw = THREE.MathUtils.lerp(p.recoilYaw, 0, Math.min(1, dt * 8.5));
    p.spreadExtra = THREE.MathUtils.lerp(p.spreadExtra, 0, Math.min(1, dt * 5.2));

    // Mouvement physique ZQSD (AZERTY) + WASD (QWERTY) + Flèches + Stick gauche
    // Course par défaut, Shift = sprint, double-Shift = sprint tactique, Alt = marche tactique silencieuse
    let kbFwd = 0;
    let kbStrafe = 0;
    if (this.keys.has('KeyW') || this.keys.has('KeyZ') || this.keys.has('ArrowUp')) kbFwd += 1;
    if (this.keys.has('KeyS') || this.keys.has('ArrowDown')) kbFwd -= 1;
    if (this.keys.has('KeyD') || this.keys.has('ArrowRight')) kbStrafe += 1;
    if (this.keys.has('KeyA') || this.keys.has('KeyQ') || this.keys.has('ArrowLeft')) kbStrafe -= 1;
    const kbMoving = Math.abs(kbFwd) + Math.abs(kbStrafe) > 0;

    let fwd = gpMoveFwd + kbFwd;
    let strafe = gpMoveStrafe + kbStrafe;

    const padMag = Math.hypot(gpMoveFwd, gpMoveStrafe);
    const padMoving = padMag > 0.04;
    const padSilentWalk = padMoving && !kbMoving && padMag < 0.62;
    const padSprint = padMoving && !kbMoving && padMag >= 0.8;
    const shiftHeld = this.keys.has('ShiftLeft') || this.keys.has('ShiftRight');
    const altHeld = this.keys.has('AltLeft') || this.keys.has('AltRight');

    // Figé pendant la phase d'achat (on peut viser/acheter, pas se déplacer)
    if (this.phase === 'buy') {
      fwd = 0;
      strafe = 0;
    }

    p.crouching = this.keys.has('ControlLeft') || this.keys.has('KeyC') || this.gpCrouchToggle;
    p.walking = altHeld || padSilentWalk;

    // Visée (ADS) : maintien clic droit / LT pour toutes les armes (lunette complète pour l'AWP)
    const w = WEAPONS[p.activeId];
    const adsInput = this.aimHeld || (this.gamepad.connected && this.gamepad.held(GP.LT));
    const adsWanted = !!(w && w.adsFov) && adsInput && p.reloadTimer <= 0;
    p.ads = adsWanted;
    if (p.ads) p.tacSprintActive = false;
    const wantScoped = p.ads && !!w && !!w.hasScope;
    if (wantScoped !== p.scoped) {
      p.scoped = wantScoped;
      $('scope-overlay').classList.toggle('hidden', !p.scoped);
      $('crosshair').classList.toggle('hidden', p.scoped);
      this.viewModel.setVisible(!p.scoped);
    }

    const rawLen = Math.hypot(fwd, strafe);
    const isMoving = rawLen > 0.04;
    const forwardInput = fwd > 0.15;

    // Gestion du sprint tactique (double-Shift / L3) : durée limitée + recharge progressive
    if (p.tacSprintActive) {
      if (p.crouching || p.walking || p.scoped || !forwardInput) {
        p.tacSprintActive = false;
      } else if (p.tacSprintSource === 'key' && !shiftHeld) {
        p.tacSprintActive = false;
      } else if (p.tacSprintSource === 'pad' && padMag < 0.3) {
        p.tacSprintActive = false;
      }
    }
    if (p.tacSprintActive) {
      p.tacSprintStamina = Math.max(0, p.tacSprintStamina - dt);
      if (p.tacSprintStamina <= 0) p.tacSprintActive = false;
    } else {
      p.tacSprintStamina = Math.min(
        GAME_CONFIG.tacSprintDuration,
        p.tacSprintStamina + GAME_CONFIG.tacSprintRecharge * dt
      );
    }
    p.tacticalSprint = p.tacSprintActive && isMoving && forwardInput && !p.crouching && !p.walking && !p.ads;
    p.sprinting = !p.tacticalSprint && isMoving && forwardInput && !p.crouching && !p.walking && !p.ads && (shiftHeld || padSprint);

    let speed;
    if (p.crouching) speed = GAME_CONFIG.crouchSpeed;
    else if (p.walking) speed = GAME_CONFIG.tacticalWalkSpeed;
    else if (p.tacticalSprint) speed = GAME_CONFIG.tacticalSprintSpeed;
    else if (p.sprinting) speed = GAME_CONFIG.sprintSpeed;
    else speed = GAME_CONFIG.runSpeed;
    speed *= w ? w.moveSpeedMult : 1;
    if (p.scoped) speed *= 0.55;
    else if (p.ads) speed *= 0.68;

    let moveNorm = 0;
    if (rawLen > 0.04) {
      const clampedLen = Math.min(1, rawLen);
      fwd /= rawLen;
      strafe /= rawLen;
      const sin = Math.sin(p.yaw);
      const cos = Math.cos(p.yaw);
      const dx = (-sin * fwd + cos * strafe) * speed * clampedLen * dt;
      const dz = (-cos * fwd - sin * strafe) * speed * clampedLen * dt;
      p.pos.x += dx;
      p.pos.z += dz;
      moveNorm = (speed * clampedLen) / GAME_CONFIG.runSpeed;

      if (p.onGround && !p.walking && !p.crouching && clampedLen > 0.55) {
        this.stepDist += Math.hypot(dx, dz);
        const stepThreshold = p.tacticalSprint ? 2.9 : p.sprinting ? 2.6 : 2.3;
        if (this.stepDist > stepThreshold) {
          this.stepDist = 0;
          const zone = this.map.getZoneName(p.pos);
          const surf = zone !== 'Sable II' ? 'stone' : 'sand';
          const vol = p.tacticalSprint ? 1.25 : p.sprinting ? 1.1 : 1.0;
          this.audio.playFootstep(surf, null, vol);
        }
      }
    }

    // Gravité & collisions
    p.velY -= GAME_CONFIG.gravity * dt;
    p.pos.y += p.velY * dt;
    const h = p.crouching ? 1.26 : GAME_CONFIG.playerHeight;
    const col = this.map.resolvePosition(p.pos, GAME_CONFIG.playerRadius, h, p.velY);
    if (col.onGround) {
      p.velY = 0;
      p.onGround = true;
    }

    // Ramasser bombe tombée (si T)
    if (p.team === 'T' && this.bombState.dropped && !this.bombState.planted) {
      if (p.pos.distanceTo(this.bombState.pos) < 1.8) {
        p.hasBomb = true;
        this.bombState.dropped = false;
        this.bombState.mesh.visible = false;
        this._showBanner('C4 RÉCUPÉRÉE', 'Direction Site A ou B', 1.5);
      }
    }

    // Interaction E / X (manette) : Planter / Désamorcer
    const holdingE = this.keys.has('KeyE') || gpPlantHold;
    const actionKeyLabel = this.gamepad.isRecentlyActive() ? '[X]' : '[E]';
    const siteAt = this.map.getBombSiteAt(p.pos);
    let promptText = '';
    let progress = -1;

    if (p.team === 'T' && p.hasBomb && !this.bombState.planted && siteAt && this.phase === 'live') {
      if (holdingE) {
        p.plantProgress += dt / GAME_CONFIG.plantTime;
        promptText = `AMORÇAGE C4 — ${siteAt.label}...`;
        progress = p.plantProgress;
        if (p.plantProgress >= 1) {
          p.plantProgress = 0;
          this._plantBomb(p, siteAt.id);
        }
      } else {
        p.plantProgress = 0;
        promptText = `Maintenez ${actionKeyLabel} pour amorcer la C4 (${siteAt.label})`;
      }
    } else if (p.team === 'CT' && this.bombState.planted && !this.bombState.defused && p.pos.distanceTo(this.bombState.pos) < 3.0) {
      if (holdingE) {
        p.defuseProgress += dt / GAME_CONFIG.defuseTime;
        promptText = 'DÉSAMORÇAGE C4...';
        progress = p.defuseProgress;
        if (p.defuseProgress >= 1) {
          p.defuseProgress = 0;
          this._defuseBomb(p);
        }
      } else {
        p.defuseProgress = 0;
        promptText = `Maintenez ${actionKeyLabel} pour désamorcer la C4`;
      }
    } else {
      p.plantProgress = 0;
      p.defuseProgress = 0;
      if (this.phase === 'buy') {
        promptText = this.gamepad.isRecentlyActive()
          ? 'Appuyez sur [Y] pour ouvrir le menu d’achat'
          : 'Appuyez sur [B] pour ouvrir le menu d’achat';
      }
    }

    // Invite de ramassage quand on vise une caisse ou une arme au sol
    if (!promptText && this.screen === 'playing') {
      const tl = this._getTargetedLoot();
      if (tl) {
        const lw = WEAPONS[tl.weaponId];
        if (lw) {
          const key = this.gamepad.isRecentlyActive() ? '[X]' : '[Clic G]';
          promptText = `${tl.type === 'crate' ? 'Ouvrir la caisse' : 'Ramasser'} — ${lw.name} ${key}`;
        }
      }
    }

    const ap = $('action-prompt');
    if (promptText) {
      ap.classList.remove('hidden');
      $('action-text').textContent = promptText;
      $('action-bar-wrap').classList.toggle('hidden', progress < 0);
      if (progress >= 0) $('action-bar').style.width = `${Math.min(100, progress * 100)}%`;
    } else {
      ap.classList.add('hidden');
    }

    // Position caméra & rotation
    const eyeH = p.crouching ? GAME_CONFIG.playerCrouchEyeHeight : GAME_CONFIG.playerEyeHeight;
    this.camera.position.set(p.pos.x, p.pos.y + eyeH, p.pos.z);
    const euler = new THREE.Euler(
      Math.max(-1.45, Math.min(1.45, p.pitch + p.recoilPitch)),
      p.yaw + p.recoilYaw,
      0,
      'YXZ'
    );
    this.camera.quaternion.setFromEuler(euler);

    // Champ de vision : sprint (élargi), visée ADS (zoom), lunette AWP (22°)
    let targetFov;
    if (p.scoped) targetFov = 22;
    else if (p.ads) targetFov = (w && w.adsFov) || 50;
    else targetFov = 72 + (p.tacticalSprint ? 6 : p.sprinting ? 3 : 0);
    if (Math.abs(this.camera.fov - targetFov) > 0.05) {
      const k = (targetFov === 22 || this.camera.fov === 22) ? 1 : Math.min(1, dt * 12);
      this.camera.fov += (targetFov - this.camera.fov) * k;
      if (Math.abs(this.camera.fov - targetFov) < 0.06) this.camera.fov = targetFov;
      this.camera.updateProjectionMatrix();
    }

    // Animation arme + écartement dynamique du réticule (resserré en visée)
    this.viewModel.update(dt, p.onGround ? Math.min(1.6, moveNorm) : 0.15, p.ads && !p.scoped);
    const gapBase = 5 + moveNorm * 9 + p.spreadExtra * 260 + (p.onGround ? 0 : 12);
    const gap = p.ads && !p.scoped ? gapBase * 0.45 : gapBase;
    $('crosshair').style.setProperty('--gap', `${gap.toFixed(1)}px`);
  }

  _updateTimers(dt) {
    if (this.bannerTimer > 0) {
      this.bannerTimer -= dt;
      if (this.bannerTimer <= 0) $('round-banner').classList.add('hidden');
    }
    if (this.hitmarkerTimer > 0) {
      this.hitmarkerTimer -= dt;
      if (this.hitmarkerTimer <= 0) $('hitmarker').classList.add('hidden');
    }
    if (this.flashIntensity > 0) {
      this.flashIntensity = Math.max(0, this.flashIntensity - dt * 0.42);
      $('flash-overlay').style.opacity = Math.min(1, this.flashIntensity);
    }
    if (this.damageVignette > 0) {
      this.damageVignette = Math.max(0, this.damageVignette - dt * 1.9);
      $('damage-vignette').style.opacity = this.damageVignette;
    }

    // Phase de round (mode 4v4 tactique uniquement — en Battle Royale, pas de manches)
    if (this.mode !== 'br') {
      if (this.phase === 'buy') {
        this.phaseTimer -= dt;
        if (this.phaseTimer <= 0) {
          this.phase = 'live';
          this.phaseTimer = GAME_CONFIG.roundTime;
          if (this.screen === 'buy') this._closeBuyMenu(true);
          this._showBanner('GO ! GO ! GO !', 'Manche en cours', 1.4);
        }
      } else if (this.phase === 'live') {
        if (this.bombState.planted && !this.bombState.defused && !this.bombState.exploded) {
          this.bombState.timer -= dt;
          const urgency = 1 - Math.max(0, this.bombState.timer / GAME_CONFIG.bombTimer);
          const interval = Math.max(0.14, 1.0 - urgency * 0.88);
          this.bombState.beepAcc += dt;
          if (this.bombState.beepAcc >= interval) {
            this.bombState.beepAcc = 0;
            this.bombState.led.visible = !this.bombState.led.visible;
            this.audio.playBombBeep(urgency);
          }
          if (this.bombState.timer <= 0) {
            this.bombState.exploded = true;
            this.bombState.mesh.visible = false;
            this.audio.playExplosion();
            this._spawnParticles(this.bombState.pos, 0xff7722, 42, 16);
            this._spawnParticles(this.bombState.pos, 0x333333, 28, 10);
            // Dégâts de zone C4
            for (const a of this.allActors) {
              if (!a.alive) continue;
              const d = a.pos.distanceTo(this.bombState.pos);
              if (d < 22) {
                const dmg = Math.round(180 * (1 - d / 24));
                if (a.isPlayer) this._damagePlayer(dmg, null, { name: 'Bombe C4' }, false);
                else {
                  const killed = a.takeDamage(dmg, false);
                  if (killed) this._onKill(null, a, { name: 'Bombe C4', killReward: 0 }, false);
                }
              }
            }
            this._endRound('T', 'La cible a été détruite !');
          }
        } else {
          this.phaseTimer -= dt;
          if (this.phaseTimer <= 0) {
            this._endRound('CT', 'Temps écoulé !');
          }
        }
      } else if (this.phase === 'post') {
        this.phaseTimer -= dt;
        if (this.phaseTimer <= 0) {
          if (this.score.CT >= GAME_CONFIG.roundsToWin || this.score.T >= GAME_CONFIG.roundsToWin) {
            this._finishMatch();
          } else {
            this.roundNumber++;
            this._startRound();
          }
        }
      }
    }
  }

  _updateFX(dt) {
    for (let i = this.tracers.length - 1; i >= 0; i--) {
      const t = this.tracers[i];
      t.life -= dt;
      t.mesh.material.opacity = Math.max(0, t.life / 0.065);
      if (t.life <= 0) {
        this.scene.remove(t.mesh);
        t.mesh.geometry?.dispose();
        t.mesh.material?.dispose();
        this.tracers.splice(i, 1);
      }
    }

    for (let i = this.particles.length - 1; i >= 0; i--) {
      const p = this.particles[i];
      p.life -= dt;
      p.vel.y -= 14 * dt;
      p.mesh.position.addScaledVector(p.vel, dt);
      if (p.mesh.position.y < 0.05) {
        p.mesh.position.y = 0.05;
        p.vel.y *= -0.3;
        p.vel.x *= 0.7;
        p.vel.z *= 0.7;
      }
      p.mesh.material.opacity = Math.max(0, p.life / p.maxLife);
      if (p.life <= 0) {
        this.scene.remove(p.mesh);
        p.mesh.material?.dispose();
        this.particles.splice(i, 1);
      }
    }

    for (let i = this.grenades.length - 1; i >= 0; i--) {
      const g = this.grenades[i];
      g.timer -= dt;
      g.vel.y -= 18 * dt;
      g.mesh.position.addScaledVector(g.vel, dt);
      // Rebond sol
      if (g.mesh.position.y < 0.12) {
        g.mesh.position.y = 0.12;
        g.vel.y *= -0.45;
        g.vel.x *= 0.72;
        g.vel.z *= 0.72;
      }
      // Rebond murs
      const prevX = g.mesh.position.x;
      const prevZ = g.mesh.position.z;
      this.map.resolvePosition(g.mesh.position, 0.15, 0.25, g.vel.y);
      if (Math.abs(g.mesh.position.x - prevX) > 0.001) g.vel.x *= -0.5;
      if (Math.abs(g.mesh.position.z - prevZ) > 0.001) g.vel.z *= -0.5;

      if (g.timer <= 0) {
        this._detonateGrenade(g);
        this.grenades.splice(i, 1);
      }
    }
  }

  _setHudText(id, value) {
    const el = $(id);
    const s = String(value);
    if (el.textContent !== s) el.textContent = s;
  }

  _updateHUD() {
    const p = this.player;
    const isBR = this.mode === 'br';
    const tEl = $('round-timer');
    $('bomb-badge').classList.toggle('hidden', !this.bombState.planted);

    if (isBR) {
      const aliveBots = this.bots.filter((b) => b.alive).length;
      const eliminated = this.bots.length - aliveBots;
      $('ct-score').textContent = p.kills;
      $('t-score').textContent = eliminated;
      $('ct-alive').textContent = p.alive ? 1 : 0;
      $('t-alive').textContent = aliveBots;
      const timeTxt = `👥 ${(p.alive ? 1 : 0) + aliveBots}`;
      if (tEl.textContent !== timeTxt) tEl.textContent = timeTxt;
      tEl.classList.remove('danger');
      $('round-phase').textContent = 'BATTLE ROYALE';
    } else {
      $('ct-score').textContent = this.score.CT;
      $('t-score').textContent = this.score.T;
      $('ct-alive').textContent = this.allActors.filter((a) => a.team === 'CT' && a.alive).length;
      $('t-alive').textContent = this.allActors.filter((a) => a.team === 'T' && a.alive).length;

      const timerSec = this.bombState.planted ? Math.max(0, this.bombState.timer) : Math.max(0, this.phaseTimer);
      const mm = String(Math.floor(timerSec / 60)).padStart(2, '0');
      const ss = String(Math.floor(timerSec % 60)).padStart(2, '0');
      const timeTxt = `${mm}:${ss}`;
      if (tEl.textContent !== timeTxt) tEl.textContent = timeTxt;
      tEl.classList.toggle('danger', this.bombState.planted || timerSec <= 15);
      $('round-phase').textContent =
        this.phase === 'buy' ? 'ACHAT' : this.phase === 'post' ? 'FIN ROUND' : `ROUND ${this.roundNumber}`;
    }

    const hpEl = $('hp-value');
    const hpTxt = String(Math.ceil(p.hp));
    if (hpEl.textContent !== hpTxt) hpEl.textContent = hpTxt;
    hpEl.classList.toggle('low', p.hp <= 25);
    this._setHudText('armor-value', Math.round(p.armor));
    this._setHudText('money-value', `$${p.money}`);
    $('bomb-carry-badge').classList.toggle('hidden', !p.hasBomb);
    this._setHudText('zone-label', this.map.getZoneName(p.pos));

    const w = WEAPONS[p.activeId];
    if (w) {
      this._setHudText('weapon-name', w.name);
      const st = p.ammo[w.id];
      this._setHudText('ammo-mag', w.magSize > 0 ? (st ? st.mag : 0) : '∞');
      this._setHudText('ammo-res', w.magSize > 0 ? (st ? st.res : 0) : '—');
    } else if (p.activeId === 'he') {
      this._setHudText('weapon-name', 'Grenade HE');
      this._setHudText('ammo-mag', p.heCount);
      this._setHudText('ammo-res', '1');
    } else if (p.activeId === 'flash') {
      this._setHudText('weapon-name', 'Flashbang');
      this._setHudText('ammo-mag', p.flashCount);
      this._setHudText('ammo-res', '2');
    }

    // Barre d'armes (reconstruite uniquement si son contenu change)
    const strip = $('weapon-strip');
    const entries = [
      p.primaryId ? { key: '1', id: p.primaryId, label: WEAPONS[p.primaryId].name } : null,
      { key: '2', id: p.pistolId, label: WEAPONS[p.pistolId].name },
      { key: '3', id: 'knife', label: 'Couteau' },
      p.heCount > 0 ? { key: '4', id: 'he', label: `HE (${p.heCount})` } : null,
      p.flashCount > 0 ? { key: '5', id: 'flash', label: `Flash (${p.flashCount})` } : null,
    ].filter(Boolean);
    const stripSig = `${p.activeId}|${entries.map((e) => `${e.key}:${e.id}:${e.label}`).join('|')}`;
    if (stripSig !== this._stripSig) {
      this._stripSig = stripSig;
      strip.innerHTML = '';
      for (const en of entries) {
        const div = document.createElement('div');
        div.className = `ws-item${p.activeId === en.id ? ' active' : ''}`;
        div.innerHTML = `<span class="ws-key">${en.key}</span>${en.label}`;
        strip.appendChild(div);
      }
    }
  }

  _renderScoreboard() {
    const ctHead = document.querySelector('.score-header .sh-team.ct');
    const tHead = document.querySelector('.score-header .sh-team.t');
    const midHead = document.querySelector('.score-header .sh-mid');
    const fillRows = (rows, bodyId) => {
      const tbody = $(bodyId);
      tbody.innerHTML = '';
      for (const a of rows) {
        const tr = document.createElement('tr');
        tr.className = `${a.isPlayer ? 'is-player' : ''} ${a.alive ? '' : 'dead'}`;
        tr.innerHTML = `<td>${a.name}${a.hasBomb ? ' [C4]' : ''}</td><td>${a.alive ? 'Vivant' : 'Mort'}</td><td>${a.kills}</td><td>${a.deaths}</td><td>$${a.money}</td>`;
        tbody.appendChild(tr);
      }
    };

    if (this.mode === 'br') {
      const aliveBots = this.bots.filter((b) => b.alive).length;
      const aliveTotal = (this.player.alive ? 1 : 0) + aliveBots;
      if (ctHead) ctHead.innerHTML = `BATTLE ROYALE — <span id="sb-full-ct">${aliveTotal} SURVIVANT(S)</span>`;
      if (tHead) tHead.innerHTML = `<span id="sb-full-t">${this.player.kills}</span> — VOS ÉLIMINATIONS`;
      if (midHead) midHead.innerHTML = 'SABLE II • FREE-FOR-ALL';
      const rows = [...this.allActors].sort((a, b) => b.kills - a.kills || a.deaths - b.deaths);
      fillRows(rows, 'sb-ct-body');
      fillRows([], 'sb-t-body');
      return;
    }

    if (ctHead) ctHead.innerHTML = `DÉFENSEURS — <span id="sb-full-ct">${this.score.CT}</span>`;
    if (tHead) tHead.innerHTML = `<span id="sb-full-t">${this.score.T}</span> — ASSAILLANTS`;
    if (midHead) midHead.innerHTML = `SABLE II • ROUND <span id="sb-full-round">${this.roundNumber}</span>`;
    fillRows(
      this.allActors.filter((a) => a.team === 'CT').sort((a, b) => b.kills - a.kills || a.deaths - b.deaths),
      'sb-ct-body'
    );
    fillRows(
      this.allActors.filter((a) => a.team === 'T').sort((a, b) => b.kills - a.kills || a.deaths - b.deaths),
      'sb-t-body'
    );
  }

  _renderRadar() {
    const ctx = this.radarCtx;
    const S = 168;
    const cx = S / 2;
    const cy = S / 2;
    const scale = 1.9;

    ctx.clearRect(0, 0, S, S);
    ctx.fillStyle = '#182028';
    ctx.fillRect(0, 0, S, S);

    ctx.save();
    ctx.translate(cx, cy);
    // Rotation pour que l'avant du joueur soit en haut
    ctx.rotate(this.player.yaw);

    const px = this.player.pos.x;
    const pz = this.player.pos.z;

    // Murs / caisses (ne dessine que ceux proches du radar : rayon visible ≈ 44 m)
    const RADAR_CULL = 60;
    for (const w of this.map.radarWalls) {
      const rx = w.x - px;
      const rz = w.z - pz;
      if (rx > RADAR_CULL || rx + w.w < -RADAR_CULL || rz > RADAR_CULL || rz + w.d < -RADAR_CULL) continue;
      ctx.fillStyle = w.kind === 'crate' ? '#8b6a43' : w.kind === 'door' ? '#9e5c3f' : '#3a4652';
      ctx.fillRect(rx * scale, rz * scale, w.w * scale, w.d * scale);
    }

    // Sites A & B
    ctx.font = 'bold 11px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    for (const s of this.map.bombSites) {
      const sx = (s.center.x - px) * scale;
      const sz = (s.center.z - pz) * scale;
      ctx.fillStyle = 'rgba(235, 88, 65, 0.25)';
      ctx.beginPath();
      ctx.arc(sx, sz, s.radius * scale, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = '#ff8a65';
      ctx.fillText(s.id, sx, sz);
    }

    // Bombe C4
    if (this.bombState.planted || this.bombState.dropped) {
      const bx = (this.bombState.pos.x - px) * scale;
      const bz = (this.bombState.pos.z - pz) * scale;
      ctx.fillStyle = '#ff2222';
      ctx.fillRect(bx - 3.5, bz - 3.5, 7, 7);
    }

    // Bots
    for (const b of this.bots) {
      if (!b.alive) continue;
      const isAlly = this.mode !== 'br' && b.team === this.player.team;
      const dist = b.pos.distanceTo(this.player.pos);
      if (dist > 44) continue; // hors du cercle du radar : rien à dessiner
      // Les ennemis n'apparaissent que s'ils sont proches ou visibles
      // (test de ligne de vue mis en cache 0.25 s)
      if (!isAlly && dist > 28) {
        const now = performance.now();
        if (!b._radarLos || now - b._radarLos.t > 250) {
          b._radarLos = { t: now, vis: this.map.hasLineOfSight(this.camera.position, b.getEyePos()) };
        }
        if (!b._radarLos.vis) continue;
      }
      ctx.fillStyle = isAlly ? '#5ca9e6' : '#ef5350';
      ctx.beginPath();
      ctx.arc((b.pos.x - px) * scale, (b.pos.z - pz) * scale, 3.6, 0, Math.PI * 2);
      ctx.fill();
    }

    ctx.restore();

    // Cône joueur
    ctx.fillStyle = '#fff';
    ctx.beginPath();
    ctx.moveTo(cx, cy - 6);
    ctx.lineTo(cx - 4, cy + 4);
    ctx.lineTo(cx + 4, cy + 4);
    ctx.closePath();
    ctx.fill();
  }

  _handleGamepadMenus(dt) {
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
        this._selectMode(this.mode === 'br' ? '4v4' : 'br');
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
  }

  // Résolution adaptative : si le GPU peine, on réduit la résolution interne
  // du canvas (entre 0.55x et la résolution max) pour garder un framerate fluide.
  _adaptResolution(dt) {
    this._perfTime += dt;
    this._perfFrames++;
    if (this._perfTime < 2) return;
    const fps = this._perfFrames / this._perfTime;
    this._perfTime = 0;
    this._perfFrames = 0;
    let target = this._pixelRatio;
    if (fps < 45) target = Math.max(0.55, this._pixelRatio - 0.15);
    else if (fps > 57) target = Math.min(this._maxPixelRatio, this._pixelRatio + 0.05);
    if (Math.abs(target - this._pixelRatio) > 0.01) {
      this._pixelRatio = target;
      this.renderer.setPixelRatio(target);
    }
  }

  _loop(now) {
    const dt = Math.min(0.05, (now - this.lastTime) / 1000);
    this.lastTime = now;

    this.gamepad.poll();

    if (this.screen === 'menu') {
      this._handleGamepadMenus(dt);
      const t = now * 0.00018;
      this.camera.position.set(Math.sin(t) * 28, 17 + Math.sin(t * 1.6) * 2, Math.cos(t) * 26);
      this.camera.lookAt(0, 1.8, -8);
    } else if (this.screen === 'playing') {
      this._updateTimers(dt);
      this._updatePlayer(dt);
      if (this.map?.updateShadowFocus && this.map.updateShadowFocus(this.player.pos)) {
        this.renderer.shadowMap.needsUpdate = true;
      }
      const ctx = this._botContext();
      for (const b of this.bots) b.update(dt, ctx);
      this._updateLoot(dt);
      this._updateFX(dt);
      this._hudTimer += dt;
      if (this._hudTimer >= 0.1) {
        this._hudTimer = 0;
        this._updateHUD();
      }
      this._radarTimer += dt;
      if (this._radarTimer >= 0.08) {
        this._radarTimer = 0;
        this._renderRadar();
      }
    } else if (this.screen === 'buy') {
      this._handleGamepadMenus(dt);
      // Les bots et timers continuent pendant l'achat
      this._updateTimers(dt);
      if (this.map?.updateShadowFocus && this.map.updateShadowFocus(this.player.pos)) {
        this.renderer.shadowMap.needsUpdate = true;
      }
      const ctx = this._botContext();
      for (const b of this.bots) b.update(dt, ctx);
      this._updateLoot(dt);
      this._updateFX(dt);
      this._hudTimer += dt;
      if (this._hudTimer >= 0.1) {
        this._hudTimer = 0;
        this._updateHUD();
      }
    } else {
      this._handleGamepadMenus(dt);
    }

    // En pause / fin de match, le dernier rendu reste affiché : inutile de redessiner.
    if (this.screen !== 'paused' && this.screen !== 'end') {
      this._adaptResolution(dt);
      this.renderer.render(this.scene, this.camera);
    }
    requestAnimationFrame((t) => this._loop(t));
  }
}

window.addEventListener('DOMContentLoaded', () => {
  new StrikeArenaGame();
});
