// L'application web AXΨL a trois sources : web/app.html, web/app.js, web/app.css ;
// la landing page (GET /decouvrir) en a trois aussi : web/landing.html, landing.js, landing.css.
// Pharo les sert depuis trois méthodes de classe d'AXPLWebServer (des chaînes
// Smalltalk) : appPage (GET /), appScript (GET /app.js), appStyle (GET /app.css).
//   node tools/sync-page.mjs           recopie les fichiers dans les méthodes
//   node tools/sync-page.mjs --check   échoue si une méthode n'est pas à jour (CI)
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const here = (p) => fileURLToPath(new URL(p, import.meta.url));
const st = here("../../src/AXPL-Web/AXPLWebServer.class.st");
const parts = [
  { file: "../app.html", selector: "appPage", comment: "La page de l'application web AXΨL (GET /). Source : web/app.html (npm run sync)." },
  { file: "../app.js", selector: "appScript", comment: "Le JavaScript de l'application web (GET /app.js). Source : web/app.js (npm run sync)." },
  { file: "../app.css", selector: "appStyle", comment: "La feuille de style de l'application web (GET /app.css). Source : web/app.css (npm run sync)." },
  { file: "../landing.html", selector: "landingPage", comment: "La landing page d'AXΨL Platform (GET /decouvrir). Source : web/landing.html (npm run sync)." },
  { file: "../landing.js", selector: "landingScript", comment: "Le script de la landing page (GET /landing.js). Source : web/landing.js (npm run sync)." },
  { file: "../landing.css", selector: "landingStyle", comment: "La feuille de style de la landing page (GET /landing.css). Source : web/landing.css (npm run sync)." },
  { file: "../i18n/en.json", selector: "appEnglish", comment: "Le dictionnaire français → anglais de l'interface (GET /i18n/en.json). Source : web/i18n/en.json (npm run sync)." }
];

const original = readFileSync(st, "utf8");
let source = original;
for (const part of parts) {
  // Dans une chaîne Smalltalk, l'apostrophe se double.
  const literal = readFileSync(here(part.file), "utf8").replaceAll("'", "''");
  const header = `AXPLWebServer class >> ${part.selector} [`;
  const at = source.indexOf(header);
  if (at < 0) {
    source = source.replace(/\n*$/, "\n") +
      `\n{ #category : 'page' }\n${header}\n\t"${part.comment}"\n\t^ '${literal}'\n]\n`;
    continue;
  }
  const start = source.indexOf("\t^ '", at);
  const end = source.indexOf("'\n]\n", start);
  if (start < 0 || end < 0) { console.error(`Littéral de ${part.selector} introuvable`); process.exit(2); }
  source = source.slice(0, start) + "\t^ '" + literal + source.slice(end);
}

if (process.argv.includes("--check")) {
  if (source !== original) {
    console.error("AXPLWebServer n'est pas à jour avec web/app.html, app.js, app.css, i18n/en.json : lancez  npm run sync  dans web/.");
    process.exit(1);
  }
  console.log("appPage, appScript, appStyle et appEnglish sont à jour.");
} else {
  writeFileSync(st, source);
  console.log(source === original ? "Déjà à jour." : "AXPLWebServer mis à jour depuis web/.");
}
