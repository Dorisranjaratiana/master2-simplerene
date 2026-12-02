// Mesure Lighthouse de l'application web AXΨL (performance, accessibilité,
// bonnes pratiques), sur ordinateur et sur téléphone, contre le serveur Pharo.
// Échoue si une note passe sous le seuil. Le rapport HTML est écrit dans
// web/lighthouse-report/.
//   AXPL_URL=http://127.0.0.1:8080 npm run lighthouse
import { mkdirSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import lighthouse from "lighthouse";
import * as chromeLauncher from "chrome-launcher";

const require = createRequire(import.meta.url);
const base = (process.env.AXPL_URL || "http://127.0.0.1:8080").replace(/\/$/, "");
const chromePath = process.env.PW_CHROMIUM || require("@playwright/test").chromium.executablePath();
const thresholds = { performance: 0.9, accessibility: 1, "best-practices": 0.95 };

// Un dossier de mesure, supprimé à la fin.
const id = `lighthouse-${process.pid}`;
const created = await (await fetch(`${base}/api/dossiers`, {
  method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ name: id })
})).json();
if (created.error) { console.error(created.error); process.exit(2); }

const pages = [
  { name: "accueil", url: `${base}/` },
  { name: "dossier", url: `${base}/dossiers/${encodeURIComponent(id)}?level=expert` }
];
const chrome = await chromeLauncher.launch({ chromePath, chromeFlags: ["--headless=new", "--no-sandbox"] });
mkdirSync("lighthouse-report", { recursive: true });
let failed = false;
try {
  for (const formFactor of ["desktop", "mobile"]) {
    for (const page of pages) {
      const config = formFactor === "desktop"
        ? { extends: "lighthouse:default", settings: { formFactor: "desktop", screenEmulation: { mobile: false, width: 1440, height: 1000, deviceScaleFactor: 1, disabled: false }, throttlingMethod: "simulate" } }
        : { extends: "lighthouse:default", settings: { formFactor: "mobile" } };
      const result = await lighthouse(page.url, {
        port: chrome.port, output: "html", logLevel: "error", onlyCategories: Object.keys(thresholds)
      }, config);
      writeFileSync(`lighthouse-report/${page.name}-${formFactor}.html`, result.report);
      const scores = Object.keys(thresholds).map((key) => {
        const score = result.lhr.categories[key].score;
        const ok = score >= thresholds[key];
        if (!ok) { failed = true; }
        return `${key} ${Math.round(score * 100)}${ok ? "" : ` (seuil ${thresholds[key] * 100})`}`;
      });
      console.log(`${page.name} — ${formFactor === "desktop" ? "ordinateur" : "téléphone"} : ${scores.join(", ")}`);
      if (failed) {
        for (const key of Object.keys(thresholds)) {
          const audits = result.lhr.categories[key].auditRefs
            .map((ref) => result.lhr.audits[ref.id])
            .filter((a) => a.score !== null && a.score < 1 && a.scoreDisplayMode !== "informative");
          for (const a of audits.slice(0, 8)) {
            console.log(`   - ${key} : ${a.title} (${a.displayValue || a.score})`);
            // Les éléments en cause, pour corriger sans ouvrir le rapport.
            const items = (a.details && a.details.items) || [];
            for (const item of items.slice(0, 6)) {
              const node = item.node || {};
              if (node.selector) { console.log(`       ${node.selector}  ${(node.snippet || "").slice(0, 100)}`); }
            }
          }
        }
      }
    }
  }
} finally {
  await chrome.kill();
  await fetch(`${base}/api/dossiers/${encodeURIComponent(id)}`, { method: "DELETE" });
}
process.exit(failed ? 1 : 0);
