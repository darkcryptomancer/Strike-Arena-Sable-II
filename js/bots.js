import * as THREE from 'three';
import { clone as cloneSkinned } from 'three/examples/jsm/utils/SkeletonUtils.js';
import { TEAMS, WEAPONS, BUY_ORDER_BY_TEAM, DIFFICULTY_PRESETS, GAME_CONFIG } from './config.js';

const ENEMY_GLB_WEAPONS = [
  'AK', 'GrenadeLauncher', 'Knife_1', 'Knife_2', 'Pistol', 'Revolver',
  'Revolver_Small', 'RocketLauncher', 'ShortCannon', 'Shotgun', 'Shovel',
  'SMG', 'Sniper', 'Sniper_2',
];

// Mappage entre les IDs d'armes config.js et les noms de maillages GLB
const WEAPON_MESH_MAP = {
  knife: 'Knife_1',
  usp: 'Pistol',
  glock: 'Pistol',
  deagle: 'Revolver', // ou Pistole/Revolver_Small selon modèle
  mp5: 'SMG',
  m4a4: 'AK', // Modèle de fusil par défaut, pas de M4 spécifique
  ak47: 'AK',
  awp: 'Sniper_2',
};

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

  _buildMesh(textures, models, modelAnimations) {
    const t = TEAMS[this.team] || {
      color: '#9aa4ae',
      colorHex: 0x7d8790,
      accentHex: 0x3a4048,
      skinHex: 0xd2a885,
      helmetHex: 0x353a40,
    };
    this.group = new THREE.Group();
    this.scene.add(this.group);

    if (models && models.enemy) {
      // Clonage sécurisé du squelette (SkinnedMesh) pour chaque bot
      this.characterModel = cloneSkinned(models.enemy);

      this.characterModel.traverse((child) => {
        if (child.isMesh) {
          child.castShadow = true;
          child.receiveShadow = true;
          // Clone les matériaux pour permettre le flash de dégât & teinte CT/T
          if (child.material) {
            const m = child.material.clone();
            if (m.name === 'Enemy_Red' || m.name === 'Red') {
              m.color.setHex(this.team === 'CT' ? 0x3b7ec2 : 0xc44b32);
              this.tintMaterials.push(m);
            }
            child.material = m;
          }
        }
      });

      // Normalise l'échelle pour une hauteur d'environ 1.78 m et pieds à y = 0
      this.characterModel.updateMatrixWorld(true);
      const box = new THREE.Box3().setFromObject(this.characterModel);
      const rawH = box.max.y - box.min.y;
      if (rawH > 0.1 && isFinite(rawH)) {
        const s = 1.78 / rawH;
        this.characterModel.scale.setScalar(s);
        this.characterModel.position.y = -box.min.y * s;
      }
      this.group.add(this.characterModel);

      // Animations natives du GLB (Idle, Run_Gun, Walk_Shoot, Death...)
      const clips = modelAnimations?.enemy || [];
      if (clips.length > 0) {
        this.mixer = new THREE.AnimationMixer(this.characterModel);
        for (const clip of clips) {
          this.actions[clip.name] = this.mixer.clipAction(clip);
        }
        this._playAnim('Idle');
      }

      // Flash de bouche, sac C4 & pivot arme (requis par update / die / _shootAt)
      this.gunPivot = new THREE.Group();
      this.gunPivot.position.set(0.26, 1.15, 0.35);
      this.muzzleFlash = new THREE.Mesh(
        new THREE.SphereGeometry(0.11, 6, 6),
        new THREE.MeshBasicMaterial({ color: 0xffdf6b, transparent: true, opacity: 0 })
      );
      this.muzzleFlash.position.set(0, 0.04, 0.42);
      this.gunPivot.add(this.muzzleFlash);
      this.group.add(this.gunPivot);

      this.c4Pack = new THREE.Mesh(
        new THREE.BoxGeometry(0.28, 0.2, 0.12),
        new THREE.MeshStandardMaterial({ color: 0xb71c1c, emissive: 0x330000 })
      );
      this.c4Pack.position.set(0, 1.05, -0.22);
      this.c4Pack.visible = false;
      this.group.add(this.c4Pack);

      // Hitboxes primitives invisibles pour le raycast rapide et précis
      const tag = (mesh, isHead) => {
        mesh.visible = false;
        mesh.userData = { botId: this.id, isHead };
        return mesh;
      };

      this.torso = tag(new THREE.Mesh(new THREE.BoxGeometry(0.56, 1.25, 0.36), new THREE.MeshBasicMaterial()), false);
      this.torso.position.set(0, 0.78, 0);
      this.group.add(this.torso);

      this.head = tag(new THREE.Mesh(new THREE.BoxGeometry(0.42, 0.42, 0.42), new THREE.MeshBasicMaterial()), true);
      this.head.position.set(0, 1.54, 0);
      this.group.add(this.head);

      this.hitMeshes = [this.torso, this.head];
      this._syncModelWeapon();
    } else {
      // Fallback si modèle non chargé
      // Textures clonées et tuilées pour ajouter du détail
      const uniformTex = textures?.wall_plaster?.clone();
      if (uniformTex) { uniformTex.repeat.set(2, 3); uniformTex.needsUpdate = true; }

      const vestTex = textures?.metal_plate?.clone();
      if (vestTex) { vestTex.repeat.set(2, 2); vestTex.needsUpdate = true; }

      const helmetTex = textures?.metal_plate?.clone();
      if (helmetTex) { helmetTex.repeat.set(1.5, 1); helmetTex.needsUpdate = true; }

      this.matUniform = new THREE.MeshStandardMaterial({ color: t.colorHex, roughness: 0.85, metalness: 0.05, map: uniformTex });
      this.matVest = new THREE.MeshStandardMaterial({ color: t.accentHex, roughness: 0.6, metalness: 0.3, map: vestTex });
      this.matSkin = new THREE.MeshStandardMaterial({ color: t.skinHex, roughness: 0.75 });
      this.matHelmet = new THREE.MeshStandardMaterial({ color: t.helmetHex, roughness: 0.5, metalness: 0.4, map: helmetTex });
      this.matGun = new THREE.MeshStandardMaterial({ color: 0x22262b, roughness: 0.4, metalness: 0.8 });

      // Hitboxes liées à l'agent via userData
      const tag = (mesh, isHead) => {
        mesh.castShadow = true;
        mesh.receiveShadow = true;
        mesh.userData = { botId: this.id, isHead };
        return mesh;
      };

      // Jambes + Genouillères supplémentaires
      const legGeo = new THREE.BoxGeometry(0.2, 0.72, 0.22);
      this.leftLeg = tag(new THREE.Mesh(legGeo, this.matUniform), false);
      this.leftLeg.position.set(-0.13, 0.36, 0);
      this.group.add(this.leftLeg);

      this.rightLeg = tag(new THREE.Mesh(legGeo, this.matUniform), false);
      this.rightLeg.position.set(0.13, 0.36, 0);
      this.group.add(this.rightLeg);

      const kneeGeo = new THREE.BoxGeometry(0.24, 0.16, 0.26);
      const leftKnee = tag(new THREE.Mesh(kneeGeo, this.matVest), false);
      leftKnee.position.set(-0.13, 0.45, 0.02);
      this.group.add(leftKnee);

      const rightKnee = tag(new THREE.Mesh(kneeGeo, this.matVest), false);
      rightKnee.position.set(0.13, 0.45, 0.02);
      this.group.add(rightKnee);

      // Torse + gilet tactique + pochettes/ceinture
      this.torso = tag(new THREE.Mesh(new THREE.BoxGeometry(0.5, 0.64, 0.3), this.matUniform), false);
      this.torso.position.set(0, 1.04, 0);
      this.group.add(this.torso);

      const vest = tag(new THREE.Mesh(new THREE.BoxGeometry(0.54, 0.48, 0.34), this.matVest), false);
      vest.position.set(0, 1.06, 0);
      this.group.add(vest);

      const belt = tag(new THREE.Mesh(new THREE.BoxGeometry(0.54, 0.1, 0.34), this.matVest), false);
      belt.position.set(0, 0.75, 0);
      this.group.add(belt);

      // Tête + casque/bandeau + oreillettes
      this.head = tag(new THREE.Mesh(new THREE.BoxGeometry(0.29, 0.3, 0.29), this.matSkin), true);
      this.head.position.set(0, 1.54, 0);
      this.group.add(this.head);

      const helmet = tag(new THREE.Mesh(new THREE.BoxGeometry(0.32, 0.16, 0.33), this.matHelmet), true);
      helmet.position.set(0, 1.65, -0.01);
      this.group.add(helmet);

      // Oreillettes tactiques
      const earGeo = new THREE.BoxGeometry(0.08, 0.14, 0.12);
      const leftEar = tag(new THREE.Mesh(earGeo, this.matHelmet), true);
      leftEar.position.set(0.16, 1.55, -0.02);
      this.group.add(leftEar);

      const rightEar = tag(new THREE.Mesh(earGeo, this.matHelmet), true);
      rightEar.position.set(-0.16, 1.55, -0.02);
      this.group.add(rightEar);

      // Visière / lunettes tactiques
      const visor = tag(
        new THREE.Mesh(
          new THREE.BoxGeometry(0.26, 0.08, 0.06),
          new THREE.MeshStandardMaterial({ color: this.team === 'CT' ? 0x2f7ec4 : 0xd48b28, roughness: 0.25, metalness: 0.7 })
        ),
        true
      );
      visor.position.set(0, 1.55, 0.14);
      this.group.add(visor);

      // Bras + arme
      this.gunPivot = new THREE.Group();
      this.gunPivot.position.set(0.28, 1.16, 0.14);
      const arm = tag(new THREE.Mesh(new THREE.BoxGeometry(0.14, 0.14, 0.46), this.matUniform), false);
      arm.position.set(0, -0.02, 0.12);
      this.gunPivot.add(arm);

      const gun = new THREE.Mesh(new THREE.BoxGeometry(0.08, 0.11, 0.62), this.matGun);
      gun.position.set(-0.04, 0.03, 0.32);
      gun.castShadow = true;
      this.gunPivot.add(gun);

      this.muzzleFlash = new THREE.Mesh(
        new THREE.SphereGeometry(0.11, 6, 6),
        new THREE.MeshBasicMaterial({ color: 0xffdf6b, transparent: true, opacity: 0 })
      );
      this.muzzleFlash.position.set(-0.04, 0.04, 0.68);
      this.gunPivot.add(this.muzzleFlash);
      this.group.add(this.gunPivot);

      // Sac C4 dans le dos (visible si porteur)
      this.c4Pack = new THREE.Mesh(
        new THREE.BoxGeometry(0.28, 0.2, 0.12),
        new THREE.MeshStandardMaterial({ color: 0xb71c1c, emissive: 0x330000 })
      );
      this.c4Pack.position.set(0, 1.08, -0.2);
      this.c4Pack.visible = false;
      this.group.add(this.c4Pack);

      this.hitMeshes = [this.leftLeg, this.rightLeg, this.torso, vest, this.head, helmet, visor, arm];
    }
  }

  _playAnim(name, loopOnce = false) {
    if (!this.mixer || !this.actions[name] || this.currentAnim === name) return;
    const prev = this.currentAnim ? this.actions[this.currentAnim] : null;
    const next = this.actions[name];
    next.reset();
    if (loopOnce) {
      next.setLoop(THREE.LoopOnce, 1);
      next.clampWhenFinished = true;
    } else {
      next.setLoop(THREE.LoopRepeat, Infinity);
    }
    next.fadeIn(0.14).play();
    if (prev && prev !== next) prev.fadeOut(0.14);
    this.currentAnim = name;
  }

  _syncModelWeapon() {
    if (!this.characterModel) return;
    const desired = WEAPON_MESH_MAP[this.weaponId] || 'AK';
    // Dans le GLB, chaque arme est un noeud multi-primitives : GLTFLoader crée un Group
    // nommé "AK", "Pistol", "Sniper_2"... dont les enfants Mesh s'appellent "Cube.xxx".
    // On filtre donc sur le nom du Group/objet (ou préfixe en cas de suffixe "_1").
    const names = [...ENEMY_GLB_WEAPONS].sort((a, b) => b.length - a.length);
    this.characterModel.traverse((child) => {
      if (!child.name) return;
      const weaponName = names.find((n) => child.name === n || child.name.startsWith(`${n}_`));
      if (weaponName) {
        child.visible = weaponName === desired;
      }
    });
  }

  respawn(spawnPos) {
    this.alive = true;
    this.maxHp = Math.round(100 * this.diff.hpMult);
    this.hp = this.maxHp;
    this.timeSinceDamage = 0;
    this.pos.copy(spawnPos);
    this.lastPos.copy(spawnPos);
    this.lastLastPos.copy(spawnPos);
    this.velY = 0;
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
  }

  buyForRound() {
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
  }

  takeDamage(amount, isHeadshot) {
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
  }

  die() {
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
  }

  getEyePos() {
    return new THREE.Vector3(this.pos.x, this.pos.y + 1.54, this.pos.z);
  }

  _chooseObjectiveNode(ctx) {
    if (ctx.bombState.planted) {
      return ctx.bombState.siteId === 'A' ? 'site_a' : 'site_b';
    }
    // Battle Royale : les bots se dispersent sur toute la grande carte (villes, plage, aéroport, collines)
    if (ctx.mode === 'br' || this.team === 'BR') {
      const list = ctx.poiNodes && ctx.poiNodes.length ? ctx.poiNodes : ['site_a', 'site_b', 'mid_north'];
      let pick = list[Math.floor(Math.random() * list.length)];
      if (pick === this.targetNodeId && list.length > 1) {
        pick = list[(list.indexOf(pick) + 1) % list.length];
      }
      return pick;
    }
    if (this.team === 'T') {
      if (this.hasBomb) {
        return ctx.roundSiteTarget === 'A' ? 'site_a' : 'site_b';
      }
      const pools =
        ctx.roundSiteTarget === 'A'
          ? ['site_a', 'site_a_front', 'short_a', 'mid_doors', 'long_mid']
          : ['site_b', 'b_tun_north', 'mid_west', 'site_b_back'];
      return pools[Math.floor(Math.random() * pools.length)];
    } else {
      // CT : couvre A, Mid ou B
      const slot = this.id % 3;
      if (slot === 0) return Math.random() < 0.7 ? 'site_a' : 'long_mid';
      if (slot === 1) return Math.random() < 0.7 ? 'site_b' : 'b_tun_north';
      return Math.random() < 0.65 ? 'mid_north' : 'short_a';
    }
  }

  update(dt, ctx) {
    if (this.mixer) {
      // LOD d'animation : à plus de 50 m du joueur, on anime à ~10 Hz au lieu de chaque frame
      if (ctx.playerPos && this.pos.distanceToSquared(ctx.playerPos) > 2500) {
        this._animAcc = (this._animAcc || 0) + dt;
        if (this._animAcc >= 0.1) {
          this.mixer.update(this._animAcc);
          this._animAcc = 0;
        }
      } else {
        this.mixer.update(dt);
      }
    }

    if (!this.alive) {
      if (!this.actions.Death && this.deathTimer > 0 && this.deathTimer < 0.6) {
        this.deathTimer += dt;
        const p = Math.min(1, this.deathTimer / 0.38);
        this.group.rotation.x = -p * (Math.PI / 2);
        this.group.position.y = Math.max(0.18, this.pos.y * (1 - p));
      }
      return;
    }

    if (this.c4Pack) this.c4Pack.visible = this.hasBomb;

    if (this.hitFlashTimer > 0) {
      this.hitFlashTimer -= dt;
      if (this.hitFlashTimer <= 0) {
        if (this.matUniform) this.matUniform.emissive.setHex(0x000000);
        for (const m of this.tintMaterials) m.emissive.setHex(0x000000);
      }
    }

    if (this.muzzleFlashTimer > 0) {
      this.muzzleFlashTimer -= dt;
      if (this.muzzleFlashTimer <= 0 && this.muzzleFlash) this.muzzleFlash.material.opacity = 0;
    }

    if (this.blindTimer > 0) this.blindTimer -= dt;
    if (this.fireCooldown > 0) this.fireCooldown -= dt;

    // Régénération lente de la vie (style Warzone) après un délai sans dégât ; l'armure ne régénère pas
    this.timeSinceDamage += dt;
    if (this.hp < this.maxHp && this.timeSinceDamage >= GAME_CONFIG.healthRegenDelay) {
      this.hp = Math.min(this.maxHp, this.hp + GAME_CONFIG.healthRegenRate * dt);
    }

    if (this.reloadTimer > 0) {
      this.reloadTimer -= dt;
      if (this.reloadTimer <= 0) {
        const w = WEAPONS[this.weaponId];
        const needed = w.magSize - this.mag;
        const take = Math.min(needed, this.reserve);
        this.mag += take;
        this.reserve -= take;
      }
    }

    // Pendant la phase d'achat et la fin de manche, les bots restent sur place
    if (ctx.phase === 'buy' || ctx.phase === 'post') {
      return;
    }

    // 1. Détection d'ennemis (ligne de vue + champ de vision / proximité)
    // Le test de ligne de vue est limité à ~6-8 Hz par bot pour épargner le CPU.
    const eye = this.getEyePos();
    let bestEnemy = null;

    if (this.blindTimer <= 0.15) {
      this._detectTimer -= dt;
      const cached = this._detectedEnemy;
      if (this._detectTimer <= 0 || (cached && !cached.alive)) {
        let bestDist = Infinity;
        this._detectedEnemy = null;
        for (const e of ctx.getEnemies(this.team, this)) {
          const eEye = e.isPlayer ? e.pos.clone().add(new THREE.Vector3(0, 1.45, 0)) : e.getEyePos();
          const dist = eye.distanceTo(eEye);
          if (dist > 64) continue;
          if (!this.map.hasLineOfSight(eye, eEye)) continue;
          if (dist < bestDist) {
            bestDist = dist;
            this._detectedEnemy = e;
          }
        }
        this._detectTimer = 0.12 + Math.random() * 0.08;
      }
      if (this._detectedEnemy && this._detectedEnemy.alive) {
        const e = this._detectedEnemy;
        const eEye = e.isPlayer ? e.pos.clone().add(new THREE.Vector3(0, 1.45, 0)) : e.getEyePos();
        const dist = eye.distanceTo(eEye);
        if (dist <= 64) bestEnemy = { entity: e, eye: eEye, dist };
      }
    }

    if (bestEnemy) {
      if (this.enemyTarget !== bestEnemy.entity) {
        this.seeEnemyTimer = 0;
      }
      this.enemyTarget = bestEnemy.entity;
      this.lastKnownEnemyPos = bestEnemy.entity.pos.clone();
      this.seeEnemyTimer += dt;
    } else {
      this.enemyTarget = null;
      this.seeEnemyTimer = Math.max(0, this.seeEnemyTimer - dt * 1.5);
    }

    // 1bis. Ramassage de la C4 tombée (équipe T)
    if (this.team === 'T' && !this.hasBomb && ctx.bombState.dropped && !ctx.bombState.planted) {
      const dBomb = Math.hypot(ctx.bombState.pos.x - this.pos.x, ctx.bombState.pos.z - this.pos.z);
      if (dBomb < 1.8) {
        ctx.pickupBomb(this);
      }
    }

    // 2. Comportement bombe (planter / désamorcer)
    const siteAt = this.map.getBombSiteAt(this.pos);
    let busyWithBomb = false;

    if (this.team === 'T' && this.hasBomb && !ctx.bombState.planted && siteAt && (!bestEnemy || bestEnemy.dist > 14)) {
      busyWithBomb = true;
      this.plantProgress += dt / GAME_CONFIG.plantTime;
      if (this.plantProgress >= 1) {
        this.plantProgress = 0;
        ctx.plantBomb(this, siteAt.id);
      }
    } else {
      this.plantProgress = 0;
    }

    if (this.team === 'CT' && ctx.bombState.planted && !ctx.bombState.defused && (!bestEnemy || bestEnemy.dist > 12)) {
      const distBomb = this.pos.distanceTo(ctx.bombState.pos);
      if (distBomb < 3.0) {
        busyWithBomb = true;
        this.defuseProgress += dt / GAME_CONFIG.defuseTime;
        if (this.defuseProgress >= 1) {
          this.defuseProgress = 0;
          ctx.defuseBomb(this);
        }
      } else {
        this.defuseProgress = 0;
      }
    } else {
      this.defuseProgress = 0;
    }

    // 3. Mouvement tactique
    let moveX = 0;
    let moveZ = 0;

    if (!busyWithBomb) {
      if (bestEnemy && this.blindTimer <= 0.2) {
        // Oriente vers l'ennemi + léger strafe tactique
        const dx = bestEnemy.eye.x - this.pos.x;
        const dz = bestEnemy.eye.z - this.pos.z;
        const targetYaw = Math.atan2(dx, dz);
        this.yaw = this._lerpAngle(this.yaw, targetYaw, Math.min(1, dt * 10));
        const targetPitch = Math.atan2(bestEnemy.eye.y - eye.y, Math.max(0.01, Math.hypot(dx, dz)));
        this.pitch += (targetPitch - this.pitch) * Math.min(1, dt * 10);

        this.strafeTimer -= dt;
        if (this.strafeTimer <= 0) {
          this.strafeDir = -this.strafeDir;
          this.strafeTimer = 0.7 + Math.random() * 1.1;
        }
        const rightX = Math.cos(this.yaw);
        const rightZ = -Math.sin(this.yaw);
        const strafeScale = bestEnemy.dist < 18 ? 0.52 : 0.35;
        moveX += rightX * this.strafeDir * strafeScale;
        moveZ += rightZ * this.strafeDir * strafeScale;

        if (bestEnemy.dist > 28) {
          moveX += Math.sin(this.yaw) * 0.45;
          moveZ += Math.cos(this.yaw) * 0.45;
        }

        // Tir si délai de réaction écoulé
        if (
          this.seeEnemyTimer >= this.diff.reactionTime &&
          this.fireCooldown <= 0 &&
          this.reloadTimer <= 0
        ) {
          if (this.mag <= 0) {
            if (this.reserve > 0) this.reloadTimer = WEAPONS[this.weaponId].reloadTime;
          } else {
            this._shootAt(bestEnemy, ctx);
          }
        }
      } else {
        // Navigation par waypoints
        this.pathRecalcTimer -= dt;
        this.pitch += (0 - this.pitch) * Math.min(1, dt * 5);

        const bombDroppedForT = this.team === 'T' && !this.hasBomb && ctx.bombState.dropped && !ctx.bombState.planted;
        const distDropped = bombDroppedForT
          ? Math.hypot(ctx.bombState.pos.x - this.pos.x, ctx.bombState.pos.z - this.pos.z)
          : Infinity;

        if (bombDroppedForT && distDropped < 12) {
          // Fonce directement sur la C4 tombée pour la récupérer
          if (distDropped > 0.05) {
            moveX = (ctx.bombState.pos.x - this.pos.x) / distDropped;
            moveZ = (ctx.bombState.pos.z - this.pos.z) / distDropped;
            this.yaw = this._lerpAngle(this.yaw, Math.atan2(moveX, moveZ), Math.min(1, dt * 8));
          }
          this.path = [];
          this.targetNodeId = null;
        } else {
          if (bombDroppedForT) {
            const bombNode = this.map.getNearestNavNode(ctx.bombState.pos);
            if (this.targetNodeId !== bombNode || !this.path.length) {
              this.targetNodeId = bombNode;
              this.path = this.map.findPath(this.pos, bombNode);
            }
          } else if (ctx.bombState.planted && this.targetNodeId !== (ctx.bombState.siteId === 'A' ? 'site_a' : 'site_b')) {
            this.targetNodeId = ctx.bombState.siteId === 'A' ? 'site_a' : 'site_b';
            this.path = this.map.findPath(this.pos, this.targetNodeId);
          } else if (!this.path.length || this.pathRecalcTimer <= 0) {
            this.targetNodeId = this._chooseObjectiveNode(ctx);
            this.path = this.map.findPath(this.pos, this.targetNodeId);
            this.pathRecalcTimer = 6 + Math.random() * 5;
          }

          if (this.path.length > 0) {
            const wp = this.path[0];
            const dx = wp.x - this.pos.x;
            const dz = wp.z - this.pos.z;
            const dist = Math.hypot(dx, dz);
            if (dist < 1.8) {
              this.path.shift();
            } else {
              moveX = dx / dist;
              moveZ = dz / dist;
              const targetYaw = Math.atan2(dx, dz);
              this.yaw = this._lerpAngle(this.yaw, targetYaw, Math.min(1, dt * 6.5));
            }
          }
        }
      }

      // Anti-blocage : Tenter de contourner en cas de faible mouvement
      const moving = Math.hypot(moveX, moveZ) > 0.05;
      if (this.pos.distanceTo(this.lastLastPos) < 0.05 && moving) {
        this.stuckTimer += dt;
        if (this.stuckTimer > 0.5) { // Si bloqué pendant 0.5s
          // OVERRIDE du mouvement pour forcer le contournement
          const rightX = Math.cos(this.yaw);
          const rightZ = -Math.sin(this.yaw);
          moveX = rightX * this.strafeDir * 4.0;
          moveZ = rightZ * this.strafeDir * 4.0;

          // Si toujours bloqué, reset le chemin pour trouver une autre route
          if (this.stuckTimer > 1.0) {
            this.strafeDir = -this.strafeDir;
            this.pathRecalcTimer = 0; // Force recalcul chemin au prochain tour
            this.stuckTimer = 0;
          }
        }
      } else {
        this.stuckTimer = 0;
      }
      this.lastLastPos.copy(this.pos);

      // Déplacement physique
      const movingFinal = Math.hypot(moveX, moveZ) > 0.05;
      if (movingFinal) {
        const len = Math.hypot(moveX, moveZ);
        const speedNow = this.speed * (this.blindTimer > 0 ? 0.55 : 1);
        this.pos.x += (moveX / len) * speedNow * dt;
        this.pos.z += (moveZ / len) * speedNow * dt;

        this.walkPhase += dt * 9;
        this.stepTimer -= dt;
        if (this.stepTimer <= 0) {
          this.stepTimer = 0.42;
          ctx.playBotFootstep(this);
        }
      } else {
        this.walkPhase = 0;
      }

      // Anti-blocage simple
      if (this.pos.distanceTo(this.lastPos) < 0.015 && moving) {
        this.stuckTimer += dt;
        if (this.stuckTimer > 1.2) {
          this.stuckTimer = 0;
          this.targetNodeId = this._chooseObjectiveNode(ctx);
          this.path = this.map.findPath(this.pos, this.targetNodeId);
        }
      } else {
        this.stuckTimer = 0;
      }
      this.lastPos.copy(this.pos);
    } else {
      // Immobile pendant la pose / le désamorçage : pas d'animation de course
      this.walkPhase = 0;
    }

    // Gravité & collisions
    this.velY -= GAME_CONFIG.gravity * dt;
    this.pos.y += this.velY * dt;
    const col = this.map.resolvePosition(this.pos, 0.42, 1.8, this.velY);
    if (col.onGround) this.velY = 0;

    // Animation jambes (fallback) ou clips GLB + position visuelle
    if (this.leftLeg && this.rightLeg) {
      const swing = Math.sin(this.walkPhase) * 0.45;
      this.leftLeg.rotation.x = swing;
      this.rightLeg.rotation.x = -swing;
    } else if (this.mixer) {
      const isMoving = this.walkPhase !== 0;
      if (this.enemyTarget && this.actions.Walk_Shoot && isMoving) this._playAnim('Walk_Shoot');
      else if (this.enemyTarget && this.actions.Idle_Shoot) this._playAnim('Idle_Shoot');
      else if (isMoving && this.actions.Run_Gun) this._playAnim('Run_Gun');
      else if (isMoving && this.actions.Walk) this._playAnim('Walk');
      else this._playAnim('Idle');
    }
    this.group.position.copy(this.pos);
    this.group.rotation.set(0, this.yaw, 0);
  }

  _shootAt(targetInfo, ctx) {
    const w = WEAPONS[this.weaponId];
    this.mag--;
    this.fireCooldown = w.fireRate * (this.difficultyKey === 'easy' ? 1.85 : this.difficultyKey === 'normal' ? 1.45 : 1.15);
    if (this.mag <= 0 && this.reserve > 0) {
      this.reloadTimer = w.reloadTime;
    }

    if (this.muzzleFlash) this.muzzleFlash.material.opacity = 0.95;
    this.muzzleFlashTimer = 0.05;

    const origin = this.getEyePos();
    const aim = targetInfo.eye.clone();
    const distSpread = this.diff.aimSpread * (0.6 + targetInfo.dist * 0.018);
    aim.x += (Math.random() - 0.5) * distSpread * targetInfo.dist * 0.3;
    aim.y += (Math.random() - 0.5) * distSpread * targetInfo.dist * 0.25;
    aim.z += (Math.random() - 0.5) * distSpread * targetInfo.dist * 0.3;
    const dir = aim.sub(origin).normalize();

    ctx.handleBotShot(this, w, origin, dir, targetInfo.entity);
  }

  _lerpAngle(a, b, t) {
    let diff = b - a;
    while (diff > Math.PI) diff -= Math.PI * 2;
    while (diff < -Math.PI) diff += Math.PI * 2;
    return a + diff * t;
  }

  dispose() {
    this.scene.remove(this.group);
  }
}
