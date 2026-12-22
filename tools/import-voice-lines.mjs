#!/usr/bin/env node
// Importe les répliques validées : voice-incoming/ -> voice/ avec les bons noms.
// Usage : node tools/import-voice-lines.mjs [dossier-source] [dossier-destination]
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const incoming = path.resolve(process.argv[2] || path.join(root, 'assets/sfx/voice-incoming'));
const outDir = path.resolve(process.argv[3] || path.join(root, 'assets/sfx/voice'));
const mappingFile = path.join(incoming, 'voice-mapping.json');

if (!fs.existsSync(mappingFile)) {
  console.error(`Aucun voice-mapping.json dans ${incoming}`);
  process.exit(1);
}

const { entries = [] } = JSON.parse(fs.readFileSync(mappingFile, 'utf8'));
fs.mkdirSync(outDir, { recursive: true });

// Manifest existant : on le complète, on ne remplace jamais les autres langues
const manifestPath = path.join(outDir, 'manifest.json');
let manifest = {};
if (fs.existsSync(manifestPath)) {
  try { manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8')); } catch { manifest = {}; }
}
const preserved = Object.keys(manifest).length;

const missing = [];
let imported = 0;
for (const e of entries) {
  if (!e.slug || !e.staged) continue;
  const src = path.join(incoming, e.staged);
  if (!fs.existsSync(src)) {
    missing.push(e.staged);
    continue;
  }
  const ext = path.extname(src).slice(1).toLowerCase() || 'mp3';
  // Si la même réplique existait dans une autre extension, on retire l'ancienne
  // variante (jamais les fichiers des autres langues).
  for (const old of fs.readdirSync(outDir)) {
    if (old.startsWith(`${e.slug}.`) && old !== `${e.slug}.${ext}`) {
      fs.unlinkSync(path.join(outDir, old));
    }
  }
  fs.copyFileSync(src, path.join(outDir, `${e.slug}.${ext}`));
  manifest[e.slug] = `assets/sfx/voice/${e.slug}.${ext}`;
  imported++;
}

fs.writeFileSync(manifestPath, JSON.stringify(manifest, null, 2));
console.log(`Importés : ${imported}/${entries.length} -> ${outDir} (${preserved} entrée(s) existante(s) conservée(s), ${Object.keys(manifest).length} au total)`);
if (missing.length) {
  console.warn(`Fichiers manquants (${missing.length}) : ${missing.join(', ')}`);
  process.exit(2);
}
