// La landing page d'AXΨL Platform (GET /decouvrir), vue par un visiteur sans
// compte, sur ordinateur et sur téléphone, contre le vrai serveur Pharo.
import { test, expect } from "@playwright/test";
import AxeBuilder from "@axe-core/playwright";

const AXE = ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"];
test.use({ storageState: { cookies: [], origins: [] } });

test.describe("Landing page", () => {
  test("se charge sans erreur, sans défilement horizontal, et ses liens mènent aux bonnes pages", async ({ page }) => {
    const errors = [];
    page.on("pageerror", (e) => errors.push(String(e)));
    page.on("console", (m) => { if (m.type() === "error") { errors.push(m.text()); } });
    const response = await page.goto("/decouvrir");
    expect(response.status()).toBe(200);
    await expect(page.locator("h1")).toContainText("Des formulaires qui s'adaptent");
    await expect(page.locator(".lp-hero .lp-btn-beacon")).toHaveAttribute("href", "/demande-de-compte");
    const [scroll, inner] = await page.evaluate(() => [document.documentElement.scrollWidth, window.innerWidth]);
    expect(scroll).toBeLessThanOrEqual(inner);
    expect(errors).toEqual([]);
    // La démo mène au formulaire de demande de compte, servi par le portail.
    await page.locator(".lp-hero .lp-btn-beacon").click();
    await expect(page).toHaveURL(/\/demande-de-compte$/);
    await expect(page.locator("#rqName")).toBeVisible();
  });

  test("respecte l'accessibilité en clair et en sombre, menu ouvert sur téléphone", async ({ page, isMobile }) => {
    for (const scheme of ["light", "dark"]) {
      await page.emulateMedia({ colorScheme: scheme, reducedMotion: "reduce" });
      await page.goto("/decouvrir");
      if (isMobile) {
        await page.locator("#lpMenu").click();
        await expect(page.locator("#lpMenu")).toHaveAttribute("aria-expanded", "true");
        await expect(page.locator("#lpNav a").first()).toBeVisible();
      }
      const result = await new AxeBuilder({ page }).withTags(AXE).analyze();
      expect(result.violations.map((v) => `${scheme} ${v.id}`)).toEqual([]);
    }
  });

  test("la maquette montre plus de champs à chaque niveau", async ({ page }) => {
    await page.emulateMedia({ reducedMotion: "reduce" });
    await page.goto("/decouvrir");
    const visible = () => page.locator("#lpFields li:visible").count();
    await page.getByRole("button", { name: "Simple", exact: true }).click();
    const simple = await visible();
    await page.getByRole("button", { name: "Base", exact: true }).click();
    const base = await visible();
    await page.getByRole("button", { name: "Expert", exact: true }).click();
    const expert = await visible();
    expect(simple).toBeLessThan(base);
    expect(base).toBeLessThan(expert);
    await expect(page.locator("#lpCount")).toHaveText(String(expert));
    await expect(page.getByRole("button", { name: "Expert", exact: true })).toHaveAttribute("aria-pressed", "true");
  });

  test("passe en anglais et s'en souvient", async ({ page }) => {
    await page.goto("/decouvrir");
    await page.locator("#lpLang").click();
    await expect(page.locator("html")).toHaveAttribute("lang", "en");
    await expect(page.locator("h1")).toHaveText("Forms that adapt, explain themselves and evolve — without a developer.");
    await page.reload();
    await expect(page.locator("h1")).toContainText("Forms that adapt");
    await page.locator("#lpLang").click();
    await expect(page.locator("html")).toHaveAttribute("lang", "fr");
    await expect(page.locator("h1")).toContainText("Des formulaires");
  });
});
