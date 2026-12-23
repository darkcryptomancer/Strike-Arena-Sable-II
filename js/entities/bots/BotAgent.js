// Agent IA : état, dégâts et cycle de vie du bot
import * as THREE from 'three';
import { BUY_ORDER_BY_TEAM, DIFFICULTY_PRESETS, GAME_CONFIG, WEAPONS } from '../../core/config.js';
import { CHARACTER_MODEL_VARIANTS } from '../../core/assets.js';
import { ENEMY_GLB_WEAPONS } from './constants.js';

// Palette des bots en Battle Royale (chacun une couleur différente)
const BOT_COLORS = [0xe4572e, 0x2e9be4, 0x7bc043, 0xf3b72f, 0xb05ad2, 0x3fbfae, 0xe05a8e, 0x8d6e4d];

export class BotAgent {
  constructor(id, name, team, scene, map, difficultyKey, textures, models, modelAnimations, squadId = null, modelVariant = null) {
    this.id = id;
    this.name = name;
    this.team = team;
    this.squadId = squadId; // binôme (Battle Royale Duo : 0 = escouade du joueur)
    this.scene = scene;
    this.map = map;
    this.difficultyKey = difficultyKey;
    this.diff = DIFFICULTY_PRESETS[difficultyKey] || DIFFICULTY_PRESETS.normal;
    this.mixer = null;
    this.actions = {};
    this.currentAnim = null;
    this.tintMaterials = [];
    // Apparence variée : chaque bot reçoit un des personnages du pack
    // (ou une variante imposée, ex. cadavre du joueur en killcam)
    this.modelVariant = modelVariant || CHARACTER_MODEL_VARIANTS[Math.floor(Math.random() * CHARACTER_MODEL_VARIANTS.length)];

    this.isPlayer = false;
    this.alive = true;
    this.maxHp = Math.round(100 * this.diff.hpMult);
    this.hp = this.maxHp;
    this.armor = 0;
    this.hasHelmet = false;
    this.timeSinceDamage = 0;
    this.money = GAME_CONFIG.startMoney;
    this.kills = 0;
    this.deaths = 0;
    this.hasBomb = false;

    // Tout le monde démarre avec un pistolet de base (USP pour les CT, Glock sinon)
    this.weaponId = team === 'CT' ? 'usp' : 'glock';
    this.mag = WEAPONS[this.weaponId].magSize;
    this.reserve = WEAPONS[this.weaponId].reserveAmmo;
    this.fireCooldown = 0;
    this.reloadTimer = 0;
    this.burstLeft = 0;
    this.burstPause = 0;

    this.pos = new THREE.Vector3();
    this.velY = 0;
    this.yaw = 0;
    this.pitch = 0;
    this.speed = 4.0 * this.diff.speedMult;

    this.path = [];
    this.pathRecalcTimer = 0;
    this.targetNodeId = null;
    this.strafeDir = Math.random() < 0.5 ? -1 : 1;
    this.strafeTimer = 1.2;
    this.enemyTarget = null;
    this._detectedEnemy = null;
    this._detectTimer = 0;
    this.seeEnemyTimer = 0;
    this.blindTimer = 0;
    this.hitFlashTimer = 0;
    this.suppressed = 0;
    this.stepTimer = 0;
    this.walkPhase = Math.random() * 6;
    this.muzzleFlashTimer = 0;
    this.deathTimer = 0;
    this.plantProgress = 0;
    this.defuseProgress = 0;
    this.lastKnownEnemyPos = null;
    this.chaseTimer = 0;
    this.stuckTimer = 0;
    this.avoidTimer = 0;
    this.avoidFailed = false;
    this.jumpCooldown = 0;
    this.holdTimer = 0;
    this.holdYaw = 0;
    this.lastPos = new THREE.Vector3();
    this.lastLastPos = new THREE.Vector3();

    this._buildMesh(textures, models, modelAnimations);
    this._buildNameplate();
  }
}

// Étiquette de pseudo au-dessus du bot (masquée quand il est mort)
BotAgent.prototype._buildNameplate = function () {
    if (typeof document === 'undefined' || !this.group) return;
    const canvas = document.createElement('canvas');
    canvas.width = 256;
    canvas.height = 64;
    const ctx = canvas.getContext('2d');
    // Réduit la police si le pseudo est long (les tags gamer peuvent faire 15+ caractères)
    let fontSize = 34;
    do {
      ctx.font = `bold ${fontSize}px Arial, sans-serif`;
      fontSize -= 2;
    } while (ctx.measureText(this.name).width > 236 && fontSize > 14);
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.lineWidth = 7;
    ctx.strokeStyle = 'rgba(0,0,0,0.85)';
    ctx.strokeText(this.name, 128, 34);
    ctx.fillStyle = this.squadId === 0 ? '#5ca9e6' : '#f2f4f7';
    ctx.fillText(this.name, 128, 34);

    const tex = new THREE.CanvasTexture(canvas);
    tex.colorSpace = THREE.SRGBColorSpace;
    const sprite = new THREE.Sprite(new THREE.SpriteMaterial({ map: tex, transparent: true, depthWrite: false }));
    sprite.scale.set(1.5, 0.375, 1);
    sprite.position.set(0, 2.15, 0);
    sprite.visible = this.alive;
    this.nameplate = sprite;
    this.nameplateTexture = tex;
    this.group.add(sprite);
  };

BotAgent.prototype.respawn = function (spawnPos) {
    this.alive = true;
    if (this.nameplate) this.nameplate.visible = true;
    this.maxHp = Math.round(100 * this.diff.hpMult);
    this.hp = this.maxHp;
    this.timeSinceDamage = 0;
    this.pos.copy(spawnPos);
    this.lastPos.copy(spawnPos);
    this.lastLastPos.copy(spawnPos);
    this.velY = 0;
    this.onGround = spawnPos.y <= 0.01;
    if (this.canopy) this.canopy.visible = false;
    this.yaw = Number.isFinite(spawnPos.x) && Number.isFinite(spawnPos.z)
      ? Math.atan2(-spawnPos.x, -spawnPos.z) // Face au centre de la carte
      : 0;
    this.pitch = 0;
    this.path = [];
    this.targetNodeId = null;
    this.enemyTarget = null;
    this._detectedEnemy = null;
    this._detectTimer = 0;
    this.seeEnemyTimer = 0;
    this.blindTimer = 0;
    this.fireCooldown = 0.25;
    this.reloadTimer = 0;
    this.burstLeft = 0;
    this.burstPause = 0;
    this.suppressed = 0;
    this.plantProgress = 0;
    this.defuseProgress = 0;
    this.deathTimer = 0;
    this.lastKnownEnemyPos = null;
    this.chaseTimer = 0;

    const w = WEAPONS[this.weaponId] || WEAPONS.usp;
    this.mag = w.magSize;
    this.reserve = w.reserveAmmo;

    this.group.visible = true;
    this.group.position.copy(this.pos);
    this.group.rotation.set(0, this.yaw, 0);
    if (this.c4Pack) this.c4Pack.visible = this.hasBomb;
    this._syncModelWeapon();
    if (this.mixer) {
      this.currentAnim = null;
      this._playAnim('Idle');
    }
  };

BotAgent.prototype.buyForRound = function () {
    // Armure si budget confortable
    if (!this.hasHelmet && this.money >= 1600) {
      this.money -= 1000;
      this.armor = 100;
      this.hasHelmet = true;
    }
    const order = BUY_ORDER_BY_TEAM[this.team];
    const current = WEAPONS[this.weaponId];
    const currentScore = current ? current.price : 0;

    for (let i = order.length - 1; i >= 0; i--) {
      const wid = order[i];
      const w = WEAPONS[wid];
      if (w.price > currentScore && this.money >= w.price) {
        // Évite de prendre trop d'AWP
        if (wid === 'awp' && Math.random() > 0.28) continue;
        this.money -= w.price;
        this.weaponId = wid;
        this.mag = w.magSize;
        this.reserve = w.reserveAmmo;
        this._syncModelWeapon();
        break;
      }
    }
  };

BotAgent.prototype._tintColor = function () {
    if (this.team !== 'BR') {
      // Mode tactique legacy : couleur d'équipe avec une nuance par bot
      const base = new THREE.Color(this.team === 'CT' ? 0x3b7ec2 : 0xc44b32);
      return base.offsetHSL(0, 0, ((this.id % 3) - 1) * 0.07).getHex();
    }
    // Battle Royale Duo : les deux membres d'un binôme partagent la même couleur
    if (this.squadId != null) return BOT_COLORS[this.squadId % BOT_COLORS.length];
    // Battle Royale : une couleur franche par combattant
    return BOT_COLORS[(this.id - 1) % BOT_COLORS.length];
  };

BotAgent.prototype._wantsWeapon = function (w) {
    // Un bot préfère toujours mieux : primaire > pistolet, puis la valeur de l'arme
    const cur = WEAPONS[this.weaponId];
    if (!cur) return true;
    if (w.slot < cur.slot) return true;
    return w.slot === cur.slot && w.price > cur.price;
  };

BotAgent.prototype.takeDamage = function (amount, isHeadshot) {
    if (!this.alive) return false;
    this.timeSinceDamage = 0;
    this.holdTimer = 0; // sous le feu, plus de pause
    let dmg = amount;
    // Style Warzone : l'armure encaisse tout tant qu'elle n'est pas à 0
    if (this.armor > 0) {
      const absorbed = Math.min(this.armor, dmg);
      this.armor -= absorbed;
      dmg -= absorbed;
    }
    if (dmg > 0) this.hp = Math.max(0, this.hp - dmg);
    this.hitFlashTimer = 0.09;
    if (this.matUniform) this.matUniform.emissive.setHex(0x661111);
    for (const m of this.tintMaterials) m.emissive.setHex(0x661111);
    if (this.hp <= 0) {
      this.die();
      return true;
    }
    // Sous le feu : réaction de repli / esquive
    this.suppressed = Math.max(this.suppressed || 0, 0.9);
    return false;
  };

BotAgent.prototype.die = function () {
    this.alive = false;
    if (this.nameplate) this.nameplate.visible = false;
    this.deaths++;
    this.hasBomb = false;
    this.armor = 0;
    this.hasHelmet = false;
    if (this.c4Pack) this.c4Pack.visible = false;
    if (this.characterModel) {
      // L'arme du bot est lâchée au sol : on la masque sur le corps
      this.characterModel.traverse((child) => {
        if (child.name && ENEMY_GLB_WEAPONS.includes(child.name)) child.visible = false;
      });
    }
    this.deathTimer = 0.01;
    if (this.muzzleFlash) this.muzzleFlash.material.opacity = 0;
    if (this.actions.Death) this._playAnim('Death', true);
  };

BotAgent.prototype.getEyePos = function () {
    return new THREE.Vector3(this.pos.x, this.pos.y + 1.54, this.pos.z);
  };

BotAgent.prototype._lerpAngle = function (a, b, t) {
    let diff = b - a;
    while (diff > Math.PI) diff -= Math.PI * 2;
    while (diff < -Math.PI) diff += Math.PI * 2;
    return a + diff * t;
  };

BotAgent.prototype.dispose = function () {
    if (this.nameplate) {
      this.group.remove(this.nameplate);
      this.nameplate.material?.dispose();
      this.nameplateTexture?.dispose();
      this.nameplate = null;
    }
    this.scene.remove(this.group);
  };
