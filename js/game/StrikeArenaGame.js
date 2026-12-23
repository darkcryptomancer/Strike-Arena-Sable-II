// Cœur du jeu : état global, rendu, boucle de jeu et résolution adaptative
import * as THREE from 'three';
import { loadAllAssets } from '../core/assets.js';
import { AudioEngine } from '../core/audio.js';
import { GAME_CONFIG, WEAPONS } from '../core/config.js';
import { GamepadManager } from '../core/gamepad.js';
import { Announcer } from '../core/voice.js';
import { PlayerProfile } from '../core/profile.js';
import { applyI18n, setLanguage, tr } from '../core/i18n.js';
import { WeaponViewModel } from '../entities/weapons/index.js';
import { $ } from '../ui/dom.js';
import { TacticalMap } from '../world/map/index.js';

export class StrikeArenaGame {
  constructor() {
    this.container = $('game-container');
    this.audio = new AudioEngine();
    // Profil persistant : crédits, XP, inventaire, statistiques (localStorage)
    this.profile = new PlayerProfile();
    // Anglais par défaut, français en option (Paramètres)
    setLanguage(this.profile.data.language || 'en');
    this.raycaster = new THREE.Raycaster();

    // État global
    this.screen = 'loading'; // loading | menu | playing | paused | buy | end
    this.difficulty = 'easy';
    this.mode = 'br'; // 'br' (Battle Royale FFA) | 'duo' (Battle Royale par binômes)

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
    this.floatingTexts = []; // nombres de dégâts / XP au-dessus des ennemis
    this.grenades = [];
    this.shellCasings = [];
    this.keys = new Set();
    this.mouseDown = false;
    this.aimHeld = false;
    this.pointerLocked = false;
    this.hitmarkerTimer = 0;
    this.flashIntensity = 0;
    this.damageVignette = 0;
    this.damageDirTimer = 0;
    this.damageDirSource = null;
    this.bannerTimer = 0;
    this.stepDist = 0;
    this.spectateBot = null;
    this.killCamMode = false;
    this.killCamTimer = 0;
    this.killCamCorpse = null;
    this.mapOpen = false;
    this._playerSpeed = 0; // vitesse horizontale du joueur (évasion des tirs de bots)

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

    // Annonceur vocal (synthèse vocale du navigateur)
    this.announcer = new Announcer();
    // Les annonces vocales passent par le dictionnaire de langue
    const announce = this.announcer.say.bind(this.announcer);
    this.announcer.say = (text, opts) => announce(tr(text), opts);

    this._initRenderer();
    this._bindUI();
    applyI18n();
    this._renderCredits();
    this._boot();
  }
}

  // Helpers
  StrikeArenaGame.prototype._isBRMode = function (mode = this.mode) {
    return mode === 'br' || mode === 'duo';
  };

  // Deux acteurs sont alliés s'ils partagent le même binôme (Duo) ou la même équipe (mode tactique legacy)
  StrikeArenaGame.prototype._isAllyActor = function (a, b = this.player) {
    if (!a || !b || a === b) return false;
    if (this.mode === 'duo') return a.squadId != null && a.squadId === b.squadId;
    if (this.mode === 'br') return false;
    return a.team === b.team;
  };

  StrikeArenaGame.prototype.getEnemies = function (team, caller) {
    if (this.phase === 'post') return [];

    // En Battle Royale (FFA ou Duo), on cible tous les acteurs vivants sauf soi-même
    // et, en Duo, les membres de son propre binôme.
    if (this.player.team === 'BR' || this.mode === 'br' || this.mode === 'duo') {
      let list = this.allActors.filter((a) => a.alive && a.id !== caller?.id);
      if (this.mode === 'duo' && caller && caller.squadId != null) {
        list = list.filter((a) => a.squadId !== caller.squadId);
      }
      // Trêve après le largage : les bots s'ignorent entre eux (le joueur reste une cible)
      if (caller && !caller.isPlayer && this.brCalmTimer > 0) {
        return list.filter((a) => a.isPlayer);
      }
      return list;
    }

    return this.allActors.filter((a) => a.team !== team && a.alive);
  };

StrikeArenaGame.prototype._boot = async function () {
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
    this._applyEquippedCosmetics();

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
    // Répliques vocales enregistrées (assets/sfx/voice), si présentes
    this.announcer.loadLines?.();

    this.lastTime = performance.now();
    requestAnimationFrame((t) => this._loop(t));
  };

StrikeArenaGame.prototype._createPlayerState = function () {
    return {
      id: -1,
      name: 'Vous',
      isPlayer: true,
      team: 'CT',
      alive: true,
      hp: 100,
      armor: 0,
      hasHelmet: false,
      plates: 0, // plaques d'armure transportées (style Warzone)
      plateTimer: 0,
      money: GAME_CONFIG.startMoney,
      kills: 0,
      deaths: 0,
      hasBomb: false,
      squadId: null, // identifiant de binôme (Battle Royale Duo : 0 = escouade du joueur)
      pos: new THREE.Vector3(0, 0, -37),
      velY: 0,
      onGround: true,
      mantleTimer: 0,
      climbLadder: null,
      climbDist: 0,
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
      // Largage en parachute (Battle Royale) : null | 'freefall' | 'canopy'
      dropState: null,
      dropAlt: 0,
      dropCutCooldown: 0,
    };
  };

StrikeArenaGame.prototype._initRenderer = function () {
    this.scene = new THREE.Scene();
    this.camera = new THREE.PerspectiveCamera(72, window.innerWidth / window.innerHeight, 0.1, 1000);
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

    // Ombre du joueur : volume invisible à l'écran (aucune écriture couleur /
    // profondeur) mais bien présent dans la shadow map.
    const shadowGeo = new THREE.CapsuleGeometry(0.34, 1.15, 4, 8);
    shadowGeo.translate(0, 0.915, 0); // base aux pieds
    this.playerShadow = new THREE.Mesh(
      shadowGeo,
      new THREE.MeshBasicMaterial({ colorWrite: false, depthWrite: false })
    );
    this.playerShadow.castShadow = true;
    this.playerShadow.frustumCulled = false;
    this.scene.add(this.playerShadow);

    window.addEventListener('resize', () => {
      this.camera.aspect = window.innerWidth / window.innerHeight;
      this.camera.updateProjectionMatrix();
      this.renderer.setSize(window.innerWidth, window.innerHeight);
    });

    this.radarCtx = $('radar-canvas').getContext('2d');
  };

StrikeArenaGame.prototype._requestLock = function () {
    if (this.renderer.domElement.requestPointerLock) {
      const res = this.renderer.domElement.requestPointerLock();
      if (res && typeof res.catch === 'function') res.catch(() => {});
    }
  };

StrikeArenaGame.prototype._exitLock = function () {
    if (document.pointerLockElement && document.exitPointerLock) {
      document.exitPointerLock();
    }
  };

StrikeArenaGame.prototype._loop = function (now) {
    const dt = Math.min(0.05, (now - this.lastTime) / 1000);
    this.lastTime = now;

    this.gamepad.poll();

    if (this.screen === 'menu') {
      this._handleGamepadMenus(dt);
      const t = now * 0.00018;
      this.camera.position.set(Math.sin(t) * 28, 17 + Math.sin(t * 1.6) * 2, Math.cos(t) * 26);
      this.camera.lookAt(0, 1.8, -8);
    } else if (this.screen === 'playing') {
      if (this.mapOpen) {
        // Carte tactique ouverte : le jeu est figé, on ne gère que sa fermeture
        this._updateTacMapInput();
      } else {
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
      this.audio.stopTacSprintLoop();
      this.audio.stopWindLoop();
      this._handleGamepadMenus(dt);
    }

    // En pause / fin de match, le dernier rendu reste affiché : inutile de redessiner.
    if (this.screen !== 'paused' && this.screen !== 'end') {
      this._adaptResolution(dt);
      this.renderer.render(this.scene, this.camera);
    }
    requestAnimationFrame((t) => this._loop(t));
  };

  // Résolution adaptative : si le GPU peine, on réduit la résolution interne
  // du canvas (entre 0.55x et la résolution max) pour garder un framerate fluide.
StrikeArenaGame.prototype._adaptResolution = function (dt) {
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
  };
