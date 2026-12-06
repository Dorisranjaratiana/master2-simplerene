// M10 : l'application demande une connexion. Avant les tests, on installe
// AXΨL (premier administrateur) si le serveur n'a encore aucun compte, puis
// on se connecte ; la session (cookie) est gardée dans tests/.auth/ et
// reprise par chaque test (playwright.config.mjs, storageState).
import { request } from "@playwright/test";
import { mkdirSync } from "node:fs";
import { ADMIN, STATE } from "./accounts.mjs";

export default async function globalSetup(config) {
  const baseURL = config.projects[0].use.baseURL;
  const ctx = await request.newContext({ baseURL });
  const session = await (await ctx.get("/api/session")).json();
  if (session.setup) {
    const r = await (await ctx.post("/api/setup", { data: ADMIN })).json();
    if (r.error) { throw new Error(`Installation d'AXΨL refusée : ${r.error}`); }
  } else {
    const r = await ctx.post("/api/session", { data: { login: ADMIN.login, password: ADMIN.password } });
    if (!r.ok()) { throw new Error(`Connexion de l'administrateur de test refusée : ${(await r.json()).error}`); }
  }
  mkdirSync("tests/.auth", { recursive: true });
  await ctx.storageState({ path: STATE });
  await ctx.dispose();
}
