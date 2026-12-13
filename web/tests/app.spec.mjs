// Application web AXΨL, de bout en bout, contre le vrai serveur Pharo.
// Les nombres attendus sont lus dans l'API : les tests vérifient que la page
// montre ce que le framework décide, pour n'importe quel objet servi.
// Chaque test travaille sur son propre dossier, supprimé à la fin.
import { test, expect } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";
import { ADMIN } from "./accounts.mjs";

// Les violations axe-core (WCAG 2.1 A et AA) de la page, en texte.
async function axe(page) {
  const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
  return result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`);
}

let dossier = null;
let counter = 0;
const api = (path) => `/api/dossiers/${encodeURIComponent(dossier)}/${path}`;

async function form(request, level, requiredOnly = false) {
  const r = await request.get(api(`form?level=${level}&requiredOnly=${requiredOnly}`));
  return r.json();
}

async function domainOfDossier(request) {
  return (await form(request, "simple")).dossier.model;
}

// La page entière : les tests qui ne portent pas sur la forme du formulaire
// voient tous les champs du niveau.
async function open(page, level = "simple", affichage = "page") {
  await page.goto(`/dossiers/${encodeURIComponent(dossier)}?level=${level}&affichage=${affichage}`);
  await expect(page.locator("#sections section").first()).toBeVisible();
}

// Les actions moins courantes d'un document sont dans le menu « Plus d’actions ».
async function domainAction(page, id) {
  await page.locator("#domainMore > summary").click();
  await page.click(id);
}

// M09 : un dossier soumis ou validé ne se supprime pas ; on le ramène
// d'abord à un statut modifiable (l'administrateur des tests le peut).
async function unlock(request, id) {
  const path = `/api/dossiers/${encodeURIComponent(id)}/workflow`;
  for (let i = 0; i < 3; i += 1) {
    const w = await (await request.get(path)).json();
    if (!w.locked) { return; }
    const back = (w.actions || []).find((a) => a.allowed && ["retirer", "rejeter", "rouvrir"].includes(a.id));
    if (!back) { return; }
    await request.post(path, { data: { action: back.id, comment: "Nettoyage des tests" } });
  }
}

test.beforeEach(async ({ request, page }, info) => {
  dossier = `e2e-${info.project.name}-${process.pid}-${++counter}`;
  const created = await (await request.post("/api/dossiers", { data: { name: dossier } })).json();
  expect(created.error, "création du dossier de test").toBeUndefined();
  const errors = [];
  page.on("pageerror", (e) => errors.push(e.message));
  page.on("console", (m) => { if (m.type() === "error") { errors.push(m.text()); } });
  page.consoleErrors = errors;
});

test.afterEach(async ({ page, request }) => {
  // Une modification affichée tout de suite (Ψ optimiste) peut encore être en
  // route vers Pharo : on attend sa confirmation avant de supprimer le dossier.
  await page.waitForFunction(() => !document.body || !document.body.hasAttribute("aria-busy"), null, { timeout: 10000 }).catch(() => {});
  const list = await (await request.get("/api/dossiers")).json();
  for (const d of list.filter((d) => d.id.startsWith(`e2e-${test.info().project.name}-${process.pid}-`))) {
    await unlock(request, d.id);
    await request.delete(`/api/dossiers/${encodeURIComponent(d.id)}`);
  }
  // Les documents créés par les tests (titre « E2E … ») : après leurs dossiers.
  const models = await (await request.get("/api/models")).json();
  const all = await (await request.get("/api/dossiers")).json();
  const created = models.filter((m) => m.kind === "domaine" && m.title.startsWith("E2E "));
  for (const m of created) {
    // Leurs dossiers d'abord, quel que soit leur nom (un numéro FAC-… par exemple).
    for (const d of all.filter((d) => d.model === m.model)) {
      await request.delete(`/api/dossiers/${encodeURIComponent(d.id)}`);
    }
  }
  // Un document cité par un autre ne se supprime qu'après lui : plusieurs passes.
  let left = created;
  for (let pass = 0; pass < 3 && left.length; pass += 1) {
    const again = [];
    for (const m of left) {
      const r = await (await request.delete(`/api/domains/${encodeURIComponent(m.model)}`)).json();
      if (r.error) { again.push(m); }
    }
    left = again;
  }
  // Puis les domaines d'activité des tests : leurs autres documents (classes décrites) reviennent sans domaine.
  const sectors = await (await request.get("/api/sectors")).json();
  for (const sec of sectors.filter((x) => x.title.startsWith("E2E "))) {
    await request.delete(`/api/sectors/${encodeURIComponent(sec.id)}`);
  }
  // Un dossier inconnu répond 404 : le navigateur le note dans la console.
  // M10 : les comptes créés par les tests sont désactivés (leurs sessions se ferment).
  const users = await (await request.get("/api/users")).json();
  for (const u of (users.users || []).filter((x) => x.active && x.login.startsWith(`e2e-`) && x.login.includes(`-${test.info().project.name}-${process.pid}-`))) {
    await request.post(`/api/users/${encodeURIComponent(u.login)}`, { data: { active: false } });
  }
  const errors = page.consoleErrors.filter((e) =>
    !(page.allow404 && e.includes("404")) && !(page.allowNetworkErrors && e.includes("net::ERR"))
    && !(page.allowAuthErrors && (e.includes("401") || e.includes("403"))));
  expect(errors, "erreurs JavaScript dans la console").toEqual([]);
});

test("la page affiche le formulaire décidé par le framework", async ({ page, request }) => {
  const data = await form(request, "simple");
  await open(page);
  await expect(page.locator("#title")).toHaveText(data.title);
  await expect(page).toHaveTitle(`${data.title} — AXΨL`);
  await expect(page.locator("#levels button")).toHaveCount(data.levels.length);
  await expect(page.locator("#levels button[aria-pressed=true]")).toHaveText("Simple");
  await expect(page.locator(".cell")).toHaveCount(data.fields.length);
  for (const f of data.fields) {
    await expect(page.locator(`.cell[data-focus="${f.label}"] label`).first()).toHaveText(f.label);
  }
});

test("changer de niveau et de contexte", async ({ page, request }) => {
  await open(page);
  for (const level of ["base", "expert"]) {
    const data = await form(request, level);
    await page.click(`[data-level="${level}"]`);
    await expect(page.locator(".cell")).toHaveCount(data.fields.length);
    // Le singulier jusqu'à 1 : « 1 champ masqué », « 0 masqué ».
    const n = data.fields.length, h = data.hidden.length;
    await expect(page.locator("#count")).toContainText(`${n} ${n > 1 ? "champs affichés" : "champ affiché"}, ${h} ${h > 1 ? "masqués" : "masqué"}`);
  }
  const requiredOnly = await form(request, "expert", true);
  await page.check("#requiredOnly");
  await expect(page.locator(".cell")).toHaveCount(requiredOnly.fields.length);
  await expect(page.locator("#count")).toContainText(requiredOnly.context);
});

test("les champs masqués sont annoncés avec leur raison", async ({ page, request }) => {
  const data = await form(request, "simple");
  test.skip(data.hidden.length === 0, "rien de masqué au niveau Simple");
  await open(page);
  const first = data.hidden[0];
  await expect(page.locator(".note", { hasText: first.label })).toContainText(first.reason);
});

test("une saisie refusée est signalée et bloque Enregistrer", async ({ page, request }) => {
  const data = await form(request, "simple");
  const number = data.fields.find((f) => f.type === "number");
  test.skip(!number, "pas de champ nombre");
  await open(page);
  const input = page.locator(`.cell[data-focus="${number.label}"] input`);
  await input.fill("-5");
  await input.press("Tab");
  await expect(page.locator(`.cell[data-focus="${number.label}"] .error`)).toBeVisible();
  // Le message de SimpleRene est montré en français (AXPLMessages).
  await expect(page.locator(`.cell[data-focus="${number.label}"] .error`)).not.toContainText("entered");
  // La raison du refus, pas seulement le nom du champ (SRMultipleErrors de SimpleRene).
  await expect(page.locator(`.cell[data-focus="${number.label}"] .error`)).not.toHaveText(number.label);
  await expect(input).toHaveAttribute("aria-invalid", "true");
  await expect(page.locator("#save")).toBeDisabled();
  await expect(page.locator("#status")).toContainText(number.label);
  await input.fill("30");
  await input.press("Tab");
  await expect(page.locator(`.cell[data-focus="${number.label}"] .error`)).toHaveCount(0);
  await expect(page.locator("#save")).toBeEnabled();
});

test("une saisie valide est écrite dans l'objet Pharo", async ({ page, request }) => {
  const data = await form(request, "simple");
  const text = data.fields.find((f) => f.type === "string");
  await open(page);
  const input = page.locator(`.cell[data-focus="${text.label}"] input`);
  await input.fill("Rakoto");
  await input.press("Tab");
  await expect.poll(async () => (await form(request, "simple")).fields.find((f) => f.label === text.label).value).toBe("Rakoto");
  await page.reload();
  await expect(page.locator(`.cell[data-focus="${text.label}"] input`)).toHaveValue("Rakoto");
});

test("« Pourquoi ? » montre l'explication aux trois niveaux", async ({ page, request }) => {
  const data = await form(request, "base");
  const f = data.fields[data.fields.length - 1];
  await open(page, "base");
  await page.click(`[data-why="${f.label}"]`);
  await expect(page.locator("#side .fname")).toHaveText(f.label);
  await expect(page.locator("#side .expl")).toHaveCount(data.levels.length);
  await expect(page.locator("#side .expl.cur")).toContainText("votre niveau");
  if (f.explanations.base) {
    await expect(page.locator("#side .expl.cur")).toContainText(f.explanations.base);
  }
});

test("Ψ est grisé hors du niveau le plus privilégié", async ({ page }) => {
  await open(page, "simple");
  await expect(page.locator('[data-cmd="create"]')).toBeDisabled();
  await expect(page.locator('[data-cmd="rename"]')).toBeDisabled();
});

test("Ψ : créer un champ « liste de choix » puis l'annuler", async ({ page, request }) => {
  await open(page, "expert");
  const before = (await form(request, "expert")).fields.length;
  await page.click('[data-cmd="create"]');
  const dialog = page.locator("dialog#modal");
  await expect(dialog).toBeVisible();
  await expect(dialog.locator("#m-options")).toBeHidden();
  await dialog.locator("#m-label").fill("Risque");
  await dialog.locator("#m-type").selectOption("select");
  await expect(dialog.locator("#m-options")).toBeVisible();
  await dialog.locator('button[type="submit"]').click();
  await expect(dialog.locator(".merr")).toContainText("Choix proposés");
  await dialog.locator("#m-options").fill("Faible, Moyen, Élevé");
  await dialog.locator('button[type="submit"]').click();
  await expect(dialog).toBeHidden();
  await expect(page.locator(".cell")).toHaveCount(before + 1);
  await expect(page.locator('.cell[data-focus="Risque"] select option')).toHaveText(["Choisir…", "Faible", "Moyen", "Élevé"]);
  await expect(page.locator("#side .fname")).toHaveText("Risque");
  await page.click('[data-cmd="undo"]');
  await expect(page.locator(".cell")).toHaveCount(before);
});

test("Ψ : renommer et changer le niveau par les boîtes de dialogue", async ({ page, request }) => {
  const data = await form(request, "expert");
  const f = data.fields[0];
  await open(page, "expert");
  await page.click(`[data-why="${f.label}"]`);
  await page.click('[data-cmd="rename"]');
  await page.fill("#m-label", f.label + " (Ψ)");
  await page.click('dialog#modal button[type="submit"]');
  await expect(page.locator(`.cell[data-focus="${f.label} (Ψ)"]`)).toBeVisible();
  await page.click('[data-cmd="level"]');
  await page.selectOption("#m-level", "expert");
  await page.click('dialog#modal button[type="submit"]');
  await expect(page.locator("#side .badges")).toContainText("Dès le niveau Expert");
  await page.click('[data-level="simple"]');
  await expect(page.locator(`.cell[data-focus="${f.label} (Ψ)"]`)).toHaveCount(0);
});

test("Ψ optimiste : la modification s'affiche tout de suite, Pharo confirme, et un refus remet l'écran", async ({ page, request }) => {
  await open(page, "expert");
  const before = (await form(request, "expert")).fields.length;
  await page.click('[data-cmd="create"]');
  await page.fill("#m-label", "Optimiste");
  await page.click('dialog#modal button[type="submit"]');
  // À l'écran en quelques millisecondes, avant même la réponse de Pharo.
  await expect(page.locator('.cell[data-focus="Optimiste"]')).toBeVisible();
  expect(Number((await page.locator("html").getAttribute("data-psi-ms")).replace(",", "."))).toBeLessThan(100);
  // Puis Pharo confirme : les trois temps sont affichés.
  await expect(page.locator("#liveNote")).toContainText("confirmé par Pharo en");
  await expect(page.locator("#liveNote")).toContainText("Moteur Ψ :");
  expect((await form(request, "expert")).fields.length).toBe(before + 1);
  // Annuler : l'écran d'avant revient tout de suite, puis Pharo confirme.
  await page.click('[data-cmd="undo"]');
  await expect(page.locator('.cell[data-focus="Optimiste"]')).toHaveCount(0);
  await expect(page.locator("#liveNote")).toContainText("confirmé par Pharo en");
  expect((await form(request, "expert")).fields.length).toBe(before);
  expect(page.consoleErrors).toEqual([]);
});

test("Échap ferme une boîte de dialogue sans rien changer", async ({ page, request }) => {
  await open(page, "expert");
  const before = await form(request, "expert");
  await page.click('[data-cmd="create"]');
  await page.fill("#m-label", "Inutile");
  await page.keyboard.press("Escape");
  await expect(page.locator("dialog#modal")).toBeHidden();
  expect((await form(request, "expert")).fields.length).toBe(before.fields.length);
});

test("Enregistrer et Réinitialiser", async ({ page, request }) => {
  await open(page);
  await page.click("#save");
  await expect(page.locator("#toast")).toBeVisible();
  const text = (await form(request, "simple")).fields.find((f) => f.type === "string");
  const input = page.locator(`.cell[data-focus="${text.label}"] input`);
  await input.fill("Rakoto");
  await input.press("Tab");
  await page.click("#reset");
  await page.click('dialog#modal button[type="submit"]');
  await expect(page.locator(`.cell[data-focus="${text.label}"] input`)).toHaveValue("");
});

test("pas de défilement horizontal", async ({ page }) => {
  const overflow = () => page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
  for (const level of ["simple", "expert"]) {
    await open(page, level);
    expect(await overflow(), level).toBeLessThanOrEqual(0);
  }
  await page.goto("/domaines");
  await expect(page.locator(".domains").first()).toBeVisible();
  expect(await overflow(), "domaines").toBeLessThanOrEqual(0);
});

test.describe("accessibilité (axe-core, WCAG 2.1 A et AA)", () => {
  async function audit(page) {
    const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
    const summary = result.violations.map((v) => `${v.id} (${v.impact}) : ${v.help} — ${v.nodes.map((n) => n.target.join(" ")).join(", ")}`);
    expect(summary).toEqual([]);
  }
  for (const level of ["simple", "expert"]) {
    test(`niveau ${level}`, async ({ page }) => {
      await open(page, level);
      await audit(page);
    });
  }
  test("saisie refusée affichée", async ({ page, request }) => {
    const number = (await form(request, "simple")).fields.find((f) => f.type === "number");
    test.skip(!number, "pas de champ nombre");
    await open(page);
    await page.fill(`.cell[data-focus="${number.label}"] input`, "-5");
    await page.press(`.cell[data-focus="${number.label}"] input`, "Tab");
    await expect(page.locator(".error")).toBeVisible();
    await audit(page);
  });
  test("boîte de dialogue ouverte", async ({ page }) => {
    await open(page, "expert");
    await page.click('[data-cmd="create"]');
    await expect(page.locator("dialog#modal")).toBeVisible();
    await audit(page);
  });
});

test("la page, le script et le style sont compressés (gzip)", async ({ request }) => {
  for (const path of ["/", "/app.js", "/app.css"]) {
    const r = await request.get(path, { headers: { "Accept-Encoding": "gzip" } });
    expect(r.ok(), path).toBe(true);
    expect(r.headers()["content-encoding"], path).toBe("gzip");
    expect((await r.text()).length, path).toBeGreaterThan(1000);
  }
});

test.describe("sécurité", () => {
  test("en-têtes de sécurité sur la page, le script et le style", async ({ request }) => {
    for (const path of ["/", `/dossiers/${encodeURIComponent(dossier)}`, "/app.js", "/app.css"]) {
      const r = await request.get(path);
      expect(r.status(), path).toBe(200);
      const h = r.headers();
      expect(h["content-security-policy"], path).toContain("default-src 'none'");
      expect(h["content-security-policy"], path).toContain("script-src 'self'");
      expect(h["content-security-policy"], path).not.toContain("unsafe-inline");
      expect(h["x-content-type-options"], path).toBe("nosniff");
      expect(h["x-frame-options"], path).toBe("DENY");
      expect(h["referrer-policy"], path).toBe("no-referrer");
    }
    expect((await request.get("/app.js")).headers()["content-type"]).toContain("javascript");
    // Revérifiés à chaque chargement : jamais un ancien app.js après une mise à jour.
    for (const path of ["/", "/app.js", "/app.css"]) {
      expect((await request.get(path)).headers()["cache-control"], path).toBe("no-cache");
    }
    expect((await request.get("/app.css")).headers()["content-type"]).toContain("text/css");
    // La page demande la version actuelle du script et du style : celle-là se
    // garde en cache (changer de page ne la retélécharge pas).
    const html = await (await request.get("/")).text();
    const version = /\/app\.js\?v=([a-z0-9]+)/.exec(html)[1];
    expect(html).toContain(`/app.css?v=${version}`);
    for (const path of [`/app.js?v=${version}`, `/app.css?v=${version}`, `/i18n/en.json?v=${version}`]) {
      expect((await request.get(path)).headers()["cache-control"], path).toBe("public,max-age=31536000,immutable");
    }
  });

  test("la page respecte la politique de contenu (aucune violation CSP)", async ({ page }) => {
    const violations = [];
    await page.exposeFunction("reportViolation", (v) => violations.push(v));
    await page.addInitScript(() => {
      document.addEventListener("securitypolicyviolation", (e) => window.reportViolation(`${e.violatedDirective} ${e.blockedURI}`));
    });
    await open(page, "expert");
    await page.click('[data-cmd="create"]');
    await expect(page.locator("dialog#modal")).toBeVisible();
    await page.keyboard.press("Escape");
    expect(violations).toEqual([]);
  });

  test("CORS fermé : un autre site ne peut pas modifier le dossier", async ({ request }) => {
    const r = await request.post(api("reset"), { data: {}, headers: { Origin: "https://site-malveillant.example" } });
    expect(r.status()).toBe(403);
    expect(r.headers()["access-control-allow-origin"]).toBeUndefined();
    const read = await request.get(api("form?level=simple"), { headers: { Origin: "https://site-malveillant.example" } });
    expect(read.status()).toBe(403);
  });

  test("un POST qui n'est pas du JSON est refusé (formulaire d'un autre site)", async ({ request }) => {
    const r = await request.post(api("field"), { form: { label: "Nom", value: "Piraté" } });
    expect(r.status()).toBe(415);
  });

  test("l'API n'est jamais mise en cache", async ({ request }) => {
    const r = await request.get(api("form?level=simple"));
    expect(r.headers()["cache-control"]).toBe("no-store");
  });
});

test.describe("dossiers", () => {
  test("on choisit le domaine métier, puis on crée un dossier dedans", async ({ page, request }) => {
    const model = await domainOfDossier(request);
    await page.goto("/domaines");
    await expect(page.locator("#homeTitle")).toHaveText("Domaines métier");
    await expect(page.locator("#newDossier")).toBeHidden();
    await page.locator(`.domain[href="/domaines/${encodeURIComponent(model)}"]`).click();
    await expect(page).toHaveURL(new RegExp(`/domaines/${encodeURIComponent(model)}$`));
    await expect(page.locator(".dlist a.dname", { hasText: dossier })).toBeVisible();
    const name = `${dossier}-nouveau`;
    await page.click("#newDossier");
    await page.fill("#m-name", name);
    await page.click('dialog#modal button[type="submit"]');
    await expect(page).toHaveURL(new RegExp(`/dossiers/${encodeURIComponent(name)}$`));
    await expect(page.locator("#crumbName")).toHaveText(name);
    await expect(page.locator("#dossierText")).toHaveText("Pas encore enregistré");
    await expect(page.locator("#crumbDomain")).toHaveAttribute("href", `/domaines/${encodeURIComponent(model)}`);
    expect((await (await request.get(`/api/dossiers/${encodeURIComponent(name)}/form?level=simple`)).json()).dossier.model).toBe(model);
  });

  test("un nom de dossier invalide est refusé", async ({ page, request }) => {
    await page.goto(`/domaines/${encodeURIComponent(await domainOfDossier(request))}`);
    await page.click("#newDossier");
    await page.fill("#m-name", "a/b");
    await page.click('dialog#modal button[type="submit"]');
    await expect(page.locator("#toast")).toContainText("invalide");
    await expect(page).toHaveURL(/\/domaines\//);
  });

  test("enregistrer, modifier, puis voir l'état dans l'accueil", async ({ page, request }) => {
    const text = (await form(request, "simple")).fields.find((f) => f.type === "string");
    await open(page);
    await page.click("#save");
    await expect(page.locator("#dossierText")).toHaveText("Enregistré");
    const input = page.locator(`.cell[data-focus="${text.label}"] input`);
    await input.fill("Rakoto");
    await input.press("Tab");
    await expect(page.locator("#dossierText")).toHaveText("Modifications non enregistrées");
    await page.click("#save");
    await expect(page.locator("#dossierText")).toHaveText("Enregistré");
    await page.click("#crumbDomain");
    await expect(page.locator(".dlist li", { hasText: dossier }).locator(".state")).toHaveText("Enregistré");
  });

  test("Enregistrer sous crée une copie indépendante", async ({ page, request }) => {
    const text = (await form(request, "simple")).fields.find((f) => f.type === "string");
    await open(page);
    const input = page.locator(`.cell[data-focus="${text.label}"] input`);
    await input.fill("Rakoto");
    await input.press("Tab");
    await page.click("#saveAs");
    const copy = `${dossier}-copie`;
    await page.fill("#m-name", copy);
    await page.click('dialog#modal button[type="submit"]');
    await expect(page).toHaveURL(new RegExp(`/dossiers/${encodeURIComponent(copy)}`));
    await expect(page.locator(`.cell[data-focus="${text.label}"] input`)).toHaveValue("Rakoto");
    await expect(page.locator("#dossierText")).toHaveText("Enregistré");
    await page.fill(`.cell[data-focus="${text.label}"] input`, "Autre");
    await page.press(`.cell[data-focus="${text.label}"] input`, "Tab");
    await expect(page.locator("#dossierText")).toHaveText("Modifications non enregistrées");
    const original = (await form(request, "simple")).fields.find((f) => f.label === text.label);
    expect(original.value).toBe("Rakoto");
  });

  test("supprimer un dossier depuis son domaine", async ({ page, request }) => {
    await page.goto(`/domaines/${encodeURIComponent(await domainOfDossier(request))}`);
    const row = page.locator(".dlist li", { hasText: dossier });
    await row.locator("[data-delete]").click();
    await page.click('dialog#modal button[type="submit"]');
    await expect(page.locator(".dlist li", { hasText: dossier })).toHaveCount(0);
  });

  test("un dossier inconnu affiche un message et un lien vers les dossiers", async ({ page }) => {
    page.allow404 = true;
    await page.goto("/dossiers/n-existe-pas");
    await expect(page.locator("#formView .empty")).toContainText("introuvable");
    await expect(page.locator("#formView .empty a")).toHaveAttribute("href", "/domaines");
  });

  test("accessibilité des domaines et d'un domaine", async ({ page, request }) => {
    for (const path of ["/domaines", `/domaines/${encodeURIComponent(await domainOfDossier(request))}`]) {
      await page.goto(path);
      await expect(page.locator(path === "/domaines" ? ".domains" : ".dlist").first()).toBeVisible();
      const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
      expect(result.violations.map((v) => `${v.id} : ${v.help}`), path).toEqual([]);
    }
  });

  test("un domaine inconnu affiche un message et un lien vers les domaines", async ({ page }) => {
    await page.goto("/domaines/ClasseQuiNExistePas");
    await expect(page.locator("#homeTitle")).toHaveText("Document inconnu");
    await expect(page.locator("#dossierList .empty a")).toHaveAttribute("href", "/domaines");
    await expect(page.locator("#newDossier")).toBeHidden();
  });
});

test.describe("chargement et coupure de Pharo", () => {
  test("un indicateur montre qu'un chargement est en cours", async ({ page }) => {
    await open(page);
    await page.route("**/api/dossiers/*/form*", async (route) => {
      await new Promise((r) => setTimeout(r, 1200));
      await route.continue();
    });
    await page.click('[data-level="base"]');
    await expect(page.locator("body")).toHaveAttribute("aria-busy", "true");
    await expect(page.locator("#busy")).toBeVisible();
    await expect(page.locator("#busy")).toBeHidden({ timeout: 5000 });
    await expect(page.locator("body")).not.toHaveAttribute("aria-busy", "true");
  });

  test("Pharo ne répond plus : la saisie est gardée, puis envoyée au retour", async ({ page, request }) => {
    page.allowNetworkErrors = true;
    const text = (await form(request, "simple")).fields.find((f) => f.type === "string");
    await open(page);
    await page.route("**/api/**", (route) => route.abort());
    const input = page.locator(`.cell[data-focus="${text.label}"] input`);
    await input.fill("Rakoto");
    await input.press("Tab");
    await expect(page.locator("#offline")).toBeVisible();
    await expect(page.locator("#offline")).toContainText("Pharo ne répond pas");
    await expect(page.locator(`.cell[data-focus="${text.label}"] .pending`)).toBeVisible();
    await expect(page.locator("#status")).toContainText("en attente");
    await expect(page.locator("#save")).toBeDisabled();
    await page.unroute("**/api/**");
    await page.click("#retry");
    await expect(page.locator("#offline")).toBeHidden();
    await expect.poll(async () => (await form(request, "simple")).fields.find((f) => f.label === text.label).value).toBe("Rakoto");
    await expect(page.locator(`.cell[data-focus="${text.label}"] .pending`)).toHaveCount(0);
    await expect(page.locator("#save")).toBeEnabled();
  });

  test("un double clic sur Enregistrer n'envoie qu'une requête", async ({ page }) => {
    await open(page);
    let saves = 0;
    await page.route("**/api/dossiers/*/save", async (route) => {
      saves += 1;
      await new Promise((r) => setTimeout(r, 600));
      await route.continue();
    });
    await page.dblclick("#save");
    await expect(page.locator("#save")).toHaveText("Enregistrement…");
    await expect(page.locator("#dossierText")).toHaveText("Enregistré");
    expect(saves).toBe(1);
  });

  test("le bandeau hors ligne est accessible", async ({ page }) => {
    page.allowNetworkErrors = true;
    await open(page);
    await page.route("**/api/**", (route) => route.abort());
    await page.click('[data-level="base"]');
    await expect(page.locator("#offline")).toBeVisible();
    const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
    expect(result.violations.map((v) => `${v.id} : ${v.help}`)).toEqual([]);
  });
});

test.describe("mode sombre", () => {
  async function audit(page) {
    const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
    expect(result.violations.map((v) => `${v.id} : ${v.help} — ${v.nodes.map((n) => n.target.join(" ")).join(", ")}`)).toEqual([]);
  }

  test("le thème du système est suivi, et le choix est mémorisé", async ({ page }) => {
    await page.emulateMedia({ colorScheme: "dark" });
    await open(page);
    const bg = () => page.evaluate(() => getComputedStyle(document.body).backgroundColor);
    expect(await bg()).toBe("rgb(10, 24, 40)");
    await page.selectOption("#theme", "light");
    expect(await bg()).toBe("rgb(244, 248, 251)");
    await page.reload();
    await expect(page.locator("#theme")).toHaveValue("light");
    expect(await bg()).toBe("rgb(244, 248, 251)");
    await page.selectOption("#theme", "system");
    expect(await bg()).toBe("rgb(10, 24, 40)");
  });

  test("accessibilité en mode sombre : formulaire, saisie refusée, dialogue, accueil", async ({ page, request }) => {
    await page.emulateMedia({ colorScheme: "dark" });
    await open(page, "expert");
    await audit(page);
    const number = (await form(request, "expert")).fields.find((f) => f.type === "number");
    if (number) {
      await page.fill(`.cell[data-focus="${number.label}"] input`, "-5");
      await page.press(`.cell[data-focus="${number.label}"] input`, "Tab");
      await expect(page.locator(".error")).toBeVisible();
      await audit(page);
    }
    await page.click('[data-cmd="create"]');
    await expect(page.locator("dialog#modal")).toBeVisible();
    await audit(page);
    await page.keyboard.press("Escape");
    await page.goto("/domaines");
    await expect(page.locator(".domains").first()).toBeVisible();
    await audit(page);
    await page.goto(`/domaines/${encodeURIComponent(await domainOfDossier(request))}`);
    await expect(page.locator(".dlist")).toBeVisible();
    await audit(page);
  });

  test("l'en-tête de l'accueil n'affiche pas d'état de dossier", async ({ page }) => {
    await page.goto("/domaines");
    await expect(page.locator(".domains").first()).toBeVisible();
    await expect(page.locator("#dossierState")).toBeHidden();
  });
});

test.describe("générique : un domaine par classe décrite", () => {
  test("chaque domaine se choisit, crée ses dossiers et affiche son propre formulaire", async ({ page, request }) => {
    const models = await (await request.get("/api/models")).json();
    expect(models.length, "au moins un domaine").toBeGreaterThan(0);
    await page.goto("/domaines");
    await expect(page.locator(".domain")).toHaveCount(models.length);
    for (const m of models) {
      const name = `${dossier}-${m.model}`;
      await page.goto("/domaines");
      const card = page.locator(`.domain[href="/domaines/${encodeURIComponent(m.model)}"]`);
      await expect(card.locator(".dtitle")).toHaveText(m.title);
      await expect(card.locator(".dclass")).toHaveText(m.model);
      await card.click();
      await expect(page.locator("#homeTitle")).toHaveText(m.title);
      await page.click("#newDossier");
      await expect(page.locator("#m-model")).toHaveCount(0);
      await page.fill("#m-name", name);
      await page.click('dialog#modal button[type="submit"]');
      await expect(page).toHaveURL(new RegExp(`/dossiers/${encodeURIComponent(name)}`));
      await expect(page.locator("#title")).toHaveText(m.title);
      await expect(page.locator("#crumbDomain")).toHaveText(m.title);
      const data = await (await request.get(`/api/dossiers/${encodeURIComponent(name)}/form?level=simple`)).json();
      expect(data.dossier.model).toBe(m.model);
      // Un nouveau dossier s'ouvre au niveau le plus simple : une question par écran.
      await expect(page.locator("#progressLabel")).toHaveText(`Question 1 sur ${data.fields.length}`);
    }
  });

  test("un domaine ne liste que ses propres dossiers", async ({ page, request }) => {
    const models = await (await request.get("/api/models")).json();
    test.skip(models.length < 2, "un seul domaine");
    for (const m of models.slice(0, 2)) {
      await request.post("/api/dossiers", { data: { name: `${dossier}-f-${m.model}`, model: m.model } });
    }
    await page.goto(`/domaines/${encodeURIComponent(models[1].model)}`);
    await expect(page.locator(".dlist li", { hasText: `${dossier}-f-${models[1].model}` })).toBeVisible();
    await expect(page.locator(".dlist li", { hasText: `${dossier}-f-${models[0].model}` })).toHaveCount(0);
  });

  test("un modèle inconnu est refusé par l'API", async ({ request }) => {
    const r = await (await request.post("/api/dossiers", { data: { name: `${dossier}-x`, model: "ClasseQuiNExistePas" } })).json();
    expect(r.error).toContain("inconnu");
  });
});

test.describe("aperçu A4 (impression et PDF)", () => {
  async function a4(page, query = "level=base") {
    await page.goto(`/dossiers/${encodeURIComponent(dossier)}/a4?${query}`);
    await expect(page.locator(".sheet")).toBeVisible();
  }

  test("le bouton du dossier ouvre l'aperçu au même niveau, avec les réponses", async ({ page, request }) => {
    const data = await form(request, "base");
    const text = data.fields.find((f) => f.type === "string");
    await request.post(api("field"), { data: { label: text.label, value: "Rakoto" } });
    await open(page, "base");
    await page.click("#a4Link");
    await expect(page).toHaveURL(new RegExp(`/dossiers/${encodeURIComponent(dossier)}/a4\\?level=base`));
    await expect(page.locator(".sheet h1")).toHaveText(data.title);
    await expect(page.locator(".sheet .fields .fld")).toHaveCount(data.fields.length);
    const row = page.locator(".sheet .fields .fld").filter({ has: page.locator("dt", { hasText: new RegExp(`^${text.label}$`) }) });
    await expect(row.locator("dd")).toHaveText("Rakoto");
    await expect(page.locator(".sheet .meta")).toContainText("Niveau Base");
  });

  test("les options changent la feuille et restent dans l'adresse", async ({ page, request }) => {
    const data = await form(request, "base");
    await a4(page);
    // Les explications ne sont jamais imprimées : elles restent dans l'application.
    await expect(page.locator(".sheet .a4expl")).toHaveCount(0);
    await expect(page.locator("#a4Expl")).toHaveCount(0);
    await expect(page.locator(".sheet .sign")).toBeVisible();
    await page.uncheck("#a4Sign");
    await expect(page.locator(".sheet .sign")).toHaveCount(0);
    await page.check("#a4Blank");
    await expect(page.locator(".sheet .meta")).toContainText("Formulaire vierge");
    await expect(page.locator(".sheet .empty-val")).toHaveCount(0);
    await page.click('[data-a4level="expert"]');
    await expect(page.locator(".sheet .fields .fld")).toHaveCount((await form(request, "expert")).fields.length);
    await page.reload();
    await expect(page.locator("#a4Blank")).toBeChecked();
    await expect(page.locator('[data-a4level="expert"]')).toHaveAttribute("aria-pressed", "true");
  });

  test("la trace Ψ s'imprime en annexe", async ({ page, request }) => {
    await request.post(api("psi/create-field"), { data: { label: "Note A4", type: "string", level: "simple" } });
    await a4(page, "level=simple&trace=1");
    await expect(page.locator(".sheet .annex")).toContainText("Création : Note A4");
    await expect(page.locator(".sheet .fields .fld", { hasText: "Note A4" }).first()).toBeVisible();
  });

  test("le PDF est au format A4, sans la barre d'options", async ({ page, browserName }) => {
    test.skip(browserName !== "chromium", "PDF : Chromium seulement");
    await a4(page, "level=expert&trace=1");
    await page.emulateMedia({ media: "print" });
    await expect(page.locator(".a4-tools")).toBeHidden();
    await expect(page.locator(".top")).toBeHidden();
    const pdf = (await page.pdf({ preferCSSPageSize: true, printBackground: true })).toString("latin1");
    expect(pdf.startsWith("%PDF")).toBe(true);
    const box = /\/MediaBox\s*\[\s*0\s+0\s+([\d.]+)\s+([\d.]+)\s*\]/.exec(pdf);
    expect(Math.round(Number(box[1]))).toBe(595);   // 210 mm
    expect(Math.round(Number(box[2]))).toBe(842);   // 297 mm
    expect((pdf.match(/\/Type\s*\/Page[^s]/g) || []).length).toBeGreaterThanOrEqual(2);   // annexe sur sa page
  });

  test("aucun trait entre les champs, et pas de mention « obligatoire »", async ({ page }) => {
    await a4(page, "level=expert");
    await expect(page.locator(".sheet")).not.toContainText("obligatoire");
    await expect(page.locator(".sheet dt", { hasText: "*" })).toHaveCount(0);
    const borders = await page.locator(".sheet .fields .fld, .sheet dt, .sheet dd, .sheet h2").evaluateAll((els) =>
      els.filter((e) => ["Top", "Bottom"].some((side) => parseFloat(getComputedStyle(e)[`border${side}Width`]) > 0)).length);
    expect(borders).toBe(0);
  });

  test("jusqu'à 20 champs, la feuille tient sur une seule page A4, à chaque niveau", async ({ page, request, browserName }) => {
    test.skip(browserName !== "chromium", "PDF : Chromium seulement");
    // Ψ ajoute des champs jusqu'à 20 champs visibles au niveau Expert.
    const expert = await form(request, "expert");
    for (let i = expert.fields.length; i < 20; i++) {
      await request.post(api("psi/create-field"), { data: { label: `Champ ajouté ${i + 1}`, type: i % 3 ? "string" : "number", level: "simple" } });
    }
    expect((await form(request, "expert")).fields.length).toBeGreaterThanOrEqual(20);
    const values = await form(request, "expert");
    for (const f of values.fields.filter((f) => f.type === "string")) {
      await request.post(api("field"), { data: { label: f.label, value: "Une réponse assez longue pour la ligne" } });
    }
    const pages = (pdf) => (pdf.toString("latin1").match(/\/Type\s*\/Page[^s]/g) || []).length;
    for (const level of (await form(request, "simple")).levels) {
      for (const extra of ["", "&vierge=1"]) {
        await a4(page, `level=${level}${extra}`);
        await page.emulateMedia({ media: "print" });
        const pdf = await page.pdf({ preferCSSPageSize: true, printBackground: true });
        expect(pages(pdf), `niveau ${level}${extra}`).toBe(1);
        await page.emulateMedia({ media: "screen" });
      }
    }
  });

  test("la feuille reste noir sur blanc en mode sombre", async ({ page }) => {
    await page.emulateMedia({ colorScheme: "dark" });
    await a4(page);
    expect(await page.locator(".sheet").evaluate((e) => getComputedStyle(e).backgroundColor)).toBe("rgb(255, 255, 255)");
  });

  test("accessibilité de l'aperçu, vierge et rempli", async ({ page }) => {
    for (const q of ["level=base", "level=base&vierge=1&trace=1"]) {
      await a4(page, q);
      const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
      expect(result.violations.map((v) => `${v.id} : ${v.help} — ${v.nodes.map((n) => n.target.join(" ")).join(", ")}`), q).toEqual([]);
    }
  });

  test("chaque domaine a son aperçu A4", async ({ page, request }) => {
    const models = await (await request.get("/api/models")).json();
    for (const m of models) {
      const name = `${dossier}-a4-${m.model}`;
      await request.post("/api/dossiers", { data: { name, model: m.model } });
      await page.goto(`/dossiers/${encodeURIComponent(name)}/a4?level=simple`);
      await expect(page.locator(".sheet h1")).toHaveText(m.title);
      // Pas de phrase en bas de page : la feuille finit sur les signatures.
      await expect(page.locator(".sheet")).not.toContainText("Document produit");
    }
  });
});

test.describe("formes du formulaire : une page, étapes, une question", () => {
  const sectionsWithFields = (data) =>
    data.sections.filter((t) => data.fields.some((f) => (f.section || data.defaultSection) === t));

  test("par défaut, la forme suit le niveau", async ({ page, request }) => {
    const data = await form(request, "simple");
    await page.goto(`/dossiers/${encodeURIComponent(dossier)}`);
    await expect(page.locator("#display")).toHaveValue("");
    await expect(page.locator("#display option").first()).toHaveText("Selon le niveau (Une question)");
    await expect(page.locator(".cell")).toHaveCount(1);
    await expect(page.locator("#progressLabel")).toHaveText(`Question 1 sur ${data.fields.length}`);
    await expect(page.locator("#side")).toBeHidden();
    await page.click('[data-level="base"]');
    await expect(page.locator("#display option").first()).toHaveText("Selon le niveau (Étapes)");
    await expect(page.locator("#progressLabel")).toContainText("Étape 1 sur");
    await expect(page).toHaveURL(/level=base/);
    await page.click('[data-level="expert"]');
    const expert = await form(request, "expert");
    await expect(page.locator(".cell")).toHaveCount(expert.fields.length);
    await expect(page.locator("#progressLabel")).toHaveCount(0);
  });

  test("le sélecteur Affichage change la forme et reste dans l'adresse", async ({ page, request }) => {
    const data = await form(request, "simple");
    await page.goto(`/dossiers/${encodeURIComponent(dossier)}?level=simple`);
    await page.selectOption("#display", "page");
    await expect(page.locator(".cell")).toHaveCount(data.fields.length);
    await expect(page).toHaveURL(/affichage=page/);
    await page.reload();
    await expect(page.locator("#display")).toHaveValue("page");
    await expect(page.locator(".cell")).toHaveCount(data.fields.length);
    await page.selectOption("#display", "");
    await expect(page).not.toHaveURL(/affichage=/);
    await expect(page.locator(".cell")).toHaveCount(1);
  });

  test("étapes : une section par écran, avec la progression", async ({ page, request }) => {
    const data = await form(request, "base");
    const list = sectionsWithFields(data);
    test.skip(list.length < 2, "une seule section");
    await open(page, "base", "etapes");
    await expect(page.locator("#progressLabel")).toHaveText(`Étape 1 sur ${list.length} — ${list[0]}`);
    await expect(page.locator(".steps button")).toHaveCount(list.length);
    await expect(page.locator('[data-go="-1"]')).toBeDisabled();
    const first = data.fields.filter((f) => (f.section || data.defaultSection) === list[0]);
    await expect(page.locator(".cell")).toHaveCount(first.length);
    await page.click('[data-go="1"]');
    await expect(page.locator("#progressLabel")).toHaveText(`Étape 2 sur ${list.length} — ${list[1]}`);
    await expect(page.locator("#stepTitle")).toBeFocused();
    await expect(page.locator('.steps button[aria-current="step"]')).toContainText(list[1]);
    await page.click('[data-step="0"]');
    await expect(page.locator("#progressLabel")).toContainText(list[0]);
    await page.click(`[data-step="${list.length - 1}"]`);
    await expect(page.locator("[data-finish]")).toBeVisible();
    await page.click("[data-finish]");
    await expect(page.locator("#toast")).toBeVisible();
  });

  test("étapes : une saisie refusée garde l'écran", async ({ page, request }) => {
    const data = await form(request, "base");
    const list = sectionsWithFields(data);
    const number = data.fields.find((f) => f.type === "number");
    test.skip(!number || list.length < 2, "pas de champ nombre");
    await open(page, "base", "etapes");
    await page.click(`[data-step="${list.indexOf(number.section || data.defaultSection)}"]`);
    const input = page.locator(`.cell[data-focus="${number.label}"] input`);
    await input.fill("-5");
    const next = page.locator('[data-go="1"], [data-finish]').last();
    await next.click();
    await expect(page.locator(`.cell[data-focus="${number.label}"] .error`)).toBeVisible();
    await expect(input).toBeFocused();
  });

  test("une question par écran : l'explication est visible, Entrée passe à la suivante", async ({ page, request }) => {
    const data = await form(request, "simple");
    const text = data.fields.find((f) => f.type === "string");
    const index = data.sections
      .flatMap((t) => data.fields.filter((f) => (f.section || data.defaultSection) === t))
      .findIndex((f) => f.label === text.label);
    test.skip(index === data.fields.length - 1, "le champ texte est le dernier");
    await open(page, "simple", "question");
    for (let i = 0; i < index; i++) { await page.click('[data-go="1"]'); }
    await expect(page.locator("#progressLabel")).toHaveText(`Question ${index + 1} sur ${data.fields.length}`);
    await expect(page.locator(".cell.big label")).toHaveText(text.label);
    if (text.explanations.simple) {
      await expect(page.locator(".cell.big .help")).toHaveText(text.explanations.simple);
    }
    const input = page.locator(".cell.big input");
    await input.fill("Rakoto");
    await input.press("Enter");
    await expect(page.locator("#progressLabel")).toHaveText(`Question ${index + 2} sur ${data.fields.length}`);
    await expect.poll(async () => (await form(request, "simple")).fields.find((f) => f.label === text.label).value).toBe("Rakoto");
    await page.click('[data-go="-1"]');
    await expect(page.locator(".cell.big input")).toHaveValue("Rakoto");
  });

  test("une question par écran : « Vérifiez vos réponses » avant d'enregistrer", async ({ page, request }) => {
    const data = await form(request, "simple");
    const n = data.fields.length;
    test.skip(n < 2, "une seule question");
    await open(page, "simple", "question");
    for (let i = 0; i < n - 1; i++) { await page.click('[data-go="1"]'); }
    await expect(page.locator(".stepnav .primary")).toHaveText("Vérifier vos réponses");
    await page.click('[data-go="1"]');
    await expect(page.locator("#reviewTitle")).toBeFocused();
    await expect(page.locator(".rv-row")).toHaveCount(n);
    expect((await new AxeBuilder({ page }).withTags(AXE).analyze()).violations.map((v) => v.id)).toEqual([]);
    // Modifier une réponse, puis revenir directement au récapitulatif.
    const first = page.locator("[data-q]").first();
    const index = Number(await first.getAttribute("data-q"));
    await first.click();
    await expect(page.locator("#progressLabel")).toHaveText(`Question ${index + 1} sur ${n}`);
    await expect(page.locator(".stepnav .primary")).toHaveText("Revenir au récapitulatif");
    await page.click(".stepnav .primary");
    await expect(page.locator("#reviewTitle")).toBeFocused();
    await page.click("[data-finish]");
    await expect(page.locator("#toast")).toBeVisible();
  });

  test("une page : le sommaire mène à chaque section (grand écran)", async ({ page, request }, info) => {
    test.skip(info.project.name === "telephone", "sommaire masqué sur téléphone");
    await page.setViewportSize({ width: 1280, height: 800 });
    const data = await form(request, "expert");
    await open(page, "expert");
    await expect(page.locator("#toc")).toBeVisible();
    const items = page.locator("#toc a");
    expect(await items.count()).toBeGreaterThan(0);
    const last = items.last();
    const href = await last.getAttribute("href");
    await last.click();
    await expect(page.locator(href)).toBeInViewport();
    expect(data.sections.length).toBeGreaterThan(0);
    // La section à l'écran est marquée dans le sommaire.
    await expect(last).toHaveAttribute("aria-current", "location");
    await expect(page.locator("#toc a[aria-current]")).toHaveCount(1);
  });

  test("la progression de la saisie suit les champs remplis", async ({ page, request }) => {
    const data = await form(request, "simple");
    const counted = data.fields.filter((f) => f.type !== "computed" && f.type !== "boolean" && !f.condition);
    const text = counted.find((f) => f.type === "string" && (f.value == null || f.value === ""));
    test.skip(!text || counted.length !== data.fields.filter((f) => f.type !== "computed" && f.type !== "boolean").length, "pas de champ texte vide sans condition");
    const done = counted.filter((f) => f.value != null && f.value !== "" && !(Array.isArray(f.value) && !f.value.length)).length;
    const label = (n) => `${n} sur ${counted.length} ${counted.length > 1 ? "champs remplis" : "champ rempli"}`;
    await open(page);
    await expect(page.locator("#fillText")).toHaveText(label(done));
    const input = page.locator(`.cell[data-focus="${text.label}"] input`);
    await input.fill("Rakoto");
    await input.press("Tab");
    await expect(page.locator("#fillText")).toHaveText(label(done + 1));
  });

  test.describe("accessibilité de chaque forme", () => {
    for (const [level, affichage] of [["simple", "question"], ["base", "etapes"], ["expert", "page"]]) {
      test(`${affichage} (niveau ${level})`, async ({ page }) => {
        await page.goto(`/dossiers/${encodeURIComponent(dossier)}?level=${level}&affichage=${affichage}`);
        await expect(page.locator("#sections .card").first()).toBeVisible();
        const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
        expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`)).toEqual([]);
      });
    }
  });

  test("pas de défilement horizontal, quelle que soit la forme", async ({ page }) => {
    for (const [level, affichage] of [["simple", "question"], ["base", "etapes"], ["expert", "page"]]) {
      await page.goto(`/dossiers/${encodeURIComponent(dossier)}?level=${level}&affichage=${affichage}`);
      await expect(page.locator("#sections .card").first()).toBeVisible();
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      expect(overflow, affichage).toBeLessThanOrEqual(0);
    }
  });
});

test.describe("domaines créés sur le web (sans classe Pharo)", () => {
  const facture = (title) => ({ title, fields: [
    { label: "Client", type: "string", section: "Client", required: true, explanations: { simple: "Le nom du client." } },
    { label: "Montant", type: "number", section: "Paiement", level: "base" },
    { label: "Mode", type: "select", section: "Paiement", options: ["Espèces", "Virement"] }] });

  test("créer un domaine dans l'éditeur, puis un dossier de ce domaine", async ({ page, request }) => {
    await page.goto("/domaines");
    // La carte « Nouveau document » vient toujours après le dernier document.
    await expect(page.locator(".domains").last().locator("li").last().locator("#newDocument")).toBeVisible();
    await page.click("#newDocument");
    await expect(page).toHaveURL(/\/nouveau-domaine$/);
    await expect(page.locator("#editorTitle")).toHaveText("Nouveau document");
    await page.fill("#edTitle", "E2E Devis travaux");
    await page.fill("#ed-label-0", "Client");
    await page.fill("#ed-section-0", "Client");
    await page.check('[data-k="required"][data-i="0"]');
    await page.click("#edAdd");
    await page.fill("#ed-label-1", "Type de travaux");
    await page.selectOption("#ed-type-1", "select");
    await page.fill("#ed-options-1", "Peinture\nPlomberie");
    await page.click("#edAdd");
    await page.fill("#ed-label-2", "Montant estimé");
    await page.selectOption("#ed-type-2", "number");
    await page.selectOption("#ed-level-2", "base");
    await expect(page.locator("#editorStatus")).toHaveText("3 champs, dont 1 obligatoire");
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\/e2e-devis-travaux/);
    await expect(page).not.toHaveURL(/\/modifier/);
    await expect(page.locator("#homeTitle")).toHaveText("E2E Devis travaux");
    await expect(page.locator("#toast")).toContainText("créé");
    const models = await (await request.get("/api/models")).json();
    const created = models.find((m) => m.model === "e2e-devis-travaux");
    expect(created).toMatchObject({ kind: "domaine", fields: 3 });
    // Un dossier de ce domaine : le même formulaire que pour une classe décrite.
    const name = `${dossier}-devis`;
    await page.click("#newDossier");
    await page.fill("#m-name", name);
    await page.click('dialog#modal button[type="submit"]');
    await expect(page).toHaveURL(new RegExp(`/dossiers/${encodeURIComponent(name)}`));
    await expect(page.locator("#title")).toHaveText("E2E Devis travaux");
    await page.selectOption("#display", "page");
    await expect(page.locator(".cell")).toHaveCount(2);
    await page.locator('.cell[data-focus="Client"] input').fill("Rakoto");
    await page.locator('.cell[data-focus="Client"] input').press("Tab");
    await page.click("#save");
    await expect(page.locator("#dossierText")).toHaveText("Enregistré");
    await page.click('[data-level="base"]');
    await expect(page.locator(".cell")).toHaveCount(3);
    // Il s'imprime comme les autres.
    await page.goto(`/dossiers/${encodeURIComponent(name)}/a4?level=base`);
    await expect(page.locator(".sheet h1")).toHaveText("E2E Devis travaux");
    await expect(page.locator(".sheet .fields .fld", { hasText: "Client" }).locator("dd")).toHaveText("Rakoto");
  });

  test("l'éditeur liste les erreurs en haut, chacune mène à sa case", async ({ page }) => {
    await page.goto("/nouveau-domaine");
    await expect(page.locator("#ed-label-0")).toBeVisible();
    await page.click("#edAdd");
    await page.fill("#ed-label-0", "Nom");
    await page.fill("#ed-label-1", "Nom");
    await page.click("#editorSave");
    const summary = page.locator("#editorErrors");
    await expect(summary).toBeFocused();
    await expect(summary).toContainText("Donnez un nom au document.");
    await expect(summary).toContainText("Deux champs s’appellent « Nom ».");
    await expect(page).toHaveTitle(/^Erreur : /);
    await expect(page.locator("#edTitle")).toHaveAttribute("aria-invalid", "true");
    await summary.getByText("Deux champs").click();
    await expect(page.locator("#ed-label-1")).toBeFocused();
    await expect(page).toHaveURL(/\/nouveau-domaine$/);
  });

  test("dupliquer une classe décrite en domaine modifiable", async ({ page, request }) => {
    const model = await domainOfDossier(request);
    const def = await (await request.get(`/api/models/${encodeURIComponent(model)}/definition`)).json();
    await page.goto(`/domaines/${encodeURIComponent(model)}`);
    await expect(page.locator("#editDomain")).toHaveCount(0);
    await expect(page.locator("#deleteDomain")).toHaveCount(0);
    await domainAction(page, "#copyDomain");
    await expect(page.locator("#edTitle")).toHaveValue(`${def.title} (copie)`);
    await expect(page.locator(".ed-field")).toHaveCount(def.fields.length);
    await page.fill("#edTitle", "E2E Copie");
    await page.locator("[data-drop]").first().click();
    await expect(page.locator(".ed-field")).toHaveCount(def.fields.length - 1);
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\/e2e-copie/);
    await expect(page).not.toHaveURL(/\/modifier/);
    const created = (await (await request.get("/api/models")).json()).find((m) => m.model === "e2e-copie");
    expect(created.fields).toBe(def.fields.length - 1);
  });

  test("modifier un domaine : ses dossiers suivent et gardent leurs valeurs", async ({ page, request }) => {
    const id = (await (await request.post("/api/domains", { data: facture("E2E Facture") })).json()).id;
    const name = `${dossier}-facture`;
    await request.post("/api/dossiers", { data: { name, model: id } });
    await request.post(`/api/dossiers/${encodeURIComponent(name)}/field`, { data: { label: "Client", value: "Rakoto" } });
    await page.goto(`/domaines/${id}`);
    await page.click("#editDomain");
    await expect(page).toHaveURL(new RegExp(`/domaines/${id}/modifier$`));
    await expect(page.locator(".ed-field")).toHaveCount(3);
    await expect(page.locator("#ed-label-0")).toHaveValue("Client");
    await page.click("#edAdd");
    await page.fill("#ed-label-3", "Échéance");
    await page.selectOption("#ed-type-3", "date");
    await page.click('[data-move="-1"][data-i="3"]');
    await expect(page.locator("#ed-label-2")).toHaveValue("Échéance");
    await page.click("#editorSave");
    await expect(page.locator("#toast")).toContainText("enregistré");
    const form = await (await request.get(`/api/dossiers/${encodeURIComponent(name)}/form?level=expert`)).json();
    expect(form.fields.map((f) => f.label)).toEqual(["Client", "Montant", "Échéance", "Mode"]);
    expect(form.fields[0].value).toBe("Rakoto");
  });

  test("un domaine qui a des dossiers ne se supprime pas", async ({ page, request }) => {
    const id = (await (await request.post("/api/domains", { data: facture("E2E À supprimer") })).json()).id;
    const name = `${dossier}-sup`;
    await request.post("/api/dossiers", { data: { name, model: id } });
    await page.goto(`/domaines/${id}`);
    await domainAction(page, "#deleteDomain");
    await page.click('dialog#modal button[type="submit"]');
    await expect(page.locator("#toast")).toContainText("encore 1 dossier");
    await request.delete(`/api/dossiers/${encodeURIComponent(name)}`);
    await domainAction(page, "#deleteDomain");
    await page.click('dialog#modal button[type="submit"]');
    await expect(page).toHaveURL(/\/domaines$/);
    expect((await (await request.get("/api/models")).json()).some((m) => m.model === id)).toBe(false);
  });

  test("l'API refuse un domaine incohérent, en français", async ({ request }) => {
    const r = await (await request.post("/api/domains", { data: { title: "E2E X", fields: [{ label: "A", type: "select", options: [] }] } })).json();
    expect(r.error).toBe("La liste « A » doit proposer au moins un choix.");
  });

  test("accessibilité de l'éditeur, vide, rempli et en erreur", async ({ page }) => {
    const audit = async (label) => {
      const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
      expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), label).toEqual([]);
    };
    await page.goto("/nouveau-domaine");
    await expect(page.locator("#ed-label-0")).toBeVisible();
    await audit("vide");
    await page.click("#editorSave");
    await expect(page.locator("#editorErrors")).toBeVisible();
    await audit("en erreur");
    await page.goto("/nouveau-domaine?depuis=" + encodeURIComponent((await (await page.request.get("/api/models")).json())[0].model));
    await expect(page.locator(".ed-field").first()).toBeVisible();
    await page.locator("details.ed-expl").first().evaluate((d) => { d.open = true; });
    await audit("rempli");
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
    expect(overflow).toBeLessThanOrEqual(0);
  });
});

test.describe("en-tête imprimé : logo et informations de chaque domaine", () => {
  // Une image PNG de 1 × 1 pixel.
  const png = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==", "base64");
  async function domainWithDossier(request, title) {
    const id = (await (await request.post("/api/domains", { data: { title, fields: [{ label: "Client", type: "string" }, { label: "Montant", type: "number" }] } })).json()).id;
    const name = `${dossier}-${id}`;
    await request.post("/api/dossiers", { data: { name, model: id } });
    return { id, name };
  }

  test("choisir un logo et des informations, puis les voir sur la feuille A4", async ({ page, request, browserName }) => {
    const { id, name } = await domainWithDossier(request, "E2E Facture INTIA");
    await page.goto(`/domaines/${id}`);
    await domainAction(page, "#letterheadLink");
    await expect(page).toHaveURL(new RegExp(`/domaines/${id}/en-tete$`));
    await expect(page.locator("#lhLogoRight")).toBeChecked();
    await expect(page.locator("#lhInfoRight")).toBeChecked();
    await expect(page.locator("#lhLogoBox")).toHaveText("Aucun logo");
    await page.locator("#lhFile").setInputFiles({ name: "logo.png", mimeType: "image/png", buffer: png });
    await expect(page.locator("#lhLogoBox img")).toHaveAttribute("src", /^data:image\/png;base64,/);
    await page.fill("#lhName", "INTIA");
    await page.fill("#lhLines", "NIF : 4000 123 456\nSTAT : 86101 11 2020 0 00123\n\nTél. : 034 00 000 00");
    await expect(page.locator("#lhPreview .issuer-text")).toContainText("NIF : 4000 123 456");
    await expect(page.locator("#lhStatus")).toHaveText("Modifications non enregistrées");
    await page.click("#lhSave");
    await expect(page.locator("#toast")).toContainText("En-tête enregistré");
    const saved = await (await request.get(`/api/models/${id}/letterhead`)).json();
    expect(saved).toMatchObject({ name: "INTIA", logoPosition: "droite", infoPosition: "droite", lines: ["NIF : 4000 123 456", "STAT : 86101 11 2020 0 00123", "Tél. : 034 00 000 00"] });
    expect(saved.logo).toMatch(/^data:image\/png;base64,/);

    await page.goto(`/dossiers/${encodeURIComponent(name)}/a4?level=expert`);
    const head = page.locator(".sheet .shead");
    // Seulement le logo et les informations : ni titre visible, ni niveau, ni date.
    await expect(head.locator(".lh-side.right img")).toBeVisible();
    await expect(head.locator(".lh-side.right .issuer-text .org")).toHaveText("INTIA");
    await expect(head.locator(".lh-side.right")).toContainText("STAT : 86101 11 2020 0 00123");
    await expect(head.locator("h1")).toHaveText("E2E Facture INTIA");
    await expect(head.locator("h1")).toHaveClass(/sr-only/);
    await expect(head).not.toContainText("Niveau");
    await expect(head).not.toContainText("Imprimé le");
    if (browserName === "chromium") {
      await page.emulateMedia({ media: "print" });
      const pdf = (await page.pdf({ preferCSSPageSize: true, printBackground: true })).toString("latin1");
      expect((pdf.match(/\/Type\s*\/Page[^s]/g) || []).length).toBe(1);
      await page.emulateMedia({ media: "screen" });
    }

    // Le logo à gauche, les informations à droite (une fois l'en-tête enregistré chargé).
    await page.goto(`/domaines/${id}/en-tete`);
    await expect(page.locator("#lhName")).toHaveValue("INTIA");
    await page.check("#lhLogoLeft");
    await expect(page.locator("#lhPreview .lh-side.left img")).toBeVisible();
    await page.click("#lhSave");
    await expect(page.locator("#toast")).toContainText("En-tête enregistré");
    await page.goto(`/dossiers/${encodeURIComponent(name)}/a4?level=expert`);
    await expect(page.locator(".sheet .lh-side.left img")).toBeVisible();
    await expect(page.locator(".sheet .lh-side.right .issuer-text")).toContainText("NIF : 4000 123 456");
    // Les informations à gauche, sans logo.
    await page.goto(`/domaines/${id}/en-tete`);
    await expect(page.locator("#lhName")).toHaveValue("INTIA");
    await page.check("#lhInfoLeft");
    await page.click("#lhRemove");
    await expect(page.locator("#lhLogoBox")).toHaveText("Aucun logo");
    await page.click("#lhSave");
    await expect(page.locator("#toast")).toContainText("En-tête enregistré");
    await page.goto(`/dossiers/${encodeURIComponent(name)}/a4?level=expert`);
    await expect(page.locator(".sheet .lh-side.left .issuer-text .org")).toHaveText("INTIA");
    await expect(page.locator(".sheet .shead img")).toHaveCount(0);
  });

  test("chaque domaine garde son propre en-tête", async ({ page, request }) => {
    const a = await domainWithDossier(request, "E2E Domaine A");
    const b = await domainWithDossier(request, "E2E Domaine B");
    await request.post(`/api/models/${a.id}/letterhead`, { data: { name: "Organisation A", lines: ["NIF : 1"] } });
    await page.goto(`/dossiers/${encodeURIComponent(b.name)}/a4?level=simple`);
    await expect(page.locator(".sheet h1")).toHaveText("E2E Domaine B");
    await expect(page.locator(".sheet .lh-side")).toHaveCount(0);
    await page.goto(`/dossiers/${encodeURIComponent(a.name)}/a4?level=simple`);
    await expect(page.locator(".sheet .issuer-text .org")).toHaveText("Organisation A");
  });

  test("un fichier qui n'est pas une image est refusé, dans la page et par l'API", async ({ page, request }) => {
    const { id } = await domainWithDossier(request, "E2E Logo refusé");
    await page.goto(`/domaines/${id}/en-tete`);
    await page.locator("#lhFile").setInputFiles({ name: "x.txt", mimeType: "text/plain", buffer: Buffer.from("bonjour") });
    await expect(page.locator("#lhErrors")).toContainText("Ce fichier n’est pas une image.");
    for (const logo of ["javascript:alert(1)", "data:text/html;base64,PGgxPg=="]) {
      const r = await (await request.post(`/api/models/${id}/letterhead`, { data: { logo } })).json();
      expect(r.error).toBe("Le logo doit être une image PNG, JPEG, WebP ou SVG.");
    }
    const unknown = await (await request.post("/api/models/ClasseQuiNExistePas/letterhead", { data: {} })).json();
    expect(unknown.error).toContain("inconnu");
  });

  test("accessibilité de la page de l'en-tête", async ({ page, request }) => {
    const { id } = await domainWithDossier(request, "E2E En-tête accessible");
    await request.post(`/api/models/${id}/letterhead`, { data: { name: "INTIA", lines: ["NIF : 1"], logo: `data:image/png;base64,${png.toString("base64")}` } });
    await page.goto(`/domaines/${id}/en-tete`);
    await expect(page.locator("#lhPreview img")).toBeVisible();
    const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`)).toEqual([]);
    const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
    expect(overflow).toBeLessThanOrEqual(0);
  });
});

test.describe("lignes répétées et calculs (factures, devis…)", () => {
  const facture = (title) => ({ title, fields: [
    { label: "Client", type: "string", section: "Client" },
    { label: "Articles", type: "table", section: "Articles", required: true, columns: [
      { label: "Désignation", type: "string" },
      { label: "Quantité", type: "number" },
      { label: "Prix unitaire", type: "number" },
      { label: "Total", type: "computed", formula: "[Quantité] * [Prix unitaire]" }] },
    { label: "Total HT", type: "computed", section: "Totaux", formula: "somme([Articles].[Total])" },
    { label: "TVA", type: "computed", section: "Totaux", formula: "arrondi([Total HT] * 0,2; 2)" },
    { label: "Total TTC", type: "computed", section: "Totaux", formula: "[Total HT] + [TVA]" }] });
  async function factureDossier(request, title) {
    const created = await (await request.post("/api/domains", { data: facture(title) })).json();
    expect(created.error, "création du domaine").toBeUndefined();
    const name = `${dossier}-${created.id}`;
    await request.post("/api/dossiers", { data: { name, model: created.id } });
    return { id: created.id, name };
  }
  const total = (page, label) => page.locator(`[data-computed="${label}"]`).first();

  test("remplir les lignes d'une facture : les totaux se calculent à chaque saisie", async ({ page, request }) => {
    const { name } = await factureDossier(request, "E2E Facture lignes");
    await page.goto(`/dossiers/${encodeURIComponent(name)}?level=expert&affichage=page`);
    const table = page.locator("[data-table]");
    await expect(table.locator(".no-row")).toBeVisible();
    await expect(total(page, "Total TTC")).toHaveText("0");
    await page.click("[data-addrow]");
    const r1 = table.locator("tbody tr").nth(0);
    await expect(r1.locator('[data-col="0"]')).toBeFocused();
    await r1.locator('[data-col="0"]').fill("Clavier");
    await r1.locator('[data-col="1"]').fill("2");
    await r1.locator('[data-col="2"]').fill("25.5");
    await r1.locator('[data-col="2"]').press("Tab");
    await expect(r1.locator("output")).toHaveText("51");
    await expect(total(page, "Total HT")).toHaveText("51");
    await page.click("[data-addrow]");
    const r2 = table.locator("tbody tr").nth(1);
    await r2.locator('[data-col="0"]').fill("Souris");
    await r2.locator('[data-col="1"]').fill("3");
    await r2.locator('[data-col="2"]').fill("9.99");
    await r2.locator('[data-col="2"]').press("Tab");
    await expect(total(page, "Total TTC")).toHaveText("97,16");
    await expect(total(page, "TVA")).toHaveText("16,19");
    // Pharo garde les lignes ; les calculs ne se saisissent pas.
    const form = await (await request.get(`/api/dossiers/${encodeURIComponent(name)}/form?level=expert`)).json();
    expect(form.fields.find((f) => f.label === "Articles").value.map((r) => r.Total)).toEqual([51, 29.97]);
    const refused = await (await request.post(`/api/dossiers/${encodeURIComponent(name)}/field`, { data: { label: "Total TTC", value: 1 } })).json();
    expect(refused.error).toBe("Ce champ est calculé : il ne se saisit pas.");
    // Retirer une ligne recalcule.
    await table.locator('[data-delrow="0"]').click();
    await expect(total(page, "Total TTC")).toHaveText("35,96");
    await page.reload();
    await expect(page.locator("[data-table] tbody tr")).toHaveCount(1);
    await expect(total(page, "Total TTC")).toHaveText("35,96");
  });

  test("la facture s'imprime : tableau des articles et bloc de totaux, sur une page", async ({ page, request, browserName }) => {
    const { name } = await factureDossier(request, "E2E Facture A4");
    await request.post(`/api/dossiers/${encodeURIComponent(name)}/field`, { data: { label: "Articles", value: [
      { "Désignation": "Clavier", "Quantité": 2, "Prix unitaire": 25.5 }, { "Désignation": "Souris", "Quantité": 3, "Prix unitaire": 9.99 }] } });
    await page.goto(`/dossiers/${encodeURIComponent(name)}/a4?level=expert`);
    const lines = page.locator(".sheet table.lines");
    await expect(lines.locator("thead th")).toHaveText(["Désignation", "Quantité", "Prix unitaire", "Total"]);
    await expect(lines.locator("tbody tr")).toHaveCount(2);
    await expect(lines.locator("tbody tr").nth(1).locator("td").last()).toHaveText("29,97");
    const totals = page.locator(".sheet table.totals");
    await expect(totals.locator("tr.grand")).toContainText("Total TTC");
    await expect(totals.locator("tr.grand td")).toHaveText("97,16");
    if (browserName === "chromium") {
      await page.emulateMedia({ media: "print" });
      const pdf = (await page.pdf({ preferCSSPageSize: true, printBackground: true })).toString("latin1");
      expect((pdf.match(/\/Type\s*\/Page[^s]/g) || []).length).toBe(1);
    }
  });

  test("créer un tableau et un calcul dans l'éditeur de domaine", async ({ page, request }) => {
    await page.goto("/nouveau-domaine");
    await page.fill("#edTitle", "E2E Devis");
    await page.fill("#ed-label-0", "Lignes");
    await page.selectOption("#ed-type-0", "table");
    // Un tableau commence avec deux colonnes à renommer.
    await expect(page.locator(".ed-col")).toHaveCount(2);
    await page.click("[data-addcol]");
    await page.fill("#ed-clabel-0-2", "Prix");
    await page.click("[data-addcol]");
    await page.fill("#ed-clabel-0-3", "Montant");
    await page.selectOption("#ed-ctype-0-3", "computed");
    await expect(page.locator("#ed-cfh-0-3")).toContainText("[Quantité]");
    await page.fill("#ed-cformula-0-3", "[Quantité] * [Prix]");
    await page.click("#edAdd");
    await page.fill("#ed-label-1", "Total");
    await page.selectOption("#ed-type-1", "computed");
    await expect(page.locator("#ed-fhint-1")).toContainText("[Lignes].[Montant]");
    await page.fill("#ed-formula-1", "somme([Lignes].[Montant])");
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\/e2e-devis/);
    await expect(page).not.toHaveURL(/\/modifier/);
    const def = await (await request.get("/api/models/e2e-devis/definition")).json();
    expect(def.fields.map((f) => f.type)).toEqual(["table", "computed"]);
    expect(def.fields[0].columns.map((c) => c.label)).toEqual(["Désignation", "Quantité", "Prix", "Montant"]);
    expect(def.fields[1].formula).toBe("somme([Lignes].[Montant])");
  });

  test("une formule qui cite un champ inexistant est refusée, avec la raison", async ({ page }) => {
    await page.goto("/nouveau-domaine");
    await page.fill("#edTitle", "E2E Formule fausse");
    await page.fill("#ed-label-0", "Montant");
    await page.selectOption("#ed-type-0", "number");
    await page.click("#edAdd");
    await page.fill("#ed-label-1", "Double");
    await page.selectOption("#ed-type-1", "computed");
    await page.fill("#ed-formula-1", "[Montan] * 2");
    await page.click("#editorSave");
    await expect(page.locator("#editorErrors")).toContainText("Le calcul « Double » cite [Montan] : ce champ n’existe pas.".replace("’", "'"));
    await expect(page).toHaveURL(/\/nouveau-domaine$/);
  });

  test("accessibilité d'une facture : formulaire et aperçu A4", async ({ page, request }) => {
    const { name } = await factureDossier(request, "E2E Facture accessible");
    await request.post(`/api/dossiers/${encodeURIComponent(name)}/field`, { data: { label: "Articles", value: [{ "Désignation": "Clavier", "Quantité": 1, "Prix unitaire": 10 }] } });
    for (const path of [`/dossiers/${encodeURIComponent(name)}?level=expert&affichage=page`, `/dossiers/${encodeURIComponent(name)}?level=simple`, `/dossiers/${encodeURIComponent(name)}/a4?level=expert`]) {
      await page.goto(path);
      await expect(page.locator("#sections .card, .sheet").first()).toBeVisible();
      const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
      expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), path).toEqual([]);
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      expect(overflow, path).toBeLessThanOrEqual(0);
    }
  });
});

test.describe("domaines d'activité : un domaine regroupe ses documents", () => {
  test("créer « Hôpital », y ajouter une facture prête et un document existant", async ({ page, request }) => {
    const model = await domainOfDossier(request);
    await request.post(`/api/models/${encodeURIComponent(model)}/sector`, { data: { sector: null } });
    await page.goto("/domaines");
    // La carte « Nouveau domaine » vient après le dernier domaine.
    await expect(page.locator(".domains.sectors li").last().locator("#newSector")).toBeVisible();
    await page.click("#newSector");
    await page.fill("#m-title", "E2E Hôpital");
    await page.click('dialog#modal button[type="submit"]');
    await expect(page).toHaveURL(/\/secteurs\/e2e-hopital/);
    await expect(page.locator("#homeTitle")).toHaveText("E2E Hôpital");
    await expect(page.locator("#toast")).toContainText("créé");
    // La bibliothèque de modèles prêts.
    await page.click("#addDocument");
    await expect(page).toHaveURL(/\/secteurs\/e2e-hopital\/ajouter$/);
    const templates = await (await request.get("/api/templates")).json();
    expect(templates.map((t) => t.template)).toEqual(expect.arrayContaining(["facture", "fiche-patient", "fiche-inscription"]));
    await expect(page.locator("[data-template]")).toHaveCount(templates.length);
    await page.click('[data-template="facture"]');
    await page.fill("#m-title", "E2E Facture de soins");
    await page.click('dialog#modal button[type="submit"]');
    await expect(page).toHaveURL(/\/domaines\/e2e-facture-de-soins/);
    await expect(page.locator("#homeCrumbSector")).toHaveText("E2E Hôpital");
    // Un document existant (classe décrite) rangé dans le domaine.
    await page.goto("/secteurs/e2e-hopital/ajouter");
    await page.click(`[data-adopt="${model}"]`);
    await expect(page).toHaveURL(/\/secteurs\/e2e-hopital/);
    await expect(page.locator(".domains .domain")).toHaveCount(2);
    const sectors = await (await request.get("/api/sectors")).json();
    expect(sectors.find((x) => x.id === "e2e-hopital").documents.map((d) => d.model)).toEqual(["e2e-facture-de-soins", model]);
    // L'accueil le montre ; le document rangé n'est plus « sans domaine ».
    await page.goto("/domaines");
    await expect(page.locator(".sector", { hasText: "E2E Hôpital" })).toContainText("2 documents");
    await expect(page.locator(`.domain[href="/domaines/${encodeURIComponent(model)}"]`)).toHaveCount(0);
  });

  test("l'en-tête du domaine s'imprime sur ses documents, celui d'un document passe avant", async ({ page, request }) => {
    const sec = (await (await request.post("/api/sectors", { data: { title: "E2E Clinique" } })).json()).id;
    const doc = (await (await request.post(`/api/sectors/${sec}/documents`, { data: { template: "recu", title: "E2E Reçu" } })).json()).id;
    const name = `${dossier}-recu`;
    await request.post("/api/dossiers", { data: { name, model: doc } });
    await page.goto(`/secteurs/${sec}`);
    await domainAction(page, "#sectorLetterhead");
    await expect(page).toHaveURL(new RegExp(`/secteurs/${sec}/en-tete$`));
    await expect(page.locator("#lhTitle")).toContainText("E2E Clinique");
    await page.fill("#lhName", "Clinique des Lilas");
    await page.click("#lhSave");
    await expect(page.locator("#toast")).toContainText("En-tête enregistré");
    await page.goto(`/dossiers/${encodeURIComponent(name)}/a4?level=simple`);
    await expect(page.locator(".sheet .issuer-text .org")).toHaveText("Clinique des Lilas");
    await expect(page.locator("#a4CrumbDomain")).toHaveText("E2E Reçu");
    await request.post(`/api/models/${doc}/letterhead`, { data: { name: "Caisse centrale" } });
    await page.reload();
    await expect(page.locator(".sheet .issuer-text .org")).toHaveText("Caisse centrale");
    // Le fil d'Ariane du dossier passe par le domaine.
    await page.goto(`/dossiers/${encodeURIComponent(name)}`);
    await expect(page.locator("#crumbSector")).toHaveText("E2E Clinique");
    await expect(page.locator("#crumbSector")).toHaveAttribute("href", `/secteurs/${sec}`);
  });

  test("changer un document de domaine, renommer puis supprimer le domaine", async ({ page, request }) => {
    const a = (await (await request.post("/api/sectors", { data: { title: "E2E École" } })).json()).id;
    const b = (await (await request.post("/api/sectors", { data: { title: "E2E Lycée" } })).json()).id;
    const doc = (await (await request.post(`/api/sectors/${a}/documents`, { data: { template: "fiche-inscription", title: "E2E Inscription" } })).json()).id;
    await page.goto(`/domaines/${doc}`);
    await domainAction(page, "#moveDocument");
    await page.selectOption("#m-sector", b);
    await page.click('dialog#modal button[type="submit"]');
    await expect(page.locator("#homeCrumbSector")).toHaveText("E2E Lycée");
    await page.goto(`/secteurs/${b}`);
    await page.click("#renameSector");
    await page.fill("#m-title", "E2E Lycée Jules Ferry");
    await page.click('dialog#modal button[type="submit"]');
    await expect(page.locator("#homeTitle")).toHaveText("E2E Lycée Jules Ferry");
    await domainAction(page, "#deleteSector");
    await page.click('dialog#modal button[type="submit"]');
    await expect(page).toHaveURL(/\/domaines$/);
    // Le document reste, sans domaine.
    const models = await (await request.get("/api/models")).json();
    expect(models.find((m) => m.model === doc).sector).toBeNull();
  });

  test("un document vide créé depuis un domaine y est rangé", async ({ page, request }) => {
    const sec = (await (await request.post("/api/sectors", { data: { title: "E2E Garage" } })).json()).id;
    await page.goto(`/secteurs/${sec}/ajouter`);
    await page.click("#blankDocument");
    await expect(page).toHaveURL(new RegExp(`/nouveau-domaine\\?secteur=${sec}$`));
    await page.fill("#edTitle", "E2E Fiche véhicule");
    await page.fill("#ed-label-0", "Immatriculation");
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\/e2e-fiche-vehicule/);
    await expect(page).not.toHaveURL(/\/modifier/);
    await expect(page.locator("#homeCrumbSector")).toHaveText("E2E Garage");
  });

  test("accessibilité : accueil, domaine, ajout d'un document", async ({ page, request }) => {
    const sec = (await (await request.post("/api/sectors", { data: { title: "E2E Accessible" } })).json()).id;
    await request.post(`/api/sectors/${sec}/documents`, { data: { template: "facture", title: "E2E Facture accessible" } });
    for (const path of ["/domaines", `/secteurs/${sec}`, `/secteurs/${sec}/ajouter`, `/secteurs/${sec}/en-tete`]) {
      await page.goto(path);
      await expect(page.locator("#dossierList .domains, #dossierList .empty, #lhForm").first()).toBeVisible();
      const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
      expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), path).toEqual([]);
      const overflow = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
      expect(overflow, path).toBeLessThanOrEqual(0);
    }
  });
});

test.describe("numérotation automatique et valeurs par défaut", () => {
  const year = String(new Date().getFullYear());
  const today = () => { const d = new Date(); return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, "0")}-${String(d.getDate()).padStart(2, "0")}`; };
  async function numbered(request, title) {
    const r = await (await request.post("/api/domains", { data: { title, fields: [
      { label: "N° de facture", type: "string", numbering: "FAC-{AAAA}-{0000}" },
      { label: "Date", type: "date", default: "today" },
      { label: "Mode de paiement", type: "select", options: ["Espèces", "Virement"], default: "Virement" },
      { label: "Client", type: "string", locked: true }] } })).json();
    expect(r.error, "création du document").toBeUndefined();
    return r.id;
  }

  test("le nouveau dossier reçoit le prochain numéro et la date du jour", async ({ page, request }) => {
    const id = await numbered(request, "E2E Facture numérotée");
    await page.goto(`/domaines/${id}`);
    await page.click("#newDossier");
    // Le prochain numéro est proposé comme nom du dossier.
    await expect(page.locator("#m-name")).toHaveValue(`FAC-${year}-0001`);
    await page.click('dialog#modal button[type="submit"]');
    await expect(page).toHaveURL(new RegExp(`/dossiers/FAC-${year}-0001`));
    await page.selectOption("#display", "page");
    const num = page.locator('.cell[data-focus="N° de facture"] input');
    await expect(num).toHaveValue(`FAC-${year}-0001`);
    await expect(num).toHaveAttribute("readonly", "");
    await expect(page.locator('.cell[data-focus="N° de facture"] .lockinfo')).toContainText("attribué automatiquement");
    await expect(page.locator('.cell[data-focus="Date"] input')).toHaveValue(today());
    await expect(page.locator('.cell[data-focus="Mode de paiement"] select')).toHaveValue("Virement");
    // Un numéro attribué ne se modifie plus.
    const refused = await (await request.post(`/api/dossiers/FAC-${year}-0001/field`, { data: { label: "N° de facture", value: "FAC-1" } })).json();
    expect(refused.error).toBe("Ce champ ne se modifie plus une fois rempli.");
    // Un champ verrouillé se remplit une fois, puis ne change plus.
    const client = page.locator('.cell[data-focus="Client"] input');
    await expect(client).not.toHaveAttribute("readonly", "");
    await client.fill("Rakoto");
    await client.press("Tab");
    await page.reload();
    await expect(page.locator('.cell[data-focus="Client"] input')).toHaveAttribute("readonly", "");
    // Le dossier suivant reçoit le numéro suivant.
    await request.post("/api/dossiers", { data: { name: `${dossier}-b`, model: id } });
    const next = await (await request.get(`/api/models/${id}/next`)).json();
    expect(next.number).toBe(`FAC-${year}-0003`);
    await request.delete(`/api/dossiers/FAC-${year}-0001`);
  });

  test("les modèles prêts se numérotent : la facture d'un domaine", async ({ request }) => {
    const sec = (await (await request.post("/api/sectors", { data: { title: "E2E Numéros" } })).json()).id;
    const doc = (await (await request.post(`/api/sectors/${sec}/documents`, { data: { template: "facture", title: "E2E Facture modèle" } })).json()).id;
    const name = `${dossier}-fm`;
    await request.post("/api/dossiers", { data: { name, model: doc } });
    const form = await (await request.get(`/api/dossiers/${encodeURIComponent(name)}/form?level=expert`)).json();
    expect(form.fields.find((f) => f.label === "N° de facture").value).toBe(`FAC-${year}-0001`);
    expect(form.fields.find((f) => f.label === "Date").value).toBe(today());
  });

  test("régler la numérotation et la valeur par défaut dans l'éditeur", async ({ page, request }) => {
    await page.goto("/nouveau-domaine");
    await page.fill("#edTitle", "E2E Bon de livraison");
    await page.fill("#ed-label-0", "N° de bon");
    await page.locator(".ed-more").first().evaluate((d) => { d.open = true; });
    await page.check("#ed-non-0");
    await page.fill("#ed-numbering-0", "BL-{AAAA}-{000}");
    await expect(page.locator("#ed-npreview-0")).toHaveText(`BL-${year}-001`);
    await expect(page.locator("#ed-locked-0")).toBeChecked();
    await page.click("#edAdd");
    await page.fill("#ed-label-1", "Livré le");
    await page.selectOption("#ed-type-1", "date");
    await page.locator(".ed-field").nth(1).locator(".ed-more").first().evaluate((d) => { d.open = true; });
    await page.selectOption("#ed-default-1", "today");
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\/e2e-bon-de-livraison/);
    await expect(page).not.toHaveURL(/\/modifier/);
    const def = await (await request.get("/api/models/e2e-bon-de-livraison/definition")).json();
    expect(def.fields[0]).toMatchObject({ numbering: "BL-{AAAA}-{000}", locked: true });
    expect(def.fields[1].default).toBe("today");
  });

  test("un format de numérotation sans compteur est refusé", async ({ request }) => {
    const r = await (await request.post("/api/domains", { data: { title: "E2E Mauvais format", fields: [{ label: "N°", type: "string", numbering: "FAC-{AAAA}" }] } })).json();
    expect(r.error).toBe("Le format « FAC-{AAAA} » doit contenir le compteur : {0000} ou {N}.");
  });

  test("accessibilité : dossier numéroté et options de l'éditeur", async ({ page, request }) => {
    const id = await numbered(request, "E2E Numéro accessible");
    const name = `${dossier}-acc`;
    await request.post("/api/dossiers", { data: { name, model: id } });
    for (const path of [`/dossiers/${encodeURIComponent(name)}?level=expert&affichage=page`, `/domaines/${id}/modifier`]) {
      await page.goto(path);
      await expect(page.locator("#sections .card, .ed-field").first()).toBeVisible();
      await page.locator(".ed-more").evaluateAll((all) => all.forEach((d) => { d.open = true; }));
      const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
      expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), path).toEqual([]);
    }
  });
});

test.describe("liens entre documents : une fiche en cite une autre", () => {
  // Une fiche patient et une facture qui la cite : le nom et le téléphone sont recopiés.
  async function linked(request, suffix) {
    const patient = await (await request.post("/api/domains", { data: { title: `E2E Fiche patient ${suffix}`, fields: [
      { label: "Nom", type: "string" }, { label: "Prénom", type: "string" }, { label: "Téléphone", type: "string" }] } })).json();
    expect(patient.error, "fiche patient").toBeUndefined();
    const invoice = await (await request.post("/api/domains", { data: { title: `E2E Facture de soins ${suffix}`, fields: [
      { label: "Patient", type: "reference", reference: patient.id, display: ["Nom", "Prénom"],
        copies: [{ from: "Nom", to: "Client" }, { from: "Téléphone", to: "Téléphone" }] },
      { label: "Client", type: "string" }, { label: "Téléphone", type: "string" }, { label: "Montant", type: "number" }] } })).json();
    expect(invoice.error, "facture").toBeUndefined();
    const p = `${dossier}-patient`, f = `${dossier}-facture`;
    await request.post("/api/dossiers", { data: { name: p, model: patient.id } });
    for (const [label, value] of [["Nom", "Rakoto"], ["Prénom", "Jean"], ["Téléphone", "034 00 000 00"]]) {
      await request.post(`/api/dossiers/${encodeURIComponent(p)}/field`, { data: { label, value } });
    }
    await request.post("/api/dossiers", { data: { name: f, model: invoice.id } });
    return { patient: patient.id, invoice: invoice.id, p, f };
  }

  test("choisir le patient d'une facture recopie ses valeurs ; la fiche patient le sait", async ({ page, request }) => {
    const ids = await linked(request, "A");
    await page.goto(`/dossiers/${encodeURIComponent(ids.f)}?level=expert&affichage=page`);
    const ref = page.locator('.cell[data-focus="Patient"] select');
    // La liste propose les fiches par leur nom, pas par leur identifiant.
    await expect(ref.locator("option")).toHaveText(["Choisir une fiche…", "Rakoto Jean"]);
    await expect(page.locator('.cell[data-focus="Patient"] .reflink')).toContainText("ses valeurs sont recopiées ici");
    await ref.selectOption({ label: "Rakoto Jean" });
    await expect(page.locator('.cell[data-focus="Client"] input')).toHaveValue("Rakoto");
    await expect(page.locator('.cell[data-focus="Téléphone"] input')).toHaveValue("034 00 000 00");
    await expect(page.locator("#toast")).toContainText("2 valeurs recopiées depuis « Rakoto Jean »");
    const open = page.locator('.cell[data-focus="Patient"] .reflink a');
    await expect(open).toHaveText("ouvrir « Rakoto Jean »");
    // Rechargée, la facture garde le patient choisi.
    await page.reload();
    await expect(page.locator('.cell[data-focus="Patient"] select')).toHaveValue(ids.p);
    // La fiche patient affiche « Lié à » la facture.
    await page.locator('.cell[data-focus="Patient"] .reflink a').click();
    await expect(page).toHaveURL(new RegExp(`/dossiers/${encodeURIComponent(ids.p)}`));
    await expect(page.locator("#backlinks")).toBeVisible();
    await expect(page.locator("#backlinks")).toContainText(`Lié à : ${ids.f} (E2E Facture de soins A)`);
    await page.locator("#backlinks a").click();
    await expect(page).toHaveURL(new RegExp(`/dossiers/${encodeURIComponent(ids.f)}`));
    // L'aperçu A4 imprime le nom du patient, pas son identifiant.
    await page.goto(`/dossiers/${encodeURIComponent(ids.f)}/a4?level=expert`);
    await expect(page.locator(".sheet .fld", { hasText: "Patient" }).locator("dd")).toHaveText("Rakoto Jean");
  });

  test("une fiche d'un autre document ou inconnue est refusée", async ({ request }) => {
    const ids = await linked(request, "B");
    const write = async (value) => (await request.post(`/api/dossiers/${encodeURIComponent(ids.f)}/field`, { data: { label: "Patient", value } })).json();
    expect((await write(ids.f)).error).toBe("Choisissez une fiche de « E2E Fiche patient B ».");
    expect((await write("inconnu-xyz")).error).toBe("Choisissez une fiche de « E2E Fiche patient B ».");
    const ok = await write(ids.p);
    expect(ok.copied).toEqual({ Client: "Rakoto", Téléphone: "034 00 000 00" });
    // Le document cité ne se supprime pas tant qu'un autre le cite.
    await request.delete(`/api/dossiers/${encodeURIComponent(ids.p)}`);
    const refused = await (await request.delete(`/api/domains/${ids.patient}`)).json();
    expect(refused.error).toBe("Le document « E2E Facture de soins B » cite ce document : retirez d'abord sa référence.");
    // Une référence vers un document inconnu est refusée.
    const bad = await (await request.post("/api/domains", { data: { title: "E2E Mauvaise référence", fields: [{ label: "R", type: "reference", reference: "inconnu-xyz" }] } })).json();
    expect(bad.error).toBe("La référence « R » cite un document inconnu : inconnu-xyz.");
  });

  test("créer une référence dans l'éditeur : document cité, nom affiché, recopies", async ({ page, request }) => {
    const patient = (await (await request.post("/api/domains", { data: { title: "E2E Fiche client", fields: [
      { label: "Raison sociale", type: "string" }, { label: "NIF", type: "string" }] } })).json()).id;
    await page.goto("/nouveau-domaine");
    await page.fill("#edTitle", "E2E Devis client");
    await page.fill("#ed-label-0", "Client cité");
    await page.click("#edAdd");
    await page.fill("#ed-label-1", "NIF du client");
    await page.selectOption("#ed-type-0", "reference");
    await expect(page.locator("#ed-type-0")).toBeFocused();
    await expect(page.locator("#ed-ref-0")).toBeVisible();
    // Sans document cité, l'enregistrement est refusé avec la raison.
    await page.click("#editorSave");
    await expect(page.locator("#editorErrors")).toContainText("La référence « Client cité » doit nommer le document cité.");
    await page.selectOption("#ed-ref-0", patient);
    await page.check('.ed-names input[value="Raison sociale"]');
    await page.click('[data-addcopy="0"]');
    await expect(page.locator("#ed-cpfrom-0-0")).toBeFocused();
    await page.selectOption("#ed-cpfrom-0-0", "NIF");
    await page.selectOption("#ed-cpto-0-0", "NIF du client");
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\/e2e-devis-client/);
    await expect(page).not.toHaveURL(/\/modifier/);
    const def = await (await request.get("/api/models/e2e-devis-client/definition")).json();
    expect(def.fields[0]).toMatchObject({ type: "reference", reference: patient, display: ["Raison sociale"], copies: [{ from: "NIF", to: "NIF du client" }] });
    // Modifier le document garde la référence et ses recopies.
    await page.goto("/domaines/e2e-devis-client/modifier");
    await expect(page.locator("#ed-ref-0")).toHaveValue(patient);
    await expect(page.locator('.ed-names input[value="Raison sociale"]')).toBeChecked();
    await expect(page.locator("#ed-cpto-0-0")).toHaveValue("NIF du client");
  });

  test("accessibilité : facture liée, fiche citée, éditeur d'une référence", async ({ page, request }) => {
    const ids = await linked(request, "C");
    await request.post(`/api/dossiers/${encodeURIComponent(ids.f)}/field`, { data: { label: "Patient", value: ids.p } });
    for (const path of [`/dossiers/${encodeURIComponent(ids.f)}?level=expert&affichage=page`, `/dossiers/${encodeURIComponent(ids.p)}?level=expert&affichage=page`,
      `/domaines/${ids.invoice}/modifier`, `/dossiers/${encodeURIComponent(ids.f)}/a4?level=expert`]) {
      await page.goto(path);
      await expect(page.locator("#sections .card, .ed-field, .sheet .fld").first()).toBeVisible();
      const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
      expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), path).toEqual([]);
    }
  });
});

test.describe("types de champ spécialisés : montant, courriel, téléphone, identifiant, fichiers, signature", () => {
  // Une image PNG de 1 × 1 pixel : la vraie signature d'un PNG, que le serveur reconnaît.
  const PNG = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==", "base64");
  async function specialised(request, title) {
    const r = await (await request.post("/api/domains", { data: { title, fields: [
      { label: "Montant", type: "money", currency: "MGA" },
      { label: "Prix en euros", type: "money", currency: "EUR" },
      { label: "Courriel", type: "email" },
      { label: "Téléphone", type: "phone" },
      { label: "STAT", type: "identifier", mask: "00000 00 0000 0 00000" },
      { label: "Observations", type: "longtext" },
      { label: "Photo", type: "image" },
      { label: "Justificatif", type: "file" },
      { label: "Signature", type: "signature" }] } })).json();
    expect(r.error, "création du document").toBeUndefined();
    const id = `${dossier}-types`;
    await request.post("/api/dossiers", { data: { name: id, model: r.id } });
    return { model: r.id, id };
  }
  const cell = (page, label) => page.locator(`.cell[data-focus="${label}"]`);
  async function type(page, label, value) {
    const input = cell(page, label).locator("input, textarea").first();
    await input.fill(value);
    await input.press("Tab");
  }

  test("l'API décrit chaque type et la liste des devises", async ({ request }) => {
    const { id } = await specialised(request, "E2E Types décrits");
    const data = await (await request.get(`/api/dossiers/${encodeURIComponent(id)}/form?level=simple&requiredOnly=false`)).json();
    const byLabel = Object.fromEntries(data.fields.map((f) => [f.label, f]));
    expect(byLabel.Montant).toMatchObject({ type: "money", currency: { code: "MGA", symbol: "Ar", decimals: 0 } });
    expect(byLabel["Prix en euros"].currency).toMatchObject({ code: "EUR", decimals: 2 });
    expect(byLabel.STAT).toMatchObject({ type: "identifier", mask: "00000 00 0000 0 00000", maskHint: "17 chiffres" });
    expect(byLabel.Signature).toMatchObject({ type: "signature", accept: ["image/png"] });
    expect(byLabel.Photo.type).toBe("image");
    expect(byLabel.Observations.type).toBe("longtext");
    const currencies = await (await request.get("/api/currencies")).json();
    expect(currencies[0]).toEqual({ code: "MGA", name: "Ariary", symbol: "Ar", decimals: 0 });
  });

  test("montant, courriel, téléphone et identifiant : refus en français, puis valeur rangée", async ({ page, request }) => {
    const { id } = await specialised(request, "E2E Types saisis");
    await page.goto(`/dossiers/${encodeURIComponent(id)}?level=simple&affichage=page`);
    await expect(cell(page, "Montant").locator(".cur")).toContainText("Ar");
    await type(page, "Montant", "12.5");
    await expect(cell(page, "Montant").locator(".error")).toHaveText("Un montant en Ariary s'écrit sans décimales.");
    await type(page, "Montant", "150000");
    await expect(cell(page, "Montant").locator(".error")).toHaveCount(0);
    await type(page, "Prix en euros", "12.75");
    await expect(cell(page, "Prix en euros").locator(".error")).toHaveCount(0);
    await type(page, "Courriel", "rakoto@");
    await expect(cell(page, "Courriel").locator(".error")).toContainText("Adresse de courriel invalide");
    await type(page, "Courriel", "  rakoto@exemple.mg ");
    await expect(cell(page, "Courriel").locator(".error")).toHaveCount(0);
    await type(page, "Téléphone", "12");
    await expect(cell(page, "Téléphone").locator(".error")).toContainText("Numéro de téléphone invalide");
    await type(page, "Téléphone", "+261 34 12 345 67");
    await expect(cell(page, "Téléphone").locator(".error")).toHaveCount(0);
    // L'identifiant se tape avec ou sans espaces : il est remis au format du masque.
    await expect(cell(page, "STAT").locator(".maskinfo")).toContainText("17 chiffres");
    await type(page, "STAT", "8610111");
    await expect(cell(page, "STAT").locator(".error")).toHaveText("Format attendu : 00000 00 0000 0 00000 (17 chiffres).");
    await type(page, "STAT", "86101112020000123");
    await expect(cell(page, "STAT").locator("input")).toHaveValue("86101 11 2020 0 00123");
    await type(page, "Observations", "Première ligne\nDeuxième ligne");
    await page.reload();
    await expect(cell(page, "Montant").locator("input")).toHaveValue("150000");
    await expect(cell(page, "Courriel").locator("input")).toHaveValue("rakoto@exemple.mg");
    await expect(cell(page, "STAT").locator("input")).toHaveValue("86101 11 2020 0 00123");
    await expect(cell(page, "Observations").locator("textarea")).toHaveValue("Première ligne\nDeuxième ligne");
    // Sur la feuille A4 : le montant en Ariary, sans décimales.
    await page.goto(`/dossiers/${encodeURIComponent(id)}/a4?level=simple`);
    await expect(page.locator(".sheet .fld", { hasText: "Montant" }).first().locator("dd")).toContainText("150");
    await expect(page.locator(".sheet .fld", { hasText: "Montant" }).first().locator("dd")).toContainText("Ar");
    await expect(page.locator(".sheet .fld", { hasText: "STAT" }).locator(".ident")).toHaveText("86101 11 2020 0 00123");
  });

  test("joindre une image et un fichier, les retirer ; un faux fichier est refusé", async ({ page, request }) => {
    const { id } = await specialised(request, "E2E Pièces jointes");
    await page.goto(`/dossiers/${encodeURIComponent(id)}?level=simple&affichage=page`);
    await cell(page, "Photo").locator("input[type=file]").setInputFiles({ name: "photo.png", mimeType: "image/png", buffer: PNG });
    await expect(cell(page, "Photo").locator("img.att-img")).toBeVisible();
    await expect(page.locator("#toast")).toContainText("« photo.png » ajouté");
    // Le contenu est servi à part, avec son vrai type.
    const file = await request.get(`/api/dossiers/${encodeURIComponent(id)}/file?label=Photo`);
    expect(file.headers()["content-type"]).toContain("image/png");
    expect(Buffer.from(await file.body()).equals(PNG)).toBe(true);
    // Un texte déguisé en PDF est refusé : le type se lit dans le contenu, pas dans le nom.
    await cell(page, "Justificatif").locator("input[type=file]").setInputFiles({ name: "facture.pdf", mimeType: "application/pdf", buffer: Buffer.from("<html>pas un pdf</html>") });
    await expect(cell(page, "Justificatif").locator(".error")).toBeVisible();
    await cell(page, "Justificatif").locator("input[type=file]").setInputFiles({ name: "facture.pdf", mimeType: "application/pdf", buffer: Buffer.from("%PDF-1.4\n%%EOF\n") });
    await expect(cell(page, "Justificatif").locator(".att-file a")).toHaveText("facture.pdf");
    await expect(cell(page, "Justificatif").locator(".error")).toHaveCount(0);
    await page.reload();
    await expect(cell(page, "Photo").locator("img.att-img")).toBeVisible();
    await cell(page, "Photo").getByRole("button", { name: "Retirer" }).click();
    await expect(cell(page, "Photo").locator("img.att-img")).toHaveCount(0);
    await expect(cell(page, "Photo").locator("input[type=file]")).toBeFocused();
    page.allow404 = true;
    expect((await request.get(`/api/dossiers/${encodeURIComponent(id)}/file?label=Photo`)).status()).toBe(404);
  });

  test("signer en tapant son nom, puis voir la signature sur la feuille A4", async ({ page, request }) => {
    const { id } = await specialised(request, "E2E Signature");
    await page.goto(`/dossiers/${encodeURIComponent(id)}?level=simple&affichage=page`);
    const sig = cell(page, "Signature");
    // Sans rien signer, l'enregistrement demande de signer d'abord.
    await sig.getByRole("button", { name: "Enregistrer la signature" }).click();
    await expect(page.locator("#toast")).toContainText("Signez d’abord");
    await sig.getByLabel("Ou tapez votre nom pour signer").fill("Rakoto Jean");
    await sig.getByRole("button", { name: "Enregistrer la signature" }).click();
    await expect(sig.locator("img.sig-img")).toBeVisible();
    await expect(page.locator("#toast")).toContainText("Signature enregistrée.");
    const stored = await request.get(`/api/dossiers/${encodeURIComponent(id)}/file?label=Signature`);
    expect(stored.headers()["content-type"]).toContain("image/png");
    await page.goto(`/dossiers/${encodeURIComponent(id)}/a4?level=simple`);
    await expect(page.locator(".sheet img.a4-sig")).toBeVisible();
    // La signature s'est vraiment chargée (pas une image cassée).
    expect(await page.locator(".sheet img.a4-sig").evaluate((img) => img.naturalWidth)).toBeGreaterThan(0);
  });

  test("signer à la souris dans le cadre", async ({ page, request, isMobile }) => {
    test.skip(isMobile, "la souris : sur l'ordinateur");
    const { id } = await specialised(request, "E2E Signature souris");
    await page.goto(`/dossiers/${encodeURIComponent(id)}?level=simple&affichage=page`);
    const pad = cell(page, "Signature").locator("canvas.sig-pad");
    // Au milieu de l'écran : la barre d'actions, fixée en bas, ne doit pas recevoir le tracé.
    await pad.evaluate((c) => c.scrollIntoView({ block: "center" }));
    const box = await pad.boundingBox();
    await page.mouse.move(box.x + 20, box.y + box.height / 2);
    await page.mouse.down();
    await page.mouse.move(box.x + box.width / 2, box.y + 20, { steps: 8 });
    await page.mouse.move(box.x + box.width - 20, box.y + box.height - 20, { steps: 8 });
    await page.mouse.up();
    await cell(page, "Signature").getByRole("button", { name: "Enregistrer la signature" }).click();
    await expect(cell(page, "Signature").locator("img.sig-img")).toBeVisible();
  });

  test("l'éditeur règle la devise d'un montant et le masque d'un identifiant", async ({ page, request }) => {
    await page.goto("/nouveau-domaine");
    await page.fill("#edTitle", "E2E Fiche fournisseur");
    await page.fill("#ed-label-0", "Plafond");
    await page.selectOption("#ed-type-0", "money");
    await expect(page.locator("#ed-currency-0")).toHaveValue("MGA");
    await page.selectOption("#ed-currency-0", "EUR");
    await page.click("#edAdd");
    await page.fill("#ed-label-1", "NIF");
    await page.selectOption("#ed-type-1", "identifier");
    await page.selectOption("#ed-mpreset-1", "0000000000");
    await expect(page.locator("#ed-mask-1")).toHaveValue("0000000000");
    // Un masque sans case à remplir est refusé avant l'envoi.
    await page.fill("#ed-mask-1", "---");
    await page.click("#editorSave");
    await expect(page.locator("#editorErrors")).toBeVisible();
    await page.selectOption("#ed-mpreset-1", "000 000 000 000");
    await page.click("#edAdd");
    await page.fill("#ed-label-2", "Signature du fournisseur");
    await page.selectOption("#ed-type-2", "signature");
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\/e2e-fiche-fournisseur/);
    await expect(page).not.toHaveURL(/\/modifier/);
    const def = await (await request.get("/api/models/e2e-fiche-fournisseur/definition")).json();
    expect(def.fields[0]).toMatchObject({ label: "Plafond", type: "money", currency: "EUR" });
    expect(def.fields[1]).toMatchObject({ label: "NIF", type: "identifier", mask: "000 000 000 000" });
    expect(def.fields[2]).toMatchObject({ type: "signature" });
    await page.goto("/domaines/e2e-fiche-fournisseur/modifier");
    await expect(page.locator("#ed-currency-0")).toHaveValue("EUR");
    await expect(page.locator("#ed-mask-1")).toHaveValue("000 000 000 000");
  });

  test("l'API refuse une devise inconnue, un masque vide et une valeur par défaut sur un fichier", async ({ request }) => {
    const post = async (fields) => (await (await request.post("/api/domains", { data: { title: "E2E Types refusés", fields } })).json()).error;
    expect(await post([{ label: "M", type: "money", currency: "XYZ" }])).toContain("XYZ");
    expect(await post([{ label: "I", type: "identifier", mask: "" }])).toBeTruthy();
    expect(await post([{ label: "F", type: "file", default: "x" }])).toBeTruthy();
  });

  test("accessibilité : saisie des types spécialisés, pièces jointes, A4 et éditeur", async ({ page, request }) => {
    const { id, model } = await specialised(request, "E2E Types accessibles");
    await request.post(`/api/dossiers/${encodeURIComponent(id)}/field`, { data: { label: "Photo", value: { name: "photo.png", data: PNG.toString("base64") } } });
    await request.post(`/api/dossiers/${encodeURIComponent(id)}/field`, { data: { label: "Courriel", value: "faux" } });
    for (const path of [`/dossiers/${encodeURIComponent(id)}?level=simple&affichage=page`, `/dossiers/${encodeURIComponent(id)}/a4?level=simple`,
      `/dossiers/${encodeURIComponent(id)}/a4?level=simple&vierge=1`, `/domaines/${model}/modifier`]) {
      await page.goto(path);
      await expect(page.locator("#sections .card, .ed-field, .sheet .fld").first()).toBeVisible();
      const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
      expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), path).toEqual([]);
    }
  });
});

// M10 et M09 : des comptes de chaque rôle, chacun dans son navigateur.
const BASE = process.env.AXPL_URL || "http://127.0.0.1:8080";
const AXE = ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"];
// Un compte de ce rôle, créé par l'administrateur des tests.
async function account(request, role, extra = {}) {
  const login = `e2e-${role}-${test.info().project.name}-${process.pid}-${++counter}`;
  const password = "Mot-de-passe-initial-1";
  const r = await (await request.post("/api/users", { data: { login, name: `E2E ${role} ${counter}`, role, password, ...extra } })).json();
  expect(r.error, "création du compte").toBeUndefined();
  return { login, password, name: r.user.name };
}
// Sans cookie : sinon Playwright reprend la session de l'administrateur
// (use.storageState de la configuration), même pour playwright.request.
const NO_SESSION = { cookies: [], origins: [] };
// Un navigateur à part (sans la session de l'administrateur), aux dimensions du projet.
async function freshContext(browser, storageState = NO_SESSION) {
  const { viewport, userAgent, isMobile, hasTouch, deviceScaleFactor } = test.info().project.use;
  return browser.newContext({ baseURL: BASE, viewport, userAgent, isMobile, hasTouch, deviceScaleFactor, storageState });
}
// Ce compte, connecté et son mot de passe déjà changé : sa page et son API.
async function signedIn(playwright, browser, acct) {
  const api = await playwright.request.newContext({ baseURL: BASE, storageState: NO_SESSION });
  expect((await api.post("/api/session", { data: { login: acct.login, password: acct.password } })).ok()).toBe(true);
  acct.password = "Mot-de-passe-choisi-2";
  const changed = await (await api.post("/api/me/password", { data: { current: "Mot-de-passe-initial-1", password: acct.password } })).json();
  expect(changed.error, "changement du mot de passe").toBeUndefined();
  const context = await freshContext(browser, await api.storageState());
  return { api, context, page: await context.newPage() };
}


test.describe("comptes, rôles et sessions (M10)", () => {
  test("sans session, l'API répond 401 et la page demande de se connecter", async ({ browser, playwright }) => {
    const api = await playwright.request.newContext({ baseURL: BASE, storageState: NO_SESSION });
    const r = await api.get("/api/dossiers");
    expect(r.status()).toBe(401);
    expect((await r.json()).error).toBe("Connectez-vous pour continuer.");
    expect((await (await api.get("/api/session")).json())).toMatchObject({ user: null, setup: false, authentication: true });
    // Une seconde installation est refusée.
    expect((await (await api.post("/api/setup", { data: { login: "pirate", name: "", password: "un-bon-mot-de-passe" } })).json()).error)
      .toBe("AXΨL est déjà installé : connectez-vous.");
    const context = await freshContext(browser);
    const page = await context.newPage();
    await page.goto(`/dossiers/${encodeURIComponent(dossier)}`);
    await expect(page.locator("#authView h1")).toHaveText("Connexion");
    await expect(page.locator("#formView")).toBeHidden();
    await expect(page.locator("#auLogin")).toBeFocused();
    // Un mauvais mot de passe : refusé, sans dire si le compte existe.
    await page.fill("#auLogin", ADMIN.login);
    await page.fill("#auPassword", "pas-le-bon");
    await page.click("#authSubmit");
    await expect(page.locator("#authError")).toHaveText("Identifiant ou mot de passe incorrect.");
    await expect(page.locator("#auPassword")).toHaveAttribute("aria-invalid", "true");
    // Le bon : la page demandée s'ouvre.
    await page.fill("#auPassword", ADMIN.password);
    await page.click("#authSubmit");
    await expect(page.locator("#formView")).toBeVisible();
    await expect(page.locator("#crumbName")).toHaveText(dossier);
    // Le cookie de session : illisible par le script, jamais envoyé par un autre site.
    const cookie = (await context.cookies()).find((c) => c.name === "axpl_session");
    expect(cookie).toMatchObject({ httpOnly: true, sameSite: "Strict", path: "/" });
    expect(await page.evaluate(() => document.cookie)).not.toContain("axpl_session");
    await context.close();
    await api.dispose();
  });

  test("l'administrateur crée un compte ; à sa première connexion, la personne choisit son mot de passe", async ({ page, browser }) => {
    const login = `e2e-agent-${test.info().project.name}-${process.pid}-${++counter}`;
    await page.goto("/utilisateurs");
    await expect(page.locator("#usersTitle")).toHaveText("Utilisateurs");
    await expect(page.locator("section[aria-labelledby=accountsTitle] li", { hasText: `${ADMIN.login} ·` })).toContainText("vous");
    await page.click("#newUser");
    await expect(page.locator("#ufName")).toBeFocused();
    await page.fill("#ufName", "Jean Rakoto");
    await page.fill("#ufLogin", login);
    await page.selectOption("#ufRole", "agent");
    await expect(page.locator("#ufRoleHint")).toHaveText("Crée et remplit les dossiers.");
    await page.click("#ufSave");
    await expect(page.locator("#createdNote")).toBeFocused();
    await expect(page.locator("#createdNote")).toContainText("Compte « Jean Rakoto » créé.");
    const temporary = (await page.locator("#tempPassword").textContent()).trim();
    expect(temporary).toHaveLength(12);
    await expect(page.locator("section[aria-labelledby=accountsTitle] li", { hasText: `${login} ·` })).toContainText("Mot de passe à changer");
    // Un identifiant déjà pris est refusé, avec la raison.
    await page.click("#newUser");
    await page.fill("#ufLogin", login);
    await page.click("#ufSave");
    await expect(page.locator("#ufError")).toHaveText(`L'identifiant « ${login} » est déjà pris.`);
    // Sa première connexion : le changement de mot de passe d'abord.
    const context = await freshContext(browser);
    const other = await context.newPage();
    await other.goto("/espace");
    await other.fill("#auLogin", login);
    await other.fill("#auPassword", temporary);
    await other.click("#authSubmit");
    await expect(other.locator("#authView h1")).toHaveText("Changer votre mot de passe");
    await expect(other.locator("#authView")).toContainText("choisissez le vôtre avant de continuer");
    await other.fill("#auCurrent", temporary);
    await other.fill("#auPassword", "Mon-mot-de-passe-1");
    await other.fill("#auConfirm", "Mon-mot-de-passe-2");
    await other.click("#authSubmit");
    await expect(other.locator("#authError")).toHaveText("Les deux mots de passe ne sont pas identiques.");
    await other.fill("#auConfirm", "Mon-mot-de-passe-1");
    await other.click("#authSubmit");
    await expect(other.locator("#portalView")).toBeVisible();
    await expect(other.locator("#toast")).toHaveText("Mot de passe changé.");
    // Son menu : son nom et son rôle ; pas d'accès aux comptes.
    await other.click("#userMenu summary");
    await expect(other.locator("#meRole")).toHaveText(`Agent de saisie · ${login}`);
    await expect(other.locator("#menuUsers")).toBeHidden();
    await context.close();
  });

  test("un agent remplit les dossiers mais ne conçoit pas : Ψ et le Studio lui sont fermés", async ({ request, playwright, browser }) => {
    const acct = await account(request, "agent");
    const s = await signedIn(playwright, browser, acct);
    await s.page.goto("/domaines");
    await expect(s.page.locator("#homeView")).toBeVisible();
    await expect(s.page.locator("#newSector")).toBeHidden();
    await expect(s.page.locator("#newDocument")).toBeHidden();
    await s.page.goto(`/dossiers/${encodeURIComponent(dossier)}?level=expert&affichage=page`);
    await expect(s.page.locator("#side")).toContainText("Votre rôle (Agent de saisie) ne permet pas de modifier la structure.");
    await expect(s.page.locator('#side [data-cmd="create"]')).toBeDisabled();
    await expect(s.page.locator("#save")).toBeVisible();
    // Le serveur refuse de même, avec la raison.
    const psi = await s.api.post(`/api/dossiers/${encodeURIComponent(dossier)}/psi/create-field`, { data: { label: "X", type: "string", level: "simple" } });
    expect(psi.status()).toBe(403);
    expect((await psi.json()).error).toBe("Votre rôle (Agent de saisie) ne permet pas de concevoir et publier les documents.");
    expect((await s.api.get("/api/users")).status()).toBe(403);
    await s.page.goto("/utilisateurs");
    await expect(s.page.locator("#usersView")).toContainText("ne permet pas de gérer les utilisateurs");
    await s.context.close();
    await s.api.dispose();
  });

  test("un lecteur lit sans rien modifier", async ({ request, playwright, browser }) => {
    const acct = await account(request, "lecteur");
    const s = await signedIn(playwright, browser, acct);
    await s.page.goto(`/dossiers/${encodeURIComponent(dossier)}?level=expert&affichage=page`);
    await expect(s.page.locator("#readOnlyNote")).toHaveText("Lecture seule : votre rôle (Lecteur) ne permet pas de modifier ce dossier.");
    await expect(s.page.locator("#sections input").first()).toBeDisabled();
    await expect(s.page.locator("#save")).toBeHidden();
    await expect(s.page.locator("#saveAs")).toBeHidden();
    await expect(s.page.locator("#a4Link")).toBeHidden();
    const write = await s.api.post(`/api/dossiers/${encodeURIComponent(dossier)}/field`, { data: { label: "Nom", value: "Pirate" } });
    expect(write.status()).toBe(403);
    expect((await write.json()).error).toBe("Votre rôle (Lecteur) ne permet pas de modifier les dossiers.");
    expect((await s.api.delete(`/api/dossiers/${encodeURIComponent(dossier)}`)).status()).toBe(403);
    await s.context.close();
    await s.api.dispose();
  });

  test("un compte limité à un domaine ne voit que ses documents", async ({ request, playwright, browser }) => {
    const sector = (await (await request.post("/api/sectors", { data: { title: `E2E Clinique ${test.info().project.name}` } })).json()).id;
    const doc = await (await request.post(`/api/sectors/${encodeURIComponent(sector)}/documents`, { data: { template: "facture", title: `E2E Facture clinique ${test.info().project.name}` } })).json();
    expect(doc.error).toBeUndefined();
    const acct = await account(request, "agent", { sectors: [sector] });
    const s = await signedIn(playwright, browser, acct);
    const models = await (await s.api.get("/api/models")).json();
    expect(models.map((m) => m.model)).toEqual([doc.id]);
    await s.page.goto("/domaines");
    await expect(s.page.locator("a.sector")).toHaveCount(1);
    await expect(s.page.locator("a.sector")).toContainText(`E2E Clinique ${test.info().project.name}`);
    // Un dossier d'un autre domaine : refusé.
    const other = await s.api.get(`/api/dossiers/${encodeURIComponent(dossier)}/form?level=simple`);
    expect(other.status()).toBe(403);
    expect((await other.json()).error).toBe("Ce dossier appartient à un domaine qui ne vous est pas ouvert.");
    // Un domaine inconnu ne se donne pas à un compte.
    const bad = await (await request.post(`/api/users/${acct.login}`, { data: { sectors: ["inconnu-xyz"] } })).json();
    expect(bad.error).toBe("Domaine inconnu : inconnu-xyz.");
    await s.context.close();
    await s.api.dispose();
  });

  test("fermer une session, réinitialiser un mot de passe, désactiver un compte", async ({ page, request, playwright, browser }) => {
    const acct = await account(request, "agent");
    const s = await signedIn(playwright, browser, acct);
    await s.page.goto("/domaines");
    await expect(s.page.locator("#homeView")).toBeVisible();
    await page.goto("/utilisateurs");
    const row = page.locator("section[aria-labelledby=sessionsTitle] li", { hasText: acct.name });
    await expect(row).toHaveCount(1);
    await expect(page.locator("section[aria-labelledby=sessionsTitle] li", { hasText: "cette session" })).toHaveCount(1);
    await row.getByRole("button", { name: `Fermer la session de ${acct.name}` }).click();
    await expect(page.locator("#toast")).toHaveText("Session fermée.");
    await expect(row).toHaveCount(0);
    await s.page.reload();
    await expect(s.page.locator("#authView h1")).toHaveText("Connexion");
    // Réinitialiser : ses sessions se ferment, un mot de passe temporaire est donné.
    expect((await s.api.post("/api/session", { data: { login: acct.login, password: acct.password } })).ok()).toBe(true);
    expect((await s.api.get("/api/dossiers")).ok()).toBe(true);
    await page.locator("section[aria-labelledby=accountsTitle] li", { hasText: `${acct.login} ·` }).getByRole("button", { name: /Réinitialiser le mot de passe/ }).click();
    await page.locator("#modal button[type=submit]").click();
    await expect(page.locator("#createdNote")).toContainText(`Mot de passe de « ${acct.name} » réinitialisé.`);
    expect((await s.api.get("/api/dossiers")).status()).toBe(401);
    const temporary = (await page.locator("#tempPassword").textContent()).trim();
    // Désactiver : il ne se connecte plus, même avec le bon mot de passe.
    await page.locator("section[aria-labelledby=accountsTitle] li", { hasText: `${acct.login} ·` }).getByRole("button", { name: /Modifier le compte/ }).click();
    await page.uncheck("#ufActive");
    await page.click("#ufSave");
    await expect(page.locator("section[aria-labelledby=accountsTitle] li", { hasText: `${acct.login} ·` })).toContainText("Désactivé");
    expect((await s.api.post("/api/session", { data: { login: acct.login, password: temporary } })).status()).toBe(401);
    // L'administrateur ne se désactive pas lui-même.
    await page.locator("section[aria-labelledby=accountsTitle] li", { hasText: `${ADMIN.login} ·` }).getByRole("button", { name: /Modifier le compte/ }).click();
    await expect(page.locator("#ufActive")).toBeDisabled();
    await s.context.close();
    await s.api.dispose();
  });

  test("accessibilité : connexion, changement de mot de passe, utilisateurs, menu", async ({ page, browser }) => {
    await page.goto("/utilisateurs");
    await expect(page.locator("#usersTitle")).toBeVisible();
    await page.click("#newUser");
    let result = await new AxeBuilder({ page }).withTags(AXE).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), "utilisateurs").toEqual([]);
    await page.goto("/mot-de-passe");
    await expect(page.locator("#authView h1")).toHaveText("Changer votre mot de passe");
    result = await new AxeBuilder({ page }).withTags(AXE).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), "mot de passe").toEqual([]);
    await page.goto("/domaines");
    await page.click("#userMenu summary");
    await expect(page.locator("#menuUsers")).toBeVisible();
    result = await new AxeBuilder({ page }).withTags(AXE).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), "menu").toEqual([]);
    await page.keyboard.press("Escape");
    await expect(page.locator("#menuUsers")).toBeHidden();
    const context = await freshContext(browser);
    const login = await context.newPage();
    await login.goto("/connexion");
    await expect(login.locator("#authView h1")).toHaveText("Connexion");
    await login.click("#authSubmit");
    await expect(login.locator("#authError")).toHaveText("À remplir : Identifiant.");
    result = await new AxeBuilder({ page: login }).withTags(AXE).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), "connexion").toEqual([]);
    // Pas de défilement horizontal sur l'écran de connexion.
    expect(await login.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth)).toBe(true);
    await context.close();
  });
});

test.describe("versions des documents (M08)", () => {
  test("un dossier soumis garde sa version du modèle, un brouillon passe à la nouvelle", async ({ page, request }) => {
    const model = (await (await request.post("/api/domains", { data: {
      title: "E2E Versionné", fields: [{ label: "Nom", type: "string", required: true }] } })).json()).id;
    const soumis = `${dossier}-ver-s`, brouillon = `${dossier}-ver-b`;
    for (const name of [soumis, brouillon]) {
      await request.post("/api/dossiers", { data: { name, model } });
      await request.post(`/api/dossiers/${encodeURIComponent(name)}/field`, { data: { label: "Nom", value: "Rabe" } });
      expect((await (await request.post(`/api/dossiers/${encodeURIComponent(name)}/save`, { data: {} })).json()).saved).toBe(true);
    }
    expect((await (await request.post(`/api/dossiers/${encodeURIComponent(soumis)}/workflow`, { data: { action: "soumettre" } })).json()).status).toBe("soumis");
    // Le document change : une version 2, avec sa note.
    const def = await (await request.get(`/api/models/${model}/definition`)).json();
    expect(def.publication).toMatchObject({ number: 1 });
    expect(def.publication.sha256).toMatch(/^[0-9a-f]{64}$/);
    await request.post(`/api/domains/${model}`, { data: { title: "E2E Versionné", note: "Ajout de la ville.",
      fields: [...def.fields, { label: "Ville", type: "string" }] } });
    // Le dossier soumis s'affiche toujours avec la version 1.
    await page.goto(`/dossiers/${encodeURIComponent(soumis)}?level=expert&affichage=page`);
    await expect(page.locator("#flowVersion")).toHaveText("Version 1 du modèle · le modèle est en version 2 ; ce dossier, soumis, garde la sienne.");
    await expect(page.locator('.cell[data-focus="Nom"]')).toBeVisible();
    await expect(page.locator('.cell[data-focus="Ville"]')).toHaveCount(0);
    // Le brouillon passe à la version 2.
    await page.goto(`/dossiers/${encodeURIComponent(brouillon)}?level=expert&affichage=page`);
    await expect(page.locator("#flowVersion")).toHaveText("Version 2 du modèle");
    await expect(page.locator('.cell[data-focus="Ville"]')).toBeVisible();
    // La page des versions : la version actuelle, la note et l'empreinte vérifiée.
    await page.goto(`/domaines/${model}/versions`);
    await expect(page.locator("#versionsView .v-current")).toContainText("Version actuelle : 2 · Publiée le");
    await expect(page.locator("#versionsView .vlist > li")).toHaveCount(1);
    await expect(page.locator("#versionsView .vlist > li").first()).toContainText("Version 1");
    await expect(page.locator(".v-altered")).toHaveCount(0);
    const versions = await (await request.get(`/api/domains/${model}/versions`)).json();
    expect(versions).toMatchObject({ version: 2, intact: true, publication: { number: 2, note: "Ajout de la ville." } });
    expect(versions.versions[0]).toMatchObject({ number: 1, intact: true });
    // La page Versions se recharge en direct : la quitter avant que le nettoyage
    // ne supprime le document (sinon elle le redemande, et Pharo répond 404).
    await page.goto("/domaines");
  });

  test("matrice de compatibilité : un champ rempli ne se supprime pas, il se désactive (EX-08-10)", async ({ page, request }) => {
    const model = (await (await request.post("/api/domains", { data: {
      title: "E2E Matrice", fields: [{ label: "Nom", type: "string" }, { label: "Ville", type: "string" }] } })).json()).id;
    const name = `${dossier}-matrice`;
    await request.post("/api/dossiers", { data: { name, model } });
    await request.post(`/api/dossiers/${encodeURIComponent(name)}/field`, { data: { label: "Ville", value: "Antsirabe" } });
    expect((await (await request.post(`/api/dossiers/${encodeURIComponent(name)}/save`, { data: {} })).json()).saved).toBe(true);
    const matrix = await (await request.get("/api/compatibility")).json();
    expect(matrix.find((r) => r.id === "supprimer-avec-donnees")).toMatchObject({ draft: "RP", closed: "CV" });
    // Supprimer « Ville » dans le Studio : refusé, avec la raison, et rien n'est publié.
    await page.goto(`/domaines/${model}/modifier`);
    await page.click('[data-drop="1"]');
    await page.click("#editorSave");
    await expect(page.locator("#editorErrors")).toContainText("Refusé par la matrice de compatibilité : « Ville »");
    expect((await (await request.get(`/api/models/${model}/definition`)).json()).publication.number).toBe(1);
    // Rendre « Nom » obligatoire : l'analyse d'impact demande une justification.
    await page.goto(`/domaines/${model}/modifier`);
    await page.check('[data-k="required"][data-i="0"]');
    await page.click("#editorSave");
    const dlg = page.locator("dialog#modal");
    await expect(dlg.locator("h2")).toHaveText("Analyse d’impact");
    await expect(dlg).toContainText("Migration avec confirmation « Nom » : Devient obligatoire");
    await expect(dlg).toContainText("qui attendront la confirmation de leur auteur : 1");
    expect(await axe(page)).toEqual([]);
    await dlg.locator('button[type="submit"]').click();
    await expect(dlg.locator(".merr")).toHaveText("Donnez une justification pour publier.");
    await dlg.locator("#m-justif").fill("Le nom est exigé par le service.");
    await dlg.locator('button[type="submit"]').click();
    await expect(page).not.toHaveURL(/\/modifier/);
    await expect.poll(async () => (await (await request.get(`/api/models/${model}/definition`)).json()).publication.number).toBe(2);
    expect((await (await request.get(`/api/models/${model}/definition`)).json()).publication.note).toBe("Le nom est exigé par le service.");
    await page.goto("/domaines");
  });

  test("un document archivé n'accepte plus de dossier ; les siens se lisent et s'exportent (EX-08-07)", async ({ page, request }) => {
    const id = (await (await request.post("/api/domains", { data: { title: "E2E Archivé M08", fields: [{ label: "Nom", type: "string" }] } })).json()).id;
    const name = `e2e-archive-${Date.now()}`;
    expect((await (await request.post("/api/dossiers", { data: { name, model: id } })).json()).error).toBeUndefined();
    await request.post(`/api/dossiers/${name}/field`, { data: { label: "Nom", value: "Rabearivelo" } });
    expect((await (await request.post(`/api/dossiers/${name}/save`, { data: {} })).json()).saved).toBe(true);
    const before = await (await request.get(`/api/journal?object=${id}&action=document.archiver`)).json();
    await page.goto(`/domaines/${id}`);
    await expect(page.locator("#domainArchived")).toBeHidden();
    await domainAction(page, "#archiveDomain");
    await expect(page.locator("dialog#modal")).toContainText("Ses dossiers restent lisibles");
    await page.locator('dialog#modal button[type="submit"]').click();
    await expect(page.locator("#toast")).toHaveText("Document « E2E Archivé M08 » archivé.");
    await expect(page.locator("#domainArchived")).toBeVisible();
    await expect(page.locator("#newDossier")).toBeHidden();
    await expect(page.locator("#editDomain")).toHaveCount(0);
    await expect(page.locator("#dossierList")).toContainText(name);
    expect(await axe(page)).toEqual([]);
    // Création refusée, même par l'API, et copie aussi.
    expect((await (await request.post("/api/dossiers", { data: { name: `${name}-2`, model: id } })).json()).error).toContain("est archivé");
    expect((await (await request.post(`/api/dossiers/${name}/save-as`, { data: { name: `${name}-3` } })).json()).error).toContain("est archivé");
    // Sa description ne change plus.
    const update = await request.post(`/api/domains/${id}`, { data: { title: "E2E Archivé M08", fields: [{ label: "Nom", type: "string" }, { label: "Ville", type: "string" }] } });
    expect(update.status()).toBe(409);
    // Lecture et export possibles.
    await page.goto(`/dossiers/${name}`);
    await expect(page.locator(`.cell[data-focus="Nom"] input`)).toHaveValue("Rabearivelo");
    const csv = await (await request.get(`/api/export.csv?model=${id}`)).text();
    expect(csv).toContain("Rabearivelo");
    // Badge dans la liste, et l'archivage est au journal.
    await page.goto("/domaines");
    await expect(page.locator(".domain", { hasText: "E2E Archivé M08" }).first()).toContainText("Archivé");
    // Un archivage de plus (un autre projet a pu en archiver un de même nom).
    const after = await (await request.get(`/api/journal?object=${id}&action=document.archiver`)).json();
    expect(after.length).toBe(before.length + 1);
    expect(after[0].actionTitle).toBe("Archivage d'un document");
    // Désarchivé : on y crée de nouveau des dossiers.
    await page.goto(`/domaines/${id}`);
    await domainAction(page, "#archiveDomain");
    await expect(page.locator("#toast")).toContainText("désarchivé");
    await expect(page.locator("#domainArchived")).toBeHidden();
    await expect(page.locator("#newDossier")).toBeVisible();
    await expect(page.locator("#editDomain")).toBeVisible();
    await request.delete(`/api/dossiers/${name}`);
    expect((await (await request.delete(`/api/domains/${id}`)).json()).ok).toBe(true);
  });
  test("un champ désactivé : le brouillon y passe à sa demande, sa valeur reste dans « Valeurs non reprises »", async ({ page, request }) => {
    const model = (await (await request.post("/api/domains", { data: {
      title: "E2E Non repris", fields: [{ label: "Nom", type: "string" }, { label: "Ville", type: "string" }] } })).json()).id;
    const name = `${dossier}-nc`, path = (p) => `/api/dossiers/${encodeURIComponent(name)}/${p}`;
    await request.post("/api/dossiers", { data: { name, model } });
    await request.post(path("field"), { data: { label: "Nom", value: "Rabe" } });
    await request.post(path("field"), { data: { label: "Ville", value: "Antsirabe" } });
    expect((await (await request.post(path("save"), { data: {} })).json()).saved).toBe(true);
    const def = await (await request.get(`/api/models/${model}/definition`)).json();
    // Supprimer un champ rempli : la matrice refuse (RP).
    expect((await request.post(`/api/domains/${model}`, { data: { title: "E2E Non repris", fields: def.fields.filter((f) => f.label !== "Ville") } })).status()).toBe(409);
    const off = await request.post(`/api/domains/${model}`, { data: { title: "E2E Non repris",
      fields: def.fields.map((f) => (f.label === "Ville" ? { ...f, active: false } : f)) } });
    expect((await off.json()).ok).toBe(true);
    // EX-08-06 : le brouillon ne passe pas seul à la version 2 ; il le propose.
    await page.goto(`/dossiers/${encodeURIComponent(name)}?level=expert&affichage=page`);
    const upgrade = page.locator("#upgradeBox");
    await expect(upgrade).toBeVisible();
    await expect(page.locator("#upgradeText")).toHaveText("Le modèle est en version 2 ; ce dossier est en version 1. Il n’y passe pas seul : cette modification demande votre confirmation.");
    await expect(page.locator("#upgradeList li.confirm")).toHaveText("« Ville » : Champ désactivé");
    await expect(page.locator("#ncBox")).toBeHidden();
    await page.click("#upgradeGo");
    await expect(page.locator("#toast")).toHaveText("Le dossier est passé à la version 2 du modèle.");
    await expect(upgrade).toBeHidden();
    const box = page.locator("#ncBox");
    await expect(box).toBeVisible();
    await expect(box.locator(".nc-list li")).toHaveCount(1);
    await expect(box.locator(".nc-list li strong")).toHaveText("Ville");
    await expect(box.locator(".nc-value")).toHaveText("Antsirabe");
    await expect(box.locator(".nc-meta")).toHaveText("Champ désactivé : sa valeur reste gardée dans le dossier. · Version 1 → version 2");
    await expect(page.locator('.cell[data-focus="Ville"]')).toHaveCount(0);
    // Copier : dans le presse-papiers, sinon la valeur est sélectionnée.
    await box.getByRole("button", { name: "Copier la valeur de Ville" }).click();
    await expect(page.locator("#toast")).toHaveText(/Valeur copiée|La valeur est sélectionnée/);
    // Migré sans autre modification en cours : le passage est daté, l'historique le résume.
    const migrations = await (await request.get(path("migrations"))).json();
    expect(migrations.migrations).toHaveLength(1);
    expect(migrations.migrations[0]).toMatchObject({ from: 1, to: 2 });
    expect(migrations.migrations[0].at).toBeTruthy();
    expect(migrations.migrations[0].fields.map((f) => [f.label, f.result])).toEqual([["Nom", "repris"], ["Ville", "non repris"]]);
    const flow = await (await request.get(path("workflow"))).json();
    expect(flow.history.some((h) => h.comment === "Le dossier passe de la version 1 à la version 2 de son modèle. Repris : 1 ; non repris (voir « Valeurs non reprises ») : « Ville ».")).toBe(true);
    // Ignorer : la valeur quitte le panneau, mais reste gardée dans le dossier.
    await box.getByRole("button", { name: "Ignorer la valeur de Ville" }).click();
    await expect(page.locator("#toast")).toHaveText("Valeur ignorée : elle reste gardée dans le dossier.");
    await expect(box).toBeHidden();
    const after = await (await request.get(path("migrations"))).json();
    expect(after.notCarried).toHaveLength(1);
    expect(after.notCarried[0]).toMatchObject({ label: "Ville", text: "Antsirabe" });
    expect(after.notCarried[0].ignoredAt).toBeTruthy();
    expect((await request.post(path("not-carried/99/ignore"), { data: {} })).status()).toBe(404);
  });
});

test.describe("circuit des dossiers (M09)", () => {
  const flow = (path) => `/api/dossiers/${encodeURIComponent(dossier)}/${path}`;
  async function act(page, title, comment) {
    await page.locator("#flowActions button", { hasText: title }).click();
    const dlg = page.locator("dialog#modal");
    await expect(dlg).toBeVisible();
    if (comment) { await dlg.locator("textarea").fill(comment); }
    await dlg.locator('button[type="submit"]').click();
  }

  test("soumettre, valider puis rouvrir : le dossier se verrouille, puis redevient modifiable", async ({ page, request, playwright, browser }) => {
    page.allowAuthErrors = true;
    const valideur = await signedIn(playwright, browser, await account(request, "valideur"));
    await open(page);
    await expect(page.locator("#flowStatus")).toHaveText("Brouillon");
    await expect(page.locator("#flowHistorySum")).toHaveText("Historique : rien pour l’instant");
    await page.click("#save");
    await expect(page.locator("#dossierText")).toHaveText("Enregistré");
    await act(page, "Soumettre", "Pour validation");
    await expect(page.locator("#flowStatus")).toHaveText("Soumis");
    await expect(page.locator("#readOnlyNote")).toHaveText("Ce dossier est « Soumis » : il ne se modifie plus. Pour le changer : « Retirer la soumission ».");
    await expect(page.locator("#sections input").first()).toBeDisabled();
    await expect(page.locator("#save")).toBeHidden();
    await expect(page.locator("#reset")).toBeHidden();
    await expect(page.locator("#flowWho")).toContainText(`soumis par ${ADMIN.name}`);
    // Séparation des tâches (AC-03) : l'administrateur qui a soumis ne valide pas.
    const own = page.locator("#flowActions button", { hasText: "Valider" });
    await expect(own).toBeDisabled();
    await expect(page.locator("#flowWhy-valider")).toHaveText("Vous avez soumis ce dossier : une autre personne doit le valider ou le rejeter.");
    const refused = await (await request.post(flow("workflow"), { data: { action: "valider" } })).json();
    expect(refused.error).toBe("Vous avez soumis ce dossier : une autre personne doit le valider ou le rejeter.");
    // Un valideur, lui, valide.
    expect((await (await valideur.api.post(flow("workflow"), { data: { action: "valider" } })).json()).status).toBe("valide");
    await valideur.context.close();
    await valideur.api.dispose();
    await page.reload();
    await expect(page.locator("#flowStatus")).toHaveText("Validé");
    await expect(page.locator("#readOnlyNote")).toContainText("Pour le changer : « Rouvrir ».");
    // Rouvrir sans dire pourquoi : refusé dans la boîte de dialogue.
    await page.locator("#flowActions button", { hasText: "Rouvrir" }).click();
    await page.locator('dialog#modal button[type="submit"]').click();
    await expect(page.locator("dialog#modal .merr")).toHaveText("À remplir : Commentaire");
    await page.locator("dialog#modal textarea").fill("Erreur sur le nom");
    await page.locator('dialog#modal button[type="submit"]').click();
    await expect(page.locator("#flowStatus")).toHaveText("Brouillon");
    await expect(page.locator("#readOnlyNote")).toBeHidden();
    await expect(page.locator("#sections input").first()).toBeEnabled();
    await expect(page.locator("#save")).toBeVisible();
    await page.locator("#flowHistorySum").click();
    await expect(page.locator("#flowHistorySum")).toHaveText("Historique (3)");
    const events = page.locator("#flowEvents li");
    await expect(events.nth(0)).toContainText("Rouvrir");
    await expect(events.nth(0)).toContainText("Erreur sur le nom");
    await expect(events.nth(2)).toContainText("Pour validation");
  });

  test("le serveur refuse de soumettre un dossier non enregistré, et de modifier un dossier soumis", async ({ request }) => {
    let r = await (await request.post(flow("workflow"), { data: { action: "soumettre" } })).json();
    expect(r.error).toBe("Enregistrez le dossier avant de le soumettre.");
    await request.post(flow("save"), { data: {} });
    r = await (await request.post(flow("workflow"), { data: { action: "soumettre" } })).json();
    expect(r.status).toBe("soumis");
    expect(r.dossier.statusTitle).toBe("Soumis");
    const write = await request.post(flow("field"), { data: { label: "Nom", value: "Pirate" } });
    expect(write.status()).toBe(409);
    expect((await write.json()).error).toContain("il ne se modifie plus");
    expect((await request.post(flow("save"), { data: {} })).status()).toBe(409);
    expect((await request.post(flow("reset"), { data: {} })).status()).toBe(409);
    expect((await request.delete(`/api/dossiers/${encodeURIComponent(dossier)}`)).status()).toBe(409);
    r = await (await request.post(flow("workflow"), { data: { action: "archiver" } })).json();
    expect(r.error).toBe("Ce dossier est « Soumis » : « Archiver » ne s'y applique pas.");
    // Séparation des tâches (AC-03) : vérifiée avant le commentaire obligatoire.
    r = await (await request.post(flow("workflow"), { data: { action: "rejeter", comment: "  " } })).json();
    expect(r.error).toBe("Vous avez soumis ce dossier : une autre personne doit le valider ou le rejeter.");
    const list = await (await request.get("/api/dossiers")).json();
    expect(list.find((d) => d.id === dossier)).toMatchObject({ status: "soumis", locked: true });
  });

  test("un agent soumet, un valideur rejette avec un commentaire, l'agent corrige", async ({ page, request, playwright, browser }) => {
    page.allowAuthErrors = true;
    await request.post(flow("save"), { data: {} });
    const agent = await signedIn(playwright, browser, await account(request, "agent"));
    const valideur = await signedIn(playwright, browser, await account(request, "valideur"));
    // L'agent soumet ; il ne peut ni valider ni rejeter.
    await agent.page.goto(`/dossiers/${encodeURIComponent(dossier)}?level=simple&affichage=page`);
    await act(agent.page, "Soumettre");
    await expect(agent.page.locator("#flowStatus")).toHaveText("Soumis");
    await expect(agent.page.locator("#flowActions button")).toHaveText(["Retirer la soumission"]);
    const refused = await (await agent.api.post(flow("workflow"), { data: { action: "valider" } })).json();
    expect(refused.error).toBe("Votre rôle (Agent de saisie) ne permet pas de « Valider ».");
    // Le valideur rejette, en disant pourquoi.
    await valideur.page.goto(`/dossiers/${encodeURIComponent(dossier)}?level=simple&affichage=page`);
    await expect(valideur.page.locator("#flowActions button")).toHaveText(["Prendre en charge", "Valider", "Rejeter", "Demander une correction", "Confier à…"]);
    await act(valideur.page, "Prendre en charge");
    await expect(valideur.page.locator("#flowStatus")).toHaveText("En validation");
    await act(valideur.page, "Rejeter", "Il manque le nom du patient.");
    await expect(valideur.page.locator("#flowStatus")).toHaveText("Rejeté");
    // L'agent voit le rejet et son commentaire, et peut corriger.
    await agent.page.reload();
    await expect(agent.page.locator("#flowStatus")).toHaveText("Rejeté");
    await agent.page.locator("#flowHistorySum").click();
    await expect(agent.page.locator("#flowEvents li").first()).toContainText("Il manque le nom du patient.");
    await expect(agent.page.locator("#sections input").first()).toBeEnabled();
    // Un commentaire, sans changer de statut.
    await agent.page.locator("#flowText").fill("Corrigé, merci.");
    await agent.page.locator("#flowComment button[type=submit]").click();
    await expect(agent.page.locator("#flowEvents li").first()).toContainText("Corrigé, merci.");
    await expect(agent.page.locator("#flowStatus")).toHaveText("Rejeté");
    // Un valideur ne valide pas un dossier qu'il a lui-même soumis.
    await valideur.api.post(flow("workflow"), { data: { action: "soumettre" } });
    const own = await (await valideur.api.post(flow("workflow"), { data: { action: "valider" } })).json();
    expect(own.error).toBe("Vous avez soumis ce dossier : une autre personne doit le valider ou le rejeter.");
    for (const s of [agent, valideur]) { await s.context.close(); await s.api.dispose(); }
  });

  test("demander une correction, renvoyer, puis réaffecter : tout reste dans l'historique (EX-10-01, EX-09-06)", async ({ request, playwright, browser }) => {
    await request.post(flow("save"), { data: {} });
    const agentAcct = await account(request, "agent");
    const valideurAcct = await account(request, "valideur");
    const autre = await account(request, "valideur");
    const agent = await signedIn(playwright, browser, agentAcct);
    const valideur = await signedIn(playwright, browser, valideurAcct);
    agent.page.allowAuthErrors = true;
    valideur.page.allowAuthErrors = true;
    const url = `/dossiers/${encodeURIComponent(dossier)}?level=simple&affichage=page`;
    await agent.page.goto(url);
    await act(agent.page, "Soumettre");
    await valideur.page.goto(url);
    await act(valideur.page, "Prendre en charge");
    await expect(valideur.page.locator("#flowWho")).toContainText(`responsable : ${valideurAcct.name}`);
    // Demander une correction : le motif est obligatoire.
    await valideur.page.locator("#flowActions button", { hasText: "Demander une correction" }).click();
    await valideur.page.locator('dialog#modal button[type="submit"]').click();
    await expect(valideur.page.locator("dialog#modal .merr")).toHaveText("À remplir : Commentaire");
    await valideur.page.locator("dialog#modal textarea").fill("Ajoutez le nom du patient.");
    await valideur.page.locator('dialog#modal button[type="submit"]').click();
    await expect(valideur.page.locator("#flowStatus")).toHaveText("En correction");
    await expect(valideur.page.locator("#flowLine [aria-current=step]")).toContainText("En correction");
    // L'agent le reprend, modifiable, puis le renvoie au même responsable.
    await agent.page.reload();
    await expect(agent.page.locator("#flowStatus")).toHaveText("En correction");
    await expect(agent.page.locator("#sections input").first()).toBeEnabled();
    await expect(agent.page.locator("#flowActions button")).toHaveText(["Renvoyer"]);
    expect(await axe(agent.page)).toEqual([]);
    await act(agent.page, "Renvoyer", "Nom ajouté.");
    await expect(agent.page.locator("#flowStatus")).toHaveText("En validation");
    await expect(agent.page.locator("#sections input").first()).toBeDisabled();
    // Le responsable réaffecte le dossier, avec un motif.
    await valideur.page.reload();
    await valideur.page.locator("#flowAssign").click();
    await expect(valideur.page.locator("dialog#modal")).toContainText("Réaffecter le dossier");
    expect(await axe(valideur.page)).toEqual([]);
    await valideur.page.selectOption("#m-to", autre.login);
    await valideur.page.locator("#m-comment").fill("Absent demain.");
    await valideur.page.locator('dialog#modal button[type="submit"]').click();
    await expect(valideur.page.locator("#toast")).toHaveText(`Dossier « ${dossier} » confié à ${autre.name}.`);
    await expect(valideur.page.locator("#flowWho")).toContainText(`responsable : ${autre.name}`);
    await expect(valideur.page.locator("#flowAssign")).toHaveCount(0);
    // L'ancien responsable ne le traite plus.
    const refused = await (await valideur.api.post(flow("workflow"), { data: { action: "valider" } })).json();
    expect(refused.error).toBe(`Ce dossier est confié à ${autre.name} : seule cette personne, ou un administrateur, peut « Valider ».`);
    // L'historique montre la correction et la réaffectation.
    await valideur.page.locator("#flowHistorySum").click();
    const last = valideur.page.locator("#flowEvents li").first();
    await expect(last).toContainText("Réaffectation");
    await expect(last).toContainText(`${valideurAcct.name} → ${autre.name}`);
    await expect(last).toContainText("Absent demain.");
    const w = await (await request.get(flow("workflow"))).json();
    expect(w.history.map((e) => e.action)).toEqual(["soumettre", "prendre", "corriger", "renvoyer", "reaffecter"]);
    expect(w.history[2]).toMatchObject({ from: "en-validation", to: "en-correction", comment: "Ajoutez le nom du patient." });
    expect(w.history[4]).toMatchObject({ previous: valideurAcct.login, responsible: autre.login, comment: "Absent demain." });
    const events = await (await request.get(`/api/journal?object=${encodeURIComponent(dossier)}&action=circuit.affecter`)).json();
    expect(events[0].actionTitle).toBe("Affectation ou réaffectation");
    // Jamais à un compte qui ne valide pas.
    expect((await (await request.post(flow("assign"), { data: { to: agentAcct.login } })).json()).error).toContain("ne peut pas valider");
    for (const s of [agent, valideur]) { await s.context.close(); await s.api.dispose(); }
  });

  test("la liste des dossiers montre le statut, sans Supprimer pour un dossier verrouillé", async ({ page, request }) => {
    await request.post(flow("save"), { data: {} });
    await request.post(flow("workflow"), { data: { action: "soumettre" } });
    const model = await domainOfDossier(request);
    await page.goto(`/domaines/${encodeURIComponent(model)}`);
    const row = page.locator(".dlist li", { hasText: dossier });
    await expect(row.locator(".wf")).toHaveText("Soumis");
    await expect(row.locator("[data-delete]")).toHaveCount(0);
  });

  test("accessibilité : circuit, historique, commentaire et boîte de dialogue", async ({ page, request }) => {
    await request.post(flow("save"), { data: {} });
    await request.post(flow("workflow"), { data: { action: "soumettre", comment: "Premier envoi" } });
    await request.post(flow("comments"), { data: { text: "Une précision" } });
    await open(page);
    await page.locator("#flowHistorySum").click();
    let result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`)).toEqual([]);
    await page.locator("#flowActions button", { hasText: "Retirer la soumission" }).click();
    await expect(page.locator("dialog#modal")).toBeVisible();
    result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`)).toEqual([]);
  });
});

test.describe("journal et versions (M13)", () => {

  test("une saisie est notée avec l'avant et l'après, dans le journal et dans le dossier", async ({ page, request }) => {
    const text = (await form(request, "simple")).fields.find((f) => f.type === "string");
    await open(page);
    const input = page.locator(`.cell[data-focus="${text.label}"] input`);
    const sent = page.waitForResponse((r) => r.url().endsWith("/field") && r.request().method() === "POST");
    await input.fill("Rakotomalala");
    await input.press("Tab");
    expect((await sent).ok()).toBe(true);
    // Le volet du dossier.
    await page.locator("#dossierJournal summary").click();
    const mine = page.locator("#dossierJournalList li", { hasText: "Rakotomalala" }).first();
    await expect(mine).toContainText("Saisie d'un champ");
    await expect(mine.locator(".j-new")).toHaveText("Rakotomalala");
    await expect(mine).toContainText(ADMIN.name);
    // La page Journal, filtrée sur ce dossier.
    await page.goto(`/journal?object=${encodeURIComponent(dossier)}`);
    await expect(page.locator("#journalList li").first()).toContainText("Saisie d'un champ");
    await expect(page.locator("#journalList li", { hasText: "Création d'un dossier" })).toHaveCount(1);
    await page.locator("#jq").fill("rakotomalala");
    await page.locator("#journalFilter button[type=submit]").click();
    await expect(page.locator("#journalCount")).toHaveText("1 événement");
    await page.locator("#jResult").selectOption("refuse");
    await page.locator("#journalFilter button[type=submit]").click();
    await expect(page.locator("#journalCount")).toHaveText("Aucun événement ne correspond.");
    await expect(page).toHaveURL(/result=refuse/);
    // Le journal est réservé aux administrateurs.
    expect((await request.get("/api/journal?limit=1")).ok()).toBe(true);
  });

  test("un document garde ses versions : comparer puis restaurer", async ({ page, request }) => {
    const created = await (await request.post("/api/domains", { data: { title: "E2E Versions", fields: [{ label: "Nom", type: "string" }, { label: "Ville", type: "string" }] } })).json();
    expect(created.error).toBeUndefined();
    const id = created.id;
    // Rendre « Nom » obligatoire demande une justification (matrice de compatibilité).
    await request.post(`/api/domains/${id}`, { data: { title: "E2E Versions", note: "Le nom devient obligatoire.",
      fields: [{ label: "Nom", type: "string", required: true }, { label: "Courriel", type: "email" }] } });
    await page.goto(`/domaines/${id}`);
    await domainAction(page, "#versionsLink");
    await expect(page).toHaveURL(new RegExp(`/domaines/${id}/versions$`));
    const v1 = page.locator(".vlist > li").first();
    await expect(v1).toContainText("Version 1");
    await expect(v1).toContainText("ajoutés depuis : Courriel");
    await expect(v1).toContainText("retirés depuis : Ville");
    await expect(v1).toContainText("Nom (obligatoire)");
    expect(await axe(page)).toEqual([]);
    await v1.locator("[data-restore]").click();
    await page.locator('dialog#modal button[type="submit"]').click();
    await expect(page.locator("#toast")).toHaveText("Version 1 restaurée.");
    await expect(page.locator(".vlist > li")).toHaveCount(2);
    const definition = await (await request.get(`/api/models/${id}/definition`)).json();
    expect(definition.fields.map((f) => f.label)).toEqual(["Nom", "Ville"]);
    // Et la restauration est dans le journal.
    const events = await (await request.get(`/api/journal?object=${id}&action=document.`)).json();
    // Les 3 derniers : un document de même titre a pu exister (autre projet).
    expect(events.slice(0, 3).map((e) => e.action)).toEqual(["document.restaurer", "document.modifier", "document.creer"]);
  });

  test("accessibilité : la page Journal et le volet du dossier", async ({ page, request }) => {
    await request.post(api("field"), { data: { label: (await form(request, "simple")).fields.find((f) => f.type === "string").label, value: "Rabe" } });
    await page.goto("/journal");
    await expect(page.locator("#journalList li").first()).toBeVisible();
    expect(await axe(page)).toEqual([]);
    await open(page);
    await page.locator("#dossierJournal summary").click();
    await expect(page.locator("#dossierJournalList li").first()).toBeVisible();
    expect(await axe(page)).toEqual([]);
  });
});

test.describe("recherche et tableau de bord (M11)", () => {
  async function fill(request, value) {
    const label = (await form(request, "simple")).fields.find((f) => f.type === "string").label;
    expect((await request.post(api("field"), { data: { label, value } })).ok()).toBe(true);
    expect((await request.post(api("save"), { data: {} })).ok()).toBe(true);
  }
  async function noScroll(page) {
    expect(await page.evaluate(() => document.documentElement.scrollWidth <= document.documentElement.clientWidth)).toBe(true);
  }

  test("chaque clic change d'écran sur place, sans recharger la page", async ({ page, request }) => {
    await fill(request, `Navigation${process.pid}`);
    await page.goto("/espace");
    await expect(page.locator("#portalView")).toBeVisible();
    // Un repère posé dans la page : il disparaîtrait avec un rechargement.
    await page.evaluate(() => { window.memePage = true; });
    for (const [link, view, url] of [["#navDomaines", "#homeView", "/domaines"], ["#navDashboard", "#dashboardView", "/tableau-de-bord"],
      ["#navSearch", "#searchView", "/recherche"], ["#navHome", "#portalView", "/espace"]]) {
      await page.click(link);
      await expect(page).toHaveURL(new RegExp(`${url}$`));
      await expect(page.locator(view)).toBeVisible();
      await expect(page.locator("main:not([hidden])")).toHaveCount(1);
      await expect(page.locator(link)).toHaveAttribute("aria-current", "page");
      await expect(page.locator("#mainNav [aria-current]")).toHaveCount(1);
      expect(await page.evaluate(() => window.memePage)).toBe(true);
      // L'écran change en quelques millisecondes ; seules les données viennent de Pharo.
      expect(Number(await page.locator("html").getAttribute("data-nav-ms"))).toBeLessThan(200);
      await expect(page.locator("html")).toHaveAttribute("data-nav-ready-ms", /^\d+$/);
    }
    // Rechercher, ouvrir le dossier trouvé, revenir : toujours la même page.
    await page.click("#navSearch");
    await page.locator("#sq").fill(`navigation${process.pid}`);
    await page.locator("#searchForm button[type=submit]").click();
    await expect(page.locator("#searchList a.rname")).toHaveText(dossier);
    await page.locator("#searchList a.rname").click();
    await expect(page.locator("#formView")).toBeVisible();
    await expect(page.locator("#crumbName")).toHaveText(dossier);
    await expect(page.locator("#sections section").first()).toBeVisible();
    expect(await page.evaluate(() => document.activeElement.id)).toBe("formView");
    expect((await new AxeBuilder({ page }).withTags(AXE).analyze()).violations.map((v) => v.id)).toEqual([]);
    await page.goBack();
    await expect(page.locator("#searchView")).toBeVisible();
    await expect(page.locator("#searchList a.rname")).toHaveText(dossier);
    await page.goForward();
    await expect(page.locator("#crumbName")).toHaveText(dossier);
    expect(await page.evaluate(() => window.memePage)).toBe(true);
  });

  test("en direct : une modification faite ailleurs apparaît aussitôt, sans clic ni rechargement", async ({ page, request }) => {
    await fill(request, `Direct${process.pid}`);
    await page.goto(`/dossiers/${encodeURIComponent(dossier)}?level=expert&affichage=page`);
    await expect(page.locator("#sections section").first()).toBeVisible();
    // La page écoute Pharo (GET /api/live).
    await expect(page.locator("html")).toHaveAttribute("data-live", "on");
    await page.evaluate(() => { window.memePage = true; });
    // Ailleurs (une autre personne, un autre onglet), le moteur Ψ ajoute un champ.
    const label = `Vu en direct ${process.pid}`;
    expect((await request.post(api("psi/create-field"), { data: { label, type: "string", level: "simple" } })).ok()).toBe(true);
    // Le champ apparaît de lui-même, sans clic, et sans recharger la page.
    await expect(page.locator(`#sections [data-label="${label}"]`)).toHaveCount(1, { timeout: 3000 });
    expect(await page.evaluate(() => window.memePage)).toBe(true);
    await expect(page.locator("#liveNote")).toContainText("Mis à jour en direct");
    expect(Number(await page.locator("html").getAttribute("data-live-ms"))).toBeLessThan(1000);
    // Pendant une saisie, la page attend : la valeur tapée n'est pas perdue.
    const input = page.locator(`#sections [data-label="${label}"]`);
    await input.focus();
    await input.pressSequentially("abc");
    const before = await page.locator("html").getAttribute("data-live-v");
    expect((await request.post(api("psi/explain"), { data: { label, text: "Ajouté en direct." } })).ok()).toBe(true);
    await page.waitForTimeout(500);
    expect(await page.locator("html").getAttribute("data-live-v")).toBe(before);
    await expect(input).toHaveValue("abc");
    // Le dossier est supprimé ailleurs : la page le dit, sans redemander le dossier (pas de 404).
    // Quitter le champ envoie « abc », puis applique la mise à jour retenue pendant la saisie
    // (le dossier est relu) : attendre les deux, sinon ils croisent la suppression (404).
    const sent = page.waitForResponse((r) => r.url().endsWith("/field") && r.request().method() === "POST");
    await input.blur();
    expect((await sent).ok()).toBe(true);
    await expect(page.locator("html")).not.toHaveAttribute("data-live-v", before, { timeout: 3000 });
    expect((await request.delete(`/api/dossiers/${encodeURIComponent(dossier)}`)).ok()).toBe(true);
    await expect(page.locator("#formView")).toContainText("Ce dossier vient d’être supprimé", { timeout: 3000 });
    expect(await page.evaluate(() => window.memePage)).toBe(true);
    expect(page.consoleErrors).toEqual([]);
  });

  test("rechercher une valeur saisie, puis exporter en CSV", async ({ page, request }) => {
    const value = `Zanakolona${process.pid}${counter}`;
    await fill(request, value);
    await page.goto("/recherche");
    await expect(page.locator("#navSearch")).toHaveAttribute("aria-current", "page");
    await page.locator("#sq").fill(value.toLowerCase());
    await page.locator("#searchForm button[type=submit]").click();
    await expect(page.locator("#searchCount")).toHaveText("1 dossier trouvé");
    await expect(page.locator("#searchList a.rname")).toHaveText(dossier);
    await expect(page).toHaveURL(new RegExp(`q=${value.toLowerCase()}`));
    await expect(page.locator("#exportCsv")).toHaveAttribute("href", `/api/export.csv?q=${value.toLowerCase()}`);
    await noScroll(page);
    const csv = await request.get(`/api/export.csv?q=${value.toLowerCase()}`);
    expect(csv.ok()).toBe(true);
    expect(csv.headers()["content-type"]).toContain("text/csv");
    expect(csv.headers()["content-disposition"]).toContain("attachment");
    const text = await csv.text();
    expect(text.charCodeAt(0)).toBe(0xfeff);
    const lines = text.slice(1).trim().split("\r\n");
    expect(lines[0]).toBe("Dossier;Document;Statut;Créé par;Modifié le;Modifié par");
    expect(lines).toHaveLength(2);
    expect(lines[1].startsWith(`${dossier};`)).toBe(true);
    // Avec le document choisi : une colonne par champ, et la valeur saisie.
    const model = await domainOfDossier(request);
    const full = await (await request.get(`/api/export.csv?q=${value.toLowerCase()}&model=${encodeURIComponent(model)}`)).text();
    expect(full).toContain(value);
    // L'export est noté au journal.
    const events = await (await request.get("/api/journal?action=export&limit=1")).json();
    expect(events[0].detail).toContain("1 dossier(s)");
    // Rien ne correspond.
    await page.locator("#sq").fill("aucun-dossier-ne-porte-ce-texte");
    await page.locator("#searchForm button[type=submit]").click();
    await expect(page.locator("#searchCount")).toHaveText("Aucun dossier ne correspond.");
  });

  test("la frise du circuit montre les étapes franchies et l'étape actuelle", async ({ page, request }) => {
    await open(page);
    await expect(page.locator('#flowLine li[aria-current="step"]')).toContainText("Brouillon");
    await fill(request, "Rasoa");
    const sent = await (await request.post(api("workflow"), { data: { action: "soumettre" } })).json();
    expect(sent.error).toBeUndefined();
    await open(page);
    await expect(page.locator("#flowLine li").first()).toHaveClass(/fl-done/);
    await expect(page.locator('#flowLine li[aria-current="step"]')).toContainText("Soumis");
    await expect(page.locator('#flowLine li[aria-current="step"] .fl-d')).toHaveText(/^\d{2}\/\d{2}\/\d{4}/);
    expect((await new AxeBuilder({ page }).withTags(AXE).analyze()).violations.map((v) => v.id)).toEqual([]);
  });

  test("les dossiers d'un document se voient en liste, en tableau ou en colonnes par statut", async ({ page, request }) => {
    await fill(request, "Rasoa");
    const sent = await (await request.post(api("workflow"), { data: { action: "soumettre" } })).json();
    expect(sent.error).toBeUndefined();
    const model = await domainOfDossier(request);
    const table = await (await request.get(`/api/models/${encodeURIComponent(model)}/table`)).json();
    expect(table.columns.length).toBeLessThanOrEqual(6);
    expect(table.states.map((s) => s.status)).toContain("soumis");
    expect(table.dossiers.find((d) => d.id === dossier).status).toBe("soumis");
    // Le tableau : une ligne par dossier, ses premiers champs, des en-têtes triables.
    await page.goto(`/domaines/${encodeURIComponent(model)}?vue=tableau`);
    await expect(page.locator('#dossierViews [data-view="tableau"]')).toHaveAttribute("aria-pressed", "true");
    const line = page.locator(".dtable tbody tr", { has: page.locator(`a.dname:text-is("${dossier}")`) });
    await expect(line).toContainText("Soumis");
    expect(await page.locator(".dtable thead th").count()).toBe(table.columns.length + 3);
    const byId = page.locator('.dtable th:has([data-sort="id"])');
    await byId.locator("button").click();
    await expect(byId).toHaveAttribute("aria-sort", "ascending");
    await byId.locator("button").click();
    await expect(byId).toHaveAttribute("aria-sort", "descending");
    expect((await new AxeBuilder({ page }).withTags(AXE).analyze()).violations.map((v) => v.id)).toEqual([]);
    // Les colonnes : une par statut du circuit, le dossier dans « Soumis ».
    await page.locator('#dossierViews [data-view="colonnes"]').click();
    await expect(page).toHaveURL(/vue=colonnes/);
    await expect(page.locator(".kcol")).toHaveCount(table.states.length);
    await expect(page.locator(".kcol", { hasText: "Soumis" }).locator(`a.dname:text-is("${dossier}")`)).toHaveCount(1);
    expect((await new AxeBuilder({ page }).withTags(AXE).analyze()).violations.map((v) => v.id)).toEqual([]);
    // Le choix est retenu d'une visite à l'autre ; « Liste » revient à la liste.
    await page.goto(`/domaines/${encodeURIComponent(model)}`);
    await expect(page.locator(".kboard")).toBeVisible();
    await page.locator('#dossierViews [data-view="liste"]').click();
    await expect(page.locator(".dlist a.dname", { hasText: dossier })).toHaveCount(1);
    await expect(page).not.toHaveURL(/vue=/);
  });

  test("le tableau de bord compte par statut et mène à la recherche filtrée", async ({ page, request }) => {
    await fill(request, "Rasoa");
    const sent = await (await request.post(api("workflow"), { data: { action: "soumettre" } })).json();
    expect(sent.error).toBeUndefined();
    const board = await (await request.get("/api/dashboard")).json();
    const submitted = board.byStatus.find((s) => s.status === "soumis");
    expect(submitted.count).toBeGreaterThanOrEqual(1);
    expect(board.toValidate.map((d) => d.id)).toContain(dossier);
    await page.goto("/tableau-de-bord");
    await expect(page.locator("#navDashboard")).toHaveAttribute("aria-current", "page");
    await expect(page.locator(".tile", { hasText: "Soumis" }).locator(".n")).toHaveText(/^[1-9][0-9]*$/);
    // Chaque statut a sa couleur et la barre de sa part du total.
    await expect(page.locator(".tile.tone-sent", { hasText: "Soumis" })).toHaveCount(1);
    await expect.poll(() => page.locator(".tile.tone-sent .tbar i").evaluate((e) => e.style.getPropertyValue("--pct"))).toMatch(/^[0-9.]+%$/);
    await expect(page.locator("#dashValidate").locator("xpath=../..").locator(".cpill")).toHaveText(/^[1-9][0-9]*$/);
    await expect(page.locator("#dashValidate").locator("xpath=../..").locator("a.rname", { hasText: dossier })).toHaveCount(1);
    await expect(page.locator("#dashActivity")).toBeVisible();
    expect((await new AxeBuilder({ page }).withTags(AXE).analyze()).violations.map((v) => v.id)).toEqual([]);
    await noScroll(page);
    await page.locator(".tile", { hasText: "Soumis" }).click();
    await expect(page).toHaveURL(/\/recherche\?status=soumis$/);
    await expect(page.locator("#sStatus")).toHaveValue("soumis");
    await expect(page.locator("#searchList a.rname", { hasText: dossier })).toHaveCount(1);
    // Un filtre s'applique dès qu'on le change, sans bouton « Rechercher ».
    await page.locator("#sStatus").selectOption("brouillon");
    await expect(page).toHaveURL(/\/recherche\?status=brouillon$/);
    await expect(page.locator("#searchList a.rname", { hasText: dossier })).toHaveCount(0);
    await page.locator("#sStatus").selectOption("soumis");
    await expect(page.locator("#searchList a.rname", { hasText: dossier })).toHaveCount(1);
    expect((await new AxeBuilder({ page }).withTags(AXE).analyze()).violations.map((v) => v.id)).toEqual([]);
    expect(page.consoleErrors).toEqual([]);
  });

  test("sans le droit d'exporter : pas de bouton, et le serveur refuse", async ({ playwright, browser, request }) => {
    const reader = await signedIn(playwright, browser, await account(request, "lecteur"));
    expect((await reader.api.get("/api/export.csv")).status()).toBe(403);
    expect((await reader.api.get("/api/search")).ok()).toBe(true);
    const board = await (await reader.api.get("/api/dashboard")).json();
    expect(board.canValidate).toBe(false);
    expect(board.activity).toEqual([]);
    await reader.page.goto(`${BASE}/recherche`);
    await expect(reader.page.locator("#searchCount")).not.toHaveText("Recherche…");
    await expect(reader.page.locator("#exportCsv")).toBeHidden();
    await reader.page.goto(`${BASE}/tableau-de-bord`);
    await expect(reader.page.locator("#dashRecent")).toBeVisible();
    await expect(reader.page.locator("#dashValidate")).toHaveCount(0);
    await reader.context.close();
    await reader.api.dispose();
  });
});

test.describe("paramètres, sauvegarde et restauration (M14)", () => {
  test("l'administrateur change le nom de l'organisation, affiché dans l'en-tête", async ({ page, request }) => {
    const before = await (await request.get("/api/settings")).json();
    try {
      await page.goto("/parametres");
      await expect(page.locator("#setCurrency")).toHaveValue(before.currency);
      await page.locator("#setOrganisation").fill("Clinique E2E");
      await page.locator("#settingsForm button[type=submit]").click();
      await expect(page.locator("#toast")).toHaveText("Paramètres enregistrés.");
      if (test.info().project.name === "ordinateur") { await expect(page.locator("#orgName")).toHaveText("Clinique E2E"); }
      await page.reload();
      await expect(page.locator("#setOrganisation")).toHaveValue("Clinique E2E");
      await expect(page.locator("#statusBody")).toContainText("Événements au journal");
      expect((await new AxeBuilder({ page }).withTags(AXE).analyze()).violations.map((v) => v.id)).toEqual([]);
      expect(await page.evaluate(() => document.documentElement.scrollWidth <= document.documentElement.clientWidth)).toBe(true);
      // Une devise inconnue est refusée, en français.
      const bad = await (await request.post("/api/settings", { data: { currency: "BTC" } })).json();
      expect(bad.error).toBe("Devise inconnue : « BTC ».");
      const events = await (await request.get("/api/journal?action=parametres&limit=1")).json();
      expect(events[0].actionTitle).toBe("Modification des paramètres");
    } finally {
      await request.post("/api/settings", { data: { organisation: before.organisation, address: before.address, country: before.country, currency: before.currency } });
    }
  });

  test("télécharger une sauvegarde puis la restaurer depuis la page", async ({ page, request }) => {
    expect((await request.post(api("save"), { data: {} })).ok()).toBe(true);
    const response = await request.get("/api/backup");
    expect(response.ok()).toBe(true);
    expect(response.headers()["content-disposition"]).toContain("axpl-sauvegarde-");
    const backup = await response.json();
    expect(backup.format).toBe("axpl-sauvegarde");
    expect(Object.keys(backup.files)).toContain(`dossiers/${dossier}.ston`);
    expect(Object.keys(backup.files).some((f) => f.startsWith("comptes") || f.includes("utilisateurs"))).toBe(false);
    await page.goto("/parametres");
    await expect(page.locator("#statusBody")).not.toContainText("aucune");
    // Sans fichier : un message.
    await page.locator("#restoreBtn").click();
    await expect(page.locator("#restoreErr")).toHaveText("Choisissez d’abord un fichier de sauvegarde.");
    // Un fichier qui n'est pas une sauvegarde.
    await page.locator("#restoreFile").setInputFiles({ name: "autre.json", mimeType: "application/json", buffer: Buffer.from("{\"a\":1}") });
    await page.locator("#restoreBtn").click();
    await expect(page.locator("#restoreErr")).toHaveText("Ce fichier n’est pas une sauvegarde AXΨL.");
    // La vraie sauvegarde.
    await page.locator("#restoreFile").setInputFiles({ name: "sauvegarde.json", mimeType: "application/json", buffer: Buffer.from(JSON.stringify(backup)) });
    await page.locator("#restoreBtn").click();
    const dlg = page.locator("dialog#modal");
    await expect(dlg).toContainText("Restaurer cette sauvegarde ?");
    await dlg.locator('button[type="submit"]').click();
    await expect(page.locator("#toast")).toContainText("Sauvegarde restaurée");
    const list = await (await request.get("/api/dossiers")).json();
    expect(list.map((d) => d.id)).toContain(dossier);
    const events = await (await request.get("/api/journal?action=sauvegarde&limit=2")).json();
    expect(events.map((e) => e.action)).toEqual(["sauvegarde.restaurer", "sauvegarde"]);
    expect(page.consoleErrors).toEqual([]);
  });

  test("hors administrateur : paramètres en lecture, sauvegarde et état refusés", async ({ playwright, browser, request }) => {
    const agent = await signedIn(playwright, browser, await account(request, "agent"));
    expect((await agent.api.get("/api/settings")).ok()).toBe(true);
    expect((await agent.api.post("/api/settings", { data: { organisation: "Piratée" } })).status()).toBe(403);
    expect((await agent.api.get("/api/backup")).status()).toBe(403);
    expect((await agent.api.post("/api/backup/restore", { data: { format: "axpl-sauvegarde", files: {} } })).status()).toBe(403);
    expect((await agent.api.get("/api/status")).status()).toBe(403);
    await agent.page.goto(`${BASE}/`);
    await agent.page.locator("#userMenu summary").click();
    await expect(agent.page.locator("#menuSettings")).toBeHidden();
    await agent.context.close();
    await agent.api.dispose();
  });
});

test.describe("domaines d'activité : décrire, catégoriser, désactiver, dupliquer (M02)", () => {
  test("modifier la description, la catégorie et l'état, puis dupliquer", async ({ page, request }) => {
    const sec = (await (await request.post("/api/sectors", { data: { title: "E2E Pharmacie" } })).json()).id;
    const doc = (await (await request.post(`/api/sectors/${sec}/documents`, { data: { template: "facture", title: "E2E Facture pharmacie" } })).json()).id;
    await page.goto(`/secteurs/${sec}`);
    await page.click("#renameSector");
    await page.fill("#m-description", "Ventes au comptoir et ordonnances");
    await page.selectOption("#m-category", "sante");
    await page.selectOption("#m-state", "inactif");
    await page.click('dialog#modal button[type="submit"]');
    await expect(page.locator("#toast")).toContainText("Domaine modifié");
    await expect(page.locator("#sectorDescription")).toHaveText("Ventes au comptoir et ordonnances");
    await expect(page.locator("#sectorState")).toContainText("désactivé");
    // Désactivé : l'API refuse un nouveau dossier, en français.
    const refused = await (await request.post("/api/dossiers", { data: { name: `${dossier}-pharma`, model: doc } })).json();
    expect(refused.error).toContain("désactivé");
    // L'accueil montre la catégorie et l'état.
    await page.goto("/domaines");
    const card = page.locator(".sector", { hasText: "E2E Pharmacie" });
    await expect(card).toContainText("Santé");
    await expect(card).toContainText("Désactivé");
    // Dupliquer : un nouveau domaine actif avec une copie de ses documents.
    await page.goto(`/secteurs/${sec}`);
    await domainAction(page, "#duplicateSector");
    await page.fill("#m-title", "E2E Pharmacie bis");
    await page.click('dialog#modal button[type="submit"]');
    await expect(page).toHaveURL(/\/secteurs\/e2e-pharmacie-bis/);
    await expect(page.locator("#toast")).toContainText("1 document copié");
    await expect(page.locator(".domains .domain")).toHaveCount(1);
    const sectors = await (await request.get("/api/sectors")).json();
    const copy = sectors.find((x) => x.id === "e2e-pharmacie-bis");
    expect(copy).toMatchObject({ category: "sante", state: "actif" });
    expect(copy.documents[0].model).not.toBe(doc);
    // Archivé : le domaine passe dans « Domaines archivés ».
    await request.post(`/api/sectors/${sec}`, { data: { state: "archive" } });
    await page.goto("/domaines");
    await expect(page.locator("details#archivedSectors")).toContainText("E2E Pharmacie");
  });
});

test.describe("règles de validation et conditions (M08)", () => {
  const definition = {
    title: "E2E Règlement",
    fields: [
      { label: "Référence", type: "string", unique: true, minLength: 3, maxLength: 8 },
      { label: "Mode", type: "select", options: ["Espèces", "Chèque"] },
      { label: "Numéro de chèque", type: "string", condition: { field: "Mode", op: "egal", value: "Chèque", effect: "required" } },
      { label: "Remarque", type: "string", condition: { field: "Mode", op: "rempli", effect: "visible" } },
      { label: "Montant", type: "number", min: 1, max: 1000000 },
      { label: "Émis le", type: "date" },
      { label: "Encaissé le", type: "date" },
    ],
    checks: [{ left: "Encaissé le", op: ">=", right: "Émis le", message: "L'encaissement suit l'émission." }],
  };

  test("longueurs, bornes, champ conditionnel, unicité et cohérence", async ({ page, request }) => {
    const model = (await (await request.post("/api/domains", { data: definition })).json()).id;
    const a = `${dossier}-reg-a`, b = `${dossier}-reg-b`;
    await request.post("/api/dossiers", { data: { name: a, model } });
    const write = (id, label, value) => request.post(`/api/dossiers/${encodeURIComponent(id)}/field`, { data: { label, value } });
    await write(a, "Référence", "R-0001");
    expect((await (await request.post(`/api/dossiers/${encodeURIComponent(a)}/save`, { data: {} })).json()).saved).toBe(true);
    // Les règles arrivent au navigateur (maxlength, min, max).
    await page.goto(`/dossiers/${encodeURIComponent(a)}?level=expert&affichage=page`);
    await expect(page.locator('.cell[data-focus="Référence"] input')).toHaveAttribute("maxlength", "8");
    await expect(page.locator('.cell[data-focus="Montant"] input')).toHaveAttribute("min", "1");
    // « Remarque » n'apparaît qu'une fois le mode choisi.
    await expect(page.locator('.cell[data-focus="Remarque"]')).toBeHidden();
    await write(a, "Mode", "Chèque");
    await page.reload();
    await expect(page.locator('.cell[data-focus="Remarque"]')).toBeVisible();
    await expect(page.locator('.cell[data-focus="Numéro de chèque"] .cond-req')).toBeVisible();
    // Le serveur refuse : chèque sans numéro, référence déjà prise, dates incohérentes.
    await request.post("/api/dossiers", { data: { name: b, model } });
    await write(b, "Référence", "r-0001");
    await write(b, "Mode", "Chèque");
    await write(b, "Émis le", "2026-06-30");
    await write(b, "Encaissé le", "2026-06-01");
    const saved = await (await request.post(`/api/dossiers/${encodeURIComponent(b)}/save`, { data: {} })).json();
    expect(saved.saved).toBe(false);
    expect(saved.invalid).toEqual([
      { label: "Référence", message: `Cette valeur est déjà utilisée par le dossier « ${a} ».` },
      { label: "Numéro de chèque", message: "Obligatoire quand « Mode » vaut « Chèque »." },
      { label: "Encaissé le", message: "L'encaissement suit l'émission." },
    ]);
    // Une longueur refusée à la saisie.
    const short = await (await write(b, "Référence", "R1")).json();
    expect(short.error).toContain("Au moins 3 caractères");
  });

  test("l'éditeur règle les bornes, la condition et un contrôle de cohérence", async ({ page, request }) => {
    await page.goto("/nouveau-domaine");
    await page.fill("#edTitle", "E2E Congé");
    await page.fill("#ed-label-0", "Début");
    await page.selectOption("#ed-type-0", "date");
    await page.click("#edAdd");
    await page.fill("#ed-label-1", "Fin");
    await page.selectOption("#ed-type-1", "date");
    await page.click("#edAdd");
    await page.fill("#ed-label-2", "Motif");
    await page.locator("summary", { hasText: /^Règles/ }).nth(2).click();
    await page.fill('[data-k="rule:maxLength"][data-i="2"]', "40");
    await page.selectOption('[data-k="cond:effect"][data-i="2"]', "required");
    await page.selectOption('[data-k="cond:field"][data-i="2"]', "Fin");
    await page.click("#edAddCheck");
    await page.selectOption('[data-k="chk:left"]', "Fin");
    await page.selectOption('[data-k="chk:op"]', ">=");
    await page.selectOption('[data-k="chk:right"]', "Début");
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\/e2e-conge/);
    await expect(page).not.toHaveURL(/\/modifier/);
    const def = await (await request.get("/api/models/e2e-conge/definition")).json();
    const motif = def.fields.find((f) => f.label === "Motif");
    expect(motif).toMatchObject({ maxLength: 40, condition: { field: "Fin", op: "rempli", effect: "required" } });
    expect(def.checks).toEqual([expect.objectContaining({ left: "Fin", op: ">=", right: "Début" })]);
    // EX-04-03 : renommer un champ cité par une condition et un contrôle ne les casse pas.
    await page.goto("/domaines/e2e-conge/modifier");
    await page.fill("#ed-label-1", "Fin du congé");
    await page.locator("#ed-label-1").press("Tab");
    await expect(page.locator('[data-k="cond:field"][data-i="2"]')).toHaveValue("Fin du congé");
    await expect(page.locator('[data-k="chk:left"]')).toHaveValue("Fin du congé");
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\/e2e-conge/);
    await expect(page).not.toHaveURL(/\/modifier/);
    const renamed = await (await request.get("/api/models/e2e-conge/definition")).json();
    expect(renamed.fields.map((f) => f.key)).toEqual(def.fields.map((f) => f.key));
    expect(renamed.fields.find((f) => f.label === "Motif").condition).toMatchObject({ field: "Fin du congé", effect: "required" });
    expect(renamed.checks).toEqual([expect.objectContaining({ left: "Fin du congé", op: ">=", right: "Début" })]);
  });
});

test.describe("modèle d'impression distinct du formulaire (M12)", () => {
  test("titre imprimé, champs exclus ou vides, signatures et pied de page", async ({ page, request }) => {
    const sec = (await (await request.post("/api/sectors", { data: { title: "E2E Quincaillerie" } })).json()).id;
    const doc = (await (await request.post(`/api/sectors/${sec}/documents`, { data: { template: "facture", title: "E2E Facture quincaillerie" } })).json()).id;
    await request.post(`/api/sectors/${sec}/letterhead`, { data: { name: "Quincaillerie Rasoa" } });
    const def = await (await request.get(`/api/models/${doc}/definition`)).json();
    const first = def.fields[0].label;
    const name = `${dossier}-quinc`;
    await request.post("/api/dossiers", { data: { name, model: doc } });
    await page.goto(`/domaines/${doc}/en-tete`);
    await expect(page.locator("#lhLayoutBox")).toBeVisible();
    await page.fill("#lhPrintTitle", "Facture");
    await page.fill("#lhFooter", "NIF 1234567890 – STAT 12345 11 2020 0 00012");
    await page.fill("#lhSignatures", "Le client\nLe vendeur");
    await page.locator(`[data-print="${first}"]`).uncheck();
    await page.check("#lhHideEmpty");
    await expect(page.locator("#lhPreview h1")).toHaveText("Facture");
    await expect(page.locator("#lhPreview .lh-foot-prev")).toContainText("NIF 1234567890");
    await page.click("#lhSave");
    await expect(page.locator("#toast")).toContainText("En-tête enregistré");
    const saved = await (await request.get(`/api/models/${doc}/letterhead?resolved=1`)).json();
    expect(saved).toMatchObject({ name: "Quincaillerie Rasoa", printTitle: "Facture", hideEmpty: true, excluded: [first], signatures: ["Le client", "Le vendeur"] });
    await page.goto(`/dossiers/${encodeURIComponent(name)}/a4?level=expert`);
    await expect(page.locator(".sheet .doc-title")).toHaveText("Facture");
    await expect(page.locator(".sheet .sheet-foot")).toContainText("NIF 1234567890");
    await expect(page.locator(".sheet .sign .sl")).toHaveText(["Fait à", "Le", "Le client", "Le vendeur"]);
    await expect(page.locator(".sheet .fields .fld", { hasText: first })).toHaveCount(0);
    // Le formulaire vierge imprime tous les champs non exclus, même vides.
    await page.goto(`/dossiers/${encodeURIComponent(name)}/a4?level=expert&vierge=1`);
    await expect(page.locator(".sheet .doc-title")).toHaveText("Facture");
    // Le domaine n'a que l'identité : pas de mise en page.
    await page.goto(`/secteurs/${sec}/en-tete`);
    await expect(page.locator("#lhLayoutBox")).toBeHidden();
    await expect(page.locator("#lhFooter")).toBeVisible();
    const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
    expect(result.violations.map((v) => v.id)).toEqual([]);
  });
});

test.describe("taux de taxe réglables (M08)", () => {
  test.afterEach(async ({ request }) => {
    // Les autres tests attendent le réglage par défaut.
    await request.post("/api/settings", { data: { taxes: [{ name: "TVA", rate: 20 }] } });
  });

  test("la TVA de la facture suit le taux réglé dans Paramètres", async ({ page, request }) => {
    const sec = (await (await request.post("/api/sectors", { data: { title: "E2E Épicerie" } })).json()).id;
    const doc = (await (await request.post(`/api/sectors/${sec}/documents`, { data: { template: "facture", title: "E2E Facture épicerie" } })).json()).id;
    const def = await (await request.get(`/api/models/${doc}/definition`)).json();
    expect(def.fields.find((f) => f.label === "TVA").formula).toBe("arrondi([Total HT] * {TVA}; 0)");
    const name = `${dossier}-epicerie`;
    await request.post("/api/dossiers", { data: { name, model: doc } });
    const lines = async () => (await (await request.post(`/api/dossiers/${encodeURIComponent(name)}/field`, {
      data: { label: "Articles", value: [{ "Désignation": "Sac de riz", "Quantité": 2, "Prix unitaire": 50000 }] } })).json()).updates;
    expect((await lines()).TVA).toBe(20000);
    await page.goto("/parametres");
    await expect(page.locator("#taxName-0")).toHaveValue("TVA");
    await page.fill("#taxRate-0", "10,5");
    await page.click("#addTax");
    await page.fill("#taxName-1", "IR");
    await page.fill("#taxRate-1", "2");
    await page.click('#taxesForm button[type="submit"]');
    await expect(page.locator("#toast")).toContainText("Taux enregistrés");
    const settings = await (await request.get("/api/settings")).json();
    expect(settings.taxes).toEqual([{ name: "TVA", rate: 10.5 }, { name: "IR", rate: 2 }]);
    expect((await lines()).TVA).toBe(10500);
    // Un taux invalide est refusé en français, sur place.
    await page.fill("#taxRate-1", "150");
    await page.click('#taxesForm button[type="submit"]');
    await expect(page.locator("#taxesErr")).toHaveText("Le taux « IR » doit être un pourcentage entre 0 et 100.");
    await page.click('[data-droptax="1"]');
    await expect(page.locator("#taxRows .tax-row")).toHaveCount(1);
    const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
    expect(result.violations.map((v) => v.id)).toEqual([]);
  });
});

test.describe("organisations : espaces de travail isolés (M01)", () => {
  test("créer une organisation, s'y connecter, n'y voir que ses données, la suspendre", async ({ page, request, browser, playwright }) => {
    const tag = `${test.info().project.name}-${process.pid}-${++counter}`;
    const name = `E2E Coopérative ${tag}`;
    const login = `e2e-org-${tag}`;
    await page.goto("/organisations");
    await expect(page.locator("#organisationsView h1")).toHaveText("Organisations");
    await expect(page.locator(".org-card").first()).toContainText("Plateforme");
    await page.click("#newOrganisation");
    await page.fill("#m-name", name);
    await page.selectOption("#m-currency", "EUR");
    await page.fill("#m-login", login);
    await page.fill("#m-adminName", "Responsable coopérative");
    await page.fill("#m-password", "Mot-de-passe-initial-1");
    await page.click('dialog#modal button[type="submit"]');
    await expect(page.locator("dialog#modal h2")).toHaveText("Organisation créée");
    await page.click('dialog#modal button[type="submit"]');
    const card = page.locator(".org-card", { hasText: name });
    await expect(card).toContainText(`Responsable coopérative (${login})`);
    await expect(card).toContainText("1 compte");
    const orgs = await (await request.get("/api/organisations")).json();
    const org = orgs.organisations.find((o) => o.name === name);
    expect(org).toMatchObject({ state: "actif", platform: false, dossiers: 0 });
    // L'administrateur de l'organisation : ses données à lui, rien de la plateforme.
    const acct = { login, password: "Mot-de-passe-initial-1" };
    const { api, context, page: orgPage } = await signedIn(playwright, browser, acct);
    try {
      expect(await (await api.get("/api/dossiers")).json()).toEqual([]);
      expect(await (await api.get("/api/sectors")).json()).toEqual([]);
      const settings = await (await api.get("/api/settings")).json();
      expect(settings).toMatchObject({ organisation: name, currency: "EUR" });
      expect((await api.get("/api/organisations")).status()).toBe(403);
      const users = await (await api.get("/api/users")).json();
      expect(users.users.map((u) => u.login)).toEqual([login]);
      // Un dossier de l'organisation n'apparaît pas pour la plateforme.
      const created = await (await api.post("/api/dossiers", { data: { name: `${dossier}-org` } })).json();
      expect(created.error).toBeUndefined();
      expect((await (await request.get("/api/dossiers")).json()).map((d) => d.id)).not.toContain(`${dossier}-org`);
      await orgPage.goto("/domaines");
      await expect(orgPage.locator("#orgName")).toHaveText(name);
      await expect(orgPage.locator("#menuOrganisations")).toBeHidden();
      // Suspendue : ses comptes sont refusés.
      await page.locator(".org-card", { hasText: name }).locator("[data-orgstate]").click();
      await page.click('dialog#modal button[type="submit"]');
      await expect(page.locator("#toast")).toContainText("Organisation suspendue");
      await expect(page.locator(".org-card", { hasText: name })).toContainText("Suspendue");
      expect((await api.get("/api/dossiers")).status()).toBe(401);
      const again = await api.post("/api/session", { data: { login, password: acct.password } });
      expect(again.status()).toBe(403);
      expect((await again.json()).error).toContain("est suspendue");
      const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
      expect(result.violations.map((v) => v.id)).toEqual([]);
    } finally {
      await context.close();
      await api.dispose();
    }
  });
});

test.describe("relations entre documents : lien dynamique, plusieurs fiches, recherche (M07)", () => {
  const post = (request, id, label, value) => request.post(`/api/dossiers/${encodeURIComponent(id)}/field`, { data: { label, value } });

  test("une consultation suit le patient ; une facture garde la copie historique", async ({ page, request }) => {
    const patient = (await (await request.post("/api/domains", { data: { title: "E2E Patient M07", fields: [
      { label: "Nom", type: "string" }, { label: "Téléphone", type: "string" }] } })).json()).id;
    const consult = await (await request.post("/api/domains", { data: { title: "E2E Consultation M07", fields: [
      { label: "Patient", type: "reference", reference: patient, display: ["Nom"], link: "dynamique", copies: [{ from: "Téléphone", to: "Téléphone" }] },
      { label: "Téléphone", type: "string" }] } })).json();
    expect(consult.error, "consultation").toBeUndefined();
    const p = `${dossier}-m07-patient`, c = `${dossier}-m07-consult`;
    await request.post("/api/dossiers", { data: { name: p, model: patient } });
    await post(request, p, "Nom", "Rabe");
    await post(request, p, "Téléphone", "034 11 111 11");
    await request.post(`/api/dossiers/${encodeURIComponent(p)}/save`);
    await request.post("/api/dossiers", { data: { name: c, model: consult.id } });
    await page.goto(`/dossiers/${encodeURIComponent(c)}?level=expert&affichage=page`);
    const note = page.locator('.cell[data-focus="Patient"] .reflink');
    await expect(note).toContainText("suivent ses changements");
    await page.locator('.cell[data-focus="Patient"] select').selectOption({ label: "Rabe" });
    // Repris de la fiche : en lecture seule, avec la raison.
    const phone = page.locator('.cell[data-focus="Téléphone"] input');
    await expect(phone).toHaveValue("034 11 111 11");
    await expect(phone).toHaveAttribute("readonly", "");
    await expect(page.locator('.cell[data-focus="Téléphone"] .lockinfo')).toHaveText("Suit la fiche choisie dans « Patient » : il se modifie sur elle.");
    expect((await (await post(request, c, "Téléphone", "autre")).json()).error).toBe("Ce champ suit la fiche citée par « Patient » : il se modifie sur elle.");
    // Le patient change de numéro : la consultation le voit à sa prochaine ouverture.
    await post(request, p, "Téléphone", "034 22 222 22");
    await page.reload();
    await expect(phone).toHaveValue("034 22 222 22");
    const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
    expect(result.violations.map((v) => v.id)).toEqual([]);
  });

  test("une commande cite plusieurs produits, cherchés par leur nom", async ({ page, request }) => {
    const produit = (await (await request.post("/api/domains", { data: { title: "E2E Produit M07", fields: [{ label: "Nom", type: "string" }] } })).json()).id;
    const commande = (await (await request.post("/api/domains", { data: { title: "E2E Commande M07", fields: [
      { label: "Produits", type: "reference", reference: produit, display: ["Nom"], multiple: true }] } })).json()).id;
    const names = ["Clou", "Vis", "Écrou", "Rondelle", "Boulon", "Cheville", "Tige"];
    for (const [k, name] of names.entries()) {
      const id = `${dossier}-m07-pr${k}`;
      await request.post("/api/dossiers", { data: { name: id, model: produit } });
      await post(request, id, "Nom", name);
    }
    const cmd = `${dossier}-m07-cmd`;
    await request.post("/api/dossiers", { data: { name: cmd, model: commande } });
    await page.goto(`/dossiers/${encodeURIComponent(cmd)}?level=expert&affichage=page`);
    const cell = page.locator('.cell[data-focus="Produits"]');
    await expect(cell.locator('[role="group"]')).toHaveAccessibleName("Produits");
    await expect(cell.locator('input[type="checkbox"]')).toHaveCount(7);
    // Plus de six fiches : une case de recherche.
    const search = cell.locator('input[type="search"]');
    await search.fill("clo");
    await expect(cell.locator("li:visible")).toHaveText(["Clou"]);
    await cell.getByLabel("Clou").check();
    await expect(cell.locator(".reflink")).toContainText("1 fiche de « E2E Produit M07 » : Clou");
    await cell.locator('input[type="search"]').fill("");
    await cell.getByLabel("Vis").check();
    await expect(cell.locator(".reflink")).toContainText("2 fiches de « E2E Produit M07 » : Clou, Vis");
    // Rechargée, la commande garde ses produits ; l'aperçu A4 les nomme.
    await page.reload();
    await expect(cell.getByLabel("Clou")).toBeChecked();
    await expect(cell.getByLabel("Vis")).toBeChecked();
    await expect(cell.getByLabel("Tige")).not.toBeChecked();
    const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
    expect(result.violations.map((v) => v.id)).toEqual([]);
    await page.goto(`/dossiers/${encodeURIComponent(cmd)}/a4?level=expert`);
    await expect(page.locator(".sheet .fld", { hasText: "Produits" }).locator("dd")).toHaveText("Clou, Vis");
    // Chaque produit sait qu'une commande le cite.
    await page.goto(`/dossiers/${encodeURIComponent(`${dossier}-m07-pr0`)}?level=expert&affichage=page`);
    await expect(page.locator("#backlinks")).toContainText(`Lié à : ${cmd} (E2E Commande M07)`);
  });

  test("dans l'éditeur : une ou plusieurs fiches, copie ou lien dynamique", async ({ page, request }) => {
    const patient = (await (await request.post("/api/domains", { data: { title: "E2E Patient éditeur M07", fields: [
      { label: "Nom", type: "string" }, { label: "Téléphone", type: "string" }] } })).json()).id;
    await page.goto("/nouveau-domaine");
    await page.fill("#edTitle", "E2E Suivi M07");
    await page.fill("#ed-label-0", "Patient suivi");
    await page.click("#edAdd");
    await page.fill("#ed-label-1", "Tél. du patient");
    await page.selectOption("#ed-type-0", "reference");
    await page.selectOption("#ed-ref-0", patient);
    await page.getByLabel("Lien dynamique : suivent la fiche, en lecture seule ici").check();
    await page.click('[data-addcopy="0"]');
    await page.selectOption("#ed-cpfrom-0-0", "Téléphone");
    await page.selectOption("#ed-cpto-0-0", "Tél. du patient");
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\//);
    await expect(page).not.toHaveURL(/\/modifier/);
    const id = decodeURIComponent(new URL(page.url()).pathname.split("/")[2]);
    let def = await (await request.get(`/api/models/${encodeURIComponent(id)}/definition`)).json();
    expect(def.fields[0]).toMatchObject({ type: "reference", link: "dynamique", multiple: false, copies: [{ from: "Téléphone", to: "Tél. du patient" }] });
    // Plusieurs fiches : les recopies disparaissent.
    await page.goto(`/domaines/${encodeURIComponent(id)}/modifier`);
    await page.getByLabel("Plusieurs fiches (une commande cite ses produits)").check();
    await expect(page.locator('[data-addcopy="0"]')).toHaveCount(0);
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\//);
    await expect(page).not.toHaveURL(/\/modifier/);
    def = await (await request.get(`/api/models/${encodeURIComponent(id)}/definition`)).json();
    expect(def.fields[0]).toMatchObject({ multiple: true, copies: [] });
  });
});

test.describe("bibliothèque de modèles : prédéfinis, personnalisés, partagés (M05)", () => {
  test.afterEach(async ({ request }) => {
    const list = await (await request.get("/api/templates")).json();
    for (const t of list.filter((x) => x.canDelete && x.title.startsWith("E2E "))) {
      await request.delete(`/api/templates/${encodeURIComponent(t.template)}`);
    }
  });

  test("les modèles du cahier des charges, par catégorie", async ({ page, request }) => {
    const list = await (await request.get("/api/templates")).json();
    expect(list.map((t) => t.template)).toEqual(expect.arrayContaining(["vierge", "facture", "devis", "bon-de-commande", "recu", "fiche-client",
      "fiche-patient", "fiche-inscription", "fiche-etudiant", "fiche-employe", "demande-de-conge", "fiche-stock", "rapport", "proces-verbal",
      "demande-administrative", "suivi-de-projet"]));
    expect(list.find((t) => t.template === "vierge").kind).toBe("vierge");
    const sec = (await (await request.post("/api/sectors", { data: { title: "E2E Bibliothèque" } })).json()).id;
    await page.goto(`/secteurs/${sec}/ajouter`);
    await expect(page.locator("[data-template]")).toHaveCount(list.length);
    await page.selectOption("#tplCategory", "Ressources humaines");
    const rh = list.filter((t) => t.category === "Ressources humaines");
    await expect(page.locator("[data-template]")).toHaveCount(rh.length);
    await expect(page.locator('[data-template="fiche-employe"]')).toBeVisible();
    const result = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa"]).analyze();
    expect(result.violations.map((v) => v.id)).toEqual([]);
  });

  test("enregistrer un document comme modèle partagé, l'utiliser, le retirer", async ({ page, request }) => {
    const source = (await (await request.post("/api/domains", { data: { title: "E2E Fiche source M05", fields: [
      { label: "Nom", type: "string", default: "Rakoto" }, { label: "Âge", type: "number", min: 0 }] } })).json()).id;
    await page.goto(`/domaines/${encodeURIComponent(source)}`);
    await domainAction(page, "#saveTemplate");
    await page.fill("#m-title", "E2E Modèle maison");
    await page.fill("#m-category", "E2E Catégorie");
    await page.selectOption("#m-shared", "oui");
    await page.click('dialog#modal button[type="submit"]');
    await expect(page.locator("#toast")).toContainText("Modèle « E2E Modèle maison » ajouté à la bibliothèque, partagé avec toutes les organisations.");
    const sec = (await (await request.post("/api/sectors", { data: { title: "E2E Bibliothèque 2" } })).json()).id;
    await page.goto(`/secteurs/${sec}/ajouter`);
    await expect(page.getByRole("heading", { name: "Modèles partagés" })).toBeVisible();
    await page.selectOption("#tplCategory", "E2E Catégorie");
    const card = page.locator(".domain.tpl", { hasText: "E2E Modèle maison" });
    await expect(page.locator("[data-template]")).toHaveCount(1);
    await expect(card).toContainText("2 champs");
    await expect(card).toContainText("partagé par");
    await card.locator("[data-template]").click();
    await page.fill("#m-title", "E2E Fiche depuis modèle");
    await page.click('dialog#modal button[type="submit"]');
    await expect(page).toHaveURL(/\/domaines\/e2e-fiche-depuis-modele/);
    // Le modèle a gardé les règles, pas la valeur saisie à la main.
    const def = await (await request.get("/api/models/e2e-fiche-depuis-modele/definition")).json();
    expect(def.fields.map((f) => [f.label, f.default, f.min])).toEqual([["Nom", null, null], ["Âge", null, 0]]);
    // Retirer le modèle de la bibliothèque : le document créé reste.
    await page.goto(`/secteurs/${sec}/ajouter`);
    await page.locator(".domain.tpl", { hasText: "E2E Modèle maison" }).locator("[data-droptemplate]").click();
    await page.click('dialog#modal button[type="submit"]');
    await expect(page.locator("#toast")).toContainText("Modèle « E2E Modèle maison » retiré.");
    await expect(page.locator(".domain.tpl", { hasText: "E2E Modèle maison" })).toHaveCount(0);
    expect((await request.get("/api/models/e2e-fiche-depuis-modele/definition")).ok()).toBeTruthy();
  });
});

test.describe("studio : palette, glisser-déposer, sections, aperçu (M04)", () => {
  const drop = async (page, source, target) => {
    // Lâché sur le haut de la cible : le champ se place avant elle.
    const dt = await page.evaluateHandle(() => new DataTransfer());
    await page.locator(target).scrollIntoViewIfNeeded();
    const box = await page.locator(target).boundingBox();
    const at = { dataTransfer: dt, clientX: box.x + 10, clientY: box.y + 2 };
    await page.locator(source).dispatchEvent("dragstart", { dataTransfer: dt });
    await page.locator(target).dispatchEvent("dragover", at);
    await page.locator(target).dispatchEvent("drop", at);
  };

  test("composer un document, ranger ses sections, garder les identifiants", async ({ page, request }) => {
    await page.goto("/nouveau-domaine");
    await page.fill("#edTitle", "E2E Studio");
    await page.fill("#ed-label-0", "Nom");
    await page.fill("#ed-section-0", "Identité");
    await page.fill("#ed-desc-0", "Tel qu'écrit sur la pièce d'identité.");
    // Un clic sur la palette ajoute à la fin ; le champ suit la section du précédent.
    await page.click('[data-palette="integer"]');
    await expect(page.locator("#ed-type-1")).toHaveValue("integer");
    await expect(page.locator("#ed-section-1")).toHaveValue("Identité");
    await page.fill("#ed-label-1", "Âge");
    await page.click('[data-palette="multiselect"]');
    await page.fill("#ed-label-2", "Langues");
    await page.fill("#ed-section-2", "Profil");
    await page.fill("#ed-options-2", "Français\nAnglais\nMalagasy");
    await page.click('[data-palette="datetime"]');
    await page.fill("#ed-label-3", "Rendez-vous");
    await page.selectOption("#ed-width-3", "large");
    // Glisser « Courriel » de la palette au-dessus du premier champ.
    await drop(page, '[data-palette="email"]', '[data-card="0"]');
    await expect(page.locator("#ed-type-0")).toHaveValue("email");
    await page.fill("#ed-label-0", "Courriel");
    await page.uncheck("#ed-active-0");
    // Glisser le dernier champ (sa poignée) au-dessus du deuxième.
    await drop(page, '[data-grip="4"]', '[data-card="1"]');
    await expect(page.locator("#ed-label-1")).toHaveValue("Rendez-vous");
    await expect(page.locator("#ed-section-0")).toHaveValue("");
    // Les sections, dans l'ordre de leur premier champ : renommer, descendre, remonter, masquer.
    await expect(page.locator("#edSectionList .ed-sec")).toHaveCount(2);
    await expect(page.locator("#ed-secname-0")).toHaveValue("Profil");
    await page.fill("#ed-secname-0", "Préférences");
    await expect(page.locator("#ed-section-1")).toHaveValue("Préférences");
    await expect(page.locator("#ed-section-4")).toHaveValue("Préférences");
    await page.locator("#ed-secname-0").dispatchEvent("change");
    await page.click('[data-secmove="1"][data-sec="0"]');
    await expect(page.locator("#ed-secname-0")).toHaveValue("Identité");
    await expect(page.locator("#ed-label-1")).toHaveValue("Nom");
    await page.click('[data-secmove="-1"][data-sec="1"]');
    await expect(page.locator("#ed-secname-0")).toHaveValue("Préférences");
    await expect(page.locator("#ed-label-1")).toHaveValue("Rendez-vous");
    await page.locator('[data-sechide="Identité"]').check();
    // L'aperçu suit : ni la section masquée, ni le champ inactif.
    const preview = page.locator("#edPreview");
    await expect(preview.locator("h3")).toHaveText(["Préférences"]);
    await expect(preview).toContainText("Français · Anglais · Malagasy");
    await expect(preview).not.toContainText("Âge");
    await expect(preview).not.toContainText("Courriel");
    const result = await new AxeBuilder({ page }).withTags(AXE).analyze();
    expect(result.violations.map((v) => v.id)).toEqual([]);
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\/e2e-studio/);
    await expect(page).not.toHaveURL(/\/modifier/);
    let def = await (await request.get("/api/models/e2e-studio/definition")).json();
    expect(def.fields.map((f) => [f.label, f.type, f.section, f.active])).toEqual([
      ["Courriel", "email", null, false],
      ["Rendez-vous", "datetime", "Préférences", true],
      ["Langues", "multiselect", "Préférences", true],
      ["Nom", "string", "Identité", true],
      ["Âge", "integer", "Identité", true]]);
    expect(def.hiddenSections).toEqual(["Identité"]);
    expect(def.fields[1].width).toBe("large");
    expect(def.fields[3].description).toBe("Tel qu'écrit sur la pièce d'identité.");
    // EX-04-03 : un identifiant technique aléatoire par champ, qui ne dépend pas du libellé.
    const keys = def.fields.map((f) => f.key);
    expect(new Set(keys).size).toBe(5);
    for (const key of keys) expect(key).toMatch(/^[0-9a-f-]{32,}$/i);
    // Renommer un champ ne change pas son identifiant technique.
    await page.goto("/domaines/e2e-studio/modifier");
    await expect(page.locator("#ed-key-2")).toHaveText(keys[2]);
    await page.fill("#ed-label-2", "Langues parlées");
    await page.click("#editorSave");
    // On part de /domaines/e2e-studio/modifier : attendre l'enregistrement lui-même.
    await expect(page).not.toHaveURL(/\/modifier/);
    await expect.poll(async () => (await (await request.get("/api/models/e2e-studio/definition")).json()).fields[2].label).toBe("Langues parlées");
    def = await (await request.get("/api/models/e2e-studio/definition")).json();
    expect(def.fields.map((f) => f.key)).toEqual(keys);
    expect(def.fields[2]).toMatchObject({ label: "Langues parlées", key: keys[2] });
    // Le dossier : cases à cocher, date et heure ; rien de la section masquée ni du champ inactif.
    const name = `${dossier}-studio`;
    await request.post("/api/dossiers", { data: { name, model: "e2e-studio" } });
    await page.goto(`/dossiers/${encodeURIComponent(name)}?level=expert&affichage=page`);
    await expect(page.locator('.cell[data-focus="Langues parlées"] input[type="checkbox"]')).toHaveCount(3);
    await expect(page.locator('.cell[data-focus="Rendez-vous"] input[type="datetime-local"]')).toBeVisible();
    await expect(page.locator('.cell[data-focus="Rendez-vous"]')).toHaveClass(/wide/);
    await expect(page.locator('.cell[data-focus="Nom"]')).toBeHidden();
    await expect(page.locator('.cell[data-focus="Courriel"]')).toBeHidden();
    await page.locator('[data-multisel="Langues parlées"][value="Anglais"]').check();
    await page.locator('[data-multisel="Langues parlées"][value="Malagasy"]').check();
    await expect.poll(async () => {
      const form = await (await request.get(`/api/dossiers/${encodeURIComponent(name)}/form?level=expert`)).json();
      return form.fields.find((f) => f.label === "Langues parlées").value;
    }).toEqual(["Anglais", "Malagasy"]);
    // Un nombre entier refuse une décimale.
    const bad = await (await request.post(`/api/dossiers/${encodeURIComponent(name)}/field`, { data: { label: "Âge", value: 12.5 } })).json();
    expect(bad.error).toBeTruthy();
  });
});

test.describe("assistant : proposer, vérifier, approuver (M15)", () => {
  test("une proposition remplit le studio et ne s'enregistre qu'approuvée", async ({ page, request }) => {
    await page.goto("/nouveau-domaine");
    await page.fill("#edAssistText", "E2E Inscription au club : nom, prénom, téléphone, langues parlées, date de début et date de fin.");
    await page.click("#edAssistGo");
    await expect(page.locator("#edAssistOut")).toContainText("Proposition de l’assistant");
    await expect(page.locator("#edTitle")).toHaveValue("E2E Inscription au club");
    await expect(page.locator("#ed-label-0")).toHaveValue("Prénom");
    await expect(page.locator("#edAssistOut .ed-notes li").first()).toContainText("vous avez écrit");
    await expect(page.locator("#edPreview")).toContainText("Langues");
    const result = await new AxeBuilder({ page }).withTags(AXE).analyze();
    expect(result.violations.map((v) => v.id)).toEqual([]);
    // Sans approbation, rien n'est enregistré.
    await page.click("#editorSave");
    await expect(page.locator("#editorErrors")).toContainText("Je l’approuve");
    const models = await (await request.get("/api/models")).json();
    expect(models.some((m) => m.title === "E2E Inscription au club")).toBe(false);
    // La personne corrige, vérifie, approuve.
    await page.fill("#ed-label-1", "Nom de famille");
    await page.click("#edReview");
    await expect(page.locator("#edAssistOut")).toContainText(/Aucune incohérence relevée|Points à vérifier/);
    await page.check("#edApprove");
    await page.click("#editorSave");
    await expect(page).toHaveURL(/\/domaines\/e2e-inscription-au-club/);
    await expect(page).not.toHaveURL(/\/modifier/);
    const def = await (await request.get("/api/models/e2e-inscription-au-club/definition")).json();
    expect(def.fields.map((f) => f.label)).toEqual(["Prénom", "Nom de famille", "Téléphone", "Date de début", "Date de fin", "Langues"]);
    expect(def.checks).toEqual([expect.objectContaining({ left: "Date de fin", op: ">=", right: "Date de début" })]);
    // L'API refuse aussi une proposition non approuvée.
    const refused = await (await request.post("/api/domains", { data: { title: "E2E Non approuvé", fields: [{ label: "Nom", type: "string" }], assisted: true } })).json();
    expect(refused.error).toContain("approuvée par une personne");
  });

  test("l'assistant relève les incohérences d'un document", async ({ request }) => {
    const r = await (await request.post("/api/assistant/review", { data: { title: "E2E Vérif", fields: [
      { label: "Mode", type: "select", options: ["Espèces"] }, { label: "Montant", type: "money", required: true }] } })).json();
    expect(r.warnings).toEqual(expect.arrayContaining(["« Mode » ne propose qu'un seul choix.",
      "« Montant » accepte un montant négatif : donnez-lui un minimum de 0 si ce n'est pas voulu."]));
  });
});

test.describe("portail d'accueil : blocs, aperçu par rôle, publication", () => {
  // L'accueil par défaut, remis après chaque test.
  test.afterEach(async ({ request }) => {
    await request.post("/api/portal/draft", { data: {} });
    await request.post("/api/portal/publish", { data: {} });
  });

  test("l'administrateur compose l'accueil, le prévisualise puis le publie", async ({ page, request }) => {
    const project = test.info().project.name;
    const soon = new Date(Date.now() + 6 * 86400000).toISOString().slice(0, 10);
    await page.goto("/espace");
    await expect(page.locator("#portalTitle")).toContainText("Bonjour");
    await expect(page.locator('[data-block="welcome"]')).toContainText("Bienvenue sur votre espace de travail");
    await expect(page.locator("#navHome")).toHaveAttribute("aria-current", "page");
    await page.click("#editPortal");
    await expect(page).toHaveURL(/\/espace\/modifier$/);
    await expect(page.locator("#pe-btitle-0")).toHaveValue("Bienvenue");
    // Une annonce importante, un événement, les indicateurs réservés aux administrateurs.
    await page.fill("#pe-wtitle", `E2E Bienvenue ${project}`);
    await page.click('[data-peadd="announcements"]');
    await page.fill("#pe-announcements-0-title", "E2E Maintenance samedi");
    await page.selectOption("#pe-announcements-0-level", "important");
    await page.click('[data-peadd="events"]');
    await page.fill("#pe-events-0-title", "E2E Réunion du personnel");
    await page.fill("#pe-events-0-day", soon);
    await page.fill("#pe-events-0-time", "09:00");
    await page.fill("#pe-events-0-place", "Salle de conférence");
    // « Mes tâches » (rang 6) monte d’un cran.
    await page.click('[data-bmove="-1"][data-i="5"]');
    await expect(page.locator("#pe-btitle-4")).toHaveValue("Mes tâches");
    // L'aperçu, vu par un agent : pas d'indicateurs.
    await page.selectOption("#pePreviewRole", "agent");
    await page.click("#pePreviewGo");
    await expect(page.locator("#pePreview")).toContainText("E2E Maintenance samedi");
    await expect(page.locator('#pePreview [data-block="statistics"]')).toHaveCount(0);
    await page.selectOption("#pePreviewRole", "administrateur");
    await page.click("#pePreviewGo");
    await expect(page.locator('#pePreview [data-block="statistics"]')).toHaveCount(1);
    const result = await new AxeBuilder({ page }).withTags(AXE).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`)).toEqual([]);
    // Enregistré en brouillon : l'accueil de tous ne change pas encore.
    await page.click("#peSave");
    await expect(page.locator("#toast")).toContainText("Brouillon enregistré");
    expect(JSON.stringify(await (await request.get("/api/portal")).json())).not.toContain("E2E Maintenance samedi");
    await page.click("#pePublish");
    await expect(page.locator("#toast")).toContainText("Accueil publié");
    await page.goto("/espace");
    await expect(page.locator('[data-block="welcome"]')).toContainText(`E2E Bienvenue ${project}`);
    await expect(page.locator(".pannounce.important")).toContainText("E2E Maintenance samedi");
    await expect(page.locator('[data-block="events"]')).toContainText("E2E Réunion du personnel");
    await expect(page.locator('[data-block="events"]')).toContainText("09:00 · Salle de conférence");
    // Les raccourcis ont leur icône ; les blocs étroits se rangent en colonnes.
    await expect(page.locator("[data-quick] .qic svg").first()).toBeVisible();
    await expect(page.locator(".portal .pcols").first()).toBeVisible();
    const home = await new AxeBuilder({ page }).withTags(AXE).analyze();
    expect(home.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`)).toEqual([]);
    expect(await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth)).toBeLessThanOrEqual(0);
    // Une adresse dangereuse est refusée.
    const bad = await (await request.post("/api/portal/draft", { data: { links: [{ title: "Piège", url: "javascript:alert(1)" }] } })).json();
    expect(bad.error).toContain("commençant par / ou https://");
  });

  test("un agent voit l'accueil publié pour son rôle, sans pouvoir le modifier", async ({ request, playwright, browser }) => {
    await request.post("/api/portal/draft", { data: { announcements: [{ title: "E2E Pour tous", level: "info" }], quick: ["create", "users"] } });
    await request.post("/api/portal/publish", { data: {} });
    const acct = await account(request, "agent");
    const s = await signedIn(playwright, browser, acct);
    await s.page.goto("/espace");
    await expect(s.page.locator("#portalTitle")).toHaveText(`Bonjour, ${acct.name}`);
    await expect(s.page.locator(".pannounce")).toContainText("E2E Pour tous");
    await expect(s.page.locator('[data-block="statistics"]')).toHaveCount(0);
    await expect(s.page.locator("[data-quick]")).toHaveCount(1);
    await expect(s.page.locator('[data-quick="create"]')).toBeVisible();
    await expect(s.page.locator("#editPortal")).toHaveCount(0);
    expect((await s.api.get("/api/portal/draft")).status()).toBe(403);
    expect((await s.api.post("/api/portal/publish", { data: {} })).status()).toBe(403);
    await s.context.close();
  });
});

test.describe("page publique : visiteurs, demandes de compte, administration", () => {
  const PNG = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==", "base64");
  test.afterEach(async ({ request }) => {
    await request.post("/api/public-site/draft", { data: {} });
    await request.post("/api/public-site/publish", { data: {} });
  });

  test("un visiteur découvre la page sans compte et demande un compte, que l'administrateur accepte", async ({ page, browser, playwright }) => {
    const project = test.info().project.name;
    const email = `visiteur-${project}-${process.pid}@exemple.mg`;
    const login = `e2e-visiteur-${project}-${process.pid}`;
    const context = await freshContext(browser);
    const visitor = await context.newPage();
    await visitor.goto("/");
    await expect(visitor.locator('[data-block="hero"] h1')).toHaveText("Simplifiez la gestion de vos activités.");
    await expect(visitor.locator('[data-block="solutions"] .sp-card')).toHaveCount(4);
    // Sans image, le bandeau montre l'application en mouvement ; chaque
    // solution, sa mini-capture. Décoratives : cachées aux lecteurs d'écran.
    await expect(visitor.locator('[data-block="hero"] .sp-mock')).toHaveAttribute("aria-hidden", "true");
    await expect(visitor.locator('[data-block="hero"] .mk-rail')).toHaveCSS("animation-name", "mkroll");
    await expect(visitor.locator('[data-block="solutions"] .sp-shot[aria-hidden="true"]')).toHaveCount(4);
    await expect(visitor.locator('[data-block="solutions"] .sp-shot .ms-doc')).toHaveCount(1);
    await expect(visitor.locator('[data-block="solutions"] .sp-shot .ms-chart')).toHaveCount(1);
    await expect(visitor.locator("#navLogin")).toBeVisible();
    await expect(visitor.locator("#mainNav")).toBeHidden();
    await expect(visitor.locator("#userMenu")).toBeHidden();
    await expect(visitor.locator("#authView")).toBeHidden();
    let result = await new AxeBuilder({ page: visitor }).withTags(AXE).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), "page publique").toEqual([]);
    expect(await visitor.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth)).toBeLessThanOrEqual(0);
    // La langue de l'interface : anglais, puis retour au français.
    await visitor.selectOption("#lang", "en");
    await expect(visitor.locator('[data-block="hero"]').getByRole("link", { name: "Discover the platform" })).toBeVisible();
    await expect(visitor.locator("#navLogin")).toHaveText("Sign in");
    await expect(visitor.locator("html")).toHaveAttribute("lang", "en");
    await expect(visitor.locator('[data-block="solutions"] h2')).toHaveText("Our solutions");
    await expect(visitor.locator('[data-block="hero"] .mk-btn')).toHaveText("Submit");
    // Moins d'animations demandées : la capture reste figée sur son état final.
    await visitor.emulateMedia({ reducedMotion: "reduce" });
    await expect(visitor.locator('[data-block="hero"] .mk-rail')).toHaveCSS("animation-name", "none");
    await visitor.emulateMedia({ reducedMotion: "no-preference" });
    await visitor.selectOption("#lang", "fr");
    await expect(visitor.locator("#navLogin")).toHaveText("Se connecter");
    await expect(visitor.locator("html")).toHaveAttribute("lang", "fr");
    // Sans compte : la page publique oui, rien d'interne.
    const api = await playwright.request.newContext({ baseURL: BASE, storageState: NO_SESSION });
    expect((await api.get("/api/public")).status()).toBe(200);
    for (const path of ["/api/dossiers", "/api/models", "/api/portal", "/api/public-site/draft", "/api/requests", "/api/journal", "/api/users"]) {
      expect((await api.get(path)).status(), path).toBe(401);
    }
    expect((await api.post("/api/public-site/publish", { data: {} })).status()).toBe(401);
    // L'espace de travail demande de se connecter.
    await visitor.goto("/espace");
    await expect(visitor.locator("#authView h1")).toHaveText("Connexion");
    // Demander un compte.
    await visitor.goto("/");
    await visitor.locator('[data-block="hero"]').getByRole("link", { name: "Demander un compte" }).click();
    await expect(visitor).toHaveURL(/\/demande-de-compte$/);
    await visitor.click("#rqSubmit");
    await expect(visitor.locator("#rqError")).toHaveText("À remplir : Nom et prénom.");
    await expect(visitor.locator("#rqName")).toBeFocused();
    await visitor.fill("#rqName", "Rasoa Vola");
    await visitor.fill("#rqEmail", email);
    await visitor.fill("#rqOrg", "Clinique Ainga");
    await visitor.fill("#rqMessage", "Secrétaire médicale : je saisis les dossiers des patients.");
    await visitor.click("#rqSubmit");
    await expect(visitor.locator("#rqError")).toContainText("Cochez la case");
    await visitor.check("#rqConsent");
    await visitor.click("#rqSubmit");
    await expect(visitor.locator("#rqDone")).toContainText("Demande envoyée");
    result = await new AxeBuilder({ page: visitor }).withTags(AXE).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), "demande envoyée").toEqual([]);
    // Les pages du pied de page.
    await visitor.goto("/");
    await visitor.locator(".sp-foot").getByRole("link", { name: "Confidentialité" }).click();
    await expect(visitor.locator("#publicView h1")).toHaveText("Confidentialité");
    await visitor.goto("/contact");
    await expect(visitor.locator("#publicView h1")).toHaveText("Nous contacter");
    await expect(visitor.locator("#rqForm")).toHaveAttribute("data-kind", "contact");
    // L'administrateur de la plateforme la voit et l'accepte.
    await page.goto("/demandes");
    const card = page.locator("[data-request]", { hasText: email });
    await expect(card).toContainText("Demande de compte");
    await expect(card).toContainText("Clinique Ainga");
    result = await new AxeBuilder({ page }).withTags(AXE).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), "demandes").toEqual([]);
    await card.locator("input[id^=rq-login-]").fill(login);
    await card.locator("select[id^=rq-role-]").selectOption("lecteur");
    await card.locator("[data-rqaccept]").click();
    await expect(page.locator("#rqNotice")).toContainText(`Compte « ${login} » créé`);
    const temporary = (await page.locator("#rqNotice .rq-pw").textContent()).trim();
    await expect(page.locator("[data-request]", { hasText: email })).toContainText("Acceptée");
    // Le visiteur se connecte : il choisit d'abord son mot de passe.
    const session = await (await api.post("/api/session", { data: { login, password: temporary } })).json();
    expect(session.user).toMatchObject({ login, role: "lecteur", mustChange: true });
    await api.dispose();
    await context.close();
  });

  test("l'administrateur modifie la page publique, la prévisualise puis la publie", async ({ page, request, browser, playwright }) => {
    const project = test.info().project.name;
    await page.goto("/");
    await page.click("#editSite");
    await expect(page).toHaveURL(/\/site\/modifier$/);
    await page.fill("#sp-hero-title", `E2E Bienvenue ${project}`);
    // Une actualité existe par défaut : la nouvelle vient après.
    const n = await page.locator('[data-skind="news"][data-f="kind"]').count();
    await page.click('[data-spadd="news"]');
    await expect(page.locator(`#sp-news-${n}-kind`)).toBeFocused();
    await page.selectOption(`#sp-news-${n}-kind`, "annonce");
    await page.fill(`#sp-news-${n}-title`, "E2E Annonce publique");
    await page.fill(`#sp-news-${n}-link`, "https://exemple.org/video");
    await page.setInputFiles(`#sp-news-${n}-image`, { name: "photo.png", mimeType: "image/png", buffer: PNG });
    await expect(page.locator(".sp-thumb-img")).toBeVisible();
    // « Nos secteurs » (5e rubrique) masqués.
    await page.uncheck("#sp-active-4");
    await page.click("#spPreviewGo");
    await expect(page.locator("#spPreview")).toContainText("E2E Annonce publique");
    await expect(page.locator('#spPreview [data-block="sectors"]')).toHaveCount(0);
    let result = await new AxeBuilder({ page }).withTags(AXE).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), "éditeur").toEqual([]);
    await page.click("#spSave");
    await expect(page.locator("#toast")).toContainText("Brouillon enregistré");
    const api = await playwright.request.newContext({ baseURL: BASE, storageState: NO_SESSION });
    expect(JSON.stringify(await (await api.get("/api/public")).json())).not.toContain("E2E Annonce publique");
    await page.click("#spPublish");
    await expect(page.locator("#toast")).toContainText("Page publique publiée");
    // Un visiteur la voit.
    const context = await freshContext(browser);
    const visitor = await context.newPage();
    await visitor.goto("/");
    await expect(visitor.locator('[data-block="hero"] h1')).toHaveText(`E2E Bienvenue ${project}`);
    await expect(visitor.locator(".sp-annonce")).toContainText("E2E Annonce publique");
    await expect(visitor.locator('[data-block="sectors"]')).toHaveCount(0);
    // L'image arrive après le texte : on attend son chargement, puis on vérifie qu'elle s'affiche.
    await expect.poll(() => visitor.locator(".sp-annonce img").evaluate((img) => img.complete && img.naturalWidth)).toBe(1);
    await expect(visitor.locator(".sp-annonce a[target=_blank]")).toHaveAttribute("rel", "noopener");
    result = await new AxeBuilder({ page: visitor }).withTags(AXE).analyze();
    expect(result.violations.map((v) => `${v.id}: ${v.nodes.map((n) => n.target).join(" ")}`), "page publiée").toEqual([]);
    await context.close();
    // Une adresse dangereuse, un fichier qui n'est pas une image : refusés.
    expect((await (await request.post("/api/public-site/draft", { data: { news: [{ title: "Piège", link: "javascript:alert(1)" }] } })).json()).error).toContain("commençant par / ou https://");
    expect((await (await request.post("/api/public-site/images", { data: { data: "data:image/png;base64," + Buffer.from("pas une image").toString("base64") } })).json()).error).toContain("n'est pas une image");
    await api.dispose();
  });

  test("seuls les administrateurs de la plateforme gèrent la page et les demandes", async ({ request, playwright, browser }) => {
    const acct = await account(request, "agent");
    const s = await signedIn(playwright, browser, acct);
    expect((await s.api.get("/api/public-site/draft")).status()).toBe(403);
    expect((await s.api.get("/api/requests")).status()).toBe(403);
    expect((await s.api.post("/api/public-site/publish", { data: {} })).status()).toBe(403);
    await s.page.goto("/site/modifier");
    await expect(s.page.locator("#siteEditView")).toContainText("Réservé aux administrateurs de la plateforme");
    // Connecté, la page publique propose « Mon espace » et pas de modification.
    await s.page.goto("/");
    await expect(s.page.locator('[data-block="cta"]').getByRole("link", { name: "Mon espace" })).toBeVisible();
    await expect(s.page.locator("#editSite")).toHaveCount(0);
    await s.page.click("#userMenu summary");
    await expect(s.page.locator("#menuRequests")).toBeHidden();
    await s.context.close();
  });
});

test.describe("langue de l'interface", () => {
  test("chaque compte garde sa langue : l'administrateur en anglais, le concepteur en français", async ({ browser, playwright, request }) => {
    // L'administrateur choisit l'anglais : toute son interface change, et le choix est gardé avec son compte.
    const admin = await signedIn(playwright, browser, await account(request, "administrateur"));
    await admin.page.goto("/domaines");
    await expect(admin.page.locator("#homeTitle")).toHaveText("Domaines métier");
    await expect(admin.page.locator("#lang")).toBeVisible();
    // Le changement est immédiat : la page ne se recharge pas (le repère posé
    // dans la page survit), le moteur note sa durée en millisecondes.
    await admin.page.evaluate(() => { window.sansRechargement = true; });
    await admin.page.selectOption("#lang", "en");
    await expect(admin.page.locator("#homeTitle")).toHaveText("Business domains");
    await expect(admin.page.locator("html")).toHaveAttribute("lang", "en");
    await expect(admin.page.locator("#navHome")).toHaveText("My workspace");
    await expect(admin.page).toHaveTitle("Business domains — AXΨL");
    expect(await admin.page.evaluate(() => window.sansRechargement)).toBe(true);
    expect(Number(await admin.page.locator("html").getAttribute("data-lang-ms"))).toBeLessThan(500);
    await expect.poll(async () => (await (await admin.api.get("/api/session")).json()).user.language).toBe("en");
    // Retour au français, puis à l'anglais : chaque texte retrouve sa langue, sur place.
    await admin.page.selectOption("#lang", "fr");
    await expect(admin.page.locator("#homeTitle")).toHaveText("Domaines métier");
    await expect(admin.page.locator("#navHome")).toHaveText("Mon espace");
    await expect(admin.page).toHaveTitle("Domaines métier — AXΨL");
    await admin.page.selectOption("#lang", "en");
    await expect(admin.page.locator("#homeTitle")).toHaveText("Business domains");
    expect(await admin.page.evaluate(() => window.sansRechargement)).toBe(true);
    await expect.poll(async () => (await (await admin.api.get("/api/session")).json()).user.language).toBe("en");
    await admin.page.goto("/utilisateurs");
    await expect(admin.page.locator("#usersTitle")).toHaveText("Users");
    await expect(admin.page.locator("#usersView")).toHaveAttribute("aria-label", "Users");
    const result = await new AxeBuilder({ page: admin.page }).withTags(AXE).analyze();
    expect(result.violations).toEqual([]);

    // Le concepteur, dans un navigateur resté en anglais, choisit le français : il le retrouve partout.
    const designer = await signedIn(playwright, browser, await account(request, "concepteur"));
    await designer.page.goto("/domaines");
    await designer.page.evaluate(() => localStorage.setItem("axpl-lang", "en"));
    await designer.page.reload();
    await expect(designer.page.locator("#homeTitle")).toHaveText("Business domains");
    await designer.page.selectOption("#lang", "fr");
    await expect(designer.page.locator("#homeTitle")).toHaveText("Domaines métier");
    await expect.poll(async () => (await (await designer.api.get("/api/session")).json()).user.language).toBe("fr");
    // Même si le navigateur repasse à l'anglais, son compte l'emporte.
    await designer.page.evaluate(() => localStorage.setItem("axpl-lang", "en"));
    await designer.page.goto("/espace");
    await expect(designer.page.locator("#navHome")).toHaveText("Mon espace");
    await expect(designer.page.locator("html")).toHaveAttribute("lang", "fr");
    // Et l'administrateur reste en anglais.
    await admin.page.goto("/espace");
    await expect(admin.page.locator("#navHome")).toHaveText("My workspace");
    // Une langue inconnue est refusée.
    expect((await (await designer.api.post("/api/me/language", { data: { language: "de" } })).json()).error).toContain("Langue inconnue");
    await admin.context.close();
    await designer.context.close();
  });
});

test.describe("barre latérale", () => {
  test("l'administration est dans la barre latérale, selon les droits", async ({ page, browser, playwright, request }, info) => {
    await page.goto("/utilisateurs");
    await expect(page.locator("#usersTitle")).toBeVisible();
    if (info.project.name === "telephone") {
      // Sur téléphone : le menu du compte, pas de barre latérale.
      await expect(page.locator("#navAdmin")).toBeHidden();
      return;
    }
    await expect(page.locator("#mainNav")).toHaveCSS("position", "fixed");
    await expect(page.locator("#navAdmin")).toBeVisible();
    await expect(page.locator("#navUsers")).toHaveAttribute("aria-current", "page");
    await page.click("#navJournal");
    await expect(page).toHaveURL(/\/journal$/);
    await expect(page.locator("#navJournal")).toHaveAttribute("aria-current", "page");
    await expect(page.locator("#navUsers")).not.toHaveAttribute("aria-current", "page");
    const result = await new AxeBuilder({ page }).withTags(AXE).analyze();
    expect(result.violations).toEqual([]);
    // Un agent n'a pas d'administration.
    const agent = await signedIn(playwright, browser, await account(request, "agent"));
    await agent.page.goto("/domaines");
    await expect(agent.page.locator("#navDomaines")).toBeVisible();
    await expect(agent.page.locator("#navAdmin")).toBeHidden();
    await agent.context.close();
  });
});

test.describe("palette de commandes (Ctrl+K)", () => {
  test("aller à un dossier ou à une page au clavier", async ({ page }) => {
    await page.goto("/tableau-de-bord");
    await expect(page.locator("#cmdkOpen")).toBeVisible();
    await page.keyboard.press("Control+k");
    await expect(page.locator("#cmdk")).toHaveAttribute("open", "");
    await expect(page.locator("#cmdkInput")).toBeFocused();
    await expect(page.locator("#cmdkList [role=option]").first()).toHaveAttribute("aria-selected", "true");
    expect((await new AxeBuilder({ page }).withTags(AXE).analyze()).violations.map((v) => v.id)).toEqual([]);
    // Échap ferme sans rien changer.
    await page.keyboard.press("Escape");
    await expect(page.locator("#cmdk")).not.toHaveAttribute("open", "");
    // Un dossier, trouvé sur le serveur pendant la frappe.
    await page.click("#cmdkOpen");
    await page.keyboard.type(dossier);
    const option = page.locator("#cmdkList [role=option]").filter({ has: page.locator(".cmdk-t", { hasText: new RegExp(`^${dossier}$`) }) });
    await expect(option).toHaveCount(1);
    await option.click();
    await expect(page).toHaveURL(new RegExp(`/dossiers/${encodeURIComponent(dossier)}$`));
    // Une page, au clavier seulement.
    await expect(page.locator("#sections section").first()).toBeVisible();
    await page.keyboard.press("Control+k");
    await page.keyboard.type("tableau de bord");
    await page.keyboard.press("Enter");
    await expect(page).toHaveURL(/\/tableau-de-bord$/);
  });
});

test.describe("référencement", () => {
  test("robots.txt et sitemap.xml : les pages publiques, pas l'espace de travail", async ({ playwright }) => {
    const api = await playwright.request.newContext({ baseURL: BASE, storageState: NO_SESSION });
    const robots = await api.get("/robots.txt");
    expect(robots.ok()).toBe(true);
    const text = await robots.text();
    expect(text).toContain("Disallow: /api/");
    expect(text).toContain("Disallow: /espace");
    expect(text).toMatch(/Sitemap: https?:\/\/[^/]+\/sitemap\.xml/);
    const map = await (await api.get("/sitemap.xml")).text();
    for (const p of ["/", "/a-propos", "/contact", "/aide", "/confidentialite", "/demande-de-compte"]) {
      expect(map).toContain(`${p}</loc>`);
    }
    expect(map).not.toContain("/espace");
  });
});
