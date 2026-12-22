// IA du bot : détection des ennemis, navigation et tir
import * as THREE from 'three';
import { BotAgent } from './BotAgent.js';
import { DROP_CONFIG, GAME_CONFIG, WEAPONS } from '../../core/config.js';

BotAgent.prototype._chooseObjectiveNode = function (ctx) {
    if (ctx.bombState.planted) {
      return ctx.bombState.siteId === 'A' ? 'site_a' : 'site_b';
    }
    // Battle Royale : les bots se dispersent sur toute la grande carte (villes, plage, aéroport, collines)
    if (ctx.mode === 'br' || ctx.mode === 'duo' || this.team === 'BR') {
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
  };

BotAgent.prototype.update = function (dt, ctx) {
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
    if (this.burstPause > 0) this.burstPause -= dt;
    if (this.suppressed > 0) this.suppressed -= dt;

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
    // Un bot encore en l'air (largage parachute) ne détecte pas et ne tire pas.
    const eye = this.getEyePos();
    let bestEnemy = null;

    if (this.onGround && this.blindTimer <= 0.15) {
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
      this.holdTimer = 0; // une cible visible interrompt la pause
      this.enemyTarget = bestEnemy.entity;
      this.lastKnownEnemyPos = bestEnemy.entity.pos.clone();
      this.seeEnemyTimer += dt;
      this.chaseTimer = 4; // continue la poursuite quelques secondes après perte de vue
    } else {
      this.enemyTarget = null;
      this.seeEnemyTimer = Math.max(0, this.seeEnemyTimer - dt * 1.5);
      this.chaseTimer = Math.max(0, (this.chaseTimer || 0) - dt);
    }

    // 1bis. Ramassage de la C4 tombée (équipe T)
    if (this.team === 'T' && !this.hasBomb && ctx.bombState.dropped && !ctx.bombState.planted) {
      const dBomb = Math.hypot(ctx.bombState.pos.x - this.pos.x, ctx.bombState.pos.z - this.pos.z);
      if (dBomb < 1.8) {
        ctx.pickupBomb(this);
      }
    }

    // 1ter. Ramassage du butin à portée : meilleure arme ou munitions si réserve basse.
    // Pendant la trêve de largage, les bots ouvrent aussi les caisses pour changer d'arme.
    if (ctx.lootPickups) {
      for (const l of [...ctx.lootPickups]) {
        if (l.opened || !l.mesh) continue;
        const dx = l.mesh.position.x - this.pos.x;
        const dz = l.mesh.position.z - this.pos.z;
        const d2 = dx * dx + dz * dz;
        // Même hauteur que le butin (un bot en parachute ne ramasse pas en passant au-dessus)
        if (Math.abs((l.mesh.position.y || 0) - this.pos.y) > 1.2) continue;
        if (l.type === 'crate') {
          if (ctx.calmActive && d2 < 4.0) ctx.openCrate?.(this, l); // ~2 m
          continue;
        }
        if (d2 > 1.7) continue; // ~1.3 m
        if (l.type === 'plate') {
          // Les bots se servent aussi des plaques d'armure
          if (this.armor >= 100) continue;
          this.armor = Math.min(100, this.armor + 50);
        } else if (l.type === 'weapon') {
          const w = WEAPONS[l.weaponId];
          if (!w || !this._wantsWeapon(w)) continue;
          this.weaponId = w.id;
          this.mag = Math.max(1, Math.min(w.magSize, l.mag ?? w.magSize));
          this.reserve = Math.max(0, l.reserve ?? w.reserveAmmo);
          this.reloadTimer = 0;
          this._syncModelWeapon();
        } else if (l.type === 'ammo') {
          const w = WEAPONS[this.weaponId];
          if (!w || w.magSize <= 0 || this.reserve >= w.reserveAmmo * 0.6) continue;
          this.reserve = Math.min(w.reserveAmmo, this.reserve + Math.ceil(w.reserveAmmo * 0.5));
        } else {
          continue;
        }
        ctx.consumeLoot(l);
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

        // Gestion de la distance + strafe : garde une distance de combat,
        // recule quand il est blessé ou en rechargement.
        const dist = bestEnemy.dist;
        const preferred = 14;
        let radial = 0;
        if (dist < preferred - 5) radial = -1;        // trop près : recule
        else if (dist > preferred + 10) radial = 1;   // trop loin : avance
        const hurt = this.hp < this.maxHp * 0.4;
        // Blessé, en rechargement ou sous le feu : se replie
        if (hurt || this.reloadTimer > 0 || this.suppressed > 0) radial = -1;

        this.strafeTimer -= dt;
        if (this.strafeTimer <= 0 || (this.suppressed > 0 && this.strafeTimer < 0.4)) {
          this.strafeDir = -this.strafeDir;
          this.strafeTimer = (this.suppressed > 0 ? 0.35 : 0.9) + Math.random() * 0.8;
        }
        const fwdX = Math.sin(this.yaw);
        const fwdZ = Math.cos(this.yaw);
        const rightX = Math.cos(this.yaw);
        const rightZ = -Math.sin(this.yaw);
        const strafeScale = dist < 18 ? 0.6 : 0.45;
        moveX += fwdX * radial * 0.8 + rightX * this.strafeDir * strafeScale;
        moveZ += fwdZ * radial * 0.8 + rightZ * this.strafeDir * strafeScale;

        // Tir par rafales si délai de réaction écoulé
        if (
          this.seeEnemyTimer >= this.diff.reactionTime &&
          this.fireCooldown <= 0 &&
          this.reloadTimer <= 0 &&
          this.burstPause <= 0
        ) {
          if (this.mag <= 0) {
            if (this.reserve > 0) this.reloadTimer = WEAPONS[this.weaponId].reloadTime;
          } else {
            if (this.burstLeft <= 0) this.burstLeft = this.diff.burstLen;
            this._shootAt(bestEnemy, ctx);
            this.burstLeft--;
            if (this.burstLeft <= 0) {
              this.burstPause = this.diff.burstPause * (0.7 + Math.random() * 0.6);
            }
          }
        }
      } else {
        // Navigation par waypoints
        this.burstLeft = 0;
        this.pathRecalcTimer -= dt;
        this.pitch += (0 - this.pitch) * Math.min(1, dt * 5);

        // Butin utile le plus proche (meilleure arme ou munitions si réserve basse).
        // Pendant la trêve de largage, les caisses deviennent l'objectif prioritaire.
        let lootTarget = null;
        if (ctx.lootPickups) {
          let bestD2 = 22 * 22;
          let bestCrateD2 = 45 * 45;
          for (const l of ctx.lootPickups) {
            if (l.opened || !l.mesh) continue;
            const d2 = (l.mesh.position.x - this.pos.x) ** 2 + (l.mesh.position.z - this.pos.z) ** 2;
            if (l.type === 'crate') {
              if (ctx.calmActive && d2 < bestCrateD2) {
                bestCrateD2 = d2;
                lootTarget = l;
              }
              continue;
            }
            if (d2 >= bestD2) continue;
            if (l.type === 'weapon') {
              const w = WEAPONS[l.weaponId];
              if (!w || !this._wantsWeapon(w)) continue;
            } else if (l.type === 'ammo') {
              const w = WEAPONS[this.weaponId];
              if (!w || w.magSize <= 0 || this.reserve >= w.reserveAmmo * 0.6) continue;
            } else if (l.type === 'plate') {
              if (this.armor >= 100) continue;
            } else {
              continue;
            }
            bestD2 = d2;
            lootTarget = l;
          }
        }

        const bombDroppedForT = this.team === 'T' && !this.hasBomb && ctx.bombState.dropped && !ctx.bombState.planted;
        const distDropped = bombDroppedForT
          ? Math.hypot(ctx.bombState.pos.x - this.pos.x, ctx.bombState.pos.z - this.pos.z)
          : Infinity;

        // Duo : le coéquipier du joueur reste dans son escouade et le suit
        const followPlayer = ctx.mode === 'duo' && this.squadId != null && this.squadId === ctx.playerSquadId;
        const playerDist = followPlayer && ctx.playerPos
          ? Math.hypot(ctx.playerPos.x - this.pos.x, ctx.playerPos.z - this.pos.z)
          : Infinity;
        const shouldFollow = followPlayer && (playerDist > 12 || (!lootTarget && playerDist > 6));

        if (bombDroppedForT && distDropped < 12) {
          // Fonce directement sur la C4 tombée pour la récupérer
          if (distDropped > 0.05) {
            moveX = (ctx.bombState.pos.x - this.pos.x) / distDropped;
            moveZ = (ctx.bombState.pos.z - this.pos.z) / distDropped;
            this.yaw = this._lerpAngle(this.yaw, Math.atan2(moveX, moveZ), Math.min(1, dt * 8));
          }
          this.path = [];
          this.targetNodeId = null;
        } else if (ctx.zone && Math.hypot(this.pos.x - ctx.zone.center.x, this.pos.z - ctx.zone.center.z) > ctx.zone.radius - 5) {
          // Battle Royale : le gaz se referme, on file vers le cercle sûr. Chaque bot
          // vise un point proche de lui à l'intérieur du cercle (pas le centre exact)
          // pour éviter que tout le monde se regroupe au même endroit.
          const dxEdge = this.pos.x - ctx.zone.center.x;
          const dzEdge = this.pos.z - ctx.zone.center.z;
          const dEdge = Math.hypot(dxEdge, dzEdge) || 1;
          const innerRadius = Math.max(0, ctx.zone.radius - 14);
          const targetX = ctx.zone.center.x + (dxEdge / dEdge) * innerRadius;
          const targetZ = ctx.zone.center.z + (dzEdge / dEdge) * innerRadius;
          const zoneNode = this.map.getNearestNavNode({ x: targetX, z: targetZ });
          if (this.targetNodeId !== zoneNode || !this.path.length) {
            this.targetNodeId = zoneNode;
            this.path = this.map.findPath(this.pos, zoneNode);
          }
          if (!this.path.length) {
            // Graphe de navigation coupé : cap direct vers l'intérieur du cercle
            const dx = targetX - this.pos.x;
            const dz = targetZ - this.pos.z;
            const dist = Math.hypot(dx, dz) || 1;
            moveX = dx / dist;
            moveZ = dz / dist;
            this.yaw = this._lerpAngle(this.yaw, Math.atan2(dx, dz), Math.min(1, dt * 8));
          }
        } else if (this.chaseTimer > 0 && this.lastKnownEnemyPos) {
          // Poursuite : rejoint la dernière position connue de l'ennemi
          const chaseNode = this.map.getNearestNavNode(this.lastKnownEnemyPos);
          if (this.targetNodeId !== chaseNode || !this.path.length) {
            this.targetNodeId = chaseNode;
            this.path = this.map.findPath(this.pos, chaseNode);
          }
          if (this.path.length <= 1) {
            // Déjà sur le nœud visé : cap direct sur la position exacte
            this.path = [new THREE.Vector3(this.lastKnownEnemyPos.x, 0, this.lastKnownEnemyPos.z)];
          }
        } else if (shouldFollow) {
          // Rejoint le joueur (son coéquipier) via le graphe de navigation
          const followNode = this.map.getNearestNavNode(ctx.playerPos);
          if (this.targetNodeId !== followNode || !this.path.length) {
            this.targetNodeId = followNode;
            this.path = this.map.findPath(this.pos, followNode);
          }
          if (this.path.length <= 1) {
            this.path = [new THREE.Vector3(ctx.playerPos.x, 0, ctx.playerPos.z)];
          }
        } else if (lootTarget) {
          // Va chercher le butin utile repéré
          const lootNode = this.map.getNearestNavNode(lootTarget.mesh.position);
          if (this.targetNodeId !== lootNode || !this.path.length) {
            this.targetNodeId = lootNode;
            this.path = this.map.findPath(this.pos, lootNode);
          }
          if (this.path.length <= 1) {
            this.path = [new THREE.Vector3(lootTarget.mesh.position.x, 0, lootTarget.mesh.position.z)];
          }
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
          } else if (this.holdTimer > 0) {
            // Pause sur place : le bot observe les environs avant de repartir
            this.holdTimer = Math.max(0, this.holdTimer - dt);
            this.yaw = this._lerpAngle(this.yaw, this.holdYaw, Math.min(1, dt * 1.6));
            this.walkPhase = 0;
          } else if (followPlayer) {
            // Près du joueur : reste dans les parages au lieu de repartir vers un POI
            this.path = [];
            this.targetNodeId = null;
          } else if (!this.path.length || this.pathRecalcTimer <= 0) {
            this.targetNodeId = this._chooseObjectiveNode(ctx);
            this.path = this.map.findPath(this.pos, this.targetNodeId);
            this.pathRecalcTimer = 6 + Math.random() * 5;
          }
        }

        // Suivi du chemin courant (objectif, bombe ou repli dans la zone)
        if (this.path.length > 0) {
          const wp = this.path[0];
          const dx = wp.x - this.pos.x;
          const dz = wp.z - this.pos.z;
          const dist = Math.hypot(dx, dz);
          if (dist < 1.8) {
            this.path.shift();
            // Arrivé à destination : pause d'observation avant de repartir
            if (!this.path.length && this.holdTimer <= 0) {
              this.holdTimer = 1.2 + Math.random() * 2.2;
              this.holdYaw = this.yaw + (Math.random() - 0.5) * 2.2;
            }
          } else {
            moveX = dx / dist;
            moveZ = dz / dist;
            const targetYaw = Math.atan2(dx, dz);
            this.yaw = this._lerpAngle(this.yaw, targetYaw, Math.min(1, dt * 6.5));
          }
        }
      }

      // Anti-blocage : sauter par-dessus un muret bas, sinon glisser le long de l'obstacle.
      // La direction de contournement est tenue un moment (fini le tremblement).
      const movedDist = Math.hypot(this.pos.x - this.lastLastPos.x, this.pos.z - this.lastLastPos.z);
      const moving = Math.hypot(moveX, moveZ) > 0.05;
      this.jumpCooldown = Math.max(0, this.jumpCooldown - dt);

      if (this.avoidTimer > 0) {
        this.avoidTimer -= dt;
        const rightX = Math.cos(this.yaw);
        const rightZ = -Math.sin(this.yaw);
        moveX = rightX * this.strafeDir;
        moveZ = rightZ * this.strafeDir;
      } else if (moving && movedDist < 0.02) {
        this.stuckTimer += dt;

        // Obstacle bas devant (bloque aux jambes mais pas au torse) : on saute par-dessus
        if (this.stuckTimer > 0.12 && this.onGround && this.jumpCooldown <= 0) {
          const len = Math.hypot(moveX, moveZ) || 1;
          const dir = { x: moveX / len, y: 0, z: moveZ / len };
          const lowHit = this.map.raycastColliders({ x: this.pos.x, y: this.pos.y + 0.35, z: this.pos.z }, dir, 1.0) < 1.0;
          const highHit = this.map.raycastColliders({ x: this.pos.x, y: this.pos.y + 1.5, z: this.pos.z }, dir, 1.0) < 1.0;
          if (lowHit && !highHit) {
            this.velY = GAME_CONFIG.jumpVelocity;
            this.onGround = false;
            this.jumpCooldown = 1.1;
            this.stuckTimer = 0;
          }
        }

        if (this.stuckTimer > 0.5) {
          this.stuckTimer = 0;
          this.avoidTimer = 0.9;
          // Si le côté précédent n'a pas débloqué, on tente l'autre
          if (this.avoidFailed) this.strafeDir = -this.strafeDir;
          this.avoidFailed = true;
        }
      } else {
        this.stuckTimer = Math.max(0, this.stuckTimer - dt * 2);
        this.avoidFailed = false;
      }
      this.lastLastPos.copy(this.pos);

      // Déplacement physique
      const movingFinal = Math.hypot(moveX, moveZ) > 0.05;
      if (movingFinal) {
        const len = Math.hypot(moveX, moveZ);
        // La vitesse suit l'amplitude du vecteur : un strafe léger reste lent
        const speedNow = this.speed * Math.min(1, len) * (this.blindTimer > 0 ? 0.55 : 1);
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

    // Gravité & collisions (descente ralentie façon parachute pendant un largage)
    if (!this.onGround && this.velY < -DROP_CONFIG.botDescentSpeed) {
      this.velY = -DROP_CONFIG.botDescentSpeed;
    }
    this.velY -= GAME_CONFIG.gravity * dt;
    this.pos.y += this.velY * dt;
    const col = this.map.resolvePosition(this.pos, 0.42, 1.8, this.velY);
    this.onGround = col.onGround;
    if (col.onGround) this.velY = 0;
    if (this.canopy) {
      const showCanopy = !this.onGround && this.pos.y > 1.0;
      if (showCanopy && !this.canopy.visible && this.velY < 0) ctx.playParachuteOpened?.(this);
      this.canopy.visible = showCanopy;
    }

    // Animation jambes (fallback) ou clips GLB + position visuelle
    if (this.leftLeg && this.rightLeg) {
      const swing = Math.sin(this.walkPhase) * 0.45;
      this.leftLeg.rotation.x = swing;
      this.rightLeg.rotation.x = -swing;
    } else if (this.mixer) {
      const isMoving = this.walkPhase !== 0;
      if (!this.onGround) this._playAnim('Idle');
      else if (this.enemyTarget && this.actions.Walk_Shoot && isMoving) this._playAnim('Walk_Shoot');
      else if (this.enemyTarget && this.actions.Idle_Shoot) this._playAnim('Idle_Shoot');
      else if (isMoving && this.actions.Run_Gun) this._playAnim('Run_Gun');
      else if (isMoving && this.actions.Walk) this._playAnim('Walk');
      else this._playAnim('Idle');
    }
    this.group.position.copy(this.pos);
    this.group.rotation.set(0, this.yaw, 0);
  };

BotAgent.prototype._shootAt = function (targetInfo, ctx) {
    const w = WEAPONS[this.weaponId];
    this.mag--;
    this.fireCooldown = w.fireRate * (this.difficultyKey === 'easy' ? 1.85 : this.difficultyKey === 'normal' ? 1.45 : 1.15);
    if (this.mag <= 0 && this.reserve > 0) {
      this.reloadTimer = w.reloadTime;
    }

    if (this.muzzleFlash) this.muzzleFlash.material.opacity = 0.95;
    this.muzzleFlashTimer = 0.05;

    const origin = this.getEyePos();
    // Vise le centre du volume de collision du corps (1.05 m), pas les yeux
    const aim = new THREE.Vector3(
      targetInfo.entity.pos.x,
      targetInfo.entity.pos.y + 1.05,
      targetInfo.entity.pos.z
    );
    const aimErr = this.diff.aimErr + targetInfo.dist * this.diff.aimErrGrowth;
    aim.x += (Math.random() - 0.5) * 2 * aimErr;
    aim.y += (Math.random() - 0.5) * 2 * aimErr * 0.8;
    aim.z += (Math.random() - 0.5) * 2 * aimErr;
    const dir = aim.sub(origin).normalize();

    ctx.handleBotShot(this, w, origin, dir, targetInfo.entity);
  };
