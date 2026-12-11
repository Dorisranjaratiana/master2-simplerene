import globals from "globals";

export default [
  {
    files: ["app.js", "landing.js"],
    languageOptions: { ecmaVersion: 2020, sourceType: "script", globals: globals.browser },
    rules: {
      "no-undef": "error",
      "no-unused-vars": "error",
      "no-redeclare": "error",
      "no-unreachable": "error",
      "no-dupe-keys": "error",
      "no-implicit-globals": "error",
      "eqeqeq": ["error", "smart"],
      "no-eval": "error",
      "no-implied-eval": "error",
      "no-new-func": "error",
      "no-alert": "error",
      "no-console": "error",
      "no-restricted-syntax": ["error", {
        "selector": "Literal[value=/style=/]",
        "message": "Pas d'attribut style : la politique de sécurité (CSP) les bloque. Utilisez une classe dans app.css."
      }]
    }
  },
  { ignores: ["node_modules/**", "playwright-report/**", "test-results/**", "tests/**", "tools/**", "*.config.mjs"] }
];
