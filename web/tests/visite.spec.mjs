// Visite de chaque écran, depuis la page de connexion, contre le vrai serveur
// Pharo. Pour chaque écran : aucune erreur JavaScript, aucune requête refusée
// sans raison, aucune violation d'accessibilité (WCAG 2.1 A et AA), rien qui
// déborde de l'écran, aucun identifiant en double, aucune image cassée, aucun
// « undefined », « null », « NaN » ou « [object Object] » affiché. Puis les
// mêmes écrans en anglais. Sur ordinateur, chaque bouton est essayé : une
// fenêtre ouverte est vérifiée puis refermée avec Échap. Pendant les clics,
// rien n'est envoyé à Pharo (les modifications sont interceptées et
// refusées) : la visite ne change rien pour les autres tests.
// Les défauts sont listés ensemble, écran par écran : un seul passage de la
// CI les montre tous.
import { gzipSync } from "node:zlib";
import { test, expect } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";
import { ADMIN } from "./accounts.mjs";

const AXE = ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"];
const PUBLIC = ["/", "/a-propos", "/aide", "/confidentialite", "/contact", "/demande-de-compte"];
// Les boutons qui changent de compte ou ouvrent l'impression : jamais cliqués.
const SKIP = /déconnecter|imprimer/i;
const BLOCKED = "Visite : modification interceptée";
const CONTROLS = "header.top button, header.top summary, main:not([hidden]) button, main:not([hidden]) summary, main:not([hidden]) [role=tab], .bar:not([hidden]) button";

// Les défauts d'une page, avec l'écran (et le bouton) où ils apparaissent.
function watch(page, problems, where, allowed = () => false) {
  page.on("pageerror", (e) => problems.push(`${where()} | erreur JavaScript | ${e.message}`));
  page.on("console", (m) => {
    // Une réponse en erreur est déjà notée ci-dessous, avec son adresse.
    if (m.type() === "error" && !/Failed to load resource/.test(m.text())) { problems.push(`${where()} | console | ${m.text()}`); }
  });
  page.on("response", (r) => {
    if (r.status() >= 400 && !allowed(r)) {
      const u = new URL(r.url());
      problems.push(`${where()} | HTTP ${r.status()} | ${r.request().method()} ${u.pathname}${u.search}`);
    }
  });
  page.on("requestfailed", (r) => {
    const f = r.failure();
    // Une requête interrompue en quittant l'écran (le canal en direct, par exemple) n'est pas un défaut.
    if (f && !/ERR_ABORTED|NS_BINDING_ABORTED/.test(f.errorText)) {
      problems.push(`${where()} | requête en échec | ${r.method()} ${new URL(r.url()).pathname} ${f.errorText}`);
    }
  });
}

// Aller à un écran. Une navigation interrompue par une autre (la page qui
// change d'adresse d'elle-même au même moment) est simplement refaite.
async function go(page, path) {
  for (let i = 0; ; i += 1) {
    try {
      return await page.goto(path);
    } catch (e) {
      if (i >= 2 || !/ERR_ABORTED|interrupted by another navigation/.test(e.message)) { throw e; }
      await page.waitForTimeout(300);
    }
  }
}

async function settle(page, pause = 250) {
  await page.waitForFunction(() => !document.body.hasAttribute("aria-busy"), null, { timeout: 10000 }).catch(() => {});
  await page.waitForTimeout(pause);
}

// Ce qui se voit à l'écran.
async function inspect(page, label, problems, { axe = true } = {}) {
  const found = await page.evaluate(() => {
    const out = [];
    const views = [...document.querySelectorAll("main")].filter((m) => !m.hidden);
    if (!views.length) { out.push("aucun écran visible"); }
    if (views.length > 1) { out.push("plusieurs écrans visibles : " + views.map((m) => m.id).join(", ")); }
    if (views.length && !views[0].innerText.trim()) { out.push(`écran ${views[0].id} vide`); }
    const doc = document.documentElement;
    if (doc.scrollWidth > doc.clientWidth + 1) {
      const wide = [...document.querySelectorAll("body *")].filter((e) => {
        const r = e.getBoundingClientRect();
        return r.width && r.right > doc.clientWidth + 1 && getComputedStyle(e).position !== "fixed";
      }).slice(-3).map((e) => e.tagName.toLowerCase() + (e.id ? "#" + e.id : "")
        + (typeof e.className === "string" && e.className.trim() ? "." + e.className.trim().split(/\s+/).join(".") : ""));
      out.push(`déborde horizontalement (${doc.scrollWidth} px pour ${doc.clientWidth}) : ${wide.join(", ")}`);
    }
    const text = document.body.innerText;
    const bad = /(^|[^\p{L}])(undefined|null|NaN)(?=$|[^\p{L}])|\[object Object\]/gu;
    let m;
    let n = 0;
    while ((m = bad.exec(text)) !== null && n < 5) {
      n += 1;
      out.push(`texte suspect « ${text.slice(Math.max(0, m.index - 30), m.index + 40).replace(/\s+/g, " ").trim()} »`);
    }
    const ids = {};
    document.querySelectorAll("[id]").forEach((e) => { ids[e.id] = (ids[e.id] || 0) + 1; });
    const dup = Object.keys(ids).filter((k) => ids[k] > 1);
    if (dup.length) { out.push("identifiants en double : " + dup.slice(0, 6).join(", ")); }
    [...document.images].forEach((i) => {
      if (i.complete && i.getAttribute("src") && !i.naturalWidth && i.offsetParent) { out.push("image cassée : " + i.getAttribute("src").slice(0, 80)); }
    });
    if (!document.title.trim() || /undefined|null/.test(document.title)) { out.push(`titre de page « ${document.title} »`); }
    return out;
  });
  found.forEach((f) => problems.push(`${label} | ${f}`));
  if (axe) {
    const r = await new AxeBuilder({ page }).withTags(AXE).analyze();
    r.violations.forEach((v) => problems.push(`${label} | accessibilité ${v.id} (${v.impact}) | ${v.nodes.slice(0, 2).map((n) => n.target.join(" ")).join(" ; ")}`));
  }
}

// Les données de la visite : un domaine d'activité, une facture tirée de la
// bibliothèque, deux dossiers (un rempli, un vide). Supprimés à la fin.
async function prepare(request, tag, data) {
  data.full = `e2e-visite-${tag}-${process.pid}`;
  data.empty = `${data.full}-vide`;
  const sector = await (await request.post("/api/sectors", { data: { title: `E2E Visite ${tag}` } })).json();
  expect(sector.error, "création du domaine d'activité").toBeUndefined();
  data.sector = sector.id;
  const doc = await (await request.post(`/api/sectors/${encodeURIComponent(data.sector)}/documents`, { data: { template: "facture", title: `E2E Facture visite ${tag}` } })).json();
  expect(doc.error, "création du document").toBeUndefined();
  data.model = doc.id;
  for (const name of [data.full, data.empty]) {
    const d = await (await request.post("/api/dossiers", { data: { name, model: data.model } })).json();
    expect(d.error, `création du dossier ${name}`).toBeUndefined();
  }
  const form = await (await request.get(`/api/dossiers/${encodeURIComponent(data.full)}/form?level=expert`)).json();
  for (const f of (form.fields || []).filter((x) => ["string", "longtext", "email", "phone", "number", "date"].includes(x.type) && !x.locked).slice(0, 6)) {
    const value = { email: "contact@exemple.mg", phone: "+261 34 00 000 00", number: "1250", date: "2026-12-07" }[f.type] || `Réponse ${f.label}`;
    await request.post(`/api/dossiers/${encodeURIComponent(data.full)}/field`, { data: { label: f.label, value } });
  }
  // Une ligne d'articles : le tableau, ses montants et les totaux calculés.
  if ((form.fields || []).some((x) => x.label === "Articles")) {
    await request.post(`/api/dossiers/${encodeURIComponent(data.full)}/field`, {
      data: { label: "Articles", value: [{ "Désignation": "Sac de riz", "Quantité": 2, "Prix unitaire": 150000 }] } });
  }
  await request.post(`/api/dossiers/${encodeURIComponent(data.full)}/save`, { data: {} });
}

async function cleanup(request, data) {
  for (const id of [data.full, data.empty].filter(Boolean)) { await request.delete(`/api/dossiers/${encodeURIComponent(id)}`); }
  if (data.model) { await request.delete(`/api/domains/${encodeURIComponent(data.model)}`); }
  if (data.sector) { await request.delete(`/api/sectors/${encodeURIComponent(data.sector)}`); }
}

function screens(d) {
  const dos = `/dossiers/${encodeURIComponent(d.full)}`;
  const mod = encodeURIComponent(d.model);
  const sec = `/secteurs/${encodeURIComponent(d.sector)}`;
  return [
    "/espace", "/domaines", `/domaines/${mod}`, `/domaines/${mod}?vue=tableau`, `/domaines/${mod}?vue=colonnes`,
    `${dos}?level=simple&affichage=question`, `${dos}?level=base&affichage=etapes`, `${dos}?level=expert&affichage=page`,
    `/dossiers/${encodeURIComponent(d.empty)}?level=expert`, `${dos}/a4?level=expert`,
    "/nouveau-domaine", `/domaines/${mod}/modifier`, `/domaines/${mod}/en-tete`, `/domaines/${mod}/versions`,
    sec, `${sec}/ajouter`, `${sec}/en-tete`,
    "/tableau-de-bord", "/recherche", "/recherche?q=e2e-visite", "/journal", "/utilisateurs", "/organisations", "/demandes",
    "/parametres", "/site/modifier", "/espace/modifier", "/mot-de-passe", ...PUBLIC
  ];
}

const report = (problems) => "\n" + problems.join("\n") + "\n";

// Les réponses de Pharo pendant la visite (lectures seulement), écrites
// compressées dans le journal de la CI : elles permettent de revoir chaque
// écran ailleurs, avec les vraies données, sans relancer Pharo.
function recordApi(page) {
  const seen = {};
  page.on("response", async (r) => {
    const u = new URL(r.url());
    if (r.request().method() !== "GET" || !u.pathname.startsWith("/api/") || u.pathname === "/api/live") { return; }
    try {
      const body = (await r.text()).replace(/"(token|password|secret)"\s*:\s*"[^"]*"/gi, "\"$1\":\"…\"");
      seen[u.pathname + u.search] = { status: r.status(), body };
    } catch { /* réponse interrompue en quittant l'écran */ }
  });
  return () => { if (Object.keys(seen).length) { console.log("VISITE-API " + gzipSync(JSON.stringify(seen)).toString("base64")); } };
}

test.describe("visite de chaque écran", () => {
  test.describe.configure({ mode: "serial" });

  test("sans compte : les pages publiques, puis la connexion", async ({ browser }) => {
    test.setTimeout(180000);
    const context = await browser.newContext({ storageState: { cookies: [], origins: [] } });
    const page = await context.newPage();
    const problems = [];
    let here = "";
    // Le mauvais mot de passe, essayé exprès : 401 attendu.
    watch(page, problems, () => here, (r) => r.status() === 401 && new URL(r.url()).pathname === "/api/session" && r.request().method() === "POST");
    try {
      for (const path of [...PUBLIC, "/connexion", "/domaines", "/dossiers/inconnu", "/parametres"]) {
        here = `${path} (sans compte)`;
        await go(page, path);
        await settle(page);
        await inspect(page, here, problems);
      }
      // La connexion : champs vides, mauvais mot de passe, puis le bon.
      here = "/connexion";
      await go(page, "/connexion");
      await settle(page);
      await page.click("#authSubmit");
      await expect(page.locator("#authError")).toBeVisible();
      await page.fill("#auLogin", ADMIN.login);
      await page.fill("#auPassword", "pas-le-bon-mot-de-passe");
      await page.click("#authSubmit");
      await expect(page.locator("#authError")).toBeVisible();
      await inspect(page, "/connexion (mot de passe refusé)", problems);
      await page.fill("#auPassword", ADMIN.password);
      await page.click("#authSubmit");
      await expect(page).toHaveURL(/\/espace$/);
      here = "/espace (après connexion)";
      await settle(page);
      await inspect(page, here, problems);
      // Une adresse ouverte sans session s'affiche après la connexion.
      await context.clearCookies();
      here = "/parametres (session perdue)";
      await go(page, "/parametres");
      await settle(page);
      await expect(page.locator("#authView")).toBeVisible();
      await page.fill("#auLogin", ADMIN.login);
      await page.fill("#auPassword", ADMIN.password);
      await page.click("#authSubmit");
      await expect(page.locator("#settingsView")).toBeVisible();
      await settle(page);
    } finally {
      await context.close();
    }
    expect(problems, report(problems)).toEqual([]);
  });

  test("chaque écran de l'application, en français puis en anglais", async ({ page, request }, info) => {
    test.setTimeout(600000);
    const data = {};
    const problems = [];
    let here = "";
    watch(page, problems, () => here);
    const dump = info.project.name === "ordinateur" ? recordApi(page) : () => {};
    try {
      await prepare(request, info.project.name, data);
      for (const path of screens(data)) {
        here = path;
        await go(page, path);
        await settle(page);
        await inspect(page, path, problems);
      }
      dump();
      // L'anglais, choisi comme dans le menu : sur place, sans recharger.
      here = "/espace (passage à l'anglais)";
      await go(page, "/espace");
      await settle(page);
      await page.evaluate(() => {
        const s = document.getElementById("lang");
        s.value = "en";
        s.dispatchEvent(new Event("change", { bubbles: true }));
      });
      await page.waitForFunction(() => document.documentElement.lang === "en", null, { timeout: 5000 });
      await settle(page);
      for (const path of screens(data)) {
        here = `${path} (anglais)`;
        await go(page, path);
        await settle(page);
        await inspect(page, here, problems, { axe: false });
      }
    } finally {
      await request.post("/api/me/language", { data: { language: "fr" } });
      await cleanup(request, data);
    }
    expect(problems, report(problems)).toEqual([]);
  });

  test("chaque bouton de chaque écran (ordinateur)", async ({ page, request }, info) => {
    test.skip(info.project.name !== "ordinateur", "une fois suffit");
    test.setTimeout(900000);
    const data = {};
    const problems = [];
    const tried = new Set();
    let here = "";
    let sent = 0;
    // Rien ne part vers Pharo pendant les clics : chaque modification est
    // refusée, comme le ferait un serveur qui dit non. L'écran doit le dire
    // proprement (et revenir comme avant).
    watch(page, problems, () => here, (r) => r.status() === 409 && r.request().method() !== "GET");
    try {
      await prepare(request, "boutons", data);
      await page.route("**/api/**", (route) => {
        if (route.request().method() === "GET") { return route.continue(); }
        sent += 1;
        return route.fulfill({ status: 409, contentType: "application/json", body: JSON.stringify({ error: BLOCKED }) });
      });
      // Une question (« Supprimer ? ») : non, rien ne change. Quitter une page
      // modifiée (beforeunload) : oui, la visite continue ailleurs.
      page.on("dialog", (d) => (d.type() === "beforeunload" ? d.accept() : d.dismiss()).catch(() => {}));
      const mark = () => page.evaluate((sel) => [...document.querySelectorAll(sel)]
        .filter((e) => e.offsetParent !== null && !e.disabled && !e.closest("[hidden]") && e.type !== "submit")
        .map((e, i) => {
          e.setAttribute("data-visite", String(i));
          const label = (e.getAttribute("aria-label") || e.textContent || e.title || "").replace(/\s+/g, " ").trim().slice(0, 50);
          return { i, label, header: !!e.closest("header.top"), key: (e.id || "") + "|" + label };
        }), CONTROLS);
      for (const path of screens(data)) {
        here = path;
        const opened = await go(page, path).then(() => true, (e) => { problems.push(`${path} | écran inaccessible | ${e.message.split("\n")[0]}`); return false; });
        if (!opened) { continue; }
        await settle(page);
        const controls = (await mark()).filter((c) => c.label && !SKIP.test(c.label) && !tried.has(c.header ? c.key : path + c.key));
        for (const c of controls.slice(0, 25)) {
          try {
            tried.add(c.header ? c.key : path + c.key);
            here = `${path} › « ${c.label} »`;
            let button = page.locator(`[data-visite="${c.i}"]`);
            if (!(await button.isVisible().catch(() => false))) {
              // Le clic précédent a changé l'écran : on y revient.
              await go(page, path);
              await settle(page);
              const again = (await mark()).find((x) => x.key === c.key);
              if (!again) { continue; }
              button = page.locator(`[data-visite="${again.i}"]`);
              if (!(await button.isVisible().catch(() => false))) { continue; }
            }
            await button.click({ timeout: 3000 }).catch((e) => problems.push(`${here} | clic impossible | ${e.message.split("\n")[0]}`));
            await settle(page, 100);
            if (await page.locator("dialog[open]").count()) {
              await inspect(page, `${here} (fenêtre)`, problems);
              await page.keyboard.press("Escape");
              await page.waitForTimeout(150);
              if (await page.locator("dialog[open]").count()) {
                problems.push(`${here} | la fenêtre ne se ferme pas avec Échap`);
                await go(page, path);
                await settle(page);
              }
            }
            const now = new URL(page.url());
            if (now.pathname !== new URL(path, page.url()).pathname) {
              await inspect(page, `${here} → ${now.pathname}`, problems, { axe: false });
              await go(page, path);
              await settle(page);
            }
          } catch (e) {
            // Un essai qui tourne mal n'arrête pas la visite : il est noté, et on repart de l'écran.
            problems.push(`${here} | visite interrompue | ${e.message.split("\n")[0]}`);
            await go(page, path).catch(() => {});
            await settle(page);
          }
        }
      }
    } finally {
      await page.unroute("**/api/**").catch(() => {});
      await cleanup(request, data);
    }
    console.log(`Visite des boutons : ${tried.size} essayés, ${sent} modifications interceptées.`);
    expect(problems, report(problems)).toEqual([]);
  });
});
