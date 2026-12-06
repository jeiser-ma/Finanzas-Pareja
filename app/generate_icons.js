const fs = require('fs');
const path = require('path');
const { PNG } = require('pngjs');

function drawIcon(size) {
  const png = new PNG({ width: size, height: size });
  const cx = size / 2;
  const cy = size / 2;

  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const idx = (size * y + x) << 2;
      
      const dx = x - cx;
      const dy = y - cy;

      // Background gradient: Deep navy to vibrant blue
      const t = y / size;
      const r = Math.round(15 + t * 15);
      const g = Math.round(23 + t * 70);
      const b = Math.round(42 + t * 140);

      // Rounded rect check
      const cornerRadius = size * 0.22;
      const rx = Math.abs(dx);
      const ry = Math.abs(dy);
      const maxDistFromCenter = size / 2;
      
      let inside = true;
      if (rx > maxDistFromCenter - cornerRadius && ry > maxDistFromCenter - cornerRadius) {
        const cx_c = rx - (maxDistFromCenter - cornerRadius);
        const cy_c = ry - (maxDistFromCenter - cornerRadius);
        if (cx_c * cx_c + cy_c * cy_c > cornerRadius * cornerRadius) {
          inside = false;
        }
      }

      if (!inside) {
        png.data[idx] = 0;
        png.data[idx + 1] = 0;
        png.data[idx + 2] = 0;
        png.data[idx + 3] = 0;
        continue;
      }

      // Two hearts & coin
      const h1x = x - (cx - size * 0.12);
      const h1y = y - (cy - size * 0.05);
      const h2x = x - (cx + size * 0.12);
      const h2y = y - (cy - size * 0.05);

      const coinDist = Math.sqrt(dx * dx + (y - (cy + size * 0.08)) * (y - (cy + size * 0.08)));
      const coinRadius = size * 0.22;
      const coinBorder = size * 0.03;

      let pr = r, pg = g, pb = b, pa = 255;

      if (coinDist <= coinRadius) {
        if (coinDist >= coinRadius - coinBorder) {
          pr = 251; pg = 191; pb = 36; // Gold border
        } else {
          pr = 245; pg = 158; pb = 11; // Gold inside
          if (Math.abs(dx) < size * 0.04 && Math.abs((y - (cy + size * 0.08))) < size * 0.12) {
            pr = 255; pg = 255; pb = 255;
          }
        }
      } else {
        const heartRadius = size * 0.2;
        const d1 = Math.sqrt(h1x * h1x + h1y * h1y);
        const d2 = Math.sqrt(h2x * h2x + h2y * h2y);

        if (d1 < heartRadius) {
          pr = 244; pg = 63; pb = 94; // Pink/Coral heart
        } else if (d2 < heartRadius) {
          pr = 56; pg = 189; pb = 248; // Blue/Cyan heart
        }
      }

      png.data[idx] = pr;
      png.data[idx + 1] = pg;
      png.data[idx + 2] = pb;
      png.data[idx + 3] = pa;
    }
  }

  return png;
}

const targets = [
  { dir: 'android/app/src/main/res/mipmap-mdpi', size: 48 },
  { dir: 'android/app/src/main/res/mipmap-hdpi', size: 72 },
  { dir: 'android/app/src/main/res/mipmap-xhdpi', size: 96 },
  { dir: 'android/app/src/main/res/mipmap-xxhdpi', size: 144 },
  { dir: 'android/app/src/main/res/mipmap-xxxhdpi', size: 192 },
  { dir: 'web/icons', size: 192, name: 'Icon-192.png' },
  { dir: 'web/icons', size: 512, name: 'Icon-512.png' },
  { dir: 'web/icons', size: 192, name: 'Icon-maskable-192.png' },
  { dir: 'web/icons', size: 512, name: 'Icon-maskable-512.png' },
  { dir: 'assets/icon', size: 512, name: 'icon.png' },
];

targets.forEach(t => {
  const fullDir = path.join(__dirname, t.dir);
  if (!fs.existsSync(fullDir)) {
    fs.mkdirSync(fullDir, { recursive: true });
  }
  const filename = t.name || 'ic_launcher.png';
  const filePath = path.join(fullDir, filename);
  const png = drawIcon(t.size);
  fs.writeFileSync(filePath, PNG.sync.write(png));
  console.log(`Generated: ${filePath}`);
});
console.log('All icons generated successfully!');
