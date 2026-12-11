// Binary brand assets are stored as base64 text (assets-base64/) so they can
// travel through text-only Git pushes; this regenerates the real files.
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const assets = [
  ["logo-mark.png.b64", "public/brand/logo-mark.png"],
  ["logo-light.png.b64", "public/brand/logo-light.png"],
  ["icon.png.b64", "app/icon.png"],
  ["apple-icon.png.b64", "app/apple-icon.png"],
  ["favicon.ico.b64", "app/favicon.ico"],
  ["og-image.png.b64", "public/og-image.png"],
];

for (const [source, target] of assets) {
  const base64 = readFileSync(join(root, "assets-base64", source), "utf8").trim();
  const destination = join(root, target);
  mkdirSync(dirname(destination), { recursive: true });
  writeFileSync(destination, Buffer.from(base64, "base64"));
}
console.log(`Generated ${assets.length} brand assets.`);
