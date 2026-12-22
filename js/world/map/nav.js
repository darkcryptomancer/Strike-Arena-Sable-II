// Graphe de navigation et recherche de chemin (A*)
import * as THREE from 'three';
import { TacticalMap } from './TacticalMap.js';

  // -------------------------------------------------------------------------
  // Graphe de navigation (rues + intérieurs + coins BR)
  // -------------------------------------------------------------------------

TacticalMap.prototype._buildNavGraph = function () {
    const nodes = [
      // Axe Rue Centrale (x = 0)
      { id: 'vs_s', x: 0, z: -72 },
      { id: 'vs_s2', x: 0, z: -52 },
      { id: 'vs_s3', x: 0, z: -28 },
      { id: 'mid_north', x: 0, z: -21 },
      { id: 'vs_s4', x: 0, z: -12 },
      { id: 'mid_doors', x: 0, z: -6 },
      { id: 'center', x: 0, z: 0 },
      { id: 'vs_n4', x: 0, z: 12 },
      { id: 'vs_n3', x: 0, z: 28 },
      { id: 'vs_n2', x: 0, z: 52 },
      { id: 'vs_n', x: 0, z: 72 },
      // Axe Rue du Marché (z = 0)
      { id: 'hs_w', x: -72, z: 0 },
      { id: 'hs_w2', x: -52, z: 0 },
      { id: 'hs_w3', x: -28, z: 0 },
      { id: 'hs_w4', x: -12, z: 0 },
      { id: 'hs_e4', x: 12, z: 0 },
      { id: 'hs_e3', x: 28, z: 0 },
      { id: 'hs_e2', x: 52, z: 0 },
      { id: 'hs_e', x: 72, z: 0 },
      // Entrepôt A (Site A)
      { id: 'site_a', x: 36, z: -32 },
      { id: 'site_a_front', x: 36, z: -12 },
      { id: 'site_a_back', x: 14, z: -32 },
      { id: 'short_a', x: 20, z: -12 },
      { id: 'long_mid', x: 56, z: -12 },
      { id: 'kiosk_out', x: 57, z: -40 },
      { id: 'kiosk_in', x: 66, z: -40 },
      { id: 'se_east', x: 77, z: -56 },
      { id: 'se_north', x: 77, z: -12 },
      { id: 'br_se', x: 64, z: -72 },
      // Appartements Les Palmiers
      { id: 'apt_north', x: -40, z: -12 },
      { id: 'apt_nw', x: -40, z: -24 },
      { id: 'apt_wdoor', x: -45, z: -30 },
      { id: 'apt_sw', x: -45, z: -36 },
      { id: 'apt_vdoor', x: -38, z: -34 },
      { id: 'apt_ne', x: -30, z: -26 },
      { id: 'apt_se', x: -30, z: -40 },
      { id: 'apt_west_out', x: -58, z: -36 },
      // Café Le Sable
      { id: 'cafe_west_out', x: 11.5, z: 26 },
      { id: 'cafe_in', x: 24, z: 24 },
      { id: 'cafe_south_out', x: 26, z: 11.5 },
      { id: 'cafe_nw', x: 11.5, z: 41 },
      { id: 'cafe_north_out', x: 26, z: 41 },
      { id: 'cafe_kdoor', x: 32, z: 32 },
      { id: 'cafe_kitchen', x: 32, z: 35 },
      // Résidence Est
      { id: 'res_west_out', x: 44, z: 26 },
      { id: 'res_west_in', x: 53, z: 26 },
      { id: 'res_south_out', x: 54, z: 11.5 },
      { id: 'res_pdoor', x: 60, z: 34 },
      { id: 'res_east_in', x: 66, z: 30 },
      { id: 'res_north_out', x: 66, z: 47 },
      { id: 'res_sw', x: 44, z: 11.5 },
      // Entrepôt B (Site B)
      { id: 'site_b', x: -40, z: 32 },
      { id: 'site_b_back', x: -18, z: 32 },
      { id: 'b_tun_north', x: -40, z: 12 },
      { id: 'mid_west', x: -12, z: 12 },
      // Coins Battle Royale
      { id: 'br_sw', x: -64, z: -72 },
      { id: 'br_ne', x: 62, z: 70 },
      { id: 'br_nw', x: -64, z: 70 },
      // Portes de ville + routes extérieures
      { id: 'north_gate', x: 0, z: 94 },
      { id: 'hill_base', x: 0, z: 106 },
      { id: 'south_gate', x: 0, z: -94 },
      { id: 'east_gate', x: 86, z: 0 },
      { id: 'west_gate', x: -86, z: 0 },
      { id: 'west_road', x: -120, z: 0 },
      { id: 'outpost', x: -156, z: 0 },
      { id: 'office_front', x: -156.9, z: -28 },
      { id: 'office_in', x: -166, z: -28 },
      // Collines (terrasses + rampes)
      { id: 'ramp1_top', x: 0, z: 127 },
      { id: 'ramp2_bottom', x: -30, z: 128 },
      { id: 'ramp2_top', x: -30, z: 149 },
      { id: 't2_mid', x: -62, z: 158 },
      { id: 'ramp3_bottom', x: -72, z: 150 },
      { id: 'ramp3_top', x: -72, z: 170 },
      { id: 'peak', x: -78, z: 184 },
      { id: 'bunker_in', x: -60, z: 186 },
      // Plage
      { id: 'prom_w', x: -160, z: -119 },
      { id: 'prom_w2', x: -80, z: -119 },
      { id: 'prom_bar', x: -42, z: -119 },
      { id: 'prom_c', x: 0, z: -119 },
      { id: 'prom_e', x: 55, z: -119 },
      { id: 'prom_hut2', x: 95, z: -119 },
      { id: 'prom_e2', x: 120, z: -119 },
      { id: 'prom_far_e', x: 170, z: -119 },
      { id: 'pier_root', x: 0, z: -132 },
      { id: 'pier_end', x: 0, z: -165 },
      { id: 'bar_in', x: -42, z: -136 },
      { id: 'hut1_in', x: 55, z: -137 },
      { id: 'hut2_in', x: 95, z: -137 },
      // Aéroport
      { id: 'airport_gate', x: 99, z: 0 },
      { id: 'plaza', x: 120, z: 0 },
      { id: 'terminal_in', x: 120, z: 24 },
      { id: 'taxi_c', x: 148, z: 0 },
      { id: 'taxi_n', x: 148, z: 55 },
      { id: 'taxi_s', x: 148, z: -70 },
      { id: 'runway_mid', x: 172, z: 0 },
      { id: 'runway_n', x: 172, z: 70 },
      { id: 'runway_s', x: 172, z: -70 },
      { id: 'hangar_out', x: 140, z: -89 },
      { id: 'hangar_in', x: 116, z: -89 },
      // Anneau extérieur (boucle routière au-delà de la vieille enceinte)
      { id: 'ring_n', x: 0, z: 228 },
      { id: 'ring_ne', x: 228, z: 228 },
      { id: 'ring_e', x: 228, z: 60 },
      { id: 'ring_se', x: 228, z: -110 },
      { id: 'ring_sw', x: -228, z: -110 },
      { id: 'ring_w', x: -228, z: 60 },
      { id: 'ring_nw', x: -228, z: 228 },
      { id: 'cargo_yard', x: 245, z: 60 },
      { id: 'canyon_camp', x: -242, z: -20 },
    ];

    const edges = [
      // Axe vertical
      ['vs_s', 'vs_s2'], ['vs_s2', 'vs_s3'], ['vs_s3', 'mid_north'], ['mid_north', 'vs_s4'],
      ['vs_s4', 'mid_doors'], ['mid_doors', 'center'], ['center', 'vs_n4'], ['vs_n4', 'vs_n3'], ['vs_n3', 'vs_n2'], ['vs_n2', 'vs_n'],
      // Axe horizontal
      ['hs_w', 'hs_w2'], ['hs_w2', 'hs_w3'], ['hs_w3', 'hs_w4'], ['hs_w4', 'center'],
      ['center', 'hs_e4'], ['hs_e4', 'hs_e3'], ['hs_e3', 'hs_e2'], ['hs_e2', 'hs_e'],
      // Entrepôt A
      ['site_a', 'site_a_front'], ['site_a', 'site_a_back'],
      ['site_a_front', 'short_a'], ['site_a_front', 'hs_e3'],
      ['short_a', 'hs_e4'], ['site_a_back', 'vs_s3'],
      // Kiosque + parking SE
      ['kiosk_out', 'kiosk_in'], ['kiosk_out', 'long_mid'],
      ['long_mid', 'hs_e2'], ['long_mid', 'hs_e'], ['long_mid', 'se_north'],
      ['br_se', 'se_east'], ['se_east', 'se_north'], ['se_north', 'hs_e'],
      // Appartements
      ['apt_north', 'apt_nw'], ['apt_nw', 'apt_wdoor'], ['apt_wdoor', 'apt_sw'],
      ['apt_sw', 'apt_vdoor'], ['apt_vdoor', 'apt_ne'], ['apt_ne', 'apt_se'],
      ['apt_sw', 'apt_west_out'], ['apt_west_out', 'hs_w2'], ['apt_north', 'hs_w3'],
      // Café
      ['cafe_west_out', 'cafe_in'], ['cafe_south_out', 'cafe_in'], ['cafe_north_out', 'cafe_in'],
      ['cafe_in', 'cafe_kdoor'], ['cafe_kdoor', 'cafe_kitchen'],
      ['cafe_west_out', 'hs_e4'], ['cafe_west_out', 'cafe_nw'], ['cafe_nw', 'cafe_north_out'],
      ['cafe_south_out', 'hs_e3'],
      // Résidence Est
      ['res_west_out', 'res_west_in'], ['res_south_out', 'res_west_in'],
      ['res_west_in', 'res_pdoor'], ['res_pdoor', 'res_east_in'], ['res_east_in', 'res_north_out'],
      ['res_west_out', 'res_sw'], ['res_sw', 'hs_e2'],
      // Entrepôt B
      ['b_tun_north', 'site_b'], ['site_b', 'site_b_back'],
      ['site_b_back', 'vs_n3'], ['b_tun_north', 'hs_w3'],
      ['b_tun_north', 'mid_west'], ['mid_west', 'vs_n4'],
      // Coins BR
      ['br_ne', 'vs_n'], ['br_ne', 'res_north_out'],
      ['br_nw', 'vs_n'], ['br_sw', 'hs_w'],
      // Sorties de ville
      ['vs_n', 'north_gate'], ['north_gate', 'hill_base'], ['hill_base', 'ramp1_top'],
      ['ramp1_top', 'ramp2_bottom'], ['ramp2_bottom', 'ramp2_top'], ['ramp2_top', 't2_mid'],
      ['t2_mid', 'ramp3_bottom'], ['ramp3_bottom', 'ramp3_top'], ['ramp3_top', 'peak'],
      ['peak', 'bunker_in'],
      ['vs_s', 'south_gate'], ['south_gate', 'prom_c'],
      ['prom_w', 'prom_w2'], ['prom_w2', 'prom_bar'], ['prom_bar', 'prom_c'], ['prom_c', 'prom_e'],
      ['prom_e', 'prom_hut2'], ['prom_hut2', 'prom_e2'], ['prom_e2', 'prom_far_e'],
      ['prom_c', 'pier_root'], ['pier_root', 'pier_end'],
      ['prom_bar', 'bar_in'], ['prom_e', 'hut1_in'], ['prom_hut2', 'hut2_in'],
      ['outpost', 'office_front'], ['office_front', 'prom_w'], ['office_front', 'office_in'],
      ['west_road', 'outpost'], ['west_gate', 'west_road'],
      ['hs_w', 'west_gate'],
      ['hs_e', 'east_gate'], ['east_gate', 'airport_gate'], ['airport_gate', 'plaza'],
      ['plaza', 'terminal_in'], ['plaza', 'taxi_c'],
      ['taxi_c', 'taxi_n'], ['taxi_c', 'taxi_s'], ['taxi_c', 'runway_mid'],
      ['runway_mid', 'runway_n'], ['runway_mid', 'runway_s'],
      ['runway_n', 'taxi_n'], ['taxi_s', 'hangar_out'], ['hangar_out', 'hangar_in'],
      ['prom_far_e', 'runway_s'],
      // Anneau extérieur : boucle + liaisons avec le reste de la carte
      ['ring_n', 'ring_ne'], ['ring_ne', 'ring_e'], ['ring_e', 'ring_se'],
      ['ring_se', 'ring_sw'], ['ring_sw', 'ring_w'], ['ring_w', 'ring_nw'], ['ring_nw', 'ring_n'],
      ['ring_e', 'runway_n'], ['ring_se', 'runway_s'], ['ring_se', 'prom_far_e'],
      ['ring_sw', 'prom_w'], ['ring_w', 'outpost'],
      ['ring_e', 'cargo_yard'], ['ring_w', 'canyon_camp'],
    ];

    this.navNodes = nodes;
    this.navMap = new Map(nodes.map((n) => [n.id, { ...n, adj: [] }]));
    for (const [a, b] of edges) {
      if (!this.navMap.has(a) || !this.navMap.has(b)) {
        console.warn(`Nav edge invalide: ${a} -> ${b}`);
        continue;
      }
      this.navMap.get(a).adj.push(b);
      this.navMap.get(b).adj.push(a);
    }
  };

TacticalMap.prototype.getNearestNavNode = function (pos) {
    let best = null;
    let bestD = Infinity;
    for (const n of this.navNodes) {
      const dx = n.x - pos.x;
      const dz = n.z - pos.z;
      const d = dx * dx + dz * dz;
      if (d < bestD) {
        bestD = d;
        best = n.id;
      }
    }
    return best;
  };

TacticalMap.prototype.findPath = function (fromPos, targetNodeId) {
    const startId = this.getNearestNavNode(fromPos);
    if (!startId || !this.navMap.has(targetNodeId)) return [];
    if (startId === targetNodeId) {
      const n = this.navMap.get(targetNodeId);
      return [new THREE.Vector3(n.x, 0, n.z)];
    }

    const queue = [[startId]];
    const visited = new Set([startId]);
    while (queue.length) {
      const path = queue.shift();
      const cur = path[path.length - 1];
      if (cur === targetNodeId) {
        return path.map((id) => {
          const n = this.navMap.get(id);
          return new THREE.Vector3(n.x, 0, n.z);
        });
      }
      for (const next of this.navMap.get(cur).adj) {
        if (!visited.has(next)) {
          visited.add(next);
          queue.push([...path, next]);
        }
      }
    }
    return [];
  };
