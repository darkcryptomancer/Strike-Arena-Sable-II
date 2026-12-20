// Génération des textures procédurales de la carte (canvas 2D)
import * as THREE from 'three';

export function createDecalTexture(text, bg, fg, border) {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 256;
  const ctx = c.getContext('2d');
  if (bg) {
    ctx.fillStyle = bg;
    ctx.fillRect(0, 0, 512, 256);
  }
  if (border) {
    ctx.strokeStyle = border;
    ctx.lineWidth = 14;
    ctx.strokeRect(12, 12, 488, 232);
  }
  ctx.fillStyle = fg;
  const family = '"Segoe UI", Arial, sans-serif';
  // Ajuste automatiquement la taille pour que le texte tienne dans le panneau
  let fontSize = 132;
  ctx.font = `bold ${fontSize}px ${family}`;
  const maxWidth = 452;
  while (ctx.measureText(text).width > maxWidth && fontSize > 22) {
    fontSize -= 3;
    ctx.font = `bold ${fontSize}px ${family}`;
  }
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(text, 256, 134);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

export function createSiteFloorTexture(letter, accentColor) {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 512;
  const ctx = c.getContext('2d');
  ctx.clearRect(0, 0, 512, 512);
  ctx.strokeStyle = accentColor;
  ctx.lineWidth = 16;
  ctx.setLineDash([36, 20]);
  ctx.strokeRect(24, 24, 464, 464);
  ctx.setLineDash([]);
  ctx.beginPath();
  ctx.arc(256, 256, 150, 0, Math.PI * 2);
  ctx.lineWidth = 12;
  ctx.strokeStyle = accentColor;
  ctx.stroke();
  ctx.fillStyle = accentColor;
  ctx.font = '900 220px "Segoe UI", Arial, sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(letter, 256, 268);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

export function createSkyTexture() {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 256;
  const ctx = c.getContext('2d');
  const grad = ctx.createLinearGradient(0, 0, 0, 256);
  grad.addColorStop(0.0, '#2a5f9e');
  grad.addColorStop(0.38, '#5f9ed0');
  grad.addColorStop(0.55, '#d8c7a3');
  grad.addColorStop(0.62, '#e6b87f');
  grad.addColorStop(1.0, '#a68964');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, 512, 256);

  const sun = ctx.createRadialGradient(360, 78, 8, 360, 78, 95);
  sun.addColorStop(0, 'rgba(255,250,225,0.95)');
  sun.addColorStop(0.25, 'rgba(255,232,175,0.45)');
  sun.addColorStop(1, 'rgba(255,232,175,0)');
  ctx.fillStyle = sun;
  ctx.fillRect(0, 0, 512, 256);

  ctx.fillStyle = 'rgba(255, 248, 232, 0.22)';
  for (let i = 0; i < 16; i++) {
    const x = (i * 57) % 512;
    const y = 34 + (i % 5) * 16;
    ctx.beginPath();
    ctx.ellipse(x, y, 36 + (i % 3) * 18, 6 + (i % 2) * 4, 0, 0, Math.PI * 2);
    ctx.fill();
  }

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}
