// Mesure Lighthouse de l'application web AXΨL (performance, accessibilité,
// bonnes pratiques ; et référencement pour les pages publiques), sur ordinateur et sur téléphone, contre le serveur Pharo.
// Échoue si une note passe sous le seuil. Le rapport HTML est écrit dans
// web/lighthouse-report/.
//   AXPL_URL=http://127.0.0.1:8080 npm run lighthouse
import { mkdirSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import lighthouse from "lighthouse";
import * as lighthouseConstants from "lighthouse/core/config/constants.js";
import * as chromeLauncher from "chrome-launcher";

const require = createRequire(import.meta.url);
const base = (process.env.AXPL_URL || "http://127.0.0.1:8080").replace(/\/$/, "");
const chromePath = process.env.PW_CHROMIUM || require("@playwright/test").chromium.executablePath();
const thresholds = { performance: 0.9, accessibility: 1, "best-practices": 0.95 };

// M10 : on se connecte d'abord (le compte des tests de bout en bout) ; le
// cookie de session accompagne chaque requête et chaque page mesurée.
const login = process.env.AXPL_LOGIN || "admin-e2e";
const password = process.env.AXPL_PASSWORD || "Mot-de-passe-e2e-2026";
const signIn = await fetch(`${base}/api/session`, {
  method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ login, password })
});
if (!signIn.ok) { console.error(`Connexion refusée : ${(await signIn.json()).error}`); process.exit(2); }
const cookie = signIn.headers.get("set-cookie").split(";")[0];
const headers = { "Content-Type": "application/json", Cookie: cookie };

// Un dossier de mesure, supprimé à la fin.
const id = `lighthouse-${process.pid}`;
const created = await (await fetch(`${base}/api/dossiers`, {
  method: "POST", headers, body: JSON.stringify({ name: id })
})).json();
if (created.error) { console.error(created.error); process.exit(2); }

const pages = [
  { name: "accueil", url: `${base}/`, seo: true },
  { name: "contact", url: `${base}/contact`, seo: true },
  { name: "decouvrir", url: `${base}/decouvrir`, seo: true },
  { name: "espace", url: `${base}/espace` },
  { name: "domaines", url: `${base}/domaines` },
  { name: "domaine", url: `${base}/domaines/${encodeURIComponent(created.model)}` },
  { name: "dossier", url: `${base}/dossiers/${encodeURIComponent(id)}?level=expert` },
  { name: "utilisateurs", url: `${base}/utilisateurs` }
];
const chrome = await chromeLauncher.launch({ chromePath, chromeFlags: ["--headless=new", "--no-sandbox"] });
mkdirSync("lighthouse-report", { recursive: true });
let failed = false;
try {
  for (const formFactor of ["desktop", "mobile"]) {
    for (const page of pages) {
      // Les pages publiques : aussi le référencement (SEO).
      const lim = page.seo ? { ...thresholds, seo: 0.9 } : thresholds;
      const config = formFactor === "desktop"
        // Ordinateur : le préréglage « desktop » de Lighthouse (réseau 4G dense,
        // processeur non ralenti). Sans lui, la mesure gardait le ralentissement
        // ×4 du téléphone, et une tâche réelle de 100 ms comptait pour 400 ms.
        ? { extends: "lighthouse:default", settings: { formFactor: "desktop", screenEmulation: { mobile: false, width: 1440, height: 1000, deviceScaleFactor: 1, disabled: false },
          throttlingMethod: "simulate", throttling: lighthouseConstants.throttling.desktopDense4G } }
        : { extends: "lighthouse:default", settings: { formFactor: "mobile" } };
      // Une mesure peut échouer (note absente : métrique non calculée) : on la refait une fois.
      const measure = async () => {
        let run;
        for (let attempt = 1; attempt <= 2; attempt += 1) {
          run = await lighthouse(page.url, {
            port: chrome.port, output: "html", logLevel: "error", onlyCategories: Object.keys(lim),
            extraHeaders: { Cookie: cookie }
          }, config);
          const missing = Object.keys(lim).some((key) => run.lhr.categories[key].score === null);
          if (!missing) { break; }
          if (attempt === 1) { console.log(`   ${page.name} (${formFactor}) : mesure incomplète, nouvel essai`); }
        }
        return run;
      };
      // La note de performance varie d'une mesure à l'autre sur une machine
      // partagée (temps de blocage) : sous le seuil, on garde la médiane de
      // cinq mesures, comme le recommande Lighthouse (« variability » : la
      // médiane de 5 mesures). Le seuil, lui, ne change pas.
      let result = await measure();
      const perf = (run) => run.lhr.categories.performance.score ?? 0;
      if (perf(result) < thresholds.performance) {
        const runs = [result];
        for (let k = 0; k < 4; k += 1) { runs.push(await measure()); }
        runs.sort((a, b) => perf(a) - perf(b));
        console.log(`   ${page.name} (${formFactor}) : performance ${runs.map((r) => Math.round(perf(r) * 100)).join(", ")} → médiane`);
        result = runs[2];
      }
      writeFileSync(`lighthouse-report/${page.name}-${formFactor}.html`, result.report);
      if (result.lhr.runtimeError) { console.log(`   erreur Lighthouse : ${result.lhr.runtimeError.code} ${result.lhr.runtimeError.message}`); }
      let pageFailed = false;
      const scores = Object.keys(lim).map((key) => {
        const score = result.lhr.categories[key].score ?? 0;
        if (result.lhr.categories[key].score === null) {
          const broken = result.lhr.categories[key].auditRefs.map((ref) => result.lhr.audits[ref.id])
            .filter((a) => a.scoreDisplayMode === "error");
          for (const a of broken) { console.log(`   ${key} non mesurable : ${a.title} — ${a.errorMessage}`); }
        }
        const ok = score >= lim[key];
        if (!ok) { failed = true; pageFailed = true; }
        return `${key} ${Math.round(score * 100)}${ok ? "" : ` (seuil ${lim[key] * 100})`}`;
      });
      console.log(`${page.name} — ${formFactor === "desktop" ? "ordinateur" : "téléphone"} : ${scores.join(", ")}`);
      if (pageFailed) {
        // D'où vient le temps de blocage : les tâches longues et le travail du fil principal.
        const long = result.lhr.audits["long-tasks"];
        for (const item of (long && long.details && long.details.items ? long.details.items : []).slice(0, 6)) {
          console.log(`   tâche longue : ${Math.round(item.duration)} ms à ${Math.round(item.startTime)} ms — ${item.url}`);
        }
        const work = result.lhr.audits["mainthread-work-breakdown"];
        for (const item of (work && work.details && work.details.items ? work.details.items : []).slice(0, 6)) {
          console.log(`   fil principal : ${item.groupLabel || item.group} ${Math.round(item.duration)} ms`);
        }
        // Les requêtes de la page (taille, durée) : une réponse lourde ou lente se voit ici.
        const net = result.lhr.audits["network-requests"];
        for (const item of (net && net.details && net.details.items ? net.details.items : []).slice(0, 12)) {
          console.log(`   requête : ${item.url.replace(base, "")} — ${Math.round((item.transferSize || 0) / 1024)} Ko transférés, ${Math.round((item.resourceSize || 0) / 1024)} Ko, ${Math.round(item.networkEndTime - item.networkRequestTime)} ms (fin à ${Math.round(item.networkEndTime)} ms)`);
        }
        // Le détail d'une tâche longue : les événements de la trace qu'elle
        // contient, par durée totale (la trace entière est jointe au rapport).
        const trace = result.artifacts && (result.artifacts.Trace || (result.artifacts.traces && result.artifacts.traces.defaultPass));
        if (trace && trace.traceEvents) {
          writeFileSync(`lighthouse-report/${page.name}-${formFactor}-trace.json`, JSON.stringify(trace));
          const events = trace.traceEvents;
          // Toute tranche de plus de 200 ms, quel que soit son nom : la plus longue d'abord.
          const tasks = events.filter((e) => e.ph === "X" && e.dur > 200000).sort((a, b) => b.dur - a.dur);
          if (!tasks.length) { console.log(`   trace : ${events.length} événements, aucun de plus de 200 ms`); }
          // Ce qui se passe, fil par fil, dans la fenêtre de la plus longue tâche
          // (repérée depuis navigationStart du document mesuré).
          const longest = long && long.details && long.details.items && long.details.items[0];
          const nav = events.filter((e) => e.name === "navigationStart" && e.args && e.args.data
            && String(e.args.data.documentLoaderURL || "").startsWith(page.url.split("?")[0])).pop();
          if (longest && nav) {
            const from = nav.ts + longest.startTime * 1000, to = from + longest.duration * 1000;
            const names = (e) => (events.find((m) => m.ph === "M" && m.name === "thread_name" && m.pid === e.pid && m.tid === e.tid) || { args: { name: "fil " + e.tid } }).args.name;
            const seen = {};
            for (const e of events) {
              if (!e.ts || e.ts > to || (e.ts + (e.dur || 0)) < from) { continue; }
              const key = `${e.pid === nav.pid ? "page" : "autre"}/${names(e)} ${e.name}/${e.ph}`;
              const clipped = e.dur ? Math.min(to, e.ts + e.dur) - Math.max(from, e.ts) : 0;
              seen[key] = seen[key] || [0, 0];
              seen[key][0] += clipped; seen[key][1] += 1;
            }
            const top = Object.entries(seen).sort((a, b) => b[1][0] - a[1][0] || b[1][1] - a[1][1]).slice(0, 15);
            for (const [k, v] of top) { console.log(`   fenêtre : ${k} — ${Math.round(v[0] / 1000)} ms, ${v[1]} événement(s)`); }
          }
          for (const t of tasks.slice(0, 4)) {
            const inside = events.filter((e) => e.pid === t.pid && e.tid === t.tid && e.ts >= t.ts && e.ts < t.ts + t.dur && e !== t && e.ph === "X");
            const byName = {};
            for (const e of inside) { byName[e.name] = (byName[e.name] || 0) + (e.dur || 0); }
            const top = Object.entries(byName).sort((a, b) => b[1] - a[1]).slice(0, 10)
              .map(([n, d]) => `${n} ${Math.round(d / 1000)} ms`).join(" ; ");
            const thread = events.find((e) => e.ph === "M" && e.name === "thread_name" && e.pid === t.pid && e.tid === t.tid);
            console.log(`   trace : ${t.name} [${t.cat}] ${Math.round(t.dur / 1000)} ms (${thread ? thread.args.name : "fil " + t.tid}) — ${top || "rien de plus fin"}`);
          }
        } else {
          console.log(`   trace absente des artefacts (${Object.keys(result.artifacts || {}).slice(0, 12).join(", ") || "aucun artefact"})`);
        }
        const boot = result.lhr.audits["bootup-time"];
        for (const item of (boot && boot.details && boot.details.items ? boot.details.items : []).slice(0, 4)) {
          console.log(`   script : ${item.url} — exécution ${Math.round(item.scripting)} ms, analyse ${Math.round(item.scriptParseCompile)} ms`);
        }
        for (const key of Object.keys(thresholds)) {
          const audits = result.lhr.categories[key].auditRefs
            .map((ref) => result.lhr.audits[ref.id])
            .filter((a) => a.score !== null && a.score < 1 && a.scoreDisplayMode !== "informative");
          for (const a of audits.slice(0, 8)) {
            console.log(`   - ${key} : ${a.title} (${a.displayValue || a.score})`);
            // Les éléments en cause, pour corriger sans ouvrir le rapport.
            const items = a.details && Array.isArray(a.details.items) ? a.details.items : [];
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
  await fetch(`${base}/api/dossiers/${encodeURIComponent(id)}`, { method: "DELETE", headers: { Cookie: cookie } });
}
process.exit(failed ? 1 : 0);
