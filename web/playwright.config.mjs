// Tests de bout en bout de l'application web AXΨL.
// Ils parlent au VRAI serveur Pharo (AXPLWebServer) : la CI le démarre,
// en local lancez dans Pharo  AXPLWebServer onPort: 8080 forTargetObject: ClientHopital new.
// AXPL_URL change l'adresse ; PW_CHROMIUM donne un Chromium déjà installé.
import { defineConfig, devices } from "@playwright/test";

const launchOptions = process.env.PW_CHROMIUM ? { executablePath: process.env.PW_CHROMIUM } : {};

export default defineConfig({
  testDir: "tests",
  workers: 1,               // un seul serveur, un seul objet : les tests se suivent
  fullyParallel: false,
  retries: 0,
  reporter: [["list"], ["html", { open: "never" }]],
  use: {
    baseURL: process.env.AXPL_URL || "http://127.0.0.1:8080",
    trace: "off",
    launchOptions
  },
  projects: [
    { name: "ordinateur", use: { ...devices["Desktop Chrome"], viewport: { width: 1440, height: 1000 }, launchOptions } },
    { name: "telephone", use: { ...devices["Pixel 7"], launchOptions } }
  ]
});
