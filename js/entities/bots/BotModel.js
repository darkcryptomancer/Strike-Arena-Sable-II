// Modèle 3D du bot, animations et synchronisation des armes
import * as THREE from 'three';
import { BotAgent } from './BotAgent.js';
import { ENEMY_GLB_WEAPONS, PACK_WEAPON_HOLDER, PACK_WEAPON_TRANSFORMS, WEAPON_MESH_MAP } from './constants.js';
import { TEAMS, WEAPONS } from '../../core/config.js';
import { clone as cloneSkinned } from 'three/examples/jsm/utils/SkeletonUtils.js';
import { mat } from '../weapons/helpers.js';

// Nuances de peau variées pour les personnages du pack (matériau « Skin » d'origine très sombre)
const SKIN_TONES = [0xf2c9a0, 0xe0ac69, 0xc68642, 0x9c6b3f, 0x6f4a2f, 0xf5d5b8];

// Fige un clip à un instant : renvoie un clip statique (pose d'inactivité armée)
function freezeClipAt(clip, time, name) {
  const tracks = [];
  for (const track of clip.tracks) {
    const value = track.createInterpolant().evaluate(time);
    const values = new value.constructor(value.length * 2);
    values.set(value, 0);
    values.set(value, value.length);
    tracks.push(new track.constructor(track.name, [0, 0.001], values));
  }
  return new THREE.AnimationClip(name, 0.001, tracks);
}

// Position de la bouche dans le repère de l'os Head, déduite du visage du modèle.
// Le matériau Face du pack ne contient que les deux grands yeux : la bouche est
// placée sous ceux-ci, collée à la surface du crâne (matériau Skin).
// Les sommets sont évalués avec la peau du squelette : la pose de repos diffère
// de la pose de liaison, une simple boîte géométrique serait mal placée.
const _mouthCache = {};
function getMouthInfo(characterModel, variantKey) {
  if (_mouthCache[variantKey]) return _mouthCache[variantKey];
  const head = characterModel.getObjectByName('Head');
  if (!head) return null;
  characterModel.updateMatrixWorld(true);
  const headInv = head.matrixWorld.clone().invert();
  const eyeBox = new THREE.Box3();
  const skinPts = [];
  const v = new THREE.Vector3();
  const toHead = new THREE.Matrix4();
  characterModel.traverse((o) => {
    if (!o.isSkinnedMesh) return;
    const matName = o.material?.name;
    if (matName !== 'Face' && matName !== 'Skin') return;
    const pos = o.geometry.attributes.position;
    toHead.multiplyMatrices(headInv, o.matrixWorld);
    for (let i = 0; i < pos.count; i++) {
      v.fromBufferAttribute(pos, i);
      o.applyBoneTransform(i, v);
      v.applyMatrix4(toHead);
      if (matName === 'Face') eyeBox.expandByPoint(v);
      else skinPts.push(v.clone());
    }
  });
  if (eyeBox.isEmpty()) return null;

  const eyeSize = eyeBox.getSize(new THREE.Vector3());
  const mouthY = Math.max(0.12, eyeBox.min.y - 0.1); // sous les yeux, mais sur le visage
  // Surface du visage à cette hauteur pour ne pas enterrer la bouche
  let surfaceZ = eyeBox.max.z;
  for (const p of skinPts) {
    if (Math.abs(p.y - mouthY) < 0.06 && Math.abs(p.x) < 0.25 && p.z > surfaceZ) surfaceZ = p.z;
  }

  const info = {
    offset: new THREE.Vector3(0, mouthY, surfaceZ + 0.015),
    width: Math.max(0.14, Math.min(0.26, eyeSize.x * 0.35)),
    height: Math.max(0.025, eyeSize.y * 0.12),
  };
  _mouthCache[variantKey] = info;
  return info;
}

BotAgent.prototype._buildMesh = function (textures, models, modelAnimations) {
    const t = TEAMS[this.team] || {
      color: '#9aa4ae',
      colorHex: 0x7d8790,
      accentHex: 0x3a4048,
      skinHex: 0xd2a885,
      helmetHex: 0x353a40,
    };
    this.group = new THREE.Group();
    this.scene.add(this.group);

    // Chaque bot utilise une apparence différente (pack Quaternius), avec retour au modèle de base
    const variantKey = this.modelVariant && models && models[this.modelVariant] ? this.modelVariant : 'enemy';
    const isPack = variantKey.startsWith('char_');

    if (models && models[variantKey]) {
      // Clonage sécurisé du squelette (SkinnedMesh) pour chaque bot
      this.characterModel = cloneSkinned(models[variantKey]);

      // Matériaux principaux à teinter selon l'équipe (un par variante)
      const TEAM_TINT_MATERIALS = new Set(['Enemy_Red', 'Character_Main', 'Hazmat_Main', 'Red']);
      // Pack de personnages : teinter une pièce de vêtement principale
      const PACK_TINT_PRIORITY = ['Main', 'Shirt', 'Top', 'Jacket', 'Clothes', 'Armor', 'Vest', 'Pants'];
      const tint = this._tintColor();
      const skinTone = SKIN_TONES[(this.id - 1) % SKIN_TONES.length];

      this.characterModel.traverse((child) => {
        if (child.isMesh) {
          child.castShadow = true;
          child.receiveShadow = true;
          // Clone les matériaux pour permettre le flash de dégât & teinte CT/T
          if (child.material) {
            const m = child.material.clone();
            if (isPack) {
              // Couleur de peau : le matériau du pack est presque noir d'origine
              if (m.name === 'Skin') m.color.setHex(skinTone);
              // Yeux et bouche : blancs d'origine, on les assombrit
              if (m.name === 'Face') m.color.setHex(0x141414);
              // Tout le personnage flashe quand il est touché
              this.tintMaterials.push(m);
            } else if (TEAM_TINT_MATERIALS.has(m.name)) {
              m.color.setHex(tint);
              this.tintMaterials.push(m);
            }
            child.material = m;
          }
        }
      });

      if (isPack) {
        // Teinte d'équipe sur la pièce de vêtement principale du personnage
        let target = null;
        let bestRank = Infinity;
        this.characterModel.traverse((child) => {
          if (!child.isMesh || !child.material) return;
          const rank = PACK_TINT_PRIORITY.indexOf(child.material.name);
          if (rank !== -1 && rank < bestRank) {
            bestRank = rank;
            target = child.material;
          }
        });
        if (target) target.color.setHex(tint);

        // Bouche visible, accrochée à l'os Head et posée devant le visage
        const head = this.characterModel.getObjectByName('Head');
        const mouthInfo = head ? getMouthInfo(this.characterModel, variantKey) : null;
        if (head && mouthInfo) {
          const mouth = new THREE.Mesh(
            new THREE.BoxGeometry(mouthInfo.width, mouthInfo.height, 0.03),
            new THREE.MeshBasicMaterial({ color: 0x141414 })
          );
          mouth.position.copy(mouthInfo.offset);
          head.add(mouth);
        }
      }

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
      const clips = modelAnimations?.[variantKey] || [];
      if (clips.length > 0) {
        this.mixer = new THREE.AnimationMixer(this.characterModel);
        for (const clip of clips) {
          this.actions[clip.name] = this.mixer.clipAction(clip);
        }
        // Alias : noms d'animations attendus par l'IA, mappés sur les clips du pack
        if (isPack) {
          // Pose d'inactivité armée : la pose de visée de Shoot_OneHanded, figée
          const shootClip = this.actions.Shoot_OneHanded?.getClip();
          if (shootClip) {
            this.actions.Armed_Idle = this.mixer.clipAction(
              freezeClipAt(shootClip, shootClip.duration * 0.5, 'Armed_Idle')
            );
          }
          const aliases = {
            Idle: 'Armed_Idle',          // arme épaulée au repos
            Idle_Shoot: 'Shoot_OneHanded',
            Walk_Shoot: 'Walk_Carry',     // arme tenue en main en marchant
            Run_Gun: 'Run_Carry',
          };
          for (const [alias, clipName] of Object.entries(aliases)) {
            if (this.actions[clipName]) this.actions[alias] = this.actions[clipName];
          }
        }
        this._playAnim('Idle');
      }

      // Flash de bouche, sac C4 & pivot arme (requis par update / die / _shootAt)
      this.gunPivot = new THREE.Group();
      this.muzzleFlash = new THREE.Mesh(
        new THREE.SphereGeometry(0.11, 6, 6),
        new THREE.MeshBasicMaterial({ color: 0xffdf6b, transparent: true, opacity: 0 })
      );
      this.muzzleFlash.position.set(0, 0.04, 0.42);
      if (isPack) {
        // Arme tenue dans la main droite : support accroché à l'os « FistR »
        this._packWeaponRig = true;
        const fist = this.characterModel.getObjectByName('FistR');
        if (fist) {
          this.gunPivot.position.fromArray(PACK_WEAPON_HOLDER.pos);
          this.gunPivot.quaternion.fromArray(PACK_WEAPON_HOLDER.quat);
          this.gunPivot.scale.setScalar(PACK_WEAPON_HOLDER.scale);
          fist.add(this.gunPivot);
        } else {
          this.gunPivot.position.set(0.26, 1.15, 0.35);
          this.group.add(this.gunPivot);
        }
        // Armes clonées du personnage ennemi, placées dans la main
        for (const [weaponName, tr] of Object.entries(PACK_WEAPON_TRANSFORMS)) {
          const src = models.enemy?.getObjectByName(weaponName);
          if (!src) continue;
          const weapon = src.clone(true);
          weapon.position.fromArray(tr.pos);
          weapon.quaternion.fromArray(tr.quat);
          weapon.scale.fromArray(tr.scale);
          weapon.visible = false;
          this.gunPivot.add(weapon);
        }
      } else {
        this.gunPivot.position.set(0.26, 1.15, 0.35);
        this.group.add(this.gunPivot);
      }
      this.gunPivot.add(this.muzzleFlash);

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

      this.torso = tag(new THREE.Mesh(new THREE.BoxGeometry(0.66, 1.45, 0.42), new THREE.MeshBasicMaterial()), false);
      this.torso.position.set(0, 0.73, 0);
      this.group.add(this.torso);

      this.head = tag(new THREE.Mesh(new THREE.BoxGeometry(0.44, 0.44, 0.44), new THREE.MeshBasicMaterial()), true);
      this.head.position.set(0, 1.55, 0);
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

      this.matUniform = new THREE.MeshStandardMaterial({ color: this._tintColor(), roughness: 0.85, metalness: 0.05, map: uniformTex });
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

    // Voile de parachute (visible pendant un largage en Battle Royale)
    this.canopy = new THREE.Mesh(
      new THREE.SphereGeometry(2.2, 10, 6, 0, Math.PI * 2, 0, Math.PI / 2),
      new THREE.MeshStandardMaterial({ color: 0x3d5a40, roughness: 0.95, side: THREE.DoubleSide })
    );
    this.canopy.scale.set(1, 0.3, 1);
    this.canopy.position.set(0, 2.7, 0);
    this.canopy.visible = false;
    this.group.add(this.canopy);
  };

BotAgent.prototype._playAnim = function (name, loopOnce = false) {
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
  };

BotAgent.prototype._syncModelWeapon = function () {
    if (!this.characterModel) return;
    const w = WEAPONS[this.weaponId];
    const CATEGORY_MESH = { rifle: 'AK', smg: 'SMG', pistol: 'Pistol', shotgun: 'Shotgun', sniper: 'Sniper_2', launcher: 'RocketLauncher', melee: 'Knife_1' };
    let desired = WEAPON_MESH_MAP[this.weaponId] || CATEGORY_MESH[w?.category] || 'AK';
    if (String(this.weaponId).startsWith('rev_')) desired = 'Revolver';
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
    // Bouche du canon : le flash suit l'arme active du pack
    if (this._packWeaponRig && this.muzzleFlash) {
      const tr = PACK_WEAPON_TRANSFORMS[desired];
      this.muzzleFlash.visible = !!tr;
      if (tr) this.muzzleFlash.position.fromArray(tr.muzzle);
    }
  };
