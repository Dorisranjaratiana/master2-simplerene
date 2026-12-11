// Les textes français de l'interface, à traduire dans web/i18n/en.json.
// Sources : web/app.js (chaînes et concaténations), web/app.html, et les
// messages des paquets Pharo (src/AXPL-*/, sauf les tests et la page
// embarquée). Une concaténation devient un modèle : « Compte « {} » créé. ».
//   node tools/i18n-extract.mjs           écrit i18n/strings.json
//   node tools/i18n-extract.mjs --check   échoue si en.json n'a pas tout traduit
import { readFileSync, writeFileSync, readdirSync, statSync, existsSync } from "node:fs";
import { fileURLToPath } from "node:url";
import * as espree from "espree";

const here = (p) => fileURLToPath(new URL(p, import.meta.url));
const found = new Map(); // texte -> origine

// Un texte d'interface : des lettres, et une espace, un accent ou une majuscule.
function isText(s) {
  const t = s.trim();
  if (t.length < 2 || !/\p{L}/u.test(t)) return false;
  if (/^[a-z0-9_.\-/#:?=&%{}]+$/.test(t)) return false;          // identifiants, classes, adresses
  if (/^(https?:|data:|\/api\/|application\/|text\/|image\/)/.test(t)) return false;
  if (/^[MmLlHhVvCcSsQqAaZz0-9 .,-]+$/.test(t) && /\d/.test(t)) return false;  // tracés SVG, marges
  if (/^[-\d\s.]+(px|em|%)?( [-\d.]+(px|em|%)?)*$/.test(t)) return false;  // marges CSS
  if (/^(<\?xml|<urlset|User-agent:|Allow:|Disallow:|Sitemap:)/.test(t)) return false;  // robots.txt, sitemap.xml
  if (/^\(?prefers-|^[.#][\w-]+[ ,.]/.test(t)) return false;                     // requêtes média, sélecteurs CSS
  if (/^[A-Z0-9_\-]+$/.test(t) && t.length < 6) return false;    // GET, POST, PDF
  if (/^[a-zA-Z]+([A-Z][a-z]+)+$/.test(t)) return false;         // camelCase
  if (!/[\sÀ-ÿ’«»]/.test(t) && !/^[A-ZÀ-Ý][a-zà-ÿ]+$/.test(t)) return false;
  if (/^[\w-]+(\s[\w-]+)*$/.test(t) && /\b(ghost|primary|small|wide|card|sp-|ed-|pe-|hint|check|in|sub|tile)\b/.test(t) && !/[A-ZÀ-Ý]/.test(t)) return false; // classes CSS
  return true;
}
function add(text, origin) {
  // Entités et espaces d'une chaîne HTML.
  let t = text.replace(/&nbsp;/g, " ").replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/\s+/g, " ").trim();
  t = t.replace(/^[·,;:–—\-\s()]+/, "").replace(/[·,;\-–—\s(]+$/, "").trim();
  if (!isText(t.replace(/\{\}/g, ""))) return;
  // Un modèle doit garder assez de texte fixe.
  if (t.includes("{}") && t.replace(/\{\}/g, "").replace(/[^\p{L}]/gu, "").length < 3) return;
  if (!found.has(t)) found.set(t, origin);
}
// Les morceaux de texte d'une chaîne qui peut contenir du HTML.
function addHtml(s, origin) {
  if (!/</.test(s)) { add(s, origin); return; }
  for (const attr of s.matchAll(/(?:aria-label|title|placeholder|alt)=\\?"([^"\\]*)\\?"/g)) add(attr[1], origin);
  const text = s.replace(/<[^>]*>/g, "\u0000").replace(/<[^>]*$/, "\u0000").replace(/^[^<]*>/, "\u0000");
  for (const piece of text.split("\u0000")) add(piece, origin);
}

// --- app.js : chaînes et concaténations « + »
const js = readFileSync(here("../app.js"), "utf8");
const ast = espree.parse(js, { ecmaVersion: "latest", range: true });
const inChain = new Set();
function flatten(node, out) {
  if (node.type === "BinaryExpression" && node.operator === "+") { flatten(node.left, out); flatten(node.right, out); }
  else out.push(node);
  return out;
}
function walk(node, parent) {
  if (!node || typeof node.type !== "string") return;
  if (node.type === "BinaryExpression" && node.operator === "+" && !(parent && parent.type === "BinaryExpression" && parent.operator === "+")) {
    const parts = flatten(node, []);
    if (parts.some((p) => p.type === "Literal" && typeof p.value === "string")) {
      const template = parts.map((p) => {
        if (p.type === "Literal" && typeof p.value === "string") { inChain.add(p); return p.value; }
        return "{}";
      }).join("").replace(/(\{\})+/g, "{}");
      addHtml(template, "app.js");
    }
  }
  if (node.type === "Literal" && typeof node.value === "string" && !inChain.has(node)) addHtml(node.value, "app.js");
  if (node.type === "TemplateLiteral") addHtml(node.quasis.map((q) => q.value.cooked).join("{}"), "app.js");
  for (const key of Object.keys(node)) {
    if (key === "parent" || key === "range") continue;
    const v = node[key];
    if (Array.isArray(v)) v.forEach((c) => walk(c, node));
    else if (v && typeof v.type === "string") walk(v, node);
  }
}
walk(ast, null);

// --- app.html
const html = readFileSync(here("../app.html"), "utf8").replace(/<script[\s\S]*?<\/script>|<style[\s\S]*?<\/style>/g, "");
addHtml(html.replace(/<head>[\s\S]*?<\/head>/, (h) => h.replace(/<title>([^<]*)<\/title>/, "<x>$1</x>").replace(/<meta[^>]*content="([^"]*)"[^>]*>/g, "<x>$1</x>")), "app.html");

// --- Pharo : chaînes et concaténations « , »
function stFiles(dir) {
  return readdirSync(dir).flatMap((f) => {
    const p = dir + "/" + f;
    return statSync(p).isDirectory() ? stFiles(p) : p.endsWith(".st") ? [p] : [];
  });
}
function tokens(src) {
  const out = [];
  let i = 0;
  while (i < src.length) {
    const c = src[i];
    if (c === "\"") { i = src.indexOf("\"", i + 1) + 1 || src.length; continue; }
    if (c === "'") {
      let j = i + 1, v = "";
      for (;;) {
        if (j >= src.length) break;
        if (src[j] === "'" && src[j + 1] === "'") { v += "'"; j += 2; continue; }
        if (src[j] === "'") break;
        v += src[j++];
      }
      out.push({ t: "str", v }); i = j + 1; continue;
    }
    if (c === "$") { out.push({ t: "lit" }); i += 2; continue; }
    if (c === "#" && src[i + 1] === "(") { out.push({ t: "(" }); i += 2; continue; }
    if (c === "#") { const m = /^#[\w:]+/.exec(src.slice(i)); out.push({ t: "lit" }); i += m ? m[0].length : 1; continue; }
    if (/\s/.test(c)) { i++; continue; }
    const id = /^[A-Za-z_]\w*:?/.exec(src.slice(i));
    if (id) { out.push({ t: id[0].endsWith(":") ? "kw" : "id" }); i += id[0].length; continue; }
    const num = /^\d[\d.r]*/.exec(src.slice(i));
    if (num) { out.push({ t: "lit" }); i += num[0].length; continue; }
    if ("()[]{}.;^".includes(c)) { out.push({ t: c }); i++; continue; }
    const bin = /^[-+*\/\\<>=~@%|&?,!]+/.exec(src.slice(i));
    if (bin) { out.push({ t: bin[0] === "," ? "," : "bin" }); i += bin[0].length; continue; }
    i++;
  }
  return out;
}
// Un opérande d'un message binaire : primaire puis messages unaires.
function operand(tk, i) {
  const start = i;
  if (i >= tk.length) return null;
  const t = tk[i].t;
  if (t === "(" || t === "[" || t === "{") {
    const close = { "(": ")", "[": "]", "{": "}" }[t];
    let depth = 0;
    for (; i < tk.length; i++) {
      if (tk[i].t === t || (t === "(" && tk[i].t === "(")) depth++;
      else if (tk[i].t === close) { depth--; if (depth === 0) { i++; break; } }
    }
  } else if (["str", "id", "lit"].includes(t)) i++;
  else return null;
  while (i < tk.length && tk[i].t === "id") i++;
  return { start, end: i, str: i - start === 1 && tk[start].t === "str" ? tk[start].v : null };
}
for (const file of stFiles(here("../../src"))) {
  if (/-Tests\//.test(file) || /BaselineOf/.test(file)) continue;
  let src = readFileSync(file, "utf8");
  // Pas les pages embarquées (appPage, appScript, appStyle, appEnglish, landing…) ni les commentaires de classe.
  src = src.replace(/AXPLWebServer class >> (app(Page|Script|Style|English)|landing(Page|Script|Style)) \[[\s\S]*?\n\]\n/g, "");
  src = src.replace(/^"[\s\S]*?"\nClass \{/m, "Class {");
  const tk = tokens(src);
  for (let i = 0; i < tk.length; i++) {
    const first = operand(tk, i);
    if (!first) continue;
    const ops = [first];
    let j = first.end;
    while (j < tk.length && tk[j].t === ",") {
      const next = operand(tk, j + 1);
      if (!next) break;
      ops.push(next);
      j = next.end;
    }
    if (ops.length > 1 && ops.some((o) => o.str !== null)) {
      add(ops.map((o) => (o.str !== null ? o.str : "{}")).join("").replace(/(\{\})+/g, "{}"), file.split("/src/")[1]);
      i = j - 1;
    } else if (first.str !== null) add(first.str, file.split("/src/")[1]);
  }
}

const list = [...found.keys()].sort((a, b) => a.localeCompare(b, "fr"));
if (process.argv.includes("--check")) {
  const en = JSON.parse(readFileSync(here("../i18n/en.json"), "utf8"));
  const missing = list.filter((s) => !(s in en));
  if (missing.length) {
    console.error(`${missing.length} texte(s) sans traduction anglaise dans web/i18n/en.json :\n` + missing.slice(0, 40).map((s) => "  " + JSON.stringify(s)).join("\n"));
    process.exit(1);
  }
  console.log(`${list.length} textes, tous traduits.`);
} else {
  writeFileSync(here("../i18n/strings.json"), JSON.stringify(list, null, 1) + "\n");
  console.log(`${list.length} textes écrits dans i18n/strings.json`);
}
