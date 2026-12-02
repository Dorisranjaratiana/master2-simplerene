// La page web AXΨL a une seule source : web/app.html.
// Pharo la sert depuis AXPLWebServer class >> appPage (une chaîne Smalltalk).
//   node tools/sync-page.mjs           recopie app.html dans la méthode
//   node tools/sync-page.mjs --check   échoue si la méthode n'est pas à jour (CI)
import { readFileSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const page = fileURLToPath(new URL("../app.html", import.meta.url));
const st = fileURLToPath(new URL("../../src/AXPL-Web/AXPLWebServer.class.st", import.meta.url));
const html = readFileSync(page, "utf8");
const source = readFileSync(st, "utf8");

const header = "AXPLWebServer class >> appPage [";
const at = source.indexOf(header);
if (at < 0) { console.error("Méthode appPage introuvable dans " + st); process.exit(2); }
const start = source.indexOf("\t^ '", at);
const end = source.indexOf("'\n]\n", start);
if (start < 0 || end < 0) { console.error("Littéral de appPage introuvable"); process.exit(2); }

// Dans une chaîne Smalltalk, l'apostrophe se double.
const expected = source.slice(0, start) + "\t^ '" + html.replaceAll("'", "''") + source.slice(end);

if (process.argv.includes("--check")) {
  if (expected !== source) {
    console.error("AXPLWebServer class >> appPage n'est pas à jour : lancez  npm run sync  dans web/.");
    process.exit(1);
  }
  console.log("appPage est à jour avec web/app.html.");
} else {
  writeFileSync(st, expected);
  console.log(expected === source ? "Déjà à jour." : "appPage mise à jour depuis web/app.html.");
}
