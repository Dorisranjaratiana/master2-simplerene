// Le compte administrateur des tests (créé à l'installation, sur un serveur neuf).
export const ADMIN = {
  login: process.env.AXPL_LOGIN || "admin-e2e",
  password: process.env.AXPL_PASSWORD || "Mot-de-passe-e2e-2026",
  name: "Administratrice E2E"
};
export const STATE = "tests/.auth/admin.json";
