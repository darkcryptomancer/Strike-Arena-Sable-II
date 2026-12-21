// Agent IA : état, dégâts et cycle de vie du bot
import * as THREE from 'three';
import { BUY_ORDER_BY_TEAM, DIFFICULTY_PRESETS, GAME_CONFIG, WEAPONS } from '../../core/config.js';
import { ENEMY_GLB_WEAPONS, ENEMY_MODEL_VARIANTS } from './constants.js';

export class BotAgent {
  constructor(id, name, team, scene, map, difficultyKey, textures, models, modelAnimations) {
    this.id = id;
    this.name = name;
    this.team = team;
    this.scene = scene;
    this.map = map;
    this.difficultyKey = difficultyKey;
    this.diff = DIFFICULTY_PRESETS[difficultyKey] || DIFFICULTY_PRESETS.normal;
    this.mixer = null;
    this.actions = {};
    this.currentAnim = null;
    this.tintMaterials = [];
    // Apparence variée : chaque bot reçoit un des personnages ennemis disponibles
    this.modelVariant = ENEMY_MODEL_VARIANTS[Math.floor(Math.random() * ENEMY_MODEL_VARIANTS.length)];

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

    this.pos = new THREE.Vector3();
    this.velY = 0;
    this.yaw = 0;
    this.pitch = 0;
    this.speed = 4.9 * this.diff.speedMult;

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
    this.stepTimer = 0;
    this.walkPhase = Math.random() * 6;
    this.muzzleFlashTimer = 0;
    this.deathTimer = 0;
    this.plantProgress = 0;
    this.defuseProgress = 0;
    this.lastKnownEnemyPos = null;
    this.stuckTimer = 0;
    this.lastPos = new THREE.Vector3();
    this.lastLastPos = new THREE.Vector3();

    this._buildMesh(textures, models, modelAnimations);
  }
}

BotAgent.prototype.respawn = function (spawnPos) {
    this.alive = true;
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
    this.plantProgress = 0;
    this.defuseProgress = 0;
    this.deathTimer = 0;
    this.lastKnownEnemyPos = null;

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

BotAgent.prototype.takeDamage = function (amount, isHeadshot) {
    if (!this.alive) return false;
    this.timeSinceDamage = 0;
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
    return false;
  };

BotAgent.prototype.die = function () {
    this.alive = false;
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
    this.scene.remove(this.group);
  };
