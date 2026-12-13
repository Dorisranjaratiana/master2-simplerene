(function () {
  "use strict";
  /* Langue de l'interface. Le français est écrit dans le code ; en anglais,
     chaque texte affiché (pages, menus, boutons, messages du serveur) est
     traduit à la volée d'après web/i18n/en.json, servi par Pharo
     (GET /i18n/en.json). Une phrase variable y est un modèle :
     « Compte « {} » créé. » → "Account “{}” created.". Le choix est gardé avec
     le compte de la personne connectée (et dans le navigateur). */
  var LANGUAGES = ["fr", "en"];
  // La version des fichiers de l'application (donnée par Pharo dans l'adresse
  // du script) : le dictionnaire de cette version se garde en cache.
  var ASSET_V = "";
  try { ASSET_V = new URL(document.currentScript.src).searchParams.get("v") || ""; } catch { ASSET_V = ""; }
  var lang = "fr";
  try { lang = localStorage.getItem("axpl-lang") === "en" ? "en" : "fr"; } catch { lang = "fr"; }
  document.documentElement.lang = lang;
  var I18N = null, I18N_TPL = [], i18nCache = new Map(), i18nSeen = new WeakMap();
  var I18N_ATTRS = ["aria-label", "title", "placeholder", "alt"];
  var I18N_SKIP = { SCRIPT: 1, STYLE: 1, TEXTAREA: 1, CODE: 1, PRE: 1 };
  function reEscape(s) { return s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"); }
  function i18nFill(en, groups) {
    var k = 0;
    return en.replace(/\{(\d?)\}/g, function (all, n) { var g = groups[n ? Number(n) - 1 : k++]; return g == null ? "" : g; });
  }
  function i18nCore(t, depth) {
    if (Object.prototype.hasOwnProperty.call(I18N, t)) { return I18N[t]; }
    if (depth > 2) { return t; }
    for (var i = 0; i < I18N_TPL.length; i++) {
      var p = I18N_TPL[i];
      if (p.pre && t.lastIndexOf(p.pre, 0) !== 0) { continue; }
      if (p.suf && t.slice(-p.suf.length) !== p.suf) { continue; }
      if (p.mid && t.indexOf(p.mid) < 0) { continue; }
      var m = p.re.exec(t);
      if (m) { return i18nFill(p.en, m.slice(1).map(function (g) { return i18nCore(g, depth + 1); })); }
    }
    // Plusieurs phrases : chacune à part.
    var parts = t.split(/(?<=[.!?…])\s+(?=[A-ZÀ-ÝÉ«(])/);
    if (parts.length > 1) {
      var out = parts.map(function (s) { return i18nCore(s, depth + 1); });
      if (out.join(" ") !== t) { return out.join(" "); }
    }
    // Des morceaux séparés par « · » (« 6 champs · 9 dossiers ») : chacun à part.
    var bits = t.split(" · ");
    if (bits.length > 1) {
      var each = bits.map(function (s) { return i18nCore(s, depth + 1); });
      if (each.join(" · ") !== t) { return each.join(" · "); }
    }
    // Une ponctuation en tête (« — visible à partir du niveau Expert » après le
    // nom en gras des champs masqués, « (facultatif) », « . Vous pouvez citer : »
    // entre deux exemples) : le reste se traduit seul, comme l'extracteur l'a noté.
    var lead = /^([—–·:,;.(-]+\s*)(.+)$/.exec(t);
    if (lead) {
      var rest = i18nCore(lead[2], depth + 1);
      if (rest !== lead[2]) { return lead[1] + rest; }
    }
    // Une ponctuation de fin (« Domaine : », « 2 fiches de Client : », « Titre * ») :
    // le texte avant elle se traduit seul ; en anglais, pas d'espace avant « : ? ! ».
    var end = /^(.*?)(\s*[:*…?!.]+)$/.exec(t);
    if (end && end[1]) {
      var head = i18nCore(end[1], depth + 1);
      // (« Document : » : le même mot en anglais, mais connu du dictionnaire.)
      if (head !== end[1] || Object.prototype.hasOwnProperty.call(I18N, end[1])) { return head + end[2].replace(/^\s+(?=[:?!])/, ""); }
    }
    return t;
  }
  // Le texte traduit (ou tel quel), en gardant les espaces autour.
  function tr(s) {
    if (!I18N || !s || !/\p{L}/u.test(s)) { return s; }
    var t = s.replace(/\s+/g, " ").trim();
    var hit = i18nCache.get(t);
    if (hit === undefined) { hit = i18nCore(t, 0); i18nCache.set(t, hit); }
    if (hit === t) { return s; }
    return /^\s*/.exec(s)[0] + hit + /\s*$/.exec(s)[0];
  }
  /* Chaque texte traduit garde son original français : revenir au français
     le remet sur place, sans recharger la page (et l'anglais se réapplique
     de même, le dictionnaire une fois chargé). */
  var i18nOrig = new WeakMap(), i18nAttrOrig = new WeakMap();
  function i18nText(node) {
    var v = node.nodeValue;
    if (i18nSeen.get(node) === v) { return; }
    var r = tr(v);
    i18nSeen.set(node, r);
    if (r !== v) { i18nOrig.set(node, v); node.nodeValue = r; }
  }
  function i18nAttrs(el) {
    I18N_ATTRS.forEach(function (a) {
      var v = el.getAttribute(a);
      if (v) {
        var r = tr(v);
        if (r !== v) {
          var o = i18nAttrOrig.get(el) || {};
          o[a] = [v, r];
          i18nAttrOrig.set(el, o);
          el.setAttribute(a, r);
        }
      }
    });
  }
  function i18nTree(root) {
    if (!I18N || !root) { return; }
    if (root.nodeType === 3) {
      var p = root.parentElement;
      if (p && !I18N_SKIP[p.nodeName] && !p.closest("[data-noi18n]")) { i18nText(root); }
      return;
    }
    if (root.nodeType !== 1 || I18N_SKIP[root.nodeName] || root.closest("[data-noi18n]")) { return; }
    i18nAttrs(root);
    var walker = document.createTreeWalker(root, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT, {
      acceptNode: function (n) {
        if (n.nodeType === 1) { return I18N_SKIP[n.nodeName] || n.hasAttribute("data-noi18n") ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_ACCEPT; }
        return NodeFilter.FILTER_ACCEPT;
      }
    });
    for (var n = walker.nextNode(); n; n = walker.nextNode()) {
      if (n.nodeType === 3) { i18nText(n); } else { i18nAttrs(n); }
    }
  }
  // Le dictionnaire anglais, chargé une fois (à l'avance si possible).
  var i18nDict = null, i18nLoading = null, i18nObserving = false, i18nTitleOrig = null;
  function i18nLoad() {
    if (i18nDict) { return Promise.resolve(i18nDict); }
    if (!i18nLoading) {
      i18nLoading = fetch("/i18n/en.json" + (ASSET_V ? "?v=" + encodeURIComponent(ASSET_V) : "")).then(function (r) { return r.json(); }).then(function (dict) {
        var built = {};
        Object.keys(dict).forEach(function (key) {
          // {} : un texte (traduit à son tour) ; {#} : un nombre (« {#} champs » : « 6 champs »).
          var en = dict[key].replace(/\{#\}/g, "{}"), fr = key.replace(/\{\d\}/g, "{}");
          if (!/\{#?\}/.test(fr)) { built[fr] = en; return; }
          var holes = fr.match(/\{#?\}/g), pieces = fr.split(/\{#?\}/);
          var longest = pieces.slice(1, -1).reduce(function (a, b) { return b.length > a.length ? b : a; }, "");
          var re = pieces.map(reEscape).reduce(function (acc, piece, i) {
            return acc + (holes[i - 1] === "{#}" ? "(\\d[\\d\\s\\u00a0\\u202f]*)" : "(.+?)") + piece;
          });
          I18N_TPL.push({ re: new RegExp("^" + re + "$"), en: en, pre: pieces[0], suf: pieces[pieces.length - 1], mid: longest,
            weight: fr.replace(/\{#?\}/g, "").length });
        });
        I18N_TPL.sort(function (a, b) { return b.weight - a.weight; });
        i18nDict = built;
        return built;
      });
      i18nLoading.catch(function () { i18nLoading = null; });
    }
    return i18nLoading;
  }
  function i18nTitle() {
    var t = tr(document.title);
    if (t !== document.title) { i18nTitleOrig = [document.title, t]; document.title = t; }
  }
  // L'anglais : toute la page traduite, puis chaque texte ajouté ou changé.
  function i18nOn() {
    I18N = i18nDict;
    i18nTree(document.body);
    i18nTitle();
    if (i18nObserving) { return; }
    i18nObserving = true;
    new MutationObserver(function (list) {
      if (!I18N) { return; }
      list.forEach(function (m) {
        if (m.type === "childList") { m.addedNodes.forEach(i18nTree); }
        else if (m.type === "characterData") { i18nTree(m.target); }
        else if (m.target.nodeType === 1 && !m.target.closest("[data-noi18n]")) { i18nAttrs(m.target); }
      });
    }).observe(document.body, { subtree: true, childList: true, characterData: true, attributes: true, attributeFilter: I18N_ATTRS });
    new MutationObserver(function () { if (I18N) { i18nTitle(); } })
      .observe(document.querySelector("title"), { childList: true, characterData: true, subtree: true });
  }
  // Le français : chaque texte retrouve son original, là où il est.
  function i18nOff() {
    I18N = null;
    var walker = document.createTreeWalker(document.body, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT);
    for (var n = walker.nextNode(); n; n = walker.nextNode()) {
      if (n.nodeType === 3) {
        var o = i18nOrig.get(n);
        if (o !== undefined && i18nSeen.get(n) === n.nodeValue) { n.nodeValue = o; }
        i18nOrig.delete(n);
        i18nSeen.delete(n);
      } else {
        var attrs = i18nAttrOrig.get(n);
        if (attrs) {
          Object.keys(attrs).forEach(function (a) { if (n.getAttribute(a) === attrs[a][1]) { n.setAttribute(a, attrs[a][0]); } });
          i18nAttrOrig.delete(n);
        }
      }
    }
    if (i18nTitleOrig && document.title === i18nTitleOrig[1]) { document.title = i18nTitleOrig[0]; }
    i18nTitleOrig = null;
  }
  function i18nReady() { document.documentElement.classList.remove("i18n-wait"); }
  if (lang === "en") {
    document.documentElement.classList.add("i18n-wait");
    setTimeout(i18nReady, 3000);
    i18nLoad().then(function () { if (lang === "en") { i18nOn(); } i18nReady(); }, i18nReady);
  }
  /* Changer de langue, sur place : les textes de la page changent tout de
     suite (sans la recharger) ; le choix est gardé dans le navigateur et,
     en arrière-plan, avec le compte. */
  function applyLanguage(next) {
    next = LANGUAGES.indexOf(next) >= 0 ? next : "fr";
    try { localStorage.setItem("axpl-lang", next); } catch { /* stockage indisponible */ }
    if (next === lang) { return Promise.resolve(); }
    lang = next;
    document.documentElement.lang = lang;
    var t0 = performance.now();
    var done = function () {
      languageChanged();
      document.documentElement.setAttribute("data-lang-ms", String(Math.round(performance.now() - t0)));
    };
    if (lang === "fr") { i18nOff(); done(); i18nReady(); return Promise.resolve(); }
    if (!i18nDict) { document.documentElement.classList.add("i18n-wait"); setTimeout(i18nReady, 3000); }
    return i18nLoad().then(function () { if (lang === "en") { i18nOn(); done(); } i18nReady(); }, i18nReady);
  }
  function setLanguage(value) {
    var next = LANGUAGES.indexOf(value) >= 0 ? value : "fr";
    applyLanguage(next);
    // Choisie avant que la session soit connue, la langue attend de savoir
    // à quel compte elle appartient (sinon elle ne serait gardée qu'ici).
    (sessionKnown || Promise.resolve()).then(function () {
      return me ? post("/api/me/language", { language: next }) : {};
    }).then(function (r) { if (r && r.error) { toast(r.error); } });
  }
  // Le dictionnaire se charge dès qu'on approche du choix de la langue.
  ["pointerover", "focusin", "touchstart"].forEach(function (ev) {
    document.addEventListener(ev, function (e) {
      if (!i18nDict && e.target && e.target.closest && e.target.closest("#langBox, #cmdkOpen")) { i18nLoad(); }
    }, { passive: true });
  });

  var EYE = "<svg aria-hidden=\"true\" width=\"16\" height=\"16\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 3l18 18\"/><path d=\"M10.6 10.6a2 2 0 0 0 2.8 2.8\"/><path d=\"M9.4 5.2A9.9 9.9 0 0 1 12 5c6.5 0 10 7 10 7a17 17 0 0 1-3.1 3.9\"/><path d=\"M6.1 6.1C3.4 7.9 2 12 2 12s3.5 7 10 7a9.6 9.6 0 0 0 5.9-2.1\"/></svg>";
  var TYPES = { string: "Texte", number: "Nombre", boolean: "Oui / Non", date: "Date", select: "Liste", password: "Mot de passe", table: "Tableau", computed: "Calcul", reference: "Référence",
    integer: "Nombre entier", datetime: "Date et heure", multiselect: "Liste multiple",
    longtext: "Texte long", money: "Montant", email: "Courriel", phone: "Téléphone", identifier: "Identifiant", file: "Pièce jointe", image: "Image", signature: "Signature" };
  // Étape D : les champs dont la valeur est un fichier (envoyé à part, servi par Pharo).
  var ATTACH = { file: true, image: true, signature: true };
  // Cet onglet : Pharo le nomme dans le canal en direct, pour ne pas lui
  // renvoyer ses propres changements.
  var TAB = Math.random().toString(36).slice(2, 10);
  function freshState() { return { level: null, requiredOnly: false, data: null, focus: null, errors: {}, display: null, step: 0, q: 0 }; }
  var state = freshState();
  /* Forme du formulaire. Par défaut elle suit le niveau : le plus simple pose
     une question par écran, le plus expert montre la page entière, les
     niveaux du milieu avancent par étapes (une section par écran). Le
     sélecteur « Affichage » permet de changer ; le choix reste dans l'adresse. */
  var DISPLAYS = { page: "Une page", etapes: "Étapes", question: "Une question" };
  var $ = function (id) { return document.getElementById(id); };
  // Adresse de la page : /  (les dossiers)  ou  /dossiers/<nom>  (un dossier).
  // Adresses : /  (les domaines métier)  ·  /domaines/<Classe>  (ses dossiers)  ·  /dossiers/<nom>
  // (Recalculées à chaque changement de page : la navigation se fait sur place.)
  var match, a4Match, a4View, dossierId, domainMatch, domainId, editMatch, editorView, editedId,
    sectorMatch, addMatch, sectorId, lhMatch, lhSectorMatch, lhModel, lhIsSector, path;
  function parseLocation() {
    var p = location.pathname;
    match = /^\/dossiers\/([^/]+)\/?$/.exec(p);
    a4Match = /^\/dossiers\/([^/]+)\/a4\/?$/.exec(p);
    a4View = !!a4Match;
    dossierId = match ? decodeURIComponent(match[1]) : (a4Match ? decodeURIComponent(a4Match[1]) : null);
    domainMatch = /^\/domaines\/([^/]+)\/?$/.exec(p);
    domainId = domainMatch ? decodeURIComponent(domainMatch[1]) : null;
    // Éditeur de domaine : /nouveau-domaine[?depuis=<modèle>]  ·  /domaines/<id>/modifier
    editMatch = /^\/domaines\/([^/]+)\/modifier\/?$/.exec(p);
    editorView = !!editMatch || /^\/nouveau-domaine\/?$/.test(p);
    editedId = editMatch ? decodeURIComponent(editMatch[1]) : null;
    // Domaines d'activité : /secteurs/<id>  ·  /secteurs/<id>/ajouter  ·  /secteurs/<id>/en-tete
    sectorMatch = /^\/secteurs\/([^/]+)\/?$/.exec(p);
    addMatch = /^\/secteurs\/([^/]+)\/ajouter\/?$/.exec(p);
    sectorId = sectorMatch ? decodeURIComponent(sectorMatch[1]) : (addMatch ? decodeURIComponent(addMatch[1]) : null);
    // En-tête imprimé : d'un document (/domaines/<modèle>/en-tete) ou de tout un domaine (/secteurs/<id>/en-tete)
    lhMatch = /^\/domaines\/([^/]+)\/en-tete\/?$/.exec(p);
    lhSectorMatch = /^\/secteurs\/([^/]+)\/en-tete\/?$/.exec(p);
    lhModel = lhMatch ? decodeURIComponent(lhMatch[1]) : (lhSectorMatch ? decodeURIComponent(lhSectorMatch[1]) : null);
    lhIsSector = !!lhSectorMatch;
    path = p.replace(/\/$/, "");
  }
  parseLocation();
  function sectorUrl(id) { return "/secteurs/" + encodeURIComponent(id); }
  function lhApi() { return (lhIsSector ? "/api/sectors/" : "/api/models/") + encodeURIComponent(lhModel) + "/letterhead"; }
  function domainUrl(model) { return "/domaines/" + encodeURIComponent(model); }
  function api(path) { return "/api/dossiers/" + encodeURIComponent(dossierId) + "/" + path; }
  function dossierUrl(id) { return "/dossiers/" + encodeURIComponent(id); }

  function esc(s) {
    return String(s == null ? "" : s).replace(/[&<>"]/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", "\"": "&quot;" }[c];
    });
  }
  function cap(s) { return s ? s.charAt(0).toUpperCase() + s.slice(1) : ""; }
  function toast(text) {
    if (text === "Pharo ne répond pas.") { return; }   // le bandeau le dit déjà
    var t = $("toast");
    t.textContent = text;
    t.hidden = false;
    clearTimeout(toast.timer);
    toast.timer = setTimeout(function () { t.hidden = true; }, 4500);
  }
  /* Échanges avec Pharo. Toujours par send() : indicateur de chargement,
     délai maximum, et si Pharo ne répond pas, bandeau « hors ligne »
     (la promesse renvoie alors { offline: true, error }). */
  var OFFLINE = "Pharo ne répond pas.";
  var busy = 0, busyTimer = null, offline = false, pingTimer = null;
  // Chaque navigation sur place change de génération : les réponses d'une
  // page quittée n'écrivent plus rien dans la nouvelle.
  var navGen = 0;
  var pending = {};   // saisies pas encore envoyées : libellé -> valeur

  function setBusy(delta) {
    busy += delta;
    clearTimeout(busyTimer);
    if (busy > 0) {
      document.body.setAttribute("aria-busy", "true");
      // Pas de clignotement pour une réponse rapide.
      busyTimer = setTimeout(function () { $("busy").hidden = false; }, 250);
    } else {
      document.body.removeAttribute("aria-busy");
      $("busy").hidden = true;
    }
  }
  function send(method, path, body) {
    var gen = navGen;
    var ctl = new AbortController();
    var timer = setTimeout(function () { ctl.abort(); }, 10000);
    var opts = { method: method, signal: ctl.signal, headers: { "X-AXPL-Tab": TAB } };
    if (body !== undefined) { opts.headers["Content-Type"] = "application/json"; opts.body = JSON.stringify(body); }
    setBusy(1);
    return fetch(path, opts).then(function (r) {
      goOnline();
      // M10 : la session a expiré (ou a été fermée) : on se reconnecte.
      if (r.status === 401 && path !== "/api/session") { sessionLost(); }
      // Dire quelle adresse a échoué : un 404 vient souvent d'une page plus
      // récente (ou plus ancienne) que le code AXΨL chargé dans Pharo.
      return r.json().catch(function () {
        return { error: "Réponse inattendue de Pharo (" + r.status + ") pour " + method + " " + path.split("?")[0]
          + (r.status === 404 ? ". Rechargez la page (Ctrl+Maj+R) ; si cela continue, rechargez AXΨL dans Pharo." : ".") };
      });
    }, function () {
      goOffline();
      return { offline: true, error: OFFLINE };
    }).finally(function () { clearTimeout(timer); setBusy(-1); }).then(function (r) {
      return gen === navGen ? r : new Promise(function () { /* page quittée : sans suite */ });
    });
  }
  function post(path, body) { return send("POST", path, body || {}); }
  function get(path) { return send("GET", path); }

  function goOffline() {
    if (offline) { return; }
    offline = true;
    $("offline").hidden = false;
    clearInterval(pingTimer);
    pingTimer = setInterval(ping, 4000);
  }
  function ping() {
    fetch("/api/dossiers", { cache: "no-store" }).then(function (r) { if (r.ok) { goOnline(); } }, function () {});
  }
  function goOnline() {
    if (!offline) { return; }
    offline = false;
    clearInterval(pingTimer);
    $("offline").hidden = true;
    flushPending().then(function () {
      toast("Connexion à Pharo rétablie.");
      reloadView();
    });
  }
  function flushPending() {
    var labels = Object.keys(pending);
    return labels.reduce(function (chain, label) {
      return chain.then(function () {
        return post(api("field"), { label: label, value: pending[label] }).then(function (r) {
          if (!r.offline) { delete pending[label]; }
        });
      });
    }, Promise.resolve());
  }

  function load() {
    var url = api("form?level=" + encodeURIComponent(state.level) + "&requiredOnly=" + state.requiredOnly);
    return get(url).then(function (data) {
      if (data.offline) { return; }
      if (data.error) { showMissing(data.error); return; }
      state.data = data;
      state.errors = {};
      var labels = data.fields.map(function (f) { return f.label; });
      if (labels.indexOf(state.focus) < 0) { state.focus = labels[0] || null; }
      render();
    });
  }

  function field(label) {
    return state.data.fields.filter(function (f) { return f.label === label; })[0];
  }

  // Un champ verrouillé et rempli (un numéro attribué…) ne se modifie plus.
  // M07 : un champ qui suit une fiche citée (lien dynamique) se modifie sur elle.
  function isLockedNow(f) { return !!f.follows || (f.locked && f.value != null && String(f.value) !== ""); }
  function lockText(f) {
    if (f.follows) { return "Suit la fiche choisie dans « " + esc(f.follows) + " » : il se modifie sur elle."; }
    return f.numbering ? "Numéro attribué automatiquement : il ne se modifie plus." : "Rempli : il ne se modifie plus.";
  }
  function inputFor(f, id) {
    var err = state.errors[f.label] ? " err" : "";
    var ro = isLockedNow(f);
    if (f.type === "table") { return tableHtml(f, id); }
    if (f.type === "computed") {
      return "<output class=\"computed\" id=\"" + id + "\" data-computed=\"" + esc(f.label) + "\">" + esc(fmtValue(f.value, f.currency)) + "</output>";
    }
    if (f.type === "reference") { return referenceInput(f, id, err, ro); }
    if (ATTACH[f.type]) { return attachmentInput(f, id, err, ro); }
    // M04 : liste multiple : des cases à cocher.
    if (f.type === "multiselect") {
      var picked = f.value || [];
      return "<div class=\"refmulti" + err + "\" id=\"" + id + "\" role=\"group\" aria-labelledby=\"" + id + "-name\"><ul class=\"refchecks\">"
        + (f.options || []).map(function (o, k) {
          return "<li><label class=\"check\"><input type=\"checkbox\" id=\"" + id + "-o" + k + "\" data-multisel=\"" + esc(f.label) + "\" value=\"" + esc(o) + "\""
            + (picked.indexOf(o) >= 0 ? " checked" : "") + (ro ? " disabled" : "") + ">" + esc(o) + "</label></li>";
        }).join("") + "</ul></div>";
    }
    var v = f.value == null ? "" : f.value;
    if (f.type === "longtext") {
      return "<textarea class=\"in" + err + (ro ? " ro" : "") + "\" id=\"" + id + "\" rows=\"4\" data-label=\"" + esc(f.label) + "\""
        + (f.rules && f.rules.maxLength != null ? " maxlength=\"" + f.rules.maxLength + "\"" : "")
        + (err ? " aria-invalid=\"true\"" : "") + (ro ? " readonly aria-describedby=\"" + id + "-lock\"" : "") + ">" + esc(v) + "</textarea>"
        + (ro ? "<p class=\"lockinfo\" id=\"" + id + "-lock\">" + lockText(f) + "</p>" : "");
    }
    if (f.type === "boolean") {
      return "<label class=\"check\"><input id=\"" + id + "\" type=\"checkbox\" data-label=\"" + esc(f.label) + "\"" + (f.value === true ? " checked" : "") + (ro ? " disabled" : "") + ">Oui</label>";
    }
    if (f.type === "select") {
      var opts = "<option value=\"\">Choisir…</option>" + f.options.map(function (o) {
        return "<option" + (o === f.value ? " selected" : "") + ">" + esc(o) + "</option>";
      }).join("");
      return "<select class=\"in" + err + "\" id=\"" + id + "\" data-label=\"" + esc(f.label) + "\"" + (ro ? " disabled" : "") + ">" + opts + "</select>";
    }
    var type = { number: "number", integer: "number", money: "number", date: "date", datetime: "datetime-local", password: "password", email: "email", phone: "tel" }[f.type] || "text";
    // Étape D : montant (devise), courriel, téléphone, identifiant (masque).
    var extra = "", described = [], after = "", placeholder = f.required && !ro ? "Obligatoire" : "";
    if (f.type === "money") {
      extra = " step=\"" + moneyStep(f.currency) + "\" inputmode=\"decimal\"";
      described.push(id + "-cur");
    }
    if (f.type === "email") { extra = " autocomplete=\"off\" spellcheck=\"false\" inputmode=\"email\""; }
    if (f.type === "integer") { extra = " step=\"1\" inputmode=\"numeric\""; }
    if (f.type === "phone") { extra = " autocomplete=\"off\""; placeholder = placeholder || "+261 34 00 000 00"; }
    if (f.type === "identifier") {
      extra = " autocomplete=\"off\" spellcheck=\"false\"";
      placeholder = f.mask || "";
      described.push(id + "-mask");
      after = "<p class=\"maskinfo\" id=\"" + id + "-mask\">Format : <span class=\"mono\">" + esc(f.mask) + "</span> (" + esc(f.maskHint || "") + ")" + (f.required && !ro ? ", obligatoire" : "") + ".</p>";
    }
    var rules = f.rules || {};
    if (rules.maxLength != null) { extra += " maxlength=\"" + rules.maxLength + "\""; }
    if (rules.minLength != null) { extra += " minlength=\"" + rules.minLength + "\""; }
    if (rules.min != null) { extra += " min=\"" + esc(rules.min) + "\""; }
    if (rules.max != null) { extra += " max=\"" + esc(rules.max) + "\""; }
    if (ro) { described.push(id + "-lock"); }
    var input = "<input class=\"in" + err + (ro ? " ro" : "") + (f.type === "identifier" ? " mono" : "") + "\" id=\"" + id + "\" type=\"" + type + "\" value=\"" + esc(v) + "\" data-label=\"" + esc(f.label) + "\"" + extra
      + (placeholder ? " placeholder=\"" + esc(placeholder) + "\"" : "") + (err ? " aria-invalid=\"true\"" : "")
      + (ro ? " readonly" : "") + (described.length ? " aria-describedby=\"" + described.join(" ") + "\"" : "") + ">";
    if (f.type === "money") {
      var cur = f.currency || {};
      input = "<div class=\"money\">" + input + "<span class=\"cur\" id=\"" + id + "-cur\">" + esc(cur.symbol || "") + "<span class=\"sr-only\"> (" + esc(cur.name || "") + ")</span></span></div>";
    }
    return input + after
      + (ro ? "<p class=\"lockinfo\" id=\"" + id + "-lock\">" + lockText(f) + "</p>" : "");
  }

  // Étape B : une fiche d'un autre document, choisie par son nom.
  // M07 : une ou plusieurs fiches ; une case de recherche quand la liste est longue.
  var REF_SEARCH = 6;
  function refMatches(c, q) { return !q || c.label.toLowerCase().indexOf(q) >= 0 || c.id.toLowerCase().indexOf(q) >= 0; }
  function refOptions(f, q) {
    var choices = f.choices || [];
    var known = choices.some(function (c) { return c.id === f.value; });
    return "<option value=\"\">Choisir une fiche…</option>"
      + (f.value && !known ? "<option value=\"" + esc(f.value) + "\" selected>" + esc(f.displayValue || f.value) + "</option>" : "")
      + choices.filter(function (c) { return c.id === f.value || refMatches(c, q); }).map(function (c) {
        return "<option value=\"" + esc(c.id) + "\"" + (c.id === f.value ? " selected" : "") + ">" + esc(c.label) + "</option>";
      }).join("");
  }
  function refSearch(f, id, ro) {
    if (ro || f.canChoose === false || (f.choices || []).length < REF_SEARCH) { return ""; }
    return "<input class=\"in refsearch\" type=\"search\" id=\"" + id + "-q\" data-refsearch=\"" + esc(f.label) + "\" autocomplete=\"off\""
      + " placeholder=\"Rechercher une fiche…\" aria-label=\"Rechercher une fiche de « " + esc(f.targetTitle || f.target) + " »\" aria-controls=\"" + id + "\">";
  }
  function referenceInput(f, id, err, ro) {
    var off = ro || f.canChoose === false;
    if (f.multiple) {
      var chosen = f.value || [];
      var items = (f.choices || []).map(function (c, k) {
        return "<li><label class=\"check\"><input type=\"checkbox\" id=\"" + id + "-c" + k + "\" data-refmulti=\"" + esc(f.label) + "\" value=\"" + esc(c.id) + "\""
          + (chosen.indexOf(c.id) >= 0 ? " checked" : "") + (off ? " disabled" : "") + ">" + esc(c.label) + "</label></li>";
      }).join("");
      return refSearch(f, id, ro)
        + "<div class=\"refmulti" + err + "\" id=\"" + id + "\" role=\"group\" aria-labelledby=\"" + id + "-name\" aria-describedby=\"" + id + "-ref\">"
        + (items ? "<ul class=\"refchecks\">" + items + "</ul>" : "") + "</div>"
        + "<p class=\"reflink\" id=\"" + id + "-ref\">" + referenceNote(f) + "</p>";
    }
    return refSearch(f, id, ro)
      + "<select class=\"in" + err + "\" id=\"" + id + "\" data-label=\"" + esc(f.label) + "\"" + (off ? " disabled" : "")
      + (err ? " aria-invalid=\"true\"" : "") + " aria-describedby=\"" + id + "-ref\">" + refOptions(f, "") + "</select>"
      + "<p class=\"reflink\" id=\"" + id + "-ref\">" + referenceNote(f) + "</p>";
  }
  function refName(f, refId) {
    var c = (f.choices || []).filter(function (x) { return x.id === refId; })[0];
    return c ? c.label : refId;
  }
  function referenceNote(f) {
    var doc = "« " + esc(f.targetTitle || f.target) + " »";
    if (f.canChoose === false) {
      return "Vous n’avez pas accès aux fiches de " + doc + (f.displayValue ? " ; choisie : « " + esc(f.displayValue) + " »." : ".");
    }
    if (f.multiple && f.value && f.value.length) {
      return plural(f.value.length, "fiche", "fiches") + " de " + doc + " : " + f.value.map(function (v) {
        return "<a href=\"" + dossierUrl(v) + "\">" + esc(refName(f, v)) + "</a>";
      }).join(", ");
    }
    if (f.value && !f.multiple) {
      return "Fiche de " + doc + " : <a href=\"" + dossierUrl(f.value) + "\">ouvrir « " + esc(f.displayValue || f.value) + " »</a>"
        + (f.link === "dynamique" ? " — les valeurs reprises suivent ses changements." : "");
    }
    if (!(f.choices || []).length) {
      return "Aucune fiche de " + doc + " pour l’instant : <a href=\"" + domainUrl(f.target) + "\">en créer une</a>.";
    }
    if (f.multiple) { return "Cochez les fiches de " + doc + " liées à ce dossier."; }
    return f.link === "dynamique"
      ? "Une fiche de " + doc + " ; ses valeurs sont reprises ici et suivent ses changements."
      : "Une fiche de " + doc + " ; ses valeurs sont recopiées ici, telles qu’au jour du choix.";
  }

  // Étape D : montants. Le pas de saisie suit les décimales de la devise
  // (1 pour l'Ariary, 0,01 pour l'Euro) ; l'affichage ajoute son symbole.
  function moneyStep(c) {
    var d = c && typeof c.decimals === "number" ? c.decimals : 2;
    return d ? (1 / Math.pow(10, d)).toFixed(d) : "1";
  }
  function fmtMoney(v, c) {
    if (typeof v !== "number") { return "—"; }
    var d = c && typeof c.decimals === "number" ? c.decimals : 2;
    return v.toLocaleString("fr-FR", { minimumFractionDigits: d, maximumFractionDigits: d }) + (c && c.symbol ? "\u00a0" + c.symbol : "");
  }
  function fmtValue(v, c) { return c ? fmtMoney(v, c) : fmtNumber(v); }

  // Étape D : une pièce jointe, une image ou une signature. Le fichier part
  // en base64 ; Pharo le vérifie d'après son contenu, le garde avec le
  // dossier et le sert à l'adresse fileUrl.
  function fileUrl(f) {
    return api("file?label=" + encodeURIComponent(f.label)) + "&v=" + encodeURIComponent(f.value && f.value.stamp || "");
  }
  function attachmentSummary(f) {
    var v = f.value;
    if (!v) { return ""; }
    if (f.type === "file") {
      return "<p class=\"att-file\"><a href=\"" + fileUrl(f) + "\" download=\"" + esc(v.name) + "\">" + esc(v.name) + "</a> <span class=\"att-size\">(" + esc(v.sizeText) + ")</span></p>";
    }
    return "<img class=\"" + (f.type === "signature" ? "sig-img" : "att-img") + "\" src=\"" + fileUrl(f) + "\" alt=\"" + esc(f.label + " : " + (f.type === "signature" ? "signature enregistrée" : v.name)) + "\">";
  }
  function attachmentInput(f, id, err, ro) {
    var v = f.value, inv = err ? " aria-invalid=\"true\"" : "";
    var html = "<div class=\"att\" data-att=\"" + esc(f.label) + "\">" + attachmentSummary(f);
    if (ro) {
      return html + "<p class=\"lockinfo\" id=\"" + id + "-lock\">Rempli : il ne se modifie plus.</p></div>";
    }
    var remove = v ? "<button type=\"button\" class=\"ghost small\" data-unattach=\"" + esc(f.label) + "\">" + (f.type === "signature" ? "Effacer la signature" : "Retirer") + "</button>" : "";
    if (f.type === "signature") {
      return html + (v ? "<div class=\"att-actions\">" + remove + "</div></div>" : "<div class=\"sig\">"
        + "<canvas class=\"sig-pad\" width=\"600\" height=\"180\" data-sigpad=\"" + esc(f.label) + "\" role=\"img\" aria-label=\"Cadre de signature : signez avec la souris ou le doigt\"></canvas>"
        + "<label class=\"sub-label\" for=\"" + id + "\">Ou tapez votre nom pour signer</label>"
        + "<input class=\"in" + (err ? " err" : "") + "\" type=\"text\" id=\"" + id + "\" data-signame=\"" + esc(f.label) + "\" autocomplete=\"off\" maxlength=\"60\"" + inv + ">"
        + "<div class=\"att-actions\"><button type=\"button\" class=\"ghost small\" data-sigclear=\"" + esc(f.label) + "\">Recommencer</button>"
        + "<button type=\"button\" class=\"primary small\" data-sigsave=\"" + esc(f.label) + "\">Enregistrer la signature</button></div></div></div>");
    }
    var accept = (f.accept || []).join(",");
    var hint = (f.type === "image" ? "PNG, JPEG ou WebP" : "PDF ou image PNG, JPEG, WebP") + ", " + (f.maxSizeText || "2 Mo") + " au plus.";
    return html + "<input class=\"in file" + (err ? " err" : "") + "\" type=\"file\" id=\"" + id + "\" data-file=\"" + esc(f.label) + "\" accept=\"" + esc(accept) + "\" aria-describedby=\"" + id + "-fhint\"" + inv + ">"
      + "<p class=\"maskinfo\" id=\"" + id + "-fhint\">" + (v ? "Choisir un autre fichier le remplace. " : "") + hint + "</p>"
      + (remove ? "<div class=\"att-actions\">" + remove + "</div>" : "") + "</div>";
  }

  function autoDisplay(d) {
    var i = d.levels.indexOf(d.level);
    return i <= 0 ? "question" : (i >= d.levels.length - 1 ? "page" : "etapes");
  }
  function display() { return state.display || autoDisplay(state.data); }
  function sectionOf(f) { return f.section || state.data.defaultSection; }
  // Les sections qui ont au moins un champ affiché : les étapes.
  function steps() {
    var d = state.data;
    return d.sections.filter(function (t) { return d.fields.some(function (f) { return sectionOf(f) === t; }); });
  }
  // Les champs affichés, dans l'ordre des sections : les questions.
  function questions() {
    var d = state.data;
    return d.sections.reduce(function (all, t) {
      return all.concat(d.fields.filter(function (f) { return sectionOf(f) === t; }));
    }, []);
  }
  function showsHelp() { return state.data.level === state.data.levels[0] || display() === "question"; }

  // Un tableau n'a pas de case unique : son nom est un titre, repris par le tableau.
  function labelTag(f, id, big) {
    if (f.type === "table" || f.type === "multiselect" || (f.type === "reference" && f.multiple)) {
      return "<span class=\"tlabel" + (big ? " qlabel" : "") + "\" id=\"" + id + "-name\">" + esc(f.label) + "</span>";
    }
    return "<label for=\"" + id + "\"" + (big ? " class=\"qlabel\" id=\"qTitle\"" : "") + ">" + esc(f.label) + "</label>";
  }
  function fmtNumber(v) {
    return typeof v === "number" ? v.toLocaleString("fr-FR", { maximumFractionDigits: 2 }) : "—";
  }
  function tableHtml(f, id) {
    var cols = f.columns || [], rows = f.value || [];
    var head = cols.map(function (c) {
      return "<th scope=\"col\"" + (c.type === "number" || c.type === "money" || c.type === "computed" ? " class=\"num\"" : "") + ">" + esc(c.label)
        + (c.currency ? " <span class=\"cur-h\">(" + esc(c.currency.symbol) + ")</span>" : "") + "</th>";
    }).join("") + "<th scope=\"col\" class=\"act\"><span class=\"sr-only\">Retirer</span></th>";
    var body = rows.map(function (row, r) {
      return "<tr>" + cols.map(function (c, k) {
        var v = row[c.label], name = esc(c.label + ", ligne " + (r + 1)), at = " data-row=\"" + r + "\" data-col=\"" + k + "\" aria-label=\"" + name + "\"";
        if (c.type === "computed") { return "<td class=\"num\"><output data-out=\"" + k + "\">" + esc(fmtValue(v, c.currency)) + "</output></td>"; }
        if (c.type === "select") {
          return "<td><select class=\"in\"" + at + "><option value=\"\">Choisir…</option>" + (c.options || []).map(function (o) {
            return "<option" + (o === v ? " selected" : "") + ">" + esc(o) + "</option>";
          }).join("") + "</select></td>";
        }
        var type = c.type === "number" ? "number\" step=\"any" : (c.type === "money" ? "number\" inputmode=\"decimal\" step=\"" + moneyStep(c.currency) : (c.type === "date" ? "date" : "text"));
        return "<td" + (c.type === "number" || c.type === "money" ? " class=\"num\"" : "") + "><input class=\"in\" type=\"" + type + "\" value=\"" + esc(v == null ? "" : v) + "\"" + at + "></td>";
      }).join("") + "<td class=\"act\"><button type=\"button\" class=\"ghost small\" data-delrow=\"" + r + "\" aria-label=\"Retirer la ligne " + (r + 1) + "\">✕</button></td></tr>";
    }).join("");
    return "<div class=\"tbl\" data-table=\"" + esc(f.label) + "\" id=\"" + id + "\">"
      // Le tableau peut défiler en largeur (téléphone) : la zone se prend au clavier.
      + "<div class=\"tbl-scroll\" role=\"region\" aria-labelledby=\"" + id + "-name\" tabindex=\"0\"><table aria-labelledby=\"" + id + "-name\"><thead><tr>" + head + "</tr></thead><tbody>"
      + (body || "<tr class=\"no-row\"><td colspan=\"" + (cols.length + 1) + "\">Aucune ligne pour l’instant.</td></tr>")
      + "</tbody></table></div>"
      + "<button type=\"button\" class=\"ghost small add-row\" data-addrow>+ Ajouter une ligne</button></div>";
  }
  function condStar(f) {
    return f.condition && f.condition.effect === "required" && !f.required
      ? "<span class=\"req cond-req\" title=\"Obligatoire dans ce cas\" hidden>*</span>" : "";
  }
  function renderCell(f, big) {
    var d = state.data, i = d.fields.indexOf(f), id = "f" + i, sel = f.label === state.focus;
    var expl = f.explanations[d.level] || "";
    var below = state.errors[f.label]
      ? "<p class=\"error\" role=\"alert\">" + esc(state.errors[f.label]) + "</p>"
      : (showsHelp() && expl ? "<p class=\"help\">" + esc(expl) + "</p>" : "");
    var wide = f.type === "table" || f.width === "large" ? " wide" : "";
    // M04 : la description du champ, sous son libellé.
    var desc = f.description ? "<p class=\"fdesc\">" + esc(f.description) + "</p>" : "";
    if (big) {
      return "<div class=\"cell big" + wide + "\" data-focus=\"" + esc(f.label) + "\">"
        + "<div class=\"lrow\">" + labelTag(f, id, true)
        + (f.required ? "<span class=\"req\" title=\"Obligatoire\">*</span>" : "") + condStar(f) + "</div>"
        + desc + inputFor(f, id) + below + "</div>";
    }
    return "<div class=\"cell" + wide + (sel ? " sel" : "") + "\" data-focus=\"" + esc(f.label) + "\">"
      + "<div class=\"lrow\">" + labelTag(f, id, false)
      + (f.required ? "<span class=\"req\" title=\"Obligatoire\">*</span>" : "") + condStar(f)
      + "<button type=\"button\" class=\"why\" data-why=\"" + esc(f.label) + "\" aria-expanded=\"" + sel + "\">Pourquoi ?</button></div>"
      + desc + inputFor(f, id) + below
      + "<div class=\"inline\"><strong>" + esc(cap(d.level)) + " :</strong> " + esc(expl || "Pas d’explication pour ce niveau.") + "</div>"
      + "</div>";
  }

  function hiddenNotes(hidden) {
    var groups = {};
    hidden.forEach(function (h) { (groups[h.reason] = groups[h.reason] || []).push(h.label); });
    return Object.keys(groups).map(function (r) {
      return "<p class=\"note\">" + EYE + "<span><b>" + esc(groups[r].join(", ")) + "</b> — " + esc(r) + "</span></p>";
    }).join("");
  }

  function renderSection(title, headingFocus) {
    var d = state.data;
    var fields = d.fields.filter(function (f) { return sectionOf(f) === title; });
    var hidden = d.hidden.filter(function (h) { return (h.section || d.defaultSection) === title; });
    if (!fields.length && !hidden.length) { return ""; }
    var total = fields.length + hidden.length;
    var count = hidden.length ? fields.length + " sur " + total : total + (total > 1 ? " champs" : " champ");
    var cells = fields.map(function (f) { return renderCell(f, false); }).join("");
    var notes = hiddenNotes(hidden);
    return "<section class=\"card\" id=\"sec-" + d.sections.indexOf(title) + "\" aria-label=\"" + esc(title) + "\"><header><span class=\"sec-n\" aria-hidden=\"true\">" + (d.sections.indexOf(title) + 1) + "</span><h2" + (headingFocus ? " tabindex=\"-1\" id=\"stepTitle\"" : "") + ">" + esc(title) + "</h2><span class=\"count\">" + count + "</span></header>"
      + (cells ? "<div class=\"grid\">" + cells + "</div>" : "")
      + (notes ? "<div class=\"hidden-notes" + (cells ? " sep" : "") + "\">" + notes + "</div>" : "")
      + "</section>";
  }

  function renderSections() {
    return state.data.sections.map(function (t) { return renderSection(t, false); }).join("");
  }

  // Sommaire de la page entière (grands écrans).
  function renderToc() {
    var d = state.data;
    var items = d.sections.map(function (t, i) {
      var n = d.fields.filter(function (f) { return sectionOf(f) === t; }).length;
      var h = d.hidden.filter(function (x) { return (x.section || d.defaultSection) === t; }).length;
      if (!n && !h) { return ""; }
      return "<li><a href=\"#sec-" + i + "\" data-sec=\"" + i + "\"><span class=\"toc-n\" aria-hidden=\"true\">" + (i + 1) + "</span><span class=\"toc-t\">" + esc(t) + "</span><span class=\"count\">" + n + "</span></a></li>";
    }).join("");
    return "<p class=\"over\">Sommaire</p><ol>" + items + "</ol>";
  }

  function progress(label, n, total) {
    return "<div class=\"progress\"><p class=\"plabel\" id=\"progressLabel\">" + label + "</p>"
      + "<progress max=\"" + total + "\" value=\"" + n + "\" aria-labelledby=\"progressLabel\"></progress></div>";
  }
  function nothingShown() {
    return "<div class=\"empty\"><p>Aucun champ affiché dans ce contexte.</p></div>";
  }

  // Étapes : une section par écran.
  function renderSteps() {
    var list = steps();
    if (!list.length) { return nothingShown() + renderHiddenOnly(); }
    state.step = Math.max(0, Math.min(state.step, list.length - 1));
    var n = state.step, last = n === list.length - 1;
    var pills = "<ol class=\"steps\" aria-label=\"Étapes\">" + list.map(function (t, i) {
      return "<li><button type=\"button\" data-step=\"" + i + "\"" + (i === n ? " aria-current=\"step\"" : "") + (i < n ? " class=\"done\"" : "") + ">"
        + "<span class=\"num\" aria-hidden=\"true\">" + (i + 1) + "</span>" + esc(t) + "</button></li>";
    }).join("") + "</ol>";
    return pills + progress("Étape " + (n + 1) + " sur " + list.length + " — " + esc(list[n]), n + 1, list.length)
      + renderSection(list[n], true)
      + (last ? renderHiddenOnly() : "")
      + "<div class=\"stepnav\"><button type=\"button\" class=\"ghost\" data-go=\"-1\"" + (n ? "" : " disabled") + ">Précédent</button>"
      + (last ? "<button type=\"button\" class=\"primary\" data-finish>Enregistrer le dossier</button>"
        : "<button type=\"button\" class=\"primary\" data-go=\"1\">Suivant : " + esc(list[n + 1]) + "</button>")
      + "</div>";
  }
  // Les sections dont tous les champs sont masqués à ce niveau : annoncées à la fin.
  function renderHiddenOnly() {
    var d = state.data, list = steps();
    return d.sections.filter(function (t) { return list.indexOf(t) < 0; }).map(function (t) { return renderSection(t, false); }).join("");
  }

  // Une question par écran : grande, avec son explication.
  // Une réponse, lisible : pour le récapitulatif.
  function answerText(f) {
    var v = f.value;
    if (f.type === "boolean") { return v ? "Oui" : "Non"; }
    if (v == null || v === "" || (Array.isArray(v) && !v.length)) { return ""; }
    if (f.type === "password") { return "••••••"; }
    if (f.type === "table") { return plural(v.length, "ligne", "lignes"); }
    if (f.type === "signature") { return "Signé"; }
    if (f.type === "file" || f.type === "image") { return v.name || "Fichier joint"; }
    if (f.type === "money" || (f.type === "computed" && f.currency)) { return fmtMoney(v, f.currency); }
    if (typeof v === "number") { return fmtNumber(v); }
    if (f.type === "date") { return frDate(v); }
    if (Array.isArray(v)) { return v.join(", "); }
    if (typeof v === "object") { return v.title || v.id || ""; }
    return String(v);
  }
  // Après la dernière question : relire ses réponses avant d'enregistrer (comme GOV.UK).
  function renderReview(list) {
    var d = state.data, rows = list.map(function (f, i) {
      var text = answerText(f), missing = !text && f.required;
      return "<div class=\"rv-row" + (missing ? " missing" : "") + "\"><dt>" + esc(f.label) + "</dt>"
        + "<dd class=\"rv-val\">" + (text ? esc(text) : "<span class=\"" + (missing ? "rv-miss" : "rv-none") + "\">" + (missing ? "À remplir" : "Non renseigné") + "</span>") + "</dd>"
        + "<dd class=\"rv-act\">" + (f.type === "computed" ? "" : "<button type=\"button\" class=\"ghost small\" data-q=\"" + i + "\">Modifier<span class=\"sr-only\"> : " + esc(f.label) + "</span></button>") + "</dd></div>";
    }).join("");
    var missing = list.filter(function (f) { return f.required && !answerText(f); }).length;
    return "<section class=\"card qcard review\" aria-labelledby=\"reviewTitle\">"
      + progress("Récapitulatif", list.length, list.length)
      + "<h2 class=\"rv-title\" id=\"reviewTitle\" tabindex=\"-1\">Vérifiez vos réponses</h2>"
      + "<p class=\"sub\">" + (missing ? (missing > 1 ? missing + " réponses obligatoires manquent." : "1 réponse obligatoire manque.") : "Relisez vos réponses, puis enregistrez le dossier.") + "</p>"
      + "<dl class=\"rv-list\">" + rows + "</dl>"
      + "<div class=\"stepnav\"><button type=\"button\" class=\"ghost\" data-go=\"-1\">Précédent</button>"
      + "<button type=\"button\" class=\"primary\" data-finish>Enregistrer le dossier</button></div></section>"
      + (d.hidden.length ? "<div class=\"card hidden-notes\">" + hiddenNotes(d.hidden) + "</div>" : "");
  }
  function renderQuestion() {
    var d = state.data, list = questions();
    if (!list.length) { return nothingShown(); }
    state.q = Math.max(0, Math.min(state.q, list.length));
    if (state.q === list.length) { state.fromReview = false; return renderReview(list); }
    var n = state.q, f = list[n], last = n === list.length - 1;
    state.focus = f.label;
    return "<section class=\"card qcard\" aria-labelledby=\"" + (f.type === "table" ? "f" + d.fields.indexOf(f) + "-name" : "qTitle") + "\">"
      + progress("Question " + (n + 1) + " sur " + list.length, n + 1, list.length)
      + "<p class=\"over\">" + esc(sectionOf(f)) + "</p>"
      + renderCell(f, true)
      + "<div class=\"stepnav\"><button type=\"button\" class=\"ghost\" data-go=\"-1\"" + (n ? "" : " disabled") + ">Précédent</button>"
      + (state.fromReview ? "<button type=\"button\" class=\"primary\" data-go=\"" + (list.length - n) + "\">Revenir au récapitulatif</button>"
        : "<button type=\"button\" class=\"primary\" data-go=\"1\">" + (last ? "Vérifier vos réponses" : "Suivant") + "</button>")
      + "</div></section>";
  }

  function renderForm() {
    var mode = display();
    $("formBody").setAttribute("data-display", mode);
    $("sections").innerHTML = mode === "page" ? renderSections() : (mode === "etapes" ? renderSteps() : renderQuestion());
    $("toc").innerHTML = mode === "page" ? renderToc() : "";
    $("toc").hidden = mode !== "page";
    $("side").hidden = mode === "question";
    if (mode !== "question") { $("side").innerHTML = renderSide(); }
    lockForm();
    applyConditions();
    updateFill();
    requestAnimationFrame(watchToc);
  }
  /* Progression de la saisie : les champs remplis parmi ceux à remplir
     (hors calculs, cases à cocher et champs masqués par une condition). */
  function filled(v) { return v != null && v !== "" && !(Array.isArray(v) && !v.length); }
  function updateFill() {
    var d = state.data;
    if (!d || !$("fillState")) { return; }
    var list = d.fields.filter(function (f) {
      return f.type !== "computed" && f.type !== "boolean" && !(f.condition && f.condition.effect === "visible" && !conditionHolds(f.condition));
    });
    var n = list.filter(function (f) { return filled(f.value); }).length, pct = list.length ? Math.round(n * 100 / list.length) : 100;
    $("fillState").hidden = !list.length;
    $("fillState").classList.toggle("full", n === list.length);
    $("fillRing").setAttribute("stroke-dasharray", pct + " 100");
    $("fillText").textContent = list.length > 1 ? n + " sur " + list.length + " champs remplis" : n + " sur " + list.length + " champ rempli";
  }
  // Après chaque saisie envoyée à Pharo, la progression suit.
  ["change", "focusout", "click"].forEach(function (type) {
    $("formView").addEventListener(type, function () {
      setTimeout(function () { lastWrite.then(updateFill, updateFill); }, 0);
    });
  });
  // Sommaire de la page entière : la section à l'écran est marquée.
  // La dernière section commencée sous l'en-tête ; en bas de page, la dernière.
  var tocFrame = 0;
  function watchToc() {
    if (!state.data || display() !== "page" || $("formView").hidden || $("formContent").hidden) { return; }
    var list = document.querySelectorAll("#sections > section.card[id^=sec-]");
    if (!list.length) { return; }
    var current = list[0];
    var bottom = window.innerHeight + window.scrollY >= document.documentElement.scrollHeight - 4;
    list.forEach(function (s) { if (s.getBoundingClientRect().top < 140) { current = s; } });
    if (bottom) { current = list[list.length - 1]; }
    var i = current.id.replace("sec-", "");
    document.querySelectorAll("#toc a").forEach(function (a) {
      if (a.getAttribute("data-sec") === i) { a.setAttribute("aria-current", "location"); } else { a.removeAttribute("aria-current"); }
    });
  }
  window.addEventListener("scroll", function () {
    if (tocFrame) { return; }
    tocFrame = requestAnimationFrame(function () { tocFrame = 0; watchToc(); });
  }, { passive: true });
  /* M08 : un champ affiché, ou rendu obligatoire, selon la valeur d'un
     autre (le serveur fait la même vérification à l'enregistrement). */
  function condValue(v) {
    if (v === true) { return "oui"; }
    if (v === false) { return "non"; }
    return v == null ? "" : String(v);
  }
  function conditionHolds(c) {
    var g = field(c.field), v = g ? g.value : null;
    var blank = v == null || v === "" || (Array.isArray(v) && !v.length);
    if (c.op === "rempli") { return !blank; }
    if (c.op === "vide") { return blank; }
    var same = condValue(v).trim().toLowerCase() === String(c.value || "").trim().toLowerCase();
    return c.op === "egal" ? same : !same;
  }
  function applyConditions() {
    if (!state.data) { return; }
    state.data.fields.forEach(function (f) {
      if (!f.condition) { return; }
      var holds = conditionHolds(f.condition);
      document.querySelectorAll(".cell").forEach(function (cell) {
        if (cell.getAttribute("data-focus") !== f.label) { return; }
        if (f.condition.effect === "visible") { cell.hidden = !holds; }
        var star = cell.querySelector(".cond-req");
        if (star) { star.hidden = !holds; }
      });
    });
  }

  // Champ(s) de l'écran courant refusé(s) : on reste sur l'écran.
  function screenHasError() {
    var mode = display(), labels;
    if (mode === "etapes") {
      var t = steps()[state.step];
      labels = state.data.fields.filter(function (f) { return sectionOf(f) === t; }).map(function (f) { return f.label; });
    } else {
      var q = questions()[state.q];
      labels = q ? [q.label] : [];
    }
    return labels.some(function (l) { return state.errors[l]; });
  }
  function moveTo(step) {
    if (display() === "etapes") { state.step = step; } else { state.q = step; }
    renderForm();
    var target = display() === "etapes" ? $("stepTitle") : (document.querySelector(".cell.big [data-label]") || $("reviewTitle"));
    if (target) { target.focus(); }
    $("formContent").scrollIntoView({ block: "start" });
  }
  function go(delta) {
    var a = document.activeElement;
    if (a && a.hasAttribute && a.hasAttribute("data-label")) { a.blur(); }
    // On attend la saisie en cours : une valeur refusée garde l'écran.
    lastWrite.then(function () {
      if (delta >= 0 && screenHasError()) {
        var bad = document.querySelector("#sections [aria-invalid=true]");
        if (bad) { bad.focus(); }
        return;
      }
      // 0 : dernier écran, « Enregistrer le dossier ».
      if (delta === 0) { $("save").click(); return; }
      moveTo((display() === "etapes" ? state.step : state.q) + delta);
    });
  }
  function writeUrl() {
    var q = new URLSearchParams(location.search);
    q.set("level", state.level);
    if (state.display) { q.set("affichage", state.display); } else { q.delete("affichage"); }
    history.replaceState(null, "", location.pathname + "?" + q.toString());
  }

  function renderSide() {
    var d = state.data, f = field(state.focus);
    var psiOn = d.psi && can("publication") && !(d.workflow && d.workflow.locked);
    var html = "";
    if (f) {
      var badges = "<span class=\"badge" + (f.required ? " req" : "") + "\">" + (f.required ? "Obligatoire" : "Facultatif") + "</span>"
        + "<span class=\"badge\">" + esc(TYPES[f.type] || f.type) + "</span>"
        + (f.requiredLevel ? "<span class=\"badge\">Dès le niveau " + esc(cap(f.requiredLevel)) + "</span>" : "")
        + (f.psiCreated ? "<span class=\"badge psi\">Créé par Ψ</span>" : "");
      var expl = d.levels.map(function (lv) {
        var t = f.explanations[lv], cur = lv === d.level;
        return "<div class=\"expl" + (cur ? " cur" : "") + "\"><p class=\"lv\">" + esc(cap(lv)) + (cur ? " · votre niveau" : "") + "</p>"
          + "<p class=\"tx" + (t ? "" : " none") + "\">" + esc(t || "Pas d’explication pour ce niveau.") + "</p></div>";
      }).join("");
      var cmds = [["rename", "Renommer…"], ["level", "Changer le niveau…"], ["explain", "Modifier l’explication…"], ["remove", "Supprimer le champ"]];
      html += "<div class=\"blk\"><p class=\"over\">Pourquoi ce champ ?</p><p class=\"fname\">" + esc(f.label) + "</p><div class=\"badges\">" + badges + "</div></div>"
        + "<div class=\"blk tight\">" + expl + "</div>"
        + "<div class=\"blk list\"><p class=\"over\">Modifier ce champ (Ψ)</p>"
        + cmds.map(function (c) { return "<button type=\"button\" class=\"cmd\" data-cmd=\"" + c[0] + "\"" + (psiOn ? "" : " disabled") + "><i aria-hidden=\"true\">Ψ</i>" + c[1] + "</button>"; }).join("")
        + "</div>";
    } else {
      html += "<div class=\"blk\"><p class=\"over\">Pourquoi ce champ ?</p><p class=\"small flush\">Aucun champ affiché dans ce contexte.</p></div>";
    }
    html += "<div class=\"blk list\"><p class=\"over psi\">Réflexivité Ψ</p>"
      + "<button type=\"button\" class=\"cmd\" data-cmd=\"create\"" + (psiOn ? "" : " disabled") + "><i aria-hidden=\"true\">+</i>Créer un champ…</button>"
      + "<button type=\"button\" class=\"cmd\" data-cmd=\"undo\"" + (psiOn && d.canUndo ? "" : " disabled") + "><i aria-hidden=\"true\">↶</i>Annuler la dernière modification</button>"
      + "<p class=\"small\">" + esc(d.lastChange ? "Dernière : " + d.lastChange : "Aucune modification du modèle.") + "</p>"
      + (psiOn ? "" : "<p class=\"small\">" + (d.workflow && d.workflow.locked
        ? "Ce dossier est « " + esc(d.workflow.statusTitle) + " » : sa structure ne change plus."
        : can("publication")
        ? "Réservé au niveau " + esc(cap(d.levels[d.levels.length - 1])) + "."
        : "Votre rôle (" + esc(me.roleTitle) + ") ne permet pas de modifier la structure.") + "</p>")
      + "</div>";
    return html;
  }

  function renderStatus() {
    var n = Object.keys(state.errors).length, p = Object.keys(pending).length;
    var s = $("status");
    s.className = "status" + (n ? " bad" : (p ? " warn" : ""));
    s.textContent = n ? n + " saisie(s) refusée(s) (" + Object.keys(state.errors).join(", ") + ")"
      : (p ? p + " saisie(s) en attente d’envoi" : "Toutes les valeurs sont valides");
    $("save").disabled = n > 0 || p > 0 || saving;
  }

  function render() {
    var d = state.data;
    $("levels").innerHTML = d.levels.map(function (lv) {
      return "<button type=\"button\" data-level=\"" + lv + "\" aria-pressed=\"" + (lv === d.level) + "\">" + esc(cap(lv)) + "</button>";
    }).join("");
    $("requiredOnly").checked = state.requiredOnly;
    $("count").textContent = d.context + " · " + plural(d.fields.length, "champ affiché", "champs affichés") + ", " + plural(d.hidden.length, "masqué", "masqués");
    renderDossierState(d.dossier);
    renderBacklinks(d.backlinks || []);
    renderFlow(d.workflow);
    renderNotCarried(d.notCarried || [], !!(d.workflow && d.workflow.locked));
    renderUpgrade(d.upgrade);
    if ($("dossierJournal").open) { loadDossierJournal(); }
    $("a4Link").href = dossierUrl(dossierId) + "/a4?level=" + encodeURIComponent(d.level);
    if (d.dossier && d.dossier.model) {
      $("crumbDomain").textContent = d.title;
      $("crumbDomain").href = domainUrl(d.dossier.model);
      $("crumbSectorWrap").hidden = !d.dossier.sector;
      if (d.dossier.sector) { $("crumbSector").textContent = d.dossier.sectorTitle; $("crumbSector").href = sectorUrl(d.dossier.sector); }
    }
    $("title").textContent = d.title;
    document.title = d.title + " — AXΨL";
    $("display").options[0].textContent = "Selon le niveau (" + DISPLAYS[autoDisplay(d)] + ")";
    $("display").value = state.display || "";
    renderForm();
    renderStatus();
    // Tout apparaît d'un coup, à la place des blocs de chargement : rien ne bouge.
    $("formLoading").hidden = true;
    $("formContent").hidden = false;
  }

  /* EX-08-09 — les valeurs qu'une nouvelle version du document n'a pas
     reprises : jamais perdues, en lecture seule ; les recopier ou les ignorer. */
  function renderNotCarried(list, locked) {
    $("ncBox").hidden = !list.length;
    $("ncList").innerHTML = list.map(function (v) {
      var versions = v.from && v.to ? "Version " + v.from + " → version " + v.to : "";
      return "<li><div class=\"nc-main\"><p><strong>" + esc(v.label) + "</strong></p>"
        + "<p class=\"nc-value\" id=\"ncValue-" + v.id + "\">" + esc(v.text || "—") + "</p>"
        + "<p class=\"nc-meta\">" + [esc(v.reason || ""), versions, v.pending ? "Gardée à l’enregistrement du dossier" : ""].filter(Boolean).join(" · ") + "</p></div>"
        + "<div class=\"nc-acts\"><button type=\"button\" class=\"ghost small\" data-nccopy=\"" + v.id + "\" aria-label=\"Copier la valeur de " + esc(v.label) + "\">Copier</button>"
        + (locked ? "" : "<button type=\"button\" class=\"ghost small\" data-ncignore=\"" + v.id + "\" aria-label=\"Ignorer la valeur de " + esc(v.label) + "\">Ignorer</button>")
        + "</div></li>";
    }).join("");
  }
  /* EX-08-06 — une version plus récente du modèle que ce brouillon n'a pas
     prise seul (la matrice de compatibilité demande sa confirmation) :
     ce qui changerait pour lui, et le bouton pour y passer. */
  function changeText(c) { return (c.label ? "« " + c.label + " » : " : "") + c.detail; }
  function renderUpgrade(u) {
    $("upgradeBox").hidden = !u;
    if (!u) { return; }
    var mine = u.changes.filter(function (c) { return c.confirm; });
    $("upgradeText").textContent = "Le modèle est en version " + u.to + " ; ce dossier est en version " + u.from
      + ". Il n’y passe pas seul : " + (mine.length > 1 ? "ces modifications demandent" : "cette modification demande") + " votre confirmation.";
    $("upgradeList").innerHTML = u.changes.map(function (c) {
      return "<li" + (c.confirm ? " class=\"confirm\"" : "") + ">" + esc(changeText(c)) + "</li>";
    }).join("");
    $("upgradeGo").textContent = "Passer à la version " + u.to;
  }
  $("upgradeGo").addEventListener("click", function () {
    post(api("migrate")).then(function (r) {
      if (r.offline) { return; }
      if (r.error) { toast(r.error); return; }
      toast("Le dossier est passé à la version " + r.modelVersion + " du modèle.");
      reloadView();
    });
  });
  $("ncList").addEventListener("click", function (e) {
    var copy = e.target.closest("[data-nccopy]"), ignore = e.target.closest("[data-ncignore]");
    if (copy) {
      var v = (state.data.notCarried || []).filter(function (x) { return String(x.id) === copy.getAttribute("data-nccopy"); })[0];
      if (!v) { return; }
      var done = function () { toast("Valeur copiée : collez-la dans le champ de votre choix."); };
      var select = function () {
        var r = document.createRange();
        r.selectNodeContents($("ncValue-" + v.id));
        window.getSelection().removeAllRanges();
        window.getSelection().addRange(r);
        toast("La valeur est sélectionnée : copiez-la avec Ctrl+C.");
      };
      if (navigator.clipboard && window.isSecureContext) { navigator.clipboard.writeText(v.text || "").then(done, select); } else { select(); }
      return;
    }
    if (ignore) {
      post(api("not-carried/" + encodeURIComponent(ignore.getAttribute("data-ncignore")) + "/ignore")).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        toast("Valeur ignorée : elle reste gardée dans le dossier.");
        reloadView();
      });
    }
  });

  // « Lié à » : les fiches d'autres documents qui citent ce dossier.
  function renderBacklinks(links) {
    var box = $("backlinks");
    box.hidden = !links.length;
    box.innerHTML = links.length ? "Lié à : " + links.map(function (l) {
      return "<a href=\"" + dossierUrl(l.id) + "\">" + esc(l.id) + "</a> <span class=\"muted\">(" + esc(l.modelTitle) + ")</span>";
    }).join(", ") : "";
  }

  function focusField(label) {
    if (state.focus === label) { return; }
    state.focus = label;
    document.querySelectorAll(".cell").forEach(function (c) {
      var on = c.getAttribute("data-focus") === label;
      c.classList.toggle("sel", on);
      var w = c.querySelector(".why");
      if (w) { w.setAttribute("aria-expanded", on); }
    });
    $("side").innerHTML = renderSide();
  }

  var lastWrite = Promise.resolve();
  function write(el) {
    var label = el.getAttribute("data-label"), f = field(label), value;
    if (el.type === "checkbox") { value = el.checked; }
    else if (f.type === "number" || f.type === "integer" || f.type === "money") { value = el.value === "" ? null : Number(el.value); }
    else if (f.type === "select" || f.type === "date" || f.type === "datetime" || f.type === "reference") { value = el.value === "" ? null : el.value; }
    else { value = el.value; }
    lastWrite = post(api("field"), { label: label, value: value }).then(function (r) {
      var cell = el.closest(".cell");
      var old = cell.querySelector(".error, .help, .pending");
      if (old) { old.remove(); }
      if (r.offline) {
        pending[label] = value;
        var w = document.createElement("p");
        w.className = "pending"; w.textContent = "Pas encore envoyé : sera envoyé dès que Pharo répond.";
        el.closest(".check") ? el.closest(".check").after(w) : el.after(w);
        renderStatus();
        return;
      }
      delete pending[label];
      if (r.error) { state.errors[label] = r.error; } else {
        delete state.errors[label]; markUnsaved(); applyUpdates(r.updates);
        // La valeur gardée par Pharo : un identifiant remis au format, un courriel sans espaces.
        f.value = Object.prototype.hasOwnProperty.call(r, "value") && f.type !== "password" ? r.value : value;
        if ((f.type === "identifier" || f.type === "email" || f.type === "phone") && el.value !== (f.value || "")) { el.value = f.value || ""; }
        if (f.type === "reference") { referenceChosen(f, el, r.copied); }
        applyConditions();
      }
      el.classList.toggle("err", !!r.error);
      if (r.error) {
        el.setAttribute("aria-invalid", "true");
        var p = document.createElement("p");
        p.className = "error"; p.setAttribute("role", "alert"); p.textContent = r.error;
        el.closest(".check") ? el.closest(".check").after(p) : el.after(p);
      } else {
        el.removeAttribute("aria-invalid");
        var expl = f.explanations[state.data.level];
        if (showsHelp() && expl) {
          var h = document.createElement("p"); h.className = "help"; h.textContent = expl;
          el.closest(".check") ? el.closest(".check").after(h) : el.after(h);
        }
      }
      renderStatus();
    });
  }

  // Une fiche choisie : son nom, son lien, et les valeurs recopiées dans les cases.
  function referenceChosen(f, el, copied) {
    var chosen = (f.choices || []).filter(function (c) { return c.id === f.value; })[0];
    f.displayValue = f.value ? (chosen ? chosen.label : f.value) : null;
    var note = $(el.id + "-ref");
    if (note) { note.innerHTML = referenceNote(f); }
    var names = Object.keys(copied || {});
    names.forEach(function (label) {
      var g = field(label);
      if (!g) { return; }
      g.value = copied[label];
      delete state.errors[label];
      document.querySelectorAll("[data-label]").forEach(function (box) {
        if (box.getAttribute("data-label") !== label) { return; }
        if (box.type === "checkbox") { box.checked = g.value === true; } else { box.value = g.value == null ? "" : g.value; }
        box.classList.remove("err");
        box.removeAttribute("aria-invalid");
        var cell = box.closest(".cell"), old = cell && cell.querySelector(".error");
        if (old) { old.remove(); }
      });
    });
    if (names.length) { toast(plural(names.length, "valeur recopiée", "valeurs recopiées") + " depuis « " + f.displayValue + " »."); }
    // M07 : lien dynamique : les champs repris passent en lecture seule (ou s'ouvrent si on retire la fiche).
    if (f.link === "dynamique") { load(); }
  }

  // Les calculs et les tableaux recalculés par Pharo après une saisie.
  function applyUpdates(updates) {
    Object.keys(updates || {}).forEach(function (label) {
      var f = field(label);
      if (!f) { return; }
      if (f.type === "table" && Array.isArray(f.value) && Array.isArray(updates[label])) {
        // Seules les colonnes calculées viennent de Pharo : les cases saisies
        // restent celles de la page (une saisie peut être partie depuis).
        f.value.forEach(function (row, r) {
          var server = updates[label][r] || {};
          f.columns.forEach(function (c) { if (c.type === "computed") { row[c.label] = server[c.label] === undefined ? null : server[c.label]; } });
        });
      } else {
        f.value = updates[label];
      }
      if (f.type === "computed") {
        document.querySelectorAll("[data-computed]").forEach(function (o) {
          if (o.getAttribute("data-computed") === label) { o.textContent = fmtValue(f.value, f.currency); }
        });
      }
      if (f.type === "table") {
        var box = tableBox(label);
        if (!box) { return; }
        box.querySelectorAll("tbody tr").forEach(function (tr, r) {
          tr.querySelectorAll("[data-out]").forEach(function (o) {
            var row = f.value[r] || {};
            var col = f.columns[Number(o.getAttribute("data-out"))];
            o.textContent = fmtValue(row[col.label], col.currency);
          });
        });
      }
    });
  }
  function tableBox(label) {
    return Array.prototype.filter.call(document.querySelectorAll("[data-table]"), function (b) { return b.getAttribute("data-table") === label; })[0];
  }
  // Un tableau s'envoie en entier (ses colonnes saisies) ; Pharo renvoie les calculs.
  // Les envois d'un tableau partent l'un après l'autre : chacun porte tout
  // le tableau, lu au moment de partir. Envoyés ensemble, une réponse
  // ancienne pouvait arriver la dernière et effacer une saisie plus récente.
  var tableQueue = Promise.resolve();
  function writeTable(box, focusAfter) {
    var label = box.getAttribute("data-table"), f = field(label), rows;
    tableQueue = tableQueue.then(function () {
      rows = (f.value || []).map(function (row) {
        var out = {};
        f.columns.forEach(function (c) { if (c.type !== "computed") { out[c.label] = row[c.label] == null ? null : row[c.label]; } });
        return out;
      });
      return post(api("field"), { label: label, value: rows });
    }).then(function (r) {
      var cell = box.closest(".cell"), old = cell && cell.querySelector(":scope > .error, :scope > .help, :scope > .pending");
      if (old) { old.remove(); }
      if (r.offline) {
        pending[label] = rows;
        var w = document.createElement("p");
        w.className = "pending"; w.textContent = "Pas encore envoyé : sera envoyé dès que Pharo répond.";
        box.after(w);
        renderStatus();
        return;
      }
      delete pending[label];
      if (r.error) {
        state.errors[label] = r.error;
        var p = document.createElement("p");
        p.className = "error"; p.setAttribute("role", "alert"); p.textContent = r.error;
        box.after(p);
      } else {
        delete state.errors[label];
        markUnsaved();
        applyUpdates(r.updates);
      }
      renderStatus();
      if (focusAfter) { focusAfter(); }
    }).catch(function () {});
    lastWrite = tableQueue;
  }
  function redrawTable(box, focusSelector) {
    var f = field(box.getAttribute("data-table"));
    var wrap = document.createElement("div");
    wrap.innerHTML = tableHtml(f, box.id);
    var fresh = wrap.firstChild;
    box.replaceWith(fresh);
    var target = focusSelector && fresh.querySelector(focusSelector);
    if (target) { target.focus(); }
    return fresh;
  }
  document.addEventListener("click", function (e) {
    var add = e.target.closest("[data-addrow]"), del = e.target.closest("[data-delrow]");
    if (!add && !del) { return; }
    var box = e.target.closest("[data-table]"), f = field(box.getAttribute("data-table"));
    f.value = (f.value || []).slice();
    if (add) {
      f.value.push({});
      box = redrawTable(box, "tbody tr:last-child [data-col]");
    } else {
      f.value.splice(Number(del.getAttribute("data-delrow")), 1);
      box = redrawTable(box, "[data-addrow]");
    }
    writeTable(box);
  });

  /* Ψ optimiste : la modification s'affiche tout de suite, d'après ce que
     Pharo va faire (predict), puis Pharo confirme. S'il refuse, l'écran
     revient tel qu'il était. Les commandes partent dans l'ordre (une
     annulation ne double jamais la création qu'elle annule). La pastille
     donne les trois temps : à l'écran, confirmé par Pharo, et dans le
     moteur Ψ lui-même. */
  var psiQueue = Promise.resolve(), psiWaiting = 0, psiBefore = [];
  function copyData(d) { return JSON.parse(JSON.stringify(d)); }
  function ms(x) { return x < 10 ? x.toFixed(1).replace(".", ",") : String(Math.round(x)); }
  // Annuler : l'écran d'avant la dernière modification Ψ faite ici, avec
  // les valeurs saisies depuis.
  function undoScreen(back) {
    return function (data) {
      var values = {}, keep = state.focus;
      data.fields.forEach(function (x) { values[x.label] = x.value; });
      Object.keys(data).forEach(function (k) { delete data[k]; });
      Object.assign(data, copyData(back));
      data.fields.forEach(function (x) { if (Object.prototype.hasOwnProperty.call(values, x.label)) { x.value = values[x.label]; } });
      if (!data.fields.some(function (x) { return x.label === keep; })) { state.focus = data.fields.length ? data.fields[0].label : null; }
    };
  }
  function psi(path, body, done, predict) {
    var t0 = performance.now(), before = null, gen = navGen, back = null;
    if (predict === "undo") {
      back = psiBefore.pop() || null;
      predict = back && undoScreen(back);
    }
    if (predict && state.data) {
      before = copyData(state.data);
      try {
        predict(state.data);
        state.data.canUndo = true;
        state.data.lastChange = done;
        render();
      } catch {
        state.data = before;
        before = null;
        render();
      }
    }
    var shown = performance.now() - t0;
    if (before) {
      if (!back) { psiBefore.push(before); }
      document.documentElement.setAttribute("data-psi-ms", ms(shown));
      liveNote("Ψ à l’écran en " + ms(shown) + " ms · Pharo confirme…");
    }
    psiWaiting++;
    psiQueue = psiQueue.then(function () { return post(api(path), body); }).then(function (r) {
      psiWaiting--;
      if (gen !== navGen) { return; }
      var total = performance.now() - t0;
      if (r.error) {
        // Refusé : l'écran revient tel qu'il était (Pharo a le dernier mot).
        if (before) { if (back) { psiBefore.push(back); } else { psiBefore.pop(); } state.data = before; render(); }
        toast("Ψ refusé : " + r.error + (before ? " L’écran est revenu comme avant." : ""));
        return;
      }
      document.documentElement.setAttribute("data-psi-confirm-ms", ms(total));
      liveNote([done,
        before ? "À l’écran en " + ms(shown) + " ms, confirmé par Pharo en " + ms(total) + " ms." : "Fait par Pharo en " + ms(total) + " ms.",
        r.pharoMicroseconds != null ? "Moteur Ψ : " + ms(r.pharoMicroseconds / 1000) + " ms." : ""]);
      // La dernière commande de la file relit le formulaire tel que Pharo l'a.
      if (!psiWaiting) { return load(); }
    });
    return psiQueue;
  }

  var TYPE_CHOICES = [["string", "Texte"], ["number", "Nombre"], ["boolean", "Oui / Non"], ["date", "Date"], ["select", "Liste de choix"]];

  /* Boîte de dialogue de la page (remplace prompt/confirm du navigateur).
     spec : { title, text, submit, danger, fields: [ { name, label, kind: "text"|"textarea"|"select",
     options: [[valeur, libellé]], value, required, hint, showIf: function (valeurs) } ] }
     Renvoie une promesse : les valeurs saisies, ou null si on annule. */
  function ask(spec) {
    return new Promise(function (resolve) {
      var dlg = $("modal");
      var fields = spec.fields || [];
      var body = fields.map(function (f, i) {
        var id = "m-" + f.name, ctl;
        if (f.kind === "select") {
          ctl = "<select class=\"in\" id=\"" + id + "\" name=\"" + f.name + "\">" + f.options.map(function (o) {
            return "<option value=\"" + esc(o[0]) + "\"" + (o[0] === f.value ? " selected" : "") + ">" + esc(o[1]) + "</option>";
          }).join("") + "</select>";
        } else if (f.kind === "textarea") {
          ctl = "<textarea class=\"in\" id=\"" + id + "\" name=\"" + f.name + "\">" + esc(f.value || "") + "</textarea>";
        } else {
          ctl = "<input class=\"in\" id=\"" + id + "\" name=\"" + f.name + "\" value=\"" + esc(f.value || "") + "\"" + (f.required ? " required" : "") + " autocomplete=\"off\">";
        }
        return "<div class=\"fld\" data-field=\"" + i + "\"><label for=\"" + id + "\">" + esc(f.label) + (f.required ? " <span class=\"req\">*</span>" : "") + "</label>" + ctl
          + (f.hint ? "<p class=\"hint\">" + esc(f.hint) + "</p>" : "") + "</div>";
      }).join("");
      dlg.innerHTML = "<form method=\"dialog\" novalidate><div class=\"mh\"><h2 id=\"modal-title\">" + esc(spec.title) + "</h2>"
        + (spec.text ? "<p>" + esc(spec.text) + "</p>" : "") + "</div>"
        + (body ? "<div class=\"mb\">" + body + "<p class=\"merr\" role=\"alert\"></p></div>" : "")
        + "<div class=\"mf\"><button type=\"button\" class=\"ghost\" data-cancel>Annuler</button>"
        + "<button type=\"submit\" class=\"" + (spec.danger ? "danger" : "primary") + "\">" + esc(spec.submit || "Valider") + "</button></div></form>";
      var form = dlg.querySelector("form");
      function values() {
        var v = {};
        fields.forEach(function (f) { v[f.name] = form.elements[f.name].value.trim(); });
        return v;
      }
      function refresh() {
        var v = values();
        fields.forEach(function (f, i) {
          var box = form.querySelector("[data-field=\"" + i + "\"]");
          box.hidden = f.showIf ? !f.showIf(v) : false;
        });
      }
      function close(result) { dlg.close(); resolve(result); }
      form.addEventListener("change", refresh);
      form.addEventListener("input", refresh);
      form.querySelector("[data-cancel]").addEventListener("click", function () { close(null); });
      dlg.oncancel = function (e) { e.preventDefault(); close(null); };
      form.addEventListener("submit", function (e) {
        e.preventDefault();
        var v = values();
        var missing = fields.filter(function (f, i) {
          return f.required && !v[f.name] && !form.querySelector("[data-field=\"" + i + "\"]").hidden;
        });
        if (missing.length) {
          form.querySelector(".merr").textContent = "À remplir : " + missing.map(function (f) { return f.label; }).join(", ");
          form.elements[missing[0].name].focus();
          return;
        }
        close(v);
      });
      refresh();
      dlg.showModal();
      var first = form.querySelector("input, select, textarea");
      if (first) { first.focus(); if (first.select) { first.select(); } }
    });
  }

  function levelChoices() {
    return state.data.levels.map(function (lv) { return [lv, cap(lv)]; });
  }

  function command(cmd) {
    var d = state.data, f = field(state.focus);
    if (cmd === "rename") {
      ask({ title: "Renommer le champ", text: "Ψ modifie le modèle : le champ garde sa valeur et ses explications.", submit: "Renommer",
        fields: [{ name: "label", label: "Nouveau nom", value: f.label, required: true }] }).then(function (v) {
        if (v && v.label !== f.label) {
          var old = f.label;
          state.focus = v.label;
          psi("psi/rename", { oldLabel: old, newLabel: v.label }, "Ψ : « " + old + " » s’appelle maintenant « " + v.label + " ».", function (data) {
            if (data.fields.some(function (x) { return x.label === v.label; })) { throw new Error("no-predict"); }
            field(old).label = v.label;
          });
        }
      });
    } else if (cmd === "level") {
      ask({ title: "Changer le niveau", text: "À partir de quel niveau « " + f.label + " » est-il visible ?", submit: "Changer",
        fields: [{ name: "level", label: "Visible à partir du niveau", kind: "select", options: levelChoices(), value: f.requiredLevel }] }).then(function (v) {
        if (v && v.level !== f.requiredLevel) {
          psi("psi/set-level", { label: f.label, level: v.level }, "Ψ : « " + f.label + " » est visible à partir du niveau " + cap(v.level) + ".", function (data) {
            var at = data.fields.indexOf(field(f.label));
            data.fields[at].requiredLevel = v.level;
            data.fields[at].level = v.level;
            // Réservé à un niveau au-dessus de celui de la page : il passe dans les champs masqués.
            if (data.levels.indexOf(v.level) > data.levels.indexOf(data.level)) {
              data.fields.splice(at, 1);
              (data.hidden = data.hidden || []).push({ label: f.label, requiredLevel: v.level, section: f.section, reason: "réservé au niveau " + cap(v.level) });
              state.focus = data.fields.length ? data.fields[Math.min(at, data.fields.length - 1)].label : null;
            }
          });
        }
      });
    } else if (cmd === "explain") {
      ask({ title: "Modifier l’explication", text: "« Pourquoi ce champ ? » pour « " + f.label + " ».", submit: "Enregistrer",
        fields: [
          { name: "level", label: "Pour le niveau", kind: "select", options: levelChoices().concat([["*", "Tous les niveaux"]]), value: d.level },
          { name: "text", label: "Explication", kind: "textarea", value: f.explanations[d.level] || "" }] }).then(function (v) {
        if (!v) { return; }
        var body = { label: f.label, text: v.text };
        if (v.level !== "*") { body.level = v.level; }
        psi("psi/explain", body, "Ψ : explication mise à jour.", function (data) {
          var x = data.fields.filter(function (g) { return g.label === f.label; })[0];
          (v.level === "*" ? data.levels : [v.level]).forEach(function (lv) { x.explanations[lv] = v.text; });
        });
      });
    } else if (cmd === "remove") {
      ask({ title: "Supprimer « " + f.label + " » ?", text: "Ψ retire ce champ du modèle. Vous pourrez l’annuler avec « Annuler la dernière modification ».", submit: "Supprimer", danger: true })
        .then(function (v) {
          if (!v) { return; }
          psi("psi/remove-field", { label: f.label }, "Ψ : champ « " + f.label + " » supprimé.", function (data) {
            var at = data.fields.indexOf(field(f.label));
            data.fields.splice(at, 1);
            state.focus = data.fields.length ? data.fields[Math.min(at, data.fields.length - 1)].label : null;
          });
        });
    } else if (cmd === "create") {
      ask({ title: "Créer un champ", text: "Ψ ajoute un champ au modèle, pendant l’exécution.", submit: "Créer le champ",
        fields: [
          { name: "label", label: "Nom du champ", required: true },
          { name: "type", label: "Type", kind: "select", options: TYPE_CHOICES, value: "string" },
          { name: "options", label: "Choix proposés", required: true, hint: "Séparés par des virgules, par exemple : Faible, Moyen, Élevé",
            showIf: function (v) { return v.type === "select"; } },
          { name: "level", label: "Visible à partir du niveau", kind: "select", options: levelChoices(), value: d.level },
          { name: "explanation", label: "Explication (facultative)", kind: "textarea", hint: "Affichée dans « Pourquoi ce champ ? », à tous les niveaux." }] }).then(function (v) {
        if (!v) { return; }
        var body = { label: v.label, type: v.type, level: v.level };
        if (v.type === "select") { body.options = v.options.split(",").map(function (o) { return o.trim(); }).filter(Boolean); }
        if (v.explanation) { body.explanation = v.explanation; }
        state.focus = v.label;
        psi("psi/create-field", body, "Ψ : champ « " + v.label + " » créé.", function (data) {
          if (data.fields.some(function (x) { return x.label === v.label; })) { throw new Error("no-predict"); }
          var expl = {};
          data.levels.forEach(function (lv) { expl[lv] = v.explanation || ""; });
          data.fields.push({ label: v.label, type: v.type, level: v.level, requiredLevel: v.level, value: v.type === "boolean" ? false : null,
            required: false, section: null, explanations: expl, psiCreated: true, help: v.explanation || "", options: body.options });
          if (data.levels.indexOf(v.level) > data.levels.indexOf(data.level)) { throw new Error("no-predict"); }
        });
      });
    } else if (cmd === "undo") {
      psi("psi/undo", {}, "Ψ annulé.", "undo");
    }
  }

  document.addEventListener("click", function (e) {
    var t = e.target.closest("[data-level],[data-why],[data-cmd],[data-go],[data-step],[data-finish],[data-q],[data-focus]");
    if (!t) { return; }
    if (t.hasAttribute("data-q")) { state.fromReview = true; moveTo(Number(t.getAttribute("data-q"))); return; }
    if (t.hasAttribute("data-level")) { state.level = t.getAttribute("data-level"); state.step = 0; state.q = 0; state.fromReview = false; writeUrl(); load(); }
    else if (t.hasAttribute("data-go")) { go(Number(t.getAttribute("data-go"))); }
    else if (t.hasAttribute("data-step")) { moveTo(Number(t.getAttribute("data-step"))); }
    else if (t.hasAttribute("data-finish")) { go(0); }
    else if (t.hasAttribute("data-why")) { focusField(t.getAttribute("data-why")); }
    else if (t.hasAttribute("data-cmd")) { command(t.getAttribute("data-cmd")); }
    else if (t.hasAttribute("data-focus") && e.target.closest("label")) { focusField(t.getAttribute("data-focus")); }
  });
  document.addEventListener("focusin", function (e) {
    var c = e.target.closest && e.target.closest("[data-focus]");
    if (c && e.target.hasAttribute("data-label")) { focusField(c.getAttribute("data-focus")); }
  });
  document.addEventListener("change", function (e) {
    if (e.target.id === "requiredOnly") { state.requiredOnly = e.target.checked; load(); }
    else if (e.target.id === "display") { state.display = DISPLAYS[e.target.value] ? e.target.value : null; state.step = 0; state.q = 0; state.fromReview = false; writeUrl(); renderForm(); }
    else if (e.target.hasAttribute("data-label")) { write(e.target); }
    else if (e.target.hasAttribute("data-col") && e.target.closest("[data-table]")) {
      var box = e.target.closest("[data-table]"), f = field(box.getAttribute("data-table"));
      var c = f.columns[Number(e.target.getAttribute("data-col"))], r = Number(e.target.getAttribute("data-row"));
      var v = e.target.value === "" ? null : (c.type === "number" || c.type === "money" ? Number(e.target.value) : e.target.value);
      f.value = (f.value || []).slice();
      f.value[r] = Object.assign({}, f.value[r] || {});
      f.value[r][c.label] = v;
      writeTable(box);
    }
  });
  // M04 : cocher les choix d'une liste multiple.
  document.addEventListener("change", function (e) {
    var box = e.target.closest && e.target.closest("[data-multisel]");
    if (!box) { return; }
    var label = box.getAttribute("data-multisel"), f = field(label), group = box.closest(".refmulti");
    var picked = Array.prototype.map.call(group.querySelectorAll("input:checked"), function (i) { return i.value; });
    var value = picked.length ? picked : null;
    lastWrite = post(api("field"), { label: label, value: value }).then(function (r) {
      if (r.offline) { toast("Pharo ne répond pas : le choix n’a pas été envoyé. Réessayez dans un instant."); return; }
      if (r.error) { state.errors[label] = r.error; } else {
        delete state.errors[label];
        f.value = Object.prototype.hasOwnProperty.call(r, "value") ? r.value : value;
        markUnsaved(); applyUpdates(r.updates); applyConditions();
      }
      redrawCell(label, "[data-multisel][value=\"" + (window.CSS && CSS.escape ? CSS.escape(box.value) : box.value) + "\"]");
      renderStatus();
    });
  });
  // M07 : chercher une fiche dans la liste ; cocher plusieurs fiches.
  document.addEventListener("input", function (e) {
    var box = e.target.closest && e.target.closest("[data-refsearch]");
    if (!box) { return; }
    var f = field(box.getAttribute("data-refsearch")), q = box.value.trim().toLowerCase();
    var target = $(box.getAttribute("aria-controls"));
    if (!f || !target) { return; }
    if (f.multiple) {
      target.querySelectorAll("li").forEach(function (li) {
        var input = li.querySelector("input");
        li.hidden = !input.checked && !refMatches({ id: input.value, label: li.textContent }, q);
      });
    } else {
      target.innerHTML = refOptions(f, q);
    }
  });
  document.addEventListener("change", function (e) {
    var box = e.target.closest && e.target.closest("[data-refmulti]");
    if (!box) { return; }
    var label = box.getAttribute("data-refmulti"), f = field(label), group = box.closest(".refmulti");
    var ids = Array.prototype.map.call(group.querySelectorAll("input:checked"), function (i) { return i.value; });
    var value = ids.length ? ids : null;
    lastWrite = post(api("field"), { label: label, value: value }).then(function (r) {
      if (r.offline) { toast("Pharo ne répond pas : le choix n’a pas été envoyé. Réessayez dans un instant."); return; }
      if (r.error) { state.errors[label] = r.error; } else {
        delete state.errors[label];
        f.value = value;
        f.displayValue = value ? value.map(function (v) { return refName(f, v); }).join(", ") : null;
        markUnsaved(); applyUpdates(r.updates); applyConditions();
      }
      redrawCell(label, "[data-refmulti][value=\"" + (window.CSS && CSS.escape ? CSS.escape(box.value) : box.value) + "\"]");
      renderStatus();
    });
  });

  // Étape D : envoyer, remplacer ou retirer un fichier ; signer.
  function redrawCell(label, focusSelector) {
    var f = field(label), cell = null;
    document.querySelectorAll(".cell").forEach(function (c) { if (c.getAttribute("data-focus") === label) { cell = c; } });
    if (!f || !cell) { return; }
    var wrap = document.createElement("div");
    wrap.innerHTML = renderCell(f, cell.classList.contains("big"));
    var fresh = wrap.firstChild;
    cell.replaceWith(fresh);
    lockForm();
    var target = focusSelector && fresh.querySelector(focusSelector);
    if (target) { target.focus(); }
  }
  function sendAttachment(label, value) {
    var f = field(label);
    lastWrite = post(api("field"), { label: label, value: value }).then(function (r) {
      if (r.offline) { toast("Pharo ne répond pas : le fichier n’a pas été envoyé. Réessayez dans un instant."); return; }
      if (r.error) {
        state.errors[label] = r.error;
      } else {
        delete state.errors[label];
        f.value = r.value || null;
        markUnsaved();
        applyUpdates(r.updates);
        toast(value
          ? (f.type === "signature" ? "Signature enregistrée." : "« " + f.value.name + " » ajouté (" + f.value.sizeText + ").")
          : (f.type === "signature" ? "Signature effacée." : "Fichier retiré."));
      }
      redrawCell(label, !r.error && f.value ? "[data-unattach]" : "[data-file],[data-signame]");
      renderStatus();
    });
  }
  function readFile(file) {
    return new Promise(function (resolve, reject) {
      var reader = new FileReader();
      reader.onerror = function () { reject(new Error("illisible")); };
      reader.onload = function () { resolve(String(reader.result)); };
      reader.readAsDataURL(file);
    });
  }
  document.addEventListener("change", function (e) {
    var input = e.target.closest && e.target.closest("[data-file]");
    if (!input || !input.files || !input.files[0]) { return; }
    var label = input.getAttribute("data-file"), f = field(label), file = input.files[0];
    if (f.maxSize && file.size > f.maxSize) {
      state.errors[label] = "« " + file.name + " » dépasse la taille permise (" + (f.maxSizeText || "2 Mo") + ").";
      redrawCell(label, "[data-file]");
      return;
    }
    readFile(file).then(function (data) { sendAttachment(label, { name: file.name, data: data }); }, function () {
      state.errors[label] = "Ce fichier ne se lit pas.";
      redrawCell(label, "[data-file]");
    });
  });
  function clearPad(canvas) {
    canvas.getContext("2d").clearRect(0, 0, canvas.width, canvas.height);
    canvas.signed = false;
    canvas.typed = false;
  }
  function padPoint(canvas, e) {
    var r = canvas.getBoundingClientRect();
    return { x: (e.clientX - r.left) * canvas.width / r.width, y: (e.clientY - r.top) * canvas.height / r.height };
  }
  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-unattach],[data-sigclear],[data-sigsave]");
    if (!b) { return; }
    if (b.hasAttribute("data-unattach")) { sendAttachment(b.getAttribute("data-unattach"), null); return; }
    var box = b.closest(".sig"), canvas = box.querySelector("canvas"), name = box.querySelector("[data-signame]");
    if (b.hasAttribute("data-sigclear")) { clearPad(canvas); name.value = ""; name.focus(); return; }
    if (!canvas.signed) { toast("Signez d’abord dans le cadre, ou tapez votre nom."); name.focus(); return; }
    sendAttachment(b.getAttribute("data-sigsave"), { name: "signature.png", data: canvas.toDataURL("image/png") });
  });
  // Signer à la souris, au doigt ou au stylet (le cadre garde le pointeur).
  document.addEventListener("pointerdown", function (e) {
    var canvas = e.target.closest && e.target.closest("[data-sigpad]");
    if (!canvas) { return; }
    e.preventDefault();
    if (canvas.setPointerCapture) { canvas.setPointerCapture(e.pointerId); }
    if (canvas.typed) {
      clearPad(canvas);
      canvas.closest(".sig").querySelector("[data-signame]").value = "";
    }
    var ctx = canvas.getContext("2d"), pt = padPoint(canvas, e);
    ctx.lineWidth = 3; ctx.lineCap = "round"; ctx.lineJoin = "round"; ctx.strokeStyle = "#111";
    ctx.beginPath(); ctx.moveTo(pt.x, pt.y); ctx.lineTo(pt.x + 0.1, pt.y + 0.1); ctx.stroke();
    canvas.drawing = true;
    canvas.signed = true;
  });
  document.addEventListener("pointermove", function (e) {
    var canvas = e.target.closest && e.target.closest("[data-sigpad]");
    if (!canvas || !canvas.drawing) { return; }
    var pt = padPoint(canvas, e), ctx = canvas.getContext("2d");
    ctx.lineTo(pt.x, pt.y);
    ctx.stroke();
  });
  ["pointerup", "pointercancel"].forEach(function (type) {
    document.addEventListener(type, function (e) {
      var canvas = e.target.closest && e.target.closest("[data-sigpad]");
      if (canvas) { canvas.drawing = false; }
    });
  });
  // Signer au clavier : le nom tapé, écrit à la main dans le cadre.
  document.addEventListener("input", function (e) {
    var name = e.target.closest && e.target.closest("[data-signame]");
    if (!name) { return; }
    var canvas = name.closest(".sig").querySelector("canvas"), ctx = canvas.getContext("2d"), text = name.value.trim(), size = 60;
    clearPad(canvas);
    if (!text) { return; }
    ctx.fillStyle = "#111"; ctx.textAlign = "center"; ctx.textBaseline = "middle";
    do {
      ctx.font = "italic " + size + "px \"Segoe Script\", \"Brush Script MT\", \"Snell Roundhand\", cursive";
      size -= 4;
    } while (ctx.measureText(text).width > canvas.width - 40 && size > 16);
    ctx.fillText(text, canvas.width / 2, canvas.height / 2);
    canvas.signed = true;
    canvas.typed = true;
  });
  document.addEventListener("keydown", function (e) {
    var el = e.target;
    if (e.key !== "Enter" || !state.data || display() !== "question" || !el.closest || !el.closest(".cell.big")) { return; }
    if (el.tagName === "INPUT" && el.type !== "checkbox" && el.hasAttribute("data-label")) { e.preventDefault(); go(state.fromReview ? questions().length - state.q : 1); }
  });
  function invalidText(r) {
    return "Impossible d’enregistrer, champs invalides :\n" + r.invalid.map(function (i) { return "– " + i.label + " : " + i.message; }).join("\n");
  }
  var saving = false;
  $("save").addEventListener("click", function () {
    if (saving) { return; }
    saving = true;
    $("save").textContent = "Enregistrement…";
    renderStatus();
    post(api("save")).then(function (r) {
      saving = false;
      $("save").textContent = "Enregistrer";
      renderStatus();
      if (r.error) { toast(r.error); return; }
      if (!r.saved) { toast(invalidText(r)); return; }
      state.data.dossier.saved = true;
      state.data.dossier.unsaved = false;
      renderDossierState(state.data.dossier);
      toast("Dossier « " + dossierId + " » enregistré.");
      // EX-08-08 : un passage de version vient d'être daté (panneau, historique).
      if ((state.data.notCarried || []).some(function (v) { return v.pending; })) { reloadView(); }
    });
  });
  $("saveAs").addEventListener("click", function () {
    ask({ title: "Enregistrer sous", text: "Une copie de ce dossier, sous un autre nom.", submit: "Enregistrer",
      fields: [{ name: "name", label: "Nom du nouveau dossier", value: dossierId + " (copie)", required: true,
        hint: "Pas de / \\ : dans le nom." }] }).then(function (v) {
      if (!v) { return; }
      post(api("save-as"), { name: v.name }).then(function (r) {
        if (r.error) { toast(r.error); return; }
        if (!r.saved) { toast(invalidText(r)); return; }
        navigate(dossierUrl(r.id) + location.search);
      });
    });
  });
  $("reset").addEventListener("click", function () {
    ask({ title: "Réinitialiser ?", text: "Repartir d’un objet vide, sans les saisies ni les modifications Ψ. Le fichier enregistré ne change pas tant que vous n’enregistrez pas.", submit: "Réinitialiser", danger: true })
      .then(function (v) { if (v) { post(api("reset")).then(function () { load(); toast("Réinitialisé."); }); } });
  });

  function renderDossierState(info) {
    var box = $("dossierState");
    box.hidden = !info;
    if (!info) { return; }
    var ok = !!(info.saved && !info.unsaved);
    box.querySelector(".dot").classList.toggle("ok", ok);
    $("dossierText").textContent = ok ? "Enregistré" : (info.saved ? "Modifications non enregistrées" : "Pas encore enregistré");
  }
  function markUnsaved() {
    if (state.data && state.data.dossier) { state.data.dossier.unsaved = true; renderDossierState(state.data.dossier); }
  }
  function showMissing(message) {
    state.data = null;
    $("formView").innerHTML = "<div class=\"empty\"><p>" + esc(message) + "</p><a class=\"primary linkbtn\" href=\"/domaines\">Voir les dossiers</a></div>";
    $("bar").hidden = true;
  }

  /* Accueil : la liste des dossiers. */
  /* Domaines métier : les classes qui déclarent descriptionForAXPL (les
     « modèles » du serveur). On choisit le domaine avant de créer un dossier. */
  function stateBadge(d) {
    // M09 : hors Brouillon, le statut du circuit dit tout (le dossier est enregistré).
    if (d.status && d.status !== "brouillon") { return flowBadge(d.status, d.statusTitle); }
    return d.saved && !d.unsaved ? "<span class=\"state\">Enregistré</span>"
      : "<span class=\"state warn\">" + (d.saved ? "Modifié" : "Non enregistré") + "</span>";
  }

  /* M09 — le circuit du dossier : statut, actions permises au rôle,
     historique et commentaires. Le serveur décide (permissions, règles,
     dossier complet) ; la page propose et affiche. */
  var FLOW_TONE = { soumis: "wait", "en-validation": "wait", "en-correction": "bad", valide: "ok", rejete: "bad" };
  var FLOW_TEXT = {
    soumettre: "Le dossier part en validation et ne se modifie plus, sauf si vous retirez la soumission.",
    retirer: "Le dossier redevient un brouillon modifiable.",
    prendre: "Vous devenez responsable de sa validation.",
    valider: "Le dossier est validé et verrouillé : pour le changer, il faudra le rouvrir.",
    rejeter: "Le dossier redevient modifiable, avec votre commentaire, pour être corrigé puis soumis à nouveau.",
    corriger: "Le dossier revient à la personne qui l’a soumis, avec votre motif : elle le corrige puis vous le renvoie.",
    renvoyer: "Le dossier repart chez son responsable, en validation, et ne se modifie plus.",
    archiver: "Le dossier est archivé : il ne changera plus.",
    rouvrir: "Le dossier redevient un brouillon modifiable. Dites pourquoi : cela reste dans son historique."
  };
  function flowBadge(status, title) {
    return "<span class=\"wf" + (FLOW_TONE[status] ? " " + FLOW_TONE[status] : "") + "\">" + esc(title) + "</span>";
  }
  function flowName(w, login) {
    var ev = w.history.filter(function (e) { return (e.by === login && e.name) || (e.responsible === login && e.responsibleName); }).pop();
    return ev ? (ev.by === login && ev.name ? ev.name : ev.responsibleName) : login;
  }
  function flowLockText(w) {
    var back = w.actions.filter(function (a) { return a.to === "brouillon"; })[0];
    return "Ce dossier est « " + w.statusTitle + " » : il ne se modifie plus." + (back ? " Pour le changer : « " + back.title + " »." : "");
  }
  function renderFlow(w) {
    $("flowBox").hidden = !w;
    if (!w) { return; }
    $("flowStatus").innerHTML = flowBadge(w.status, w.statusTitle);
    var who = [];
    if (w.submittedBy) { who.push("soumis par " + flowName(w, w.submittedBy)); }
    if (w.responsible) { who.push("responsable : " + flowName(w, w.responsible)); }
    $("flowWho").textContent = who.join(" · ");
    // EX-08-03 : la version du modèle avec laquelle ce dossier s'affiche.
    var v = $("flowVersion");
    v.hidden = !w.modelVersion;
    if (w.modelVersion) {
      v.innerHTML = "<strong>Version " + esc(String(w.modelVersion)) + " du modèle</strong>"
        + (w.modelLatest && w.modelLatest !== w.modelVersion
          ? (w.locked ? " · le modèle est en version " + esc(String(w.modelLatest)) + " ; ce dossier, " + esc((w.statusTitle || "").toLowerCase()) + ", garde la sienne."
            : " · le modèle est en version " + esc(String(w.modelLatest)) + " : ce dossier y passera à son prochain enregistrement.")
          : "");
    }
    $("flowLine").innerHTML = flowLine(w);
    $("flowActions").innerHTML = w.actions.map(function (a) {
      var main = a.id === "soumettre" || a.id === "valider";
      return "<button type=\"button\" class=\"" + (main ? "primary" : "ghost") + "\" data-flow=\"" + esc(a.id) + "\""
        + (a.allowed ? "" : " disabled aria-describedby=\"flowWhy-" + esc(a.id) + "\"") + ">" + esc(a.title) + "</button>";
    }).join("")
      // EX-09-06 : confier le dossier en cours, ou le réaffecter.
      + (w.canAssign ? "<button type=\"button\" class=\"ghost\" id=\"flowAssign\">" + (w.responsible ? "Réaffecter…" : "Confier à…") + "</button>" : "")
      + w.actions.filter(function (a) { return !a.allowed; }).map(function (a) {
      return "<p class=\"flow-why\" id=\"flowWhy-" + esc(a.id) + "\">" + esc(a.reason) + "</p>";
    }).join("");
    $("flowActions").hidden = !w.actions.length && !w.canAssign;
    var events = w.history.slice().reverse();
    $("flowHistorySum").textContent = events.length ? "Historique (" + events.length + ")" : "Historique : rien pour l’instant";
    $("flowEvents").innerHTML = events.map(function (e) {
      var moved = e.from !== e.to;
      return "<li><p class=\"ev-head\"><strong>" + esc(e.title) + "</strong>"
        + (moved ? " <span class=\"muted\">→ " + esc(flowStateTitle(e.to)) + "</span>" : "")
        + (e.responsible ? " <span class=\"muted\">" + (e.previous ? esc(e.previousName || e.previous) + " → " : "→ ") + esc(e.responsibleName || e.responsible) + "</span>" : "") + "</p>"
        + "<p class=\"ev-meta\">" + esc(e.name || e.by || "AXΨL") + " · " + esc(frStamp(e.at)) + "</p>"
        + (e.comment ? "<p class=\"ev-comment\">" + esc(e.comment) + "</p>" : "") + "</li>";
    }).join("");
    $("flowComment").hidden = !w.canComment;
  }
  /* M13 — le journal d'un dossier, chargé à l'ouverture de son volet. */
  $("dossierJournal").addEventListener("toggle", function () { if ($("dossierJournal").open) { loadDossierJournal(); } });
  function loadDossierJournal() {
    get(api("journal?limit=100")).then(function (events) {
      if (events.offline) { return; }
      $("dossierJournalList").innerHTML = events.error ? "<li>" + esc(events.error) + "</li>"
        : events.length ? events.map(function (e) { return journalItem(e, false); }).join("") : "<li class=\"muted\">Rien pour l’instant.</li>";
    });
  }
  /* La frise du circuit (comme le suivi d'une commande) : les étapes
     franchies, l'étape actuelle et celles à venir, avec leur date. */
  function flowLine(w) {
    var hist = w.history || [], s = w.status;
    var reached = function (id) {
      var at = null;
      hist.forEach(function (e) { if (e.to === id && e.from !== e.to) { at = e.at; } });
      return at;
    };
    var path = ["brouillon", "soumis"];
    // EX-10-01 : en correction, le dossier revient vers son auteur avant la validation.
    if (s === "en-correction") { path.push("en-correction"); }
    if (s === "en-validation" || s === "en-correction" || hist.some(function (e) { return e.to === "en-validation"; })) { path.push("en-validation"); }
    path.push(s === "rejete" ? "rejete" : "valide");
    if (s === "archive" || s === "valide") { path.push("archive"); }
    if (path.indexOf(s) < 0) { return ""; }
    var cur = path.indexOf(s);
    return path.map(function (id, i) {
      var kind = i < cur ? "done" : (i === cur ? (id === "rejete" ? "bad" : "now") : "next");
      var at = i === 0 && !reached(id) ? (hist.length ? hist[0].at : null) : reached(id);
      var label = { done: "étape franchie", now: "étape actuelle", bad: "étape actuelle", next: "étape à venir" }[kind];
      return "<li class=\"fl-" + kind + "\"" + (i === cur ? " aria-current=\"step\"" : "") + ">"
        + "<span class=\"fl-dot\" aria-hidden=\"true\">" + (kind === "done" ? "✓" : (kind === "bad" ? "✕" : i + 1)) + "</span>"
        + "<span class=\"fl-t\">" + esc(flowStateTitle(id)) + "</span><span class=\"sr-only\"> " + label + "</span>"
        + (at && kind !== "next" ? "<span class=\"fl-d\">" + esc(frStamp(at)) + "</span>" : "") + "</li>";
    }).join("");
  }
  var FLOW_STATES = { brouillon: "Brouillon", soumis: "Soumis", "en-validation": "En validation", "en-correction": "En correction", valide: "Validé", rejete: "Rejeté", archive: "Archivé" };
  function flowStateTitle(id) { return FLOW_STATES[id] || id; }
  function flowAction(id) {
    var w = state.data.workflow, a = w.actions.filter(function (x) { return x.id === id; })[0];
    if (!a || !a.allowed) { return; }
    var needs = a.comment === "required";
    ask({
      title: a.title + " ?", text: FLOW_TEXT[a.id] || "", submit: a.title, danger: a.id === "rejeter",
      fields: [{ name: "comment", label: needs ? "Commentaire" : "Commentaire (facultatif)", kind: "textarea", required: needs }]
    }).then(function (v) {
      if (!v) { return; }
      post(api("workflow"), { action: a.id, comment: v.comment }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        toast("Dossier « " + dossierId + " » : " + r.statusTitle + ".");
        load();
      });
    });
  }
  $("flowActions").addEventListener("click", function (e) {
    var b = e.target.closest("[data-flow]");
    if (b) { flowAction(b.getAttribute("data-flow")); }
    if (e.target.closest("#flowAssign")) { flowAssign(); }
  });
  /* EX-09-06 : un responsable unique ; chaque réaffectation est dans l'historique. */
  function flowAssign() {
    var w = state.data.workflow, people = w.assignees || [];
    if (!people.length) { toast("Personne d’autre ne peut recevoir ce dossier."); return; }
    ask({
      title: w.responsible ? "Réaffecter le dossier" : "Confier le dossier",
      text: w.responsible ? "Il est confié à " + flowName(w, w.responsible) + ". Le changement reste dans son historique." : "La personne choisie en devient le responsable.",
      submit: w.responsible ? "Réaffecter" : "Confier",
      fields: [
        { name: "to", label: "Nouveau responsable", kind: "select", options: people.map(function (p) { return [p.login, p.name || p.login]; }) },
        { name: "comment", label: w.responsible ? "Motif (facultatif)" : "Commentaire (facultatif)", kind: "textarea" }
      ]
    }).then(function (v) {
      if (!v) { return; }
      post(api("assign"), { to: v.to, comment: v.comment }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        toast("Dossier « " + dossierId + " » confié à " + flowName(r, r.responsible) + ".");
        load();
      });
    });
  }
  $("flowComment").addEventListener("submit", function (e) {
    e.preventDefault();
    var text = $("flowText").value.trim();
    $("flowCommentErr").textContent = text ? "" : "Écrivez d’abord votre commentaire.";
    if (!text) { $("flowText").focus(); return; }
    post(api("comments"), { text: text }).then(function (r) {
      if (r.offline) { return; }
      if (r.error) { $("flowCommentErr").textContent = r.error; return; }
      $("flowText").value = "";
      state.data.workflow = r;
      renderFlow(r);
      toast("Commentaire ajouté.");
    });
  });
  function plural(n, one, many) { return n + " " + (n > 1 ? many : one); }

  function docCard(m, list) {
    var count = list.filter(function (d) { return d.model === m.model; }).length;
    return "<li><a class=\"domain\" href=\"" + esc(domainUrl(m.model)) + "\"><span class=\"dtitle\">" + esc(m.title) + "</span>"
      + "<span class=\"dclass\">" + esc(m.model) + "</span>"
      + (m.kind === "domaine" ? "<span class=\"dkind\">Créé sur le web</span>" : "")
      + (m.archived ? "<span class=\"wf\">Archivé</span>" : "")
      + "<span class=\"dmeta\">" + plural(m.fields, "champ", "champs") + " · " + plural(count, "dossier", "dossiers") + "</span></a></li>";
  }
  /* Accueil : les domaines d'activité (Hôpital, École…), puis les
     documents qui ne sont rangés dans aucun domaine. */
  function loadDomains() {
    return Promise.all([get("/api/sectors"), get("/api/models"), get("/api/dossiers")]).then(function (res) {
      var sectors = res[0], models = res[1], list = res[2];
      if (sectors.offline || models.offline || list.offline) { $("homeCount").textContent = "Pharo ne répond pas"; return; }
      if (sectors.error || models.error || list.error) { toast(sectors.error || models.error || list.error); return; }
      var loose = models.filter(function (m) { return !m.sector; });
      $("homeCount").textContent = plural(sectors.length, "domaine", "domaines") + " · " + plural(models.length, "document", "documents")
        + " · choisissez un domaine, puis un document";
      var unread = list.filter(function (d) { return !d.model; }).length;
      var sectorCard = function (sec) {
        var dossiers = list.filter(function (d) { return sec.documents.some(function (m) { return m.model === d.model; }); }).length;
        return "<li><a class=\"sector\" href=\"" + esc(sectorUrl(sec.id)) + "\">"
          + "<span class=\"dbadges\">" + (sec.category && sec.category !== "autre" ? "<span class=\"dkind cat\">" + esc(sec.categoryTitle) + "</span>" : "")
          + (sec.state && sec.state !== "actif" ? "<span class=\"wf" + (sec.state === "archive" ? "" : " wait") + "\">" + esc(sec.stateTitle) + "</span>" : "") + "</span>"
          + "<span class=\"dtitle\">" + esc(sec.title) + "</span>"
          + (sec.description ? "<span class=\"tdesc\">" + esc(sec.description) + "</span>" : "")
          + "<span class=\"dnames\">" + (sec.documents.length ? esc(sec.documents.slice(0, 4).map(function (m) { return m.title; }).join(" · ")) + (sec.documents.length > 4 ? " …" : "") : "Aucun document pour l’instant") + "</span>"
          + "<span class=\"dmeta\">" + plural(sec.documents.length, "document", "documents") + " · " + plural(dossiers, "dossier", "dossiers") + "</span></a></li>";
      };
      var archived = sectors.filter(function (x) { return x.state === "archive"; });
      sectors = sectors.filter(function (x) { return x.state !== "archive"; });
      $("dossierList").innerHTML = "<h2 class=\"sec-title\">Domaines</h2><ul class=\"domains sectors\">" + sectors.map(sectorCard).join("")
        // Toujours en dernier : on peut toujours créer un domaine.
        + "<li><button type=\"button\" class=\"domain-add\" id=\"newSector\"><span class=\"plus\" aria-hidden=\"true\">+</span>"
        + "<span class=\"dtitle\">Nouveau domaine</span><span class=\"dhint\">Un métier, un service, une activité</span></button></li></ul>"
        + (archived.length ? "<details class=\"archived\" id=\"archivedSectors\"><summary>" + plural(archived.length, "domaine archivé", "domaines archivés") + "</summary><ul class=\"domains sectors\">" + archived.map(sectorCard).join("") + "</ul></details>" : "")
        + "<h2 class=\"sec-title\">" + (sectors.length ? "Documents sans domaine" : "Documents") + "</h2>"
        + "<ul class=\"domains\">" + loose.map(function (m) { return docCard(m, list); }).join("")
        + "<li><a class=\"domain-add\" id=\"newDocument\" href=\"/nouveau-domaine\"><span class=\"plus\" aria-hidden=\"true\">+</span>"
        + "<span class=\"dtitle\">Nouveau document</span><span class=\"dhint\">Décrire ses champs, sans code</span></a></li></ul>"
        + (unread ? "<p class=\"note-unread\">" + plural(unread, "dossier n’a", "dossiers n’ont") + " pas pu être lu(s) (classe absente de cette image).</p>" : "");
    });
  }
  function newSector() {
    ask({ title: "Nouveau domaine", text: "Un domaine regroupe les documents d’un même métier : fiches, factures, demandes…", submit: "Créer",
      fields: [{ name: "title", label: "Nom du domaine", required: true, hint: "Le nom d’un métier, d’un service ou d’une activité." }] }).then(function (v) {
      if (!v) { return; }
      post("/api/sectors", { title: v.title }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        navigate(sectorUrl(r.id) + "?ok=cree");
      });
    });
  }

  /* Un domaine d'activité : ses documents, et de quoi en ajouter. */
  var sector = null, sectorChoicesCache = null;
  function sectorChoices() {
    if (sectorChoicesCache) { return Promise.resolve(sectorChoicesCache); }
    return get("/api/sector-categories").then(function (c) {
      if (c.offline || c.error) { return { categories: [], states: [] }; }
      sectorChoicesCache = c;
      return c;
    });
  }
  function loadSector() {
    return Promise.all([get("/api/sectors"), get("/api/dossiers")]).then(function (res) {
      var sectors = res[0], list = res[1];
      if (sectors.offline || list.offline) { $("homeCount").textContent = "Pharo ne répond pas"; return; }
      if (sectors.error || list.error) { toast(sectors.error || list.error); return; }
      sector = sectors.filter(function (x) { return x.id === sectorId; })[0] || null;
      $("homeCrumb").hidden = false;
      if (!sector) {
        document.title = "Domaine inconnu — AXΨL";
        $("homeTitle").textContent = "Domaine inconnu";
        $("homeCrumbSectorWrap").hidden = true;
        $("homeCrumbName").textContent = sectorId;
        $("homeCount").textContent = sectorId;
        $("dossierList").innerHTML = "<div class=\"empty\"><p>Aucun domaine « " + esc(sectorId) + " ».</p><a class=\"primary linkbtn\" href=\"/domaines\">Voir les domaines</a></div>";
        return;
      }
      document.title = sector.title + " — AXΨL";
      $("homeCrumbName").textContent = sector.title;
      var dossiers = list.filter(function (d) { return sector.documents.some(function (m) { return m.model === d.model; }); }).length;
      if (addMatch) { return loadAddDocument(); }
      $("homeTitle").textContent = sector.title;
      $("homeCount").textContent = (sector.category !== "autre" ? sector.categoryTitle + " · " : "") + plural(sector.documents.length, "document", "documents") + " · " + plural(dossiers, "dossier", "dossiers")
        + (sector.state !== "actif" ? " · " + sector.stateTitle : "");
      // Comme pour un document : « Modifier » en vue, le reste dans « Plus d’actions ».
      $("domainActions").innerHTML = "<button type=\"button\" class=\"ghost\" id=\"renameSector\">Modifier</button>"
        + "<details class=\"more\" id=\"domainMore\"><summary class=\"ghost linkbtn\">Plus d’actions</summary><div class=\"menu\">"
        + "<a id=\"sectorLetterhead\" href=\"" + esc(sectorUrl(sector.id)) + "/en-tete\">En-tête et logo</a>"
        + "<button type=\"button\" id=\"duplicateSector\">Dupliquer</button>"
        + "<button type=\"button\" class=\"danger-item\" id=\"deleteSector\">Supprimer le domaine</button>"
        + "</div></details>";
      $("domainActions").hidden = false;
      var done = new URLSearchParams(location.search).get("ok");
      if (done) {
        toast(done === "cree" ? "Domaine « " + sector.title + " » créé. Ajoutez-y ses documents." : "Document ajouté au domaine « " + sector.title + " ».");
        history.replaceState(null, "", location.pathname);
      }
      var stateNote = sector.state === "actif" ? "" : "<p class=\"sector-note\" id=\"sectorState\" role=\"note\">" + (sector.state === "archive"
        ? "Domaine archivé : ses dossiers se consultent, mais on n’y crée plus de dossiers ni n’y range de documents. Pour le rouvrir : « Modifier », état « Actif »."
        : "Domaine désactivé : ses dossiers se consultent et se modifient, mais on n’y crée plus de nouveaux dossiers.") + "</p>";
      $("dossierList").innerHTML = (sector.description ? "<p class=\"sector-desc\" id=\"sectorDescription\">" + esc(sector.description) + "</p>" : "") + stateNote
        + "<ul class=\"domains\">" + sector.documents.map(function (m) { return docCard(m, list); }).join("")
        + (sector.state === "archive" ? "</ul>" : "<li><a class=\"domain-add\" id=\"addDocument\" href=\"" + esc(sectorUrl(sector.id)) + "/ajouter\"><span class=\"plus\" aria-hidden=\"true\">+</span>"
        + "<span class=\"dtitle\">Ajouter un document</span><span class=\"dhint\">Un modèle prêt, un document existant ou une page vide</span></a></li></ul>");
    });
  }
  // Ajouter un document : un modèle prêt de la bibliothèque, un document existant, ou une page vide.
  var templates = [];
  function loadAddDocument() {
    return Promise.all([get("/api/templates"), get("/api/models")]).then(function (res) {
      if (res[0].offline || res[1].offline) { return; }
      templates = Array.isArray(res[0]) ? res[0] : [];
      var loose = Array.isArray(res[1]) ? res[1].filter(function (m) { return !m.sector; }) : [];
      $("homeCrumbSectorWrap").hidden = false;
      $("homeCrumbSector").textContent = sector.title;
      $("homeCrumbSector").href = sectorUrl(sector.id);
      $("homeCrumbName").textContent = "Ajouter un document";
      $("homeTitle").textContent = "Ajouter un document";
      document.title = "Ajouter un document — " + sector.title + " — AXΨL";
      $("homeCount").textContent = "Au domaine « " + sector.title + " ». Chaque document s’adapte ensuite : titre, champs, niveaux, explications.";
      $("dossierList").innerHTML = "<div class=\"tpl-filter\"><label for=\"tplCategory\">Catégorie</label><select class=\"in\" id=\"tplCategory\"><option value=\"\">Toutes</option>"
          + templateCategories().map(function (c) { return "<option>" + esc(c) + "</option>"; }).join("") + "</select></div>"
        + "<div id=\"tplGroups\">" + templateGroups("") + "</div>"
        + "<h2 class=\"sec-title\">Documents existants</h2>"
        + (loose.length ? "<ul class=\"dlist\">" + loose.map(function (m) {
            return "<li><span class=\"dname static\">" + esc(m.title) + "</span><span class=\"model\">" + esc(m.model) + "</span>"
              + "<button type=\"button\" class=\"ghost small\" data-adopt=\"" + esc(m.model) + "\" aria-label=\"Ranger ici : " + esc(m.title) + "\">Ranger ici</button></li>";
          }).join("") + "</ul>"
          : "<p class=\"small flush\">Tous les documents sont déjà rangés dans un domaine.</p>")
        + "<h2 class=\"sec-title\">Page vide</h2><div class=\"empty\"><p>Composer un document champ par champ.</p>"
        + "<a class=\"primary linkbtn\" id=\"blankDocument\" href=\"/nouveau-domaine?secteur=" + encodeURIComponent(sector.id) + "\">Nouveau document</a></div>";
    });
  }
  // M05 : la bibliothèque, par sorte de modèle ; filtrée par catégorie (les modèles sectoriels).
  var TEMPLATE_KINDS = [["prédéfini", "Modèles prêts", "Vierge ou prédéfinis, fournis avec AXΨL."],
    ["personnalisé", "Modèles de votre organisation", "Enregistrés depuis vos documents (« Enregistrer comme modèle »)."],
    ["partagé", "Modèles partagés", "Partagés par les organisations de la plateforme."]];
  function templateCategories() {
    var seen = [];
    templates.forEach(function (t) { if (seen.indexOf(t.category) < 0) { seen.push(t.category); } });
    return seen.sort(function (a, b) { return a.localeCompare(b, "fr"); });
  }
  function templateCard(t) {
    return "<li><div class=\"domain tpl\"><span class=\"dkind cat\">" + esc(t.category) + (t.kind === "vierge" ? " · vierge" : "") + "</span><span class=\"dtitle\">" + esc(t.title) + "</span>"
      + (t.description ? "<span class=\"tdesc\">" + esc(t.description) + "</span>" : "")
      + "<span class=\"dmeta\">" + plural(t.fields, "champ", "champs") + (t.appearance ? " · avec son en-tête" : "")
      + (t.kind === "partagé" && t.organisationName ? " · partagé par " + esc(t.organisationName) : "") + "</span>"
      + "<span class=\"tpl-actions\"><button type=\"button\" class=\"primary small\" data-template=\"" + esc(t.template) + "\" aria-label=\"Ajouter le modèle " + esc(t.title) + "\">Ajouter</button>"
      + (t.canDelete ? "<button type=\"button\" class=\"ghost small\" data-droptemplate=\"" + esc(t.template) + "\" aria-label=\"Retirer le modèle " + esc(t.title) + " de la bibliothèque\">Retirer</button>" : "")
      + "</span></div></li>";
  }
  function templateGroups(category) {
    return TEMPLATE_KINDS.map(function (k) {
      var list = templates.filter(function (t) { return (t.kind === k[0] || (k[0] === "prédéfini" && t.kind === "vierge")) && (!category || t.category === category); });
      if (!list.length && k[0] !== "prédéfini") { return ""; }
      return "<h2 class=\"sec-title\">" + k[1] + "</h2><p class=\"small flush\">" + k[2] + "</p>"
        + (list.length ? "<ul class=\"domains\">" + list.map(templateCard).join("") + "</ul>" : "<p class=\"small flush\">Aucun modèle dans cette catégorie.</p>");
    }).join("");
  }
  document.addEventListener("change", function (e) {
    if (e.target.id === "tplCategory") { $("tplGroups").innerHTML = templateGroups(e.target.value); }
  });
  // M05 : enregistrer un document comme modèle de la bibliothèque.
  function saveAsTemplate() {
    ask({ title: "Enregistrer « " + domain.title + " » comme modèle",
      text: "Le modèle garde la structure, les champs, les règles, les calculs, les explications, les niveaux d’accès et l’en-tête. Jamais les dossiers ni les valeurs saisies.",
      submit: "Enregistrer le modèle", fields: [
        { name: "title", label: "Nom du modèle", value: domain.title, required: true },
        { name: "description", label: "Description", kind: "textarea", value: "", hint: "À quoi sert ce modèle (300 caractères au plus)." },
        { name: "category", label: "Catégorie", value: "", hint: "Par exemple : Commerce, Santé, Éducation. Vide : Personnalisé." },
        { name: "shared", label: "Visible par", kind: "select", value: "non", options: [["non", "Votre organisation"], ["oui", "Toutes les organisations (modèle partagé)"]] }] }).then(function (v) {
      if (!v) { return; }
      post("/api/templates", { model: domain.model, title: v.title, description: v.description, category: v.category, shared: v.shared === "oui" }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        toast("Modèle « " + v.title + " » ajouté à la bibliothèque" + (r.kind === "partagé" ? ", partagé avec toutes les organisations." : " de votre organisation."));
      });
    });
  }
  document.addEventListener("click", function (e) {
    if (e.target.closest("#saveTemplate")) { saveAsTemplate(); return; }
    var drop = e.target.closest("[data-droptemplate]");
    if (drop) {
      var dt = templates.filter(function (x) { return x.template === drop.getAttribute("data-droptemplate"); })[0];
      ask({ title: "Retirer « " + dt.title + " » de la bibliothèque ?", text: "Les documents déjà créés d’après ce modèle restent.", submit: "Retirer", danger: true }).then(function (v) {
        if (!v) { return; }
        send("DELETE", "/api/templates/" + encodeURIComponent(dt.template)).then(function (r) {
          if (r.offline) { return; }
          if (r.error) { toast(r.error); return; }
          toast("Modèle « " + dt.title + " » retiré.");
          loadAddDocument();
        });
      });
    }
  });
  document.addEventListener("click", function (e) {
    if (e.target.closest("#newSector")) { newSector(); return; }
    var tpl = e.target.closest("[data-template]"), adopt = e.target.closest("[data-adopt]");
    if (tpl) {
      var t = templates.filter(function (x) { return x.template === tpl.getAttribute("data-template"); })[0];
      ask({ title: "Ajouter « " + t.title + " »", text: "Le document sera ajouté au domaine « " + sector.title + " ». Vous pourrez ensuite le modifier.", submit: "Ajouter",
        fields: [{ name: "title", label: "Nom du document", value: t.title, required: true }] }).then(function (v) {
        if (!v) { return; }
        post("/api/sectors/" + encodeURIComponent(sector.id) + "/documents", { template: t.template, title: v.title }).then(function (r) {
          if (r.offline) { return; }
          if (r.error) { toast(r.error); return; }
          navigate(domainUrl(r.id) + "?ok=cree");
        });
      });
    } else if (adopt) {
      post("/api/sectors/" + encodeURIComponent(sector.id) + "/documents", { model: adopt.getAttribute("data-adopt") }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        navigate(sectorUrl(sector.id) + "?ok=ajoute");
      });
    } else if (e.target.closest("#renameSector")) {
      sectorChoices().then(function (c) {
        ask({ title: "Modifier le domaine", submit: "Enregistrer", fields: [
          { name: "title", label: "Nom du domaine", value: sector.title, required: true },
          { name: "description", label: "Description", kind: "textarea", value: sector.description, hint: "À quoi sert ce domaine, pour qui (500 caractères au plus)." },
          { name: "category", label: "Catégorie", kind: "select", value: sector.category, options: c.categories.map(function (x) { return [x.id, x.title]; }) },
          { name: "state", label: "État", kind: "select", value: sector.state, options: c.states.map(function (x) { return [x.id, x.title]; }),
            hint: "Désactivé : plus de nouveaux dossiers. Archivé : de plus, plus de nouveaux documents." }] }).then(function (v) {
          if (!v) { return; }
          post("/api/sectors/" + encodeURIComponent(sector.id), v).then(function (r) {
            if (r.error) { toast(r.error); return; }
            if (!r.offline) { loadSector(); toast("Domaine modifié."); }
          });
        });
      });
    } else if (e.target.closest("#duplicateSector")) {
      ask({ title: "Dupliquer « " + sector.title + " »", submit: "Dupliquer",
        text: "Un nouveau domaine avec une copie modifiable de chacun de ses documents et de son en-tête. Les dossiers ne sont pas copiés.",
        fields: [{ name: "title", label: "Nom du nouveau domaine", value: sector.title + " (copie)", required: true }] }).then(function (v) {
        if (!v) { return; }
        post("/api/sectors/" + encodeURIComponent(sector.id) + "/duplicate", { title: v.title }).then(function (r) {
          if (r.offline) { return; }
          if (r.error) { toast(r.error); return; }
          try { sessionStorage.setItem("axpl-toast", "Domaine dupliqué : " + plural(r.documents, "document copié", "documents copiés") + "."); } catch { /* stockage indisponible */ }
          navigate(sectorUrl(r.id));
        });
      });
    } else if (e.target.closest("#deleteSector")) {
      ask({ title: "Supprimer le domaine « " + sector.title + " » ?", text: "Ses documents et leurs dossiers sont gardés : ils reviennent dans « Documents sans domaine ».", submit: "Supprimer", danger: true }).then(function (v) {
        if (!v) { return; }
        send("DELETE", "/api/sectors/" + encodeURIComponent(sector.id)).then(function (r) {
          if (r.error) { toast(r.error); return; }
          if (!r.offline) { navigate("/domaines"); }
        });
      });
    } else if (e.target.closest("#moveDocument")) {
      get("/api/sectors").then(function (sectors) {
        if (!Array.isArray(sectors)) { return; }
        ask({ title: "Changer de domaine", text: "Ranger « " + domain.title + " » dans un domaine d’activité.", submit: "Ranger",
          fields: [{ name: "sector", label: "Domaine", kind: "select", value: domain.sector || "",
            options: [["", "Aucun domaine"]].concat(sectors.map(function (x) { return [x.id, x.title]; })) }] }).then(function (v) {
          if (!v) { return; }
          post(api0("models/" + encodeURIComponent(domain.model) + "/sector"), { sector: v.sector || null }).then(function (r) {
            if (r.error) { toast(r.error); return; }
            if (!r.offline) { loadDomain(); toast(v.sector ? "Document rangé." : "Document retiré de son domaine."); }
          });
        });
      });
    }
  });
  function api0(path) { return "/api/" + path; }

  var domain = null;
  function loadDomain() {
    return Promise.all([get("/api/models"), get("/api/dossiers"), get("/api/sectors")]).then(function (res) {
      var models = res[0], list = res[1], sectors = Array.isArray(res[2]) ? res[2] : [];
      if (models.offline || list.offline) { $("homeCount").textContent = "Pharo ne répond pas"; return; }
      if (models.error || list.error) { toast(models.error || list.error); return; }
      domain = models.filter(function (m) { return m.model === domainId; })[0] || null;
      if (!domain) {
        document.title = "Document inconnu — AXΨL";
        $("homeTitle").textContent = "Document inconnu";
        $("homeCrumb").hidden = false;
        $("homeCrumbSectorWrap").hidden = true;
        $("homeCrumbName").textContent = domainId;
        $("domainActions").hidden = true;
        $("homeCount").textContent = domainId;
        $("newDossier").hidden = true;
        $("dossierList").innerHTML = "<div class=\"empty\"><p>Aucun document « " + esc(domainId) + " ».</p>"
          + "<a class=\"primary linkbtn\" href=\"/domaines\">Voir les domaines</a></div>";
        return;
      }
      var shown = list.filter(function (d) { return d.model === domain.model; });
      var mySector = sectors.filter(function (x) { return x.id === domain.sector; })[0];
      $("homeCrumbSectorWrap").hidden = !mySector;
      if (mySector) { $("homeCrumbSector").textContent = mySector.title; $("homeCrumbSector").href = sectorUrl(mySector.id); }
      $("homeTitle").textContent = domain.title;
      $("homeCrumbName").textContent = domain.title;
      document.title = domain.title + " — AXΨL";
      $("homeCount").textContent = domain.model + " · " + (shown.length ? plural(shown.length, "dossier", "dossiers") : "aucun dossier pour l’instant");
      // EX-08-07 : un document archivé n'accepte plus de nouveaux dossiers.
      var archived = !!domain.archived;
      $("newDossier").hidden = archived;
      $("domainArchived").hidden = !archived;
      // Un document créé sur le web se modifie et se supprime ; tout document se duplique.
      var editable = domain.kind === "domaine";
      // Les actions de tous les jours restent visibles ; les autres sont dans « Plus d’actions ».
      $("domainActions").innerHTML = (editable && !archived
        ? "<a class=\"ghost linkbtn\" id=\"editDomain\" href=\"" + esc(domainUrl(domain.model)) + "/modifier\">Modifier le document</a>" : "")
        + "<details class=\"more\" id=\"domainMore\"><summary class=\"ghost linkbtn\">Plus d’actions</summary><div class=\"menu\">"
        + "<a id=\"letterheadLink\" href=\"" + esc(domainUrl(domain.model)) + "/en-tete\">En-tête et logo</a>"
        + "<a id=\"copyDomain\" href=\"/nouveau-domaine?depuis=" + encodeURIComponent(domain.model) + "\">"
        + (editable ? "Dupliquer" : "Dupliquer en document modifiable") + "</a>"
        + (editable ? "<a id=\"versionsLink\" href=\"" + esc(domainUrl(domain.model)) + "/versions\">Versions</a>" : "")
        + "<button type=\"button\" id=\"saveTemplate\">Enregistrer comme modèle</button>"
        + "<button type=\"button\" id=\"moveDocument\">Changer de domaine…</button>"
        + (editable ? "<button type=\"button\" id=\"archiveDomain\">" + (archived ? "Désarchiver le document" : "Archiver le document") + "</button>" : "")
        + (editable ? "<button type=\"button\" class=\"danger-item\" id=\"deleteDomain\">Supprimer le document</button>" : "")
        + "</div></details>";
      $("domainActions").hidden = false;
      var done = new URLSearchParams(location.search).get("ok");
      if (done) {
        toast(done === "modifie" ? "Document « " + domain.title + " » enregistré." : "Document « " + domain.title + " » créé. Créez maintenant son premier dossier.");
        history.replaceState(null, "", location.pathname);
      }
      domainShown = shown;
      domainTable = null;
      renderDomainView();
    });
  }
  /* Les dossiers d'un document : en liste, en tableau (les valeurs de ses
     premiers champs, triables) ou en colonnes par statut (comme Airtable). */
  var DOSSIER_VIEWS = { liste: 1, tableau: 1, colonnes: 1 };
  var domainShown = [], domainTable = null, tableSort = { key: "updated", dir: -1 };
  function domainView() {
    var v = new URLSearchParams(location.search).get("vue");
    if (!DOSSIER_VIEWS[v]) { try { v = localStorage.getItem("axpl-vue"); } catch { v = null; } }
    return DOSSIER_VIEWS[v] ? v : "liste";
  }
  function dossierListHtml(shown) {
    return shown.length
      ? "<ul class=\"dlist\">" + shown.map(function (d) {
          return "<li><a class=\"dname\" href=\"" + esc(dossierUrl(d.id)) + "\">" + esc(d.id) + "</a>" + stateBadge(d)
            + (d.locked ? "" : "<button type=\"button\" class=\"ghost small\" data-delete=\"" + esc(d.id) + "\" aria-label=\"Supprimer le dossier " + esc(d.id) + "\">Supprimer</button>") + "</li>";
        }).join("") + "</ul>"
      : domain && domain.archived
        ? "<div class=\"empty\"><p>Ce document archivé n’a aucun dossier.</p></div>"
        : "<div class=\"empty\"><p>Créez le premier dossier de ce document.</p><button type=\"button\" class=\"primary\" data-new>Nouveau dossier</button></div>";
  }
  function renderDomainView() {
    var v = domainView(), shown = domainShown;
    $("dossierViews").hidden = !shown.length;
    $("dossierViews").querySelectorAll("[data-view]").forEach(function (b) { b.setAttribute("aria-pressed", String(b.getAttribute("data-view") === v)); });
    if (!shown.length || v === "liste") { $("dossierList").innerHTML = dossierListHtml(shown); return; }
    if (domainTable) { $("dossierList").innerHTML = v === "tableau" ? dossierTableHtml(domainTable) : dossierBoardHtml(domainTable); return; }
    $("dossierList").innerHTML = "<div class=\"skeleton short\" aria-hidden=\"true\"></div>";
    get("/api/models/" + encodeURIComponent(domain.model) + "/table").then(function (t) {
      if (t.offline) { return; }
      if (t.error) { toast(t.error); $("dossierList").innerHTML = dossierListHtml(shown); return; }
      domainTable = t;
      renderDomainView();
    });
  }
  function sortValue(row, key) {
    if (key === "id") { return row.id; }
    if (key === "status") { return row.statusTitle || row.status || ""; }
    if (key === "updated") { return row.updated || ""; }
    return (row.values || {})[key.slice(2)] || "";
  }
  function compareRows(a, b) {
    var x = sortValue(a, tableSort.key), y = sortValue(b, tableSort.key);
    var nx = Number(String(x).replace(",", ".")), ny = Number(String(y).replace(",", "."));
    var c = x !== "" && y !== "" && !isNaN(nx) && !isNaN(ny) ? nx - ny : String(x).localeCompare(String(y), "fr", { numeric: true });
    return c * tableSort.dir;
  }
  /* Les valeurs du tableau viennent de Pharo en texte brut (« 750000 ») :
     un nombre ou un montant s'affiche groupé (« 750 000 »), jamais un
     identifiant (NIF, numéro), d'après le type de la colonne. */
  var NUMBER_KINDS = { number: 1, integer: 1, money: 1, computed: 1 };
  function tableValue(t, c, v) {
    var kind = (t.kinds || [])[t.columns.indexOf(c)];
    if (!v || !NUMBER_KINDS[kind] || !/^-?[\d\s\u00a0\u202f]+([.,]\d+)?$/.test(v)) { return v; }
    var n = Number(v.replace(/[\s\u00a0\u202f]/g, "").replace(",", "."));
    return isFinite(n) ? n.toLocaleString("fr-FR", { maximumFractionDigits: 2 }) : v;
  }
  function dossierTableHtml(t) {
    var cols = [["id", "Dossier"], ["status", "Statut"]].concat(t.columns.map(function (c) { return ["c:" + c, c]; })).concat([["updated", "Modifié le"]]);
    // Une colonne dont toutes les valeurs sont des nombres s'aligne à droite.
    var numeric = {};
    t.columns.forEach(function (c) {
      var vals = t.dossiers.map(function (d) { return (d.values || {})[c] || ""; }).filter(Boolean);
      numeric[c] = vals.length > 0 && vals.every(function (v) { return /^-?[\d\s\u00a0\u202f]+([.,]\d+)?$/.test(v); });
    });
    var head = cols.map(function (c) {
      var on = tableSort.key === c[0];
      return "<th scope=\"col\"" + (numeric[c[1]] && c[0].indexOf("c:") === 0 ? " class=\"num\"" : "") + " aria-sort=\"" + (on ? (tableSort.dir > 0 ? "ascending" : "descending") : "none") + "\"><button type=\"button\" class=\"th-sort\" data-sort=\"" + esc(c[0]) + "\">"
        + esc(c[1]) + "<span class=\"sort-ic\" aria-hidden=\"true\">" + (on ? (tableSort.dir > 0 ? "▲" : "▼") : "↕") + "</span></button></th>";
    }).join("");
    var rows = t.dossiers.slice().sort(compareRows).map(function (d) {
      return "<tr><th scope=\"row\"><a class=\"dname\" href=\"" + esc(dossierUrl(d.id)) + "\">" + esc(d.id) + "</a></th><td>" + stateBadge(d) + "</td>"
        + t.columns.map(function (c) { return "<td" + (numeric[c] ? " class=\"num\"" : "") + ">" + esc(tableValue(t, c, (d.values || {})[c] || "")) + "</td>"; }).join("")
        + "<td class=\"nowrap\">" + (d.updated ? esc(frStamp(d.updated)) : "") + "</td></tr>";
    }).join("");
    return "<div class=\"dtable-wrap\" role=\"region\" aria-label=\"Dossiers en tableau\" tabindex=\"0\"><table class=\"dtable\"><thead><tr>" + head + "</tr></thead><tbody>" + rows + "</tbody></table></div>";
  }
  function dossierBoardHtml(t) {
    var known = {};
    t.states.forEach(function (s) { known[s.status] = true; });
    var cols = t.states.map(function (s, i) {
      var cards = t.dossiers.filter(function (d) { return (d.status || "brouillon") === s.status; });
      return "<section class=\"kcol tone-" + (STATUS_TONES[s.status] || "draft") + "\" aria-labelledby=\"kc-" + i + "\"><header><span class=\"tdot\" aria-hidden=\"true\"></span><h2 id=\"kc-" + i + "\">" + esc(s.title) + "</h2><span class=\"cpill\">" + cards.length + "</span></header>"
        + "<ul class=\"kcards\">" + (cards.length ? cards.map(function (d) {
          var vals = t.columns.map(function (c) { return tableValue(t, c, (d.values || {})[c] || ""); }).filter(Boolean).slice(0, 2);
          return "<li class=\"kcard\"><a class=\"dname\" href=\"" + esc(dossierUrl(d.id)) + "\">" + esc(d.id) + "</a>"
            + (vals.length ? "<p class=\"kmeta\">" + esc(vals.join(" · ")) + "</p>" : "")
            + (d.updated ? "<p class=\"ev-meta\">" + esc("modifié le " + frStamp(d.updated)) + "</p>" : "") + "</li>";
        }).join("") : "<li class=\"kempty\">Aucun dossier</li>") + "</ul></section>";
    }).join("");
    return "<div class=\"kboard\" role=\"region\" aria-label=\"Dossiers par statut\" tabindex=\"0\">" + cols + "</div>";
  }
  $("dossierViews").addEventListener("click", function (e) {
    var b = e.target.closest("[data-view]");
    if (!b) { return; }
    var v = b.getAttribute("data-view"), q = new URLSearchParams(location.search);
    try { localStorage.setItem("axpl-vue", v); } catch { /* stockage indisponible */ }
    if (v === "liste") { q.delete("vue"); } else { q.set("vue", v); }
    history.replaceState(null, "", location.pathname + (q.toString() ? "?" + q.toString() : ""));
    renderDomainView();
  });
  $("dossierList").addEventListener("click", function (e) {
    var b = e.target.closest("[data-sort]");
    if (!b || !domainTable) { return; }
    var key = b.getAttribute("data-sort");
    tableSort = { key: key, dir: tableSort.key === key ? -tableSort.dir : 1 };
    $("dossierList").innerHTML = dossierTableHtml(domainTable);
    var again = $("dossierList").querySelector("[data-sort=\"" + key + "\"]");
    if (again) { again.focus(); }
  });
  function reloadView() {
    if (sectorId) { return loadSector(); }
    if (lhModel) { return lh.dirty ? Promise.resolve() : loadLetterhead(); }
    // L'éditeur garde ce qui a été saisi : on ne le recharge pas au retour de Pharo.
    if (editorView) { return ed.fields.length ? Promise.resolve() : loadEditor(); }
    if (a4View) { return loadA4(); }
    if (dossierId) { return load(); }
    return domainId ? loadDomain() : loadDomains();
  }
  function newDossier() {
    if (!domain) { return; }
    // Un document numéroté propose son prochain numéro comme nom du dossier.
    get("/api/models/" + encodeURIComponent(domain.model) + "/next").then(function (r) {
      askNewDossier(r && r.number ? r.number : "");
    });
  }
  function askNewDossier(number) {
    ask({ title: "Nouveau dossier", text: "Document : " + domain.title + ". Un formulaire vide, que vous enregistrerez ensuite.", submit: "Créer",
      fields: [{ name: "name", label: "Nom du dossier", required: true, value: number,
        hint: number ? "Proposé : le prochain numéro, attribué au dossier. Pas de / \\ : dans le nom." : "Par exemple : dupont-2026. Pas de / \\ : dans le nom." }] }).then(function (v) {
      if (!v) { return; }
      post("/api/dossiers", { name: v.name, model: domain.model }).then(function (r) {
        if (r.error) { toast(r.error); return; }
        navigate(dossierUrl(r.id));
      });
    });
  }
  function deleteDossier(id) {
    ask({ title: "Supprimer « " + id + " » ?", text: "Le dossier et son fichier sont supprimés définitivement.", submit: "Supprimer", danger: true }).then(function (v) {
      if (!v) { return; }
      send("DELETE", "/api/dossiers/" + encodeURIComponent(id)).then(function (r) {
        if (r.error) { toast(r.error); return; }
        toast("Dossier « " + id + " » supprimé.");
        reloadView();
      });
    });
  }
  $("newDossier").addEventListener("click", newDossier);
  $("retry").addEventListener("click", ping);
  window.addEventListener("offline", goOffline);
  window.addEventListener("online", ping);
  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-delete]");
    if (b) { deleteDossier(b.getAttribute("data-delete")); }
    if (e.target.closest("[data-new]")) { newDossier(); }
  });

  /* Aperçu A4 : la même description, mise en page pour l'impression ou un
     PDF (« Enregistrer au format PDF » dans la fenêtre d'impression). Les
     options sont dans l'adresse, pour qu'un aperçu se partage tel quel. */
  var a4 = { level: "simple", blank: false, trace: false, sign: true };
  function readA4Options() {
    var q = new URLSearchParams(location.search);
    a4.level = q.get("level") || "simple";
    a4.blank = q.get("vierge") === "1";
    a4.trace = q.get("trace") === "1";
    a4.sign = q.get("signature") !== "0";
  }
  function writeA4Options() {
    var q = new URLSearchParams();
    q.set("level", a4.level);
    if (a4.blank) { q.set("vierge", "1"); }
    if (a4.trace) { q.set("trace", "1"); }
    if (!a4.sign) { q.set("signature", "0"); }
    history.replaceState(null, "", location.pathname + "?" + q.toString());
  }
  function frDate(iso) {
    var m = /^(\d{4})-(\d{2})-(\d{2})/.exec(iso || "");
    return m ? m[3] + "/" + m[2] + "/" + m[1] : iso;
  }
  /* Dates à la française, sans Intl : le premier Intl.DateTimeFormat d'une
     page charge les données de fuseaux horaires (une tâche longue, non
     attribuée, de plusieurs centaines de millisecondes). */
  function two(n) { return (n < 10 ? "0" : "") + n; }
  function frDay(d) { return two(d.getDate()) + "/" + two(d.getMonth() + 1) + "/" + d.getFullYear(); }
  function frClock(d) { return frDay(d) + " " + two(d.getHours()) + ":" + two(d.getMinutes()); }
  function frDateTime(text) {
    var d = new Date(text);
    return isNaN(d.getTime()) ? text : frClock(d);
  }
  function a4Table(f) {
    var cols = f.columns || [], rows = a4.blank ? [{}, {}, {}, {}] : (f.value || []);
    var num = function (c) { return c.type === "number" || c.type === "money" || c.type === "computed"; };
    return "<table class=\"lines\"><thead><tr>" + cols.map(function (c) {
      return "<th scope=\"col\"" + (num(c) ? " class=\"num\"" : "") + ">" + esc(c.label) + (c.currency ? " (" + esc(c.currency.symbol) + ")" : "") + "</th>";
    }).join("") + "</tr></thead><tbody>" + (rows.length ? rows.map(function (row) {
      return "<tr>" + cols.map(function (c) {
        var v = row[c.label];
        var text = a4.blank ? "" : (v == null || v === "" ? "" : (num(c) ? fmtValue(v, c.currency) : (c.type === "date" ? frDate(v) : v)));
        return "<td" + (num(c) ? " class=\"num\"" : "") + ">" + esc(text) + "</td>";
      }).join("") + "</tr>";
    }).join("") : "<tr><td colspan=\"" + cols.length + "\" class=\"empty-val\">Aucune ligne</td></tr>") + "</tbody></table>";
  }
  function a4Value(f) {
    var v = f.value;
    if (f.type === "table") { return a4Table(f); }
    if (f.type === "computed") { return a4.blank ? "<span class=\"fill\"><span class=\"sr-only\">À calculer</span></span>" : "<strong>" + esc(fmtValue(v, f.currency)) + "</strong>"; }
    if (a4.blank) {
      if (f.type === "signature" || f.type === "image") { return "<span class=\"fill tall\"><span class=\"sr-only\">" + (f.type === "signature" ? "À signer" : "Image") + "</span></span>"; }
      if (f.type === "longtext") { return "<span class=\"fill tall\"><span class=\"sr-only\">À remplir</span></span>"; }
      if (f.type === "boolean") { return "<span class=\"box\">☐ Oui</span><span class=\"box\">☐ Non</span>"; }
      if (f.type === "select" || f.type === "multiselect") { return f.options.map(function (o) { return "<span class=\"box\">☐ " + esc(o) + "</span>"; }).join(" "); }
      if (f.type === "date") { return "<span class=\"fill date\"><span>jj</span><span>mm</span><span>aaaa</span></span>"; }
      return "<span class=\"fill\"><span class=\"sr-only\">À remplir</span></span>";
    }
    if (f.type === "boolean") { return v === true ? "<span class=\"box\">☑ Oui</span><span class=\"box\">☐ Non</span>" : "<span class=\"box\">☐ Oui</span><span class=\"box\">☑ Non</span>"; }
    if (v === null || v === undefined || v === "") { return "<span class=\"empty-val\">Non renseigné</span>"; }
    if (f.type === "date") { return esc(frDate(v)); }
    if (f.type === "datetime") { return esc(frDate(String(v).slice(0, 10)) + " à " + String(v).slice(11, 16)); }
    if (f.type === "multiselect") { return esc((v || []).join(", ")); }
    if (f.type === "password") { return "••••••"; }
    if (f.type === "reference") { return esc(f.displayValue || v); }
    // Étape D
    if (f.type === "money") { return esc(fmtMoney(v, f.currency)); }
    if (f.type === "longtext") { return "<span class=\"multiline\">" + esc(v) + "</span>"; }
    if (f.type === "identifier") { return "<span class=\"ident\">" + esc(v) + "</span>"; }
    if (f.type === "signature") { return "<img class=\"a4-sig\" src=\"" + fileUrl(f) + "\" alt=\"Signature\">"; }
    if (f.type === "image") { return "<img class=\"a4-img\" src=\"" + fileUrl(f) + "\" alt=\"" + esc(v.name) + "\">"; }
    if (f.type === "file") { return "Pièce jointe : " + esc(v.name) + " <span class=\"empty-val\">(" + esc(v.sizeText) + ")</span>"; }
    return esc(v);
  }
  /* Une seule page A4 : la feuille est mesurée hors écran, à la taille
     exacte de la page imprimée (186 × 267 mm entre les marges), puis
     resserrée cran par cran (espacements, 3 puis 4 colonnes, police)
     jusqu'à ce qu'elle tienne. Au-delà du dernier cran (des dizaines de
     champs), elle s'imprime sur plusieurs pages. */
  var FITS = 4;
  function fitLevel(html) {
    var probe = document.createElement("div");
    probe.className = "sheet measure";
    probe.setAttribute("aria-hidden", "true");
    probe.innerHTML = html;
    document.body.appendChild(probe);
    var limit = 263 * 96 / 25.4;   // 267 mm moins une marge de sûreté
    var level = 0;
    for (; level <= FITS; level++) {
      probe.className = "sheet measure fit-" + level;
      if (probe.offsetHeight <= limit) { break; }
    }
    probe.remove();
    return level;
  }
  // Le haut de la feuille : l'en-tête du domaine (logo, organisation,
  // informations) d'un côté, le titre et les références du document de l'autre.
  function hasLetterhead(lh) { return !!(lh && (lh.name || (lh.lines || []).length || lh.logo)); }
  function infoHtml(lh) {
    var lines = (lh.lines || []).map(function (line) {
      var m = /^([^:]{1,30}?)\s*:\s*(.+)$/.exec(line);
      return "<p>" + (m ? "<b>" + esc(m[1]) + " :</b> " + esc(m[2]) : esc(line)) + "</p>";
    }).join("");
    return lh.name || lines ? "<div class=\"issuer-text\">" + (lh.name ? "<p class=\"org\">" + esc(lh.name) + "</p>" : "") + lines + "</div>" : "";
  }
  // Avec un en-tête, le haut de la feuille ne montre que ses deux blocs, le
  // logo et les informations, chacun à gauche ou à droite ; le titre reste
  // pour les lecteurs d'écran. Sur un même côté, le logo est au bord.
  function sheetHead(title, meta, lh) {
    if (!hasLetterhead(lh)) {
      return "<header class=\"shead\"><div><p class=\"brand\">AXΨL</p><h1>" + esc(title) + "</h1></div><p class=\"meta\">" + meta + "</p></header>";
    }
    var logo = lh.logo ? "<img class=\"logo-img\" src=\"" + esc(lh.logo) + "\" alt=\"" + (lh.name ? "" : "Logo") + "\">" : "";
    var info = infoHtml(lh), left = "", right = "";
    var logoLeft = lh.logoPosition === "gauche", infoLeft = lh.infoPosition === "gauche";
    if (logoLeft) { left += logo; }
    if (infoLeft) { left += info; } else { right += info; }
    if (!logoLeft) { right += logo; }
    var sides = "<div class=\"lh-side left\">" + left + "</div><div class=\"lh-side right\">" + right + "</div>";
    if (lh.printTitle) { return "<header class=\"shead lh\">" + sides + "</header><h1 class=\"doc-title\">" + esc(title) + "</h1>"; }
    return "<header class=\"shead lh\"><h1 class=\"sr-only\">" + esc(title) + "</h1>" + sides + "</header>";
  }
  function renderA4(d, trace) {
    var today = frDay(new Date());
    var info = d.dossier || {};
    var status = a4.blank ? "Formulaire vierge" : (info.saved && !info.unsaved ? "Dossier enregistré" : "Dossier non enregistré");
    var lhp = a4.letterhead || {}, excluded = lhp.excluded || [];
    var blankValue = function (f) { var v = f.value; return v == null || v === "" || (Array.isArray(v) && !v.length); };
    var sections = d.sections.map(function (title) {
      var fields = d.fields.filter(function (f) {
        return (f.section || d.defaultSection) === title && excluded.indexOf(f.label) < 0
          && !(lhp.hideEmpty && !a4.blank && f.type !== "computed" && blankValue(f));
      });
      var hidden = d.hidden.filter(function (h) { return (h.section || d.defaultSection) === title; });
      if (!fields.length) { return ""; }
      var rows = fields.map(function (f) {
        return "<div class=\"fld" + (f.type === "table" || f.type === "longtext" ? " wide" : "") + (f.type === "computed" ? " total" : "") + "\"><dt>" + esc(f.label) + "</dt><dd>" + a4Value(f) + "</dd></div>";
      }).join("");
      var note = hidden.length ? "<p class=\"hidden-line\">Non imprimés à ce niveau : " + esc(hidden.map(function (h) { return h.label; }).join(", ")) + ".</p>" : "";
      // Une section de calculs seulement : un bloc de totaux, à droite, le dernier en gras.
      if (fields.every(function (f) { return f.type === "computed"; })) {
        return "<section class=\"totals-sec\"><h2>" + esc(title) + "</h2><table class=\"totals\"><tbody>" + fields.map(function (f, k) {
          return "<tr" + (k === fields.length - 1 && fields.length > 1 ? " class=\"grand\"" : "") + "><th scope=\"row\">" + esc(f.label) + "</th><td class=\"num\">"
            + (a4.blank ? "" : esc(fmtValue(f.value, f.currency))) + "</td></tr>";
        }).join("") + "</tbody></table>" + note + "</section>";
      }
      return "<section><h2>" + esc(title) + "</h2><dl class=\"fields\">" + rows + "</dl>" + note + "</section>";
    }).join("");
    var signers = (lhp.signatures || []).length ? lhp.signatures : ["Signature de la personne concernée", "Signature du responsable"];
    var sign = a4.sign ? "<section class=\"sign\"><h2>Signatures</h2><div class=\"sgrid\">"
      + "<div class=\"fld\"><p class=\"sl\">Fait à</p><span class=\"fill\"></span></div>"
      + "<div class=\"fld\"><p class=\"sl\">Le</p><span class=\"fill date\"><span>jj</span><span>mm</span><span>aaaa</span></span></div>"
      + signers.map(function (who) { return "<div class=\"fld\"><p class=\"sl\">" + esc(who) + "</p><span class=\"fill tall\"></span></div>"; }).join("")
      + "</div></section>" : "";
    var annex = "";
    if (a4.trace) {
      annex = "<section class=\"annex\"><h2>Annexe — modifications du modèle (Ψ)</h2>" + (trace.length
        ? "<table><tr><th scope=\"col\">Date</th><th scope=\"col\">Modification</th></tr>" + trace.map(function (t) {
            return "<tr><td>" + esc(frDateTime(t.timestamp)) + "</td><td>" + esc(t.action) + "</td></tr>";
          }).join("") + "</table>"
        : "<p>Aucune modification du modèle : le formulaire est celui déclaré par la classe.</p>") + "</section>";
    }
    var meta = (a4.blank ? "" : "Dossier <strong>" + esc(dossierId) + "</strong><br>") + "Niveau " + esc(cap(d.level))
      + "<br>" + status + "<br>Imprimé le " + today;
    var page1 = "<div class=\"page1\">" + sheetHead(lhp.printTitle || d.title, meta, a4.letterhead)
      + sections + sign
      + "</div>";
    var fit = fitLevel(page1);
    var foot = lhp.footer ? "<footer class=\"sheet-foot\">" + esc(lhp.footer).replace(/\n/g, "<br>") + "</footer>" : "";
    $("paper").innerHTML = "<article class=\"sheet fit-" + fit + (fit > FITS ? " multi" : "") + (foot ? " has-foot" : "") + "\" aria-label=\"Feuille A4\">"
      + page1 + annex + foot + "</article>";
  }
  function loadA4() {
    writeA4Options();
    $("a4Levels").innerHTML = ["simple", "base", "expert"].map(function (lv) {
      return "<button type=\"button\" data-a4level=\"" + lv + "\" aria-pressed=\"" + (lv === a4.level) + "\">" + cap(lv) + "</button>";
    }).join("");
    $("a4Blank").checked = a4.blank;
    $("a4Trace").checked = a4.trace;
    $("a4Sign").checked = a4.sign;
    var calls = [get(api("form?level=" + encodeURIComponent(a4.level)))];
    if (a4.trace) { calls.push(get(api("psi/trace"))); }
    return Promise.all(calls).then(function (res) {
      var d = res[0];
      if (d.offline) { return; }
      if (d.error) { showMissingIn("paper", d.error); return; }
      if (d.levels) {
        $("a4Levels").innerHTML = d.levels.map(function (lv) {
          return "<button type=\"button\" data-a4level=\"" + lv + "\" aria-pressed=\"" + (lv === a4.level) + "\">" + esc(cap(lv)) + "</button>";
        }).join("");
      }
      var trace = res[1] && Array.isArray(res[1]) ? res[1] : [];
      var model = d.dossier && d.dossier.model;
      return (model ? get("/api/models/" + encodeURIComponent(model) + "/letterhead?resolved=1") : Promise.resolve(null)).then(function (lh) {
        a4.letterhead = lh && !lh.error && !lh.offline ? lh : null;
        showA4(d, trace);
      });
    });
  }
  function showA4(d, trace) {
    document.title = "Aperçu A4 — " + dossierId + " — AXΨL";
    $("a4CrumbDossier").textContent = dossierId;
    $("a4CrumbDossier").href = dossierUrl(dossierId) + "?level=" + encodeURIComponent(a4.level);
    $("a4Back").href = dossierUrl(dossierId) + "?level=" + encodeURIComponent(a4.level);
    if (d.dossier && d.dossier.model) {
      $("a4CrumbDomain").textContent = d.title;
      $("a4CrumbDomain").href = domainUrl(d.dossier.model);
    }
    renderA4(d, trace);
  }
  function showMissingIn(id, message) {
    $(id).innerHTML = "<div class=\"empty\"><p>" + esc(message) + "</p><a class=\"primary linkbtn\" href=\"/domaines\">Voir les domaines</a></div>";
  }
  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-a4level]");
    if (b) { a4.level = b.getAttribute("data-a4level"); loadA4(); }
  });
  [["a4Blank", "blank"], ["a4Trace", "trace"], ["a4Sign", "sign"]].forEach(function (pair) {
    $(pair[0]).addEventListener("change", function (e) { a4[pair[1]] = e.target.checked; loadA4(); });
  });
  $("a4Print").addEventListener("click", function () { window.print(); });


  /* Éditeur de domaine : un domaine métier décrit en données (AXPLDomain),
     sans classe Pharo. On le crée, on le duplique (y compris une classe
     décrite) ou on le modifie ; Pharo vérifie tout avant d'enregistrer. */
  var ED_TYPES = [["string", "Texte"], ["longtext", "Texte long (plusieurs lignes)"], ["integer", "Nombre entier"], ["number", "Nombre décimal"], ["money", "Montant (avec devise)"],
    ["boolean", "Oui / Non"], ["date", "Date"], ["datetime", "Date et heure"], ["select", "Liste de choix (un seul)"], ["multiselect", "Liste à choix multiples"], ["email", "Courriel"], ["phone", "Téléphone"],
    ["identifier", "Identifiant (NIF, STAT, CIN…)"], ["table", "Tableau (lignes répétées)"], ["computed", "Calcul"],
    ["reference", "Référence à une autre fiche"], ["file", "Pièce jointe (PDF ou image)"], ["image", "Image"], ["signature", "Signature"]];
  // Une icône par type de champ (palette et cartes du studio ; décoratives).
  var TYPE_ICONS = { string: "M4 7V5h16v2M12 5v14M9 19h6", longtext: "M4 6h16M4 10h16M4 14h16M4 18h10",
    integer: "M4 9h16M4 15h16M10 3 8 21M16 3l-2 18", number: "M4 9h16M4 15h16M10 3 8 21M16 3l-2 18",
    money: "M12 2v20M17 6H9.5a3.5 3.5 0 0 0 0 7h5a3.5 3.5 0 0 1 0 7H6", boolean: "M8 7h8a5 5 0 0 1 0 10H8A5 5 0 0 1 8 7zM16 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z",
    date: "M4 5h16v16H4zM4 10h16M8 3v4M16 3v4", datetime: "M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM12 7v5l3 2",
    select: "M4 6h16v12H4zM9 11l3 3 3-3", multiselect: "M4 6l2 2 3-3M4 13l2 2 3-3M12 7h8M12 14h8M12 20h8M4 20h3",
    email: "M3 6h18v12H3zM3 7l9 6 9-6", phone: "M5 3h4l2 5-3 2a11 11 0 0 0 6 6l2-3 5 2v4a2 2 0 0 1-2 2A17 17 0 0 1 3 5a2 2 0 0 1 2-2z",
    identifier: "M3 5h18v14H3zM8 12a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM5 16c.5-1.7 1.7-2.5 3-2.5s2.5.8 3 2.5M14 9h4M14 13h4",
    table: "M3 5h18v14H3zM3 10h18M3 15h18M9 5v14", computed: "M5 3h14v18H5zM8 7h8M8 12h.01M12 12h.01M16 12h.01M8 16h.01M12 16h.01M16 16h.01",
    reference: "M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1",
    file: "M21 11l-8.5 8.5a5 5 0 0 1-7-7L14 4a3.5 3.5 0 0 1 5 5l-8.5 8.5a2 2 0 0 1-3-3L15 7",
    image: "M3 5h18v14H3zM8.5 10.5h.01M21 15l-5-5-11 9", signature: "M4 20h4L19 9l-4-4L4 16zM14 6l4 4" };
  function typeIcon(type, cls) {
    return "<svg class=\"" + cls + "\" viewBox=\"0 0 24 24\" aria-hidden=\"true\" focusable=\"false\"><path d=\"" + (TYPE_ICONS[type] || TYPE_ICONS.string) + "\"/></svg>";
  }
  var COL_TYPES = [["string", "Texte"], ["number", "Nombre"], ["money", "Montant"], ["date", "Date"], ["select", "Liste"], ["computed", "Calcul"]];
  // Étape D : formats d'identifiant proposés (0 chiffre, A lettre, * l'un ou l'autre).
  var MASKS = [["0000000000", "NIF (10 chiffres)"], ["00000 00 0000 0 00000", "STAT (17 chiffres)"], ["000 000 000 000", "CIN (12 chiffres)"]];
  var NUMERIC = { number: true, integer: true, money: true, computed: true };
  var ed = { levels: ["simple", "base", "expert"], title: "", fields: [], checks: [], hiddenSections: [], assisted: false, approved: false, dirty: false, saving: false, models: [], targets: {},
    currencies: [{ code: "MGA", name: "Ariary", symbol: "Ar", decimals: 0 }] };
  function emptyField() {
    return { label: "", type: "string", section: "", level: ed.levels[0], required: false, options: [], explanations: {}, columns: [], formula: "", default: null, numbering: null, locked: false, reference: "", display: [], copies: [], link: "copie", multiple: false, currency: null, mask: "",
      minLength: null, maxLength: null, min: null, max: null, unique: false, condition: null, key: "", description: "", width: "normal", active: true };
  }
  function edFieldFrom(f) {
    return { label: f.label || "", type: f.type || "string", section: f.section || "", level: f.level || ed.levels[0],
      required: f.required === true, options: (f.options || []).slice(), explanations: Object.assign({}, f.explanations || {}),
      columns: (f.columns || []).map(function (c) { return { label: c.label || "", type: c.type || "string", options: (c.options || []).slice(), formula: c.formula || "", currency: c.currency || null }; }),
      currency: f.currency || null, mask: f.mask || "",
      formula: f.formula || "", default: f.default == null ? null : f.default, numbering: f.numbering || null, locked: f.locked === true,
      reference: f.reference || "", display: (f.display || []).slice(), link: f.link === "dynamique" ? "dynamique" : "copie", multiple: f.multiple === true,
      copies: (f.copies || []).map(function (c) { return { from: c.from || "", to: c.to || "" }; }),
      minLength: f.minLength == null ? null : f.minLength, maxLength: f.maxLength == null ? null : f.maxLength,
      min: f.min == null ? null : f.min, max: f.max == null ? null : f.max, unique: f.unique === true,
      key: f.key || "", description: f.description || "", width: f.width === "large" ? "large" : "normal", active: f.active !== false,
      condition: f.condition ? { field: f.condition.field || "", op: f.condition.op || "rempli", value: f.condition.value || "", effect: f.condition.effect || "visible" } : null };
  }
  function edCard(f, i) {
    var n = i + 1, id = function (k) { return "ed-" + k + "-" + i; };
    var types = ED_TYPES.map(function (t) { return "<option value=\"" + t[0] + "\"" + (t[0] === f.type ? " selected" : "") + ">" + t[1] + "</option>"; }).join("");
    var levels = ed.levels.map(function (lv) { return "<option value=\"" + esc(lv) + "\"" + (lv === f.level ? " selected" : "") + ">" + esc(cap(lv)) + "</option>"; }).join("");
    var expl = ed.levels.map(function (lv) {
      return "<div class=\"ed-fld\"><label for=\"" + id("x" + lv) + "\">Niveau " + esc(cap(lv)) + "</label>"
        + "<textarea class=\"in\" rows=\"2\" id=\"" + id("x" + lv) + "\" data-i=\"" + i + "\" data-k=\"x:" + esc(lv) + "\">" + esc(f.explanations[lv] || "") + "</textarea></div>";
    }).join("");
    return "<section class=\"card ed-field" + (f.active ? "" : " ed-off") + "\" aria-labelledby=\"" + id("h") + "\" data-card=\"" + i + "\">"
      + "<header><span class=\"ed-grip\" draggable=\"true\" data-grip=\"" + i + "\" title=\"Glisser pour déplacer (ou ↑ ↓)\" aria-hidden=\"true\">⠿</span>"
      + "<span class=\"ed-tic\">" + typeIcon(f.type, "") + "</span>"
      + "<h2 id=\"" + id("h") + "\">Champ " + n + "<span class=\"count\" id=\"" + id("name") + "\">" + (f.label ? " — " + esc(f.label) : "") + "</span>"
      + (f.active ? "" : " <span class=\"count\">(inactif)</span>") + "</h2>"
      + "<div class=\"ed-actions\">"
      + "<button type=\"button\" class=\"ghost small\" data-move=\"-1\" data-i=\"" + i + "\"" + (i ? "" : " disabled") + " aria-label=\"Monter le champ " + n + "\">↑</button>"
      + "<button type=\"button\" class=\"ghost small\" data-move=\"1\" data-i=\"" + i + "\"" + (i < ed.fields.length - 1 ? "" : " disabled") + " aria-label=\"Descendre le champ " + n + "\">↓</button>"
      + "<button type=\"button\" class=\"ghost small\" data-drop=\"" + i + "\"" + (ed.fields.length > 1 ? "" : " disabled") + " aria-label=\"Supprimer le champ " + n + "\">Supprimer</button>"
      + "</div></header>"
      + "<div class=\"ed-grid\">"
      + "<div class=\"ed-fld\"><label for=\"" + id("label") + "\">Libellé</label><input class=\"in\" type=\"text\" id=\"" + id("label") + "\" data-i=\"" + i + "\" data-k=\"label\" data-old=\"" + esc(f.label.trim()) + "\" maxlength=\"80\" autocomplete=\"off\" value=\"" + esc(f.label) + "\"></div>"
      + "<div class=\"ed-fld\"><label for=\"" + id("type") + "\">Type</label><select class=\"in\" id=\"" + id("type") + "\" data-i=\"" + i + "\" data-k=\"type\">" + types + "</select></div>"
      + "<div class=\"ed-fld\"><label for=\"" + id("section") + "\">Section <span class=\"opt\">(facultatif)</span></label><input class=\"in\" type=\"text\" id=\"" + id("section") + "\" data-i=\"" + i + "\" data-k=\"section\" list=\"edSections\" maxlength=\"60\" autocomplete=\"off\" value=\"" + esc(f.section) + "\"></div>"
      + "<div class=\"ed-fld\"><label for=\"" + id("level") + "\">Visible à partir du niveau</label><select class=\"in\" id=\"" + id("level") + "\" data-i=\"" + i + "\" data-k=\"level\">" + levels + "</select></div>"
      + "<div class=\"ed-fld wide\"><label for=\"" + id("desc") + "\">Description <span class=\"opt\">(facultatif, affichée sous le libellé)</span></label>"
      + "<input class=\"in\" type=\"text\" id=\"" + id("desc") + "\" data-i=\"" + i + "\" data-k=\"description\" maxlength=\"300\" autocomplete=\"off\" value=\"" + esc(f.description) + "\"></div>"
      + "<div class=\"ed-fld\"><label for=\"" + id("width") + "\">Largeur</label><select class=\"in\" id=\"" + id("width") + "\" data-i=\"" + i + "\" data-k=\"width\">"
      + opts([["normal", "Normale"], ["large", "Toute la ligne"]], f.width) + "</select></div>"
      + "<div class=\"ed-fld\"><p class=\"lbl\">Identifiant technique</p><p class=\"ed-key mono\" id=\"" + id("key") + "\">"
      + (f.key ? esc(f.key) : "<span class=\"opt\">attribué à l’enregistrement</span>") + "</p></div>"
      + "<div class=\"ed-fld\"><label class=\"check\"><input type=\"checkbox\" id=\"" + id("active") + "\" data-i=\"" + i + "\" data-k=\"active\"" + (f.active ? " checked" : "") + ">Actif</label></div>"
      + "<div class=\"ed-fld wide\"" + (f.type === "select" || f.type === "multiselect" ? "" : " hidden") + " data-options=\"" + i + "\"><label for=\"" + id("options") + "\">Choix de la liste</label>"
      + "<p class=\"hint\" id=\"" + id("ohint") + "\">Un choix par ligne.</p>"
      + "<textarea class=\"in\" rows=\"3\" id=\"" + id("options") + "\" data-i=\"" + i + "\" data-k=\"options\" aria-describedby=\"" + id("ohint") + "\">" + esc(f.options.join("\n")) + "</textarea></div>"
      + (f.type === "computed" ? edFormulaBlock(f, i) : "")
      + (f.type === "table" ? edColumnsBlock(f, i) : "")
      + (f.type === "reference" ? edReferenceBlock(f, i) : "")
      + (f.type === "money" || f.type === "computed" ? edCurrencyBlock(f, i) : "")
      + (f.type === "identifier" ? edMaskBlock(f, i) : "")
      + (f.type === "computed" ? "" : "<label class=\"check wide\"><input type=\"checkbox\" data-i=\"" + i + "\" data-k=\"required\"" + (f.required ? " checked" : "") + ">"
        + (f.type === "table" ? "Obligatoire (au moins une ligne)" : "Obligatoire") + "</label>")
      + (f.type === "table" || f.type === "computed" || f.type === "reference" || f.type === "datetime" || f.type === "multiselect" || ATTACH[f.type] ? "" : edOptionsBlock(f, i))
      + edRulesBlock(f, i)
      + "<details class=\"ed-expl wide\"><summary>Explications « Pourquoi ce champ ? » <span class=\"opt\">(facultatif)</span></summary><div class=\"ed-xgrid\">" + expl + "</div></details>"
      + "</div></section>";
  }
  // Ce qu'une formule peut citer : les champs Nombre et Calcul, et les
  // colonnes Nombre et Calcul des tableaux.
  function edReferences(except) {
    var refs = [];
    ed.fields.forEach(function (f) {
      if (!f.label.trim() || f === except) { return; }
      if (NUMERIC[f.type]) { refs.push("[" + f.label.trim() + "]"); }
      if (f.type === "table") {
        f.columns.forEach(function (c) {
          if (c.label.trim() && NUMERIC[c.type]) { refs.push("[" + f.label.trim() + "].[" + c.label.trim() + "]"); }
        });
      }
    });
    return refs;
  }
  // Étape C : valeur par défaut, numérotation automatique, verrouillage.
  function numberingPreview(format) {
    var now = new Date(), pad = function (n, w) { return String(n).padStart(w, "0"); };
    return String(format || "").replace(/\{AAAA\}/g, now.getFullYear()).replace(/\{AA\}/g, pad(now.getFullYear() % 100, 2))
      .replace(/\{MM\}/g, pad(now.getMonth() + 1, 2)).replace(/\{JJ\}/g, pad(now.getDate(), 2))
      .replace(/\{N\}/g, "1").replace(/\{(0+)\}/g, function (m, zeros) { return pad(1, zeros.length); });
  }
  /* M08 : les règles d'un champ (longueur, bornes, unicité, condition) et
     les contrôles de cohérence entre champs. Des données, jamais du code. */
  var TEXT_TYPES = { string: true, longtext: true, email: true, phone: true };
  var BOUND_TYPES = { number: true, integer: true, money: true, date: true };
  var UNIQUE_TYPES = { string: true, email: true, phone: true, identifier: true, number: true, integer: true };
  var COMPARABLE = { number: true, integer: true, money: true, computed: true, date: true };
  var COND_OPS = [["rempli", "est rempli"], ["vide", "est vide"], ["egal", "vaut"], ["different", "ne vaut pas"]];
  var CHECK_OPS = [["<", "avant / plus petit que"], ["<=", "au plus égal à"], ["=", "égal à"], ["!=", "différent de"], [">=", "au moins égal à"], [">", "après / plus grand que"]];
  function opts(list, value) {
    return list.map(function (o) { return "<option value=\"" + esc(o[0]) + "\"" + (o[0] === value ? " selected" : "") + ">" + esc(o[1]) + "</option>"; }).join("");
  }
  function edRulesBlock(f, i) {
    if (f.type === "table" || ATTACH[f.type]) { return ""; }
    var id = function (k) { return "ed-" + k + "-" + i; }, at = " data-i=\"" + i + "\"";
    var num = function (k, label, value, type) {
      return "<div class=\"ed-fld\"><label for=\"" + id(k) + "\">" + label + "</label><input class=\"in\" type=\"" + (type || "number") + "\"" + (type ? "" : " step=\"any\"")
        + " id=\"" + id(k) + "\"" + at + " data-k=\"rule:" + k + "\" value=\"" + esc(value == null ? "" : value) + "\"></div>";
    };
    var others = ed.fields.filter(function (g) { return g !== f && g.label.trim() && g.type !== "table" && !ATTACH[g.type]; });
    var c = f.condition || { field: "", op: "rempli", value: "", effect: "visible" };
    var parts = [];
    if (TEXT_TYPES[f.type]) { parts.push(num("minLength", "Longueur minimale", f.minLength) + num("maxLength", "Longueur maximale", f.maxLength)); }
    if (BOUND_TYPES[f.type]) {
      var t = f.type === "date" ? "date" : null;
      parts.push(num("min", f.type === "date" ? "Date au plus tôt" : "Valeur minimale", f.min, t) + num("max", f.type === "date" ? "Date au plus tard" : "Valeur maximale", f.max, t));
    }
    if (UNIQUE_TYPES[f.type]) {
      parts.push("<div class=\"ed-fld\"><label class=\"check\"><input type=\"checkbox\"" + at + " data-k=\"rule:unique\" id=\"" + id("unique") + "\"" + (f.unique ? " checked" : "") + ">Unique : deux dossiers ne peuvent pas avoir la même valeur</label></div>");
    }
    parts.push("<fieldset class=\"ed-cond wide\"><legend>Condition</legend>"
      + "<div class=\"ed-fld\"><label for=\"" + id("ceffect") + "\">Ce champ est</label><select class=\"in\" id=\"" + id("ceffect") + "\"" + at + " data-k=\"cond:effect\">"
      + opts(f.type === "computed" ? [["visible", "affiché seulement"]] : [["visible", "affiché seulement"], ["required", "obligatoire seulement"]], c.effect) + "</select></div>"
      + "<div class=\"ed-fld\"><label for=\"" + id("cfield") + "\">quand le champ</label><select class=\"in\" id=\"" + id("cfield") + "\"" + at + " data-k=\"cond:field\">"
      + "<option value=\"\">Toujours (pas de condition)</option>" + opts(others.map(function (g) { return [g.label.trim(), g.label.trim()]; }), c.field) + "</select></div>"
      + (c.field ? "<div class=\"ed-fld\"><label for=\"" + id("cop") + "\">…</label><select class=\"in\" id=\"" + id("cop") + "\"" + at + " data-k=\"cond:op\">" + opts(COND_OPS, c.op) + "</select></div>"
        + (c.op === "egal" || c.op === "different" ? "<div class=\"ed-fld\"><label for=\"" + id("cvalue") + "\">la valeur</label><input class=\"in\" type=\"text\" id=\"" + id("cvalue") + "\"" + at
          + " data-k=\"cond:value\" autocomplete=\"off\" aria-describedby=\"" + id("cvhint") + "\" value=\"" + esc(c.value) + "\"><p class=\"hint below\" id=\"" + id("cvhint") + "\">Pour une case à cocher : oui ou non.</p></div>" : "") : "")
      + "</fieldset>");
    var active = [];
    if (f.minLength != null || f.maxLength != null) { active.push("longueur"); }
    if (f.min != null || f.max != null) { active.push("bornes"); }
    if (f.unique) { active.push("unique"); }
    if (c.field) { active.push("condition"); }
    return "<details class=\"ed-more wide\"" + (active.length ? " open" : "") + "><summary>Règles" + (active.length ? " : " + active.join(", ") : " : longueur, bornes, unicité, condition") + "</summary><div class=\"ed-mgrid\">"
      + parts.join("") + "</div></details>";
  }
  function edRenderChecks() {
    var comparable = ed.fields.filter(function (g) { return g.label.trim() && COMPARABLE[g.type]; }).map(function (g) { return [g.label.trim(), g.label.trim()]; });
    $("edChecks").innerHTML = ed.checks.length ? "<ol class=\"ed-checks\">" + ed.checks.map(function (k, n) {
      var id = function (x) { return "ed-chk" + x + "-" + n; }, at = " data-c=\"" + n + "\"";
      return "<li><fieldset><legend>Contrôle " + (n + 1) + "</legend><div class=\"ed-chk-row\">"
        + "<div class=\"ed-fld\"><label for=\"" + id("left") + "\">Le champ</label><select class=\"in\" id=\"" + id("left") + "\"" + at + " data-k=\"chk:left\"><option value=\"\">Choisir…</option>" + opts(comparable, k.left) + "</select></div>"
        + "<div class=\"ed-fld\"><label for=\"" + id("op") + "\">doit être</label><select class=\"in\" id=\"" + id("op") + "\"" + at + " data-k=\"chk:op\">" + opts(CHECK_OPS, k.op) + "</select></div>"
        + "<div class=\"ed-fld\"><label for=\"" + id("right") + "\">le champ</label><select class=\"in\" id=\"" + id("right") + "\"" + at + " data-k=\"chk:right\"><option value=\"\">Choisir…</option>" + opts(comparable, k.right) + "</select></div>"
        + "<div class=\"ed-fld wide\"><label for=\"" + id("msg") + "\">Message si ce n’est pas le cas <span class=\"opt\">(facultatif)</span></label><input class=\"in\" type=\"text\" maxlength=\"200\" id=\"" + id("msg") + "\"" + at + " data-k=\"chk:message\" autocomplete=\"off\" value=\"" + esc(k.message || "") + "\"></div>"
        + "</div><button type=\"button\" class=\"ghost small\" data-dropcheck=\"" + n + "\">Retirer le contrôle " + (n + 1) + "</button></fieldset></li>";
    }).join("") + "</ol>" : "<p class=\"hint\">Aucun contrôle. Par exemple : « Date de fin » au moins égale à « Date de début », « Acompte » au plus égal à « Total ».</p>";
  }

  function edOptionsBlock(f, i) {
    var id = function (k) { return "ed-" + k + "-" + i; }, at = " data-i=\"" + i + "\"";
    var dflt;
    if (f.type === "boolean") {
      dflt = "<select class=\"in\" id=\"" + id("default") + "\"" + at + " data-k=\"default\"><option value=\"\">Aucune</option>"
        + "<option value=\"true\"" + (f.default === true ? " selected" : "") + ">Oui</option><option value=\"false\"" + (f.default === false ? " selected" : "") + ">Non</option></select>";
    } else if (f.type === "date") {
      dflt = "<select class=\"in\" id=\"" + id("default") + "\"" + at + " data-k=\"default\"><option value=\"\">Aucune</option>"
        + "<option value=\"today\"" + (f.default === "today" ? " selected" : "") + ">Date du jour</option></select>";
    } else if (f.type === "select") {
      dflt = "<select class=\"in\" id=\"" + id("default") + "\"" + at + " data-k=\"default\"><option value=\"\">Aucune</option>"
        + f.options.map(function (o) { return "<option" + (o === f.default ? " selected" : "") + ">" + esc(o) + "</option>"; }).join("") + "</select>";
    } else {
      dflt = "<input class=\"in\" type=\"" + (f.type === "integer" ? "number\" step=\"1" : (f.type === "number" || f.type === "money" ? "number\" step=\"any" : "text")) + "\" id=\"" + id("default") + "\"" + at + " data-k=\"default\" autocomplete=\"off\" value=\"" + esc(f.default == null ? "" : f.default) + "\">";
    }
    var numbered = f.numbering != null;
    var open = f.default != null || numbered || f.locked;
    return "<details class=\"ed-more wide\"" + (open ? " open" : "") + "><summary>Options : valeur par défaut" + (f.type === "string" ? ", numérotation" : "") + ", verrouillage</summary><div class=\"ed-mgrid\">"
      + "<div class=\"ed-fld\"><label for=\"" + id("default") + "\">Valeur par défaut</label>" + dflt + "</div>"
      + (f.type === "string" ? "<div class=\"ed-fld\"><label class=\"check\"><input type=\"checkbox\"" + at + " data-k=\"numberingOn\" id=\"" + id("non") + "\"" + (numbered ? " checked" : "") + ">Numérotation automatique</label>"
        + (numbered ? "<label for=\"" + id("numbering") + "\" class=\"sub-label\">Format</label><input class=\"in mono\" type=\"text\" id=\"" + id("numbering") + "\"" + at + " data-k=\"numbering\" maxlength=\"40\" autocomplete=\"off\" spellcheck=\"false\" aria-describedby=\"" + id("nhint") + "\" value=\"" + esc(f.numbering) + "\">"
          + "<p class=\"hint below\" id=\"" + id("nhint") + "\">{AAAA} année, {MM} mois, {0000} compteur. Premier numéro : <strong id=\"" + id("npreview") + "\">" + esc(numberingPreview(f.numbering)) + "</strong></p>" : "")
        + "</div>" : "")
      + "<div class=\"ed-fld\"><label class=\"check\"><input type=\"checkbox\"" + at + " data-k=\"locked\" id=\"" + id("locked") + "\"" + (f.locked || numbered ? " checked" : "") + (numbered ? " disabled" : "") + ">Ne se modifie plus une fois rempli</label></div>"
      + "</div></details>";
  }
  // Étape D : la devise d'un montant (ou d'un calcul affiché comme un montant).
  function currencyOptions(selected, none) {
    return (none ? "<option value=\"\">" + none + "</option>" : "") + ed.currencies.map(function (c) {
      return "<option value=\"" + esc(c.code) + "\"" + (c.code === selected ? " selected" : "") + ">" + esc(c.name + " (" + c.symbol + ")") + "</option>";
    }).join("");
  }
  function edCurrencyBlock(f, i) {
    var id = "ed-currency-" + i;
    return "<div class=\"ed-fld\"><label for=\"" + id + "\">" + (f.type === "money" ? "Devise" : "Afficher le résultat") + "</label>"
      + "<select class=\"in\" id=\"" + id + "\" data-i=\"" + i + "\" data-k=\"currency\">"
      + currencyOptions(f.currency || (f.type === "money" ? "MGA" : ""), f.type === "money" ? null : "Comme un nombre") + "</select></div>";
  }
  function edMaskBlock(f, i) {
    var id = function (k) { return "ed-" + k + "-" + i; }, at = " data-i=\"" + i + "\"";
    var known = MASKS.some(function (m) { return m[0] === f.mask; });
    return "<div class=\"ed-fld\"><label for=\"" + id("mpreset") + "\">Identifiant</label><select class=\"in\" id=\"" + id("mpreset") + "\"" + at + " data-k=\"maskPreset\">"
      + MASKS.map(function (m) { return "<option value=\"" + esc(m[0]) + "\"" + (m[0] === f.mask ? " selected" : "") + ">" + esc(m[1]) + "</option>"; }).join("")
      + "<option value=\"\"" + (known ? "" : " selected") + ">Autre format…</option></select></div>"
      + "<div class=\"ed-fld\"><label for=\"" + id("mask") + "\">Format</label><input class=\"in mono\" type=\"text\" id=\"" + id("mask") + "\"" + at + " data-k=\"mask\" maxlength=\"40\" autocomplete=\"off\" spellcheck=\"false\" aria-describedby=\"" + id("mhint") + "\" value=\"" + esc(f.mask) + "\">"
      + "<p class=\"hint below\" id=\"" + id("mhint") + "\">0 un chiffre, A une lettre, * l’un ou l’autre ; espaces, tirets, points ou / entre eux. On peut ensuite taper l’identifiant avec ou sans espaces.</p></div>";
  }
  function edFormulaBlock(f, i) {
    var refs = edReferences(f);
    return "<div class=\"ed-fld wide\"><label for=\"ed-formula-" + i + "\">Formule</label>"
      + "<p class=\"hint\" id=\"ed-fhint-" + i + "\">Par exemple <code>somme([Articles].[Total])</code>, <code>arrondi([Total HT] * {TVA}; 2)</code>, <code>[Total HT] + [TVA]</code>. "
      + "Fonctions : somme, moyenne, min, max, nombre, arrondi, pourcentage. Un taux réglé dans Paramètres s’écrit entre accolades : <code>{TVA}</code>."
      + (refs.length ? " Vous pouvez citer : " + refs.map(function (r) { return "<code>" + esc(r) + "</code>"; }).join(", ") + "." : " Ajoutez d’abord un champ Nombre ou un tableau.") + "</p>"
      + "<input class=\"in mono\" type=\"text\" id=\"ed-formula-" + i + "\" data-i=\"" + i + "\" data-k=\"formula\" maxlength=\"300\" autocomplete=\"off\" spellcheck=\"false\" aria-describedby=\"ed-fhint-" + i + "\" value=\"" + esc(f.formula) + "\"></div>";
  }
  // Étape B : le document cité, les champs qui nomment ses fiches, et ce
  // qui est recopié de la fiche choisie dans ce document.
  function edReferenceBlock(f, i) {
    var id = function (k) { return "ed-" + k + "-" + i; }, at = " data-i=\"" + i + "\"";
    var docs = "<option value=\"\">Choisir un document…</option>" + ed.models.filter(function (m) { return m.model !== editedId; }).map(function (m) {
      return "<option value=\"" + esc(m.model) + "\"" + (m.model === f.reference ? " selected" : "") + ">" + esc(m.title) + "</option>";
    }).join("");
    var html = "<div class=\"ed-fld wide\"><label for=\"" + id("ref") + "\">Document cité</label>"
      + "<p class=\"hint\" id=\"" + id("rhint") + "\">Le dossier choisira l’une de ses fiches, par exemple le client d’une facture.</p>"
      + "<select class=\"in\" id=\"" + id("ref") + "\"" + at + " data-k=\"reference\" aria-describedby=\"" + id("rhint") + "\">" + docs + "</select></div>";
    if (!f.reference) { return html; }
    var labels = ed.targets[f.reference];
    if (!labels) { return html + "<p class=\"hint wide\">Chargement des champs du document…</p>"; }
    var names = labels.map(function (l, k) {
      return "<label class=\"check\"><input type=\"checkbox\"" + at + " data-k=\"display\" value=\"" + esc(l) + "\" id=\"" + id("d" + k) + "\"" + (f.display.indexOf(l) >= 0 ? " checked" : "") + ">" + esc(l) + "</label>";
    }).join("");
    var mine = ed.fields.filter(function (g) {
      return g !== f && g.label.trim() && ["table", "computed", "reference"].indexOf(g.type) < 0 && !ATTACH[g.type] && !(g.type === "string" && g.numbering);
    }).map(function (g) { return g.label.trim(); });
    var pick = function (list, value) {
      return "<option value=\"\">Choisir…</option>" + list.map(function (l) { return "<option" + (l === value ? " selected" : "") + ">" + esc(l) + "</option>"; }).join("");
    };
    var rows = f.copies.map(function (c, k) {
      var cid = function (x) { return "ed-cp" + x + "-" + i + "-" + k; }, cat = at + " data-c=\"" + k + "\"";
      return "<div class=\"ed-copy\">"
        + "<div class=\"ed-fld\"><label for=\"" + cid("from") + "\">Champ de la fiche</label><select class=\"in\" id=\"" + cid("from") + "\"" + cat + " data-k=\"copy:from\">" + pick(labels, c.from) + "</select></div>"
        + "<span class=\"arrow\" aria-hidden=\"true\">→</span>"
        + "<div class=\"ed-fld\"><label for=\"" + cid("to") + "\">Recopié dans</label><select class=\"in\" id=\"" + cid("to") + "\"" + cat + " data-k=\"copy:to\">" + pick(mine, c.to) + "</select></div>"
        + "<button type=\"button\" class=\"ghost small\" data-dropcopy=\"" + k + "\"" + at + " aria-label=\"Retirer la recopie " + (k + 1) + "\">Retirer</button>"
        + "</div>";
    }).join("");
    // M07 : le type de relation (une fiche ou plusieurs) et la nature du lien (copie figée ou dynamique).
    var relation = "<fieldset class=\"ed-fld wide ed-names\"><legend>Relation</legend><div class=\"ed-checks\">"
      + "<label class=\"check\"><input type=\"radio\" name=\"" + id("rel") + "\"" + at + " data-k=\"multiple\" value=\"one\" id=\"" + id("rel1") + "\"" + (f.multiple ? "" : " checked") + ">Une seule fiche (une facture cite son client)</label>"
      + "<label class=\"check\"><input type=\"radio\" name=\"" + id("rel") + "\"" + at + " data-k=\"multiple\" value=\"many\" id=\"" + id("reln") + "\"" + (f.multiple ? " checked" : "") + ">Plusieurs fiches (une commande cite ses produits)</label>"
      + "</div></fieldset>"
      + (f.multiple ? "" : "<fieldset class=\"ed-fld wide ed-names\"><legend>Valeurs reprises de la fiche</legend><div class=\"ed-checks\">"
        + "<label class=\"check\"><input type=\"radio\" name=\"" + id("link") + "\"" + at + " data-k=\"link\" value=\"copie\" id=\"" + id("lkc") + "\"" + (f.link === "dynamique" ? "" : " checked") + ">Copie historique : figées au jour du choix</label>"
        + "<label class=\"check\"><input type=\"radio\" name=\"" + id("link") + "\"" + at + " data-k=\"link\" value=\"dynamique\" id=\"" + id("lkd") + "\"" + (f.link === "dynamique" ? " checked" : "") + ">Lien dynamique : suivent la fiche, en lecture seule ici</label>"
        + "</div></fieldset>");
    return html + relation
      + "<fieldset class=\"ed-fld wide ed-names\"><legend>Champs qui nomment la fiche <span class=\"opt\">(sinon son nom de dossier)</span></legend><div class=\"ed-checks\">" + names + "</div></fieldset>"
      + (f.multiple ? "" : "<div class=\"ed-fld wide ed-copies\"><p class=\"lbl\">" + (f.link === "dynamique" ? "Reprendre de la fiche" : "Recopier à la sélection") + " <span class=\"opt\">(facultatif)</span></p>"
      + (mine.length ? "" : "<p class=\"hint\">Ajoutez d’abord à ce document les champs qui recevront les valeurs.</p>")
      + rows + "<button type=\"button\" class=\"ghost small\" data-addcopy=\"" + i + "\"" + at + (mine.length ? "" : " disabled") + ">+ Recopier un champ</button></div>");
  }
  // Les libellés des champs d'un document cité, lus une fois.
  function edLoadTarget(model) {
    if (!model || ed.targets[model]) { return Promise.resolve(); }
    return get("/api/models/" + encodeURIComponent(model) + "/definition").then(function (def) {
      ed.targets[model] = def && def.fields ? def.fields.map(function (g) { return g.label; }) : [];
    });
  }
  function edColumnsBlock(f, i) {
    var cols = f.columns.map(function (c, k) {
      var id = function (x) { return "ed-c" + x + "-" + i + "-" + k; };
      var at = " data-i=\"" + i + "\" data-c=\"" + k + "\"";
      var earlier = f.columns.slice(0, k).filter(function (x) { return x.label.trim() && NUMERIC[x.type]; })
        .map(function (x) { return "<code>[" + esc(x.label.trim()) + "]</code>"; });
      return "<div class=\"ed-col\">"
        + "<div class=\"ed-fld\"><label for=\"" + id("label") + "\">Colonne " + (k + 1) + "</label><input class=\"in\" type=\"text\" id=\"" + id("label") + "\"" + at + " data-k=\"col:label\" maxlength=\"60\" autocomplete=\"off\" value=\"" + esc(c.label) + "\"></div>"
        + "<div class=\"ed-fld\"><label for=\"" + id("type") + "\">Type</label><select class=\"in\" id=\"" + id("type") + "\"" + at + " data-k=\"col:type\">"
        + COL_TYPES.map(function (t) { return "<option value=\"" + t[0] + "\"" + (t[0] === c.type ? " selected" : "") + ">" + t[1] + "</option>"; }).join("") + "</select></div>"
        + (c.type === "money" || c.type === "computed" ? "<div class=\"ed-fld\"><label for=\"" + id("currency") + "\">" + (c.type === "money" ? "Devise" : "Afficher") + "</label><select class=\"in\" id=\"" + id("currency") + "\"" + at + " data-k=\"col:currency\">"
          + currencyOptions(c.currency || (c.type === "money" ? "MGA" : ""), c.type === "money" ? null : "Comme un nombre") + "</select></div>" : "")
        + (c.type === "select" ? "<div class=\"ed-fld\"><label for=\"" + id("options") + "\">Choix (séparés par des virgules)</label><input class=\"in\" type=\"text\" id=\"" + id("options") + "\"" + at + " data-k=\"col:options\" value=\"" + esc(c.options.join(", ")) + "\"></div>" : "")
        + (c.type === "computed" ? "<div class=\"ed-fld\"><label for=\"" + id("formula") + "\">Formule</label><input class=\"in mono\" type=\"text\" id=\"" + id("formula") + "\"" + at + " data-k=\"col:formula\" maxlength=\"300\" autocomplete=\"off\" spellcheck=\"false\" aria-describedby=\"" + id("fh") + "\" value=\"" + esc(c.formula) + "\">"
          + "<p class=\"hint below\" id=\"" + id("fh") + "\">" + (earlier.length ? "Colonnes utilisables : " + earlier.join(", ") + ". Par exemple <code>[Quantité] * [Prix unitaire]</code>." : "Une colonne calculée cite les colonnes Nombre placées avant elle.") + "</p></div>" : "")
        + "<button type=\"button\" class=\"ghost small ed-dropcol\" data-dropcol=\"" + k + "\" data-i=\"" + i + "\"" + (f.columns.length > 1 ? "" : " disabled") + " aria-label=\"Retirer la colonne " + (k + 1) + "\">Retirer</button>"
        + "</div>";
    }).join("");
    return "<div class=\"ed-fld wide ed-cols\"><p class=\"lbl\">Colonnes du tableau</p>" + cols
      + "<button type=\"button\" class=\"ghost small\" data-addcol=\"" + i + "\">+ Ajouter une colonne</button></div>";
  }
  function edRender(focusId) {
    $("edTitle").value = ed.title;
    $("edFields").innerHTML = ed.fields.map(edCard).join("");
    edRenderChecks();
    edSections();
    edStatus();
    if (focusId && $(focusId)) { $(focusId).focus(); }
  }
  // M04 : les sections, dans l'ordre de leur premier champ.
  function edSectionNames() {
    var seen = [];
    ed.fields.forEach(function (f) { var s = f.section.trim(); if (s && seen.indexOf(s) < 0) { seen.push(s); } });
    return seen;
  }
  function edSections() {
    var seen = edSectionNames();
    ed.hiddenSections = ed.hiddenSections.filter(function (s) { return seen.indexOf(s) >= 0; });
    $("edSections").innerHTML = seen.map(function (t) { return "<option value=\"" + esc(t) + "\"></option>"; }).join("");
    $("edSectionList").innerHTML = seen.length ? "<ul class=\"ed-seclist\">" + seen.map(function (s, k) {
      var hid = ed.hiddenSections.indexOf(s) >= 0, n = ed.fields.filter(function (f) { return f.section.trim() === s; }).length;
      return "<li class=\"ed-sec\"><label class=\"sr-only\" for=\"ed-secname-" + k + "\">Nom de la section " + (k + 1) + "</label>"
        + "<input class=\"in\" type=\"text\" id=\"ed-secname-" + k + "\" data-sec=\"" + k + "\" data-old=\"" + esc(s) + "\" maxlength=\"60\" autocomplete=\"off\" value=\"" + esc(s) + "\">"
        + "<span class=\"count\">" + plural(n, "champ", "champs") + "</span>"
        + "<button type=\"button\" class=\"ghost small\" data-secmove=\"-1\" data-sec=\"" + k + "\"" + (k ? "" : " disabled") + " aria-label=\"Monter la section " + esc(s) + "\">↑</button>"
        + "<button type=\"button\" class=\"ghost small\" data-secmove=\"1\" data-sec=\"" + k + "\"" + (k < seen.length - 1 ? "" : " disabled") + " aria-label=\"Descendre la section " + esc(s) + "\">↓</button>"
        + "<label class=\"check\"><input type=\"checkbox\" data-sechide=\"" + esc(s) + "\"" + (hid ? " checked" : "") + ">Masquée</label></li>";
    }).join("") + "</ul>" : "<p class=\"hint\">Aucune section : donnez une section aux champs pour les regrouper.</p>";
    edPreview();
  }
  // Déplacer le bloc d'une section avant ou après sa voisine.
  function edMoveSection(k, dir) {
    var names = edSectionNames(), j = k + dir;
    if (j < 0 || j >= names.length) { return; }
    var tmp = names[k]; names[k] = names[j]; names[j] = tmp;
    var free = ed.fields.filter(function (f) { return !f.section.trim(); });
    var ordered = [];
    names.forEach(function (s) { ed.fields.forEach(function (f) { if (f.section.trim() === s) { ordered.push(f); } }); });
    // Les champs sans section gardent leur place en tête.
    ed.fields = free.concat(ordered);
    ed.dirty = true;
    edRender();
    var again = document.querySelector("[data-secmove=\"" + dir + "\"][data-sec=\"" + j + "\"]");
    (again && !again.disabled ? again : $("ed-secname-" + j)).focus();
  }
  // M04 : l'aperçu du formulaire, tel que la personne le remplira.
  function edPreview() {
    var box = $("edPreview");
    if (!box) { return; }
    var html = "", current = null;
    ed.fields.forEach(function (f) {
      var s = f.section.trim();
      if (!f.active || !f.label.trim() || ed.hiddenSections.indexOf(s) >= 0) { return; }
      if (s !== current) { html += (current !== null ? "</div>" : "") + (s ? "<h3>" + esc(s) + "</h3>" : "") + "<div class=\"ed-pvgrid\">"; current = s; }
      var type = (ED_TYPES.filter(function (t) { return t[0] === f.type; })[0] || ["", f.type])[1];
      html += "<div class=\"ed-pvf" + (f.width === "large" || f.type === "table" ? " wide" : "") + "\"><span class=\"lbl\">" + esc(f.label.trim()) + (f.required ? " <span class=\"req\">*</span>" : "") + "</span>"
        + (f.description.trim() ? "<span class=\"fdesc\">" + esc(f.description.trim()) + "</span>" : "")
        + "<span class=\"ed-pvin\">" + ((f.type === "select" || f.type === "multiselect") && f.options.length ? esc(f.options.join(" · ")) : esc(type)) + "</span></div>";
    });
    box.innerHTML = html ? html + "</div>" : "<p class=\"hint\">Aucun champ actif à montrer.</p>";
  }
  function edStatus() {
    var req = ed.fields.filter(function (f) { return f.required; }).length;
    $("editorStatus").className = "status";
    $("editorStatus").textContent = plural(ed.fields.length, "champ", "champs") + (req ? ", dont " + req + " obligatoire" + (req > 1 ? "s" : "") : "");
  }
  // Vérification avant l'envoi (Pharo revérifie) : un résumé en haut, chaque erreur mène à son champ.
  function edErrors() {
    var errs = [], seen = {};
    if (!ed.title.trim()) { errs.push(["edTitle", "Donnez un nom au document."]); }
    ed.fields.forEach(function (f, i) {
      var label = f.label.trim();
      if (!label) { errs.push(["ed-label-" + i, "Le champ " + (i + 1) + " n’a pas de libellé."]); }
      else if (seen[label]) { errs.push(["ed-label-" + i, "Deux champs s’appellent « " + label + " »."]); }
      seen[label] = true;
      if ((f.type === "select" || f.type === "multiselect") && !f.options.length) { errs.push(["ed-options-" + i, "La liste « " + (label || "champ " + (i + 1)) + " » doit proposer au moins un choix."]); }
      if (f.type === "reference" && !f.reference) { errs.push(["ed-ref-" + i, "La référence « " + (label || "champ " + (i + 1)) + " » doit nommer le document cité."]); }
      if (f.type === "reference") {
        f.copies.forEach(function (c, k) {
          if (!c.from || !c.to) { errs.push(["ed-cp" + (c.from ? "to" : "from") + "-" + i + "-" + k, "La recopie " + (k + 1) + " de « " + (label || "champ " + (i + 1)) + " » est incomplète."]); }
        });
      }
      if (f.type === "identifier" && !/^(?=.*[0A*])[0A* ./-]{1,40}$/.test(f.mask)) {
        errs.push(["ed-mask-" + i, "Le format de l’identifiant « " + (label || "champ " + (i + 1)) + " » n’est pas valide : 0 pour un chiffre, A pour une lettre, * pour l’un ou l’autre."]);
      }
      if (f.type === "computed" && !f.formula.trim()) { errs.push(["ed-formula-" + i, "Le calcul « " + (label || "champ " + (i + 1)) + " » n’a pas de formule."]); }
      if (f.type === "table") {
        f.columns.forEach(function (c, k) {
          if (!c.label.trim()) { errs.push(["ed-clabel-" + i + "-" + k, "La colonne " + (k + 1) + " du tableau « " + (label || "champ " + (i + 1)) + " » n’a pas de nom."]); }
          if (c.type === "computed" && !c.formula.trim()) { errs.push(["ed-cformula-" + i + "-" + k, "La colonne « " + (c.label || k + 1) + " » n’a pas de formule."]); }
        });
      }
    });
    ed.checks.forEach(function (k, n) {
      if ((k.left || k.right) && (!k.left || !k.right)) { errs.push(["ed-chk" + (k.left ? "right" : "left") + "-" + n, "Le contrôle " + (n + 1) + " doit nommer deux champs."]); }
      else if (k.left && k.left === k.right) { errs.push(["ed-chkright-" + n, "Le contrôle " + (n + 1) + " compare un champ à lui-même."]); }
    });
    if (ed.assisted && !ed.approved) { errs.push(["edApprove", "Relisez la proposition de l’assistant et cochez « Je l’approuve » avant d’enregistrer."]); }
    ed.fields.forEach(function (f, i) {
      if (f.minLength != null && f.maxLength != null && f.minLength > f.maxLength) { errs.push(["ed-minLength-" + i, "« " + (f.label || i + 1) + " » : la longueur minimale dépasse la maximale."]); }
      if (f.min != null && f.max != null && f.min > f.max) { errs.push(["ed-min-" + i, "« " + (f.label || i + 1) + " » : le minimum dépasse le maximum."]); }
      if (f.condition && f.condition.field && (f.condition.op === "egal" || f.condition.op === "different") && !String(f.condition.value || "").trim()) {
        errs.push(["ed-cvalue-" + i, "« " + (f.label || i + 1) + " » : indiquez la valeur de la condition."]);
      }
    });
    return errs;
  }
  function edShowErrors(errs) {
    document.querySelectorAll("#editorView [aria-invalid]").forEach(function (el) { el.removeAttribute("aria-invalid"); });
    var box = $("editorErrors");
    if (!errs.length) { box.hidden = true; document.title = document.title.replace(/^Erreur : /, ""); return; }
    errs.forEach(function (e) { if ($(e[0])) { $(e[0]).setAttribute("aria-invalid", "true"); } });
    box.innerHTML = "<h2>Le document n’est pas encore enregistré</h2><ul>" + errs.map(function (e) {
      return "<li>" + (e[0] ? "<a href=\"#" + e[0] + "\" data-goto=\"" + e[0] + "\">" + esc(e[1]) + "</a>" : esc(e[1])) + "</li>";
    }).join("") + "</ul>";
    box.hidden = false;
    box.focus();
    document.title = "Erreur : " + document.title.replace(/^Erreur : /, "");
  }
  function edPayload() {
    return { title: ed.title.trim(), fields: ed.fields.map(function (f) {
      var x = {};
      Object.keys(f.explanations).forEach(function (lv) { if ((f.explanations[lv] || "").trim()) { x[lv] = f.explanations[lv].trim(); } });
      return { label: f.label.trim(), type: f.type, section: f.section.trim() || null, level: f.level, required: f.type !== "computed" && f.required,
        options: f.type === "select" || f.type === "multiselect" ? f.options : [], explanations: x,
        key: f.key || null, description: f.description.trim() || null, width: f.width, active: f.active,
        columns: f.type === "table" ? f.columns.map(function (c) {
          return { label: c.label.trim(), type: c.type, options: c.type === "select" ? c.options : [], formula: c.type === "computed" ? c.formula.trim() : null,
            currency: c.type === "money" ? c.currency || "MGA" : (c.type === "computed" ? c.currency || null : null) };
        }) : [],
        formula: f.type === "computed" ? f.formula.trim() : null,
        default: f.type === "table" || f.type === "computed" || f.type === "reference" || f.type === "datetime" || f.type === "multiselect" || ATTACH[f.type] ? null : f.default,
        currency: f.type === "money" ? f.currency || "MGA" : (f.type === "computed" ? f.currency || null : null),
        mask: f.type === "identifier" ? f.mask.trim() : null,
        reference: f.type === "reference" ? f.reference : null,
        display: f.type === "reference" ? f.display : [],
        copies: f.type === "reference" && !f.multiple ? f.copies : [],
        link: f.type === "reference" ? f.link : "copie",
        multiple: f.type === "reference" && f.multiple,
        numbering: f.type === "string" && f.numbering ? f.numbering.trim() : null,
        locked: f.type !== "table" && f.type !== "computed" && !ATTACH[f.type] && (f.locked || !!(f.type === "string" && f.numbering)),
        minLength: TEXT_TYPES[f.type] ? f.minLength : null, maxLength: TEXT_TYPES[f.type] ? f.maxLength : null,
        min: BOUND_TYPES[f.type] ? f.min : null, max: BOUND_TYPES[f.type] ? f.max : null,
        unique: !!UNIQUE_TYPES[f.type] && f.unique,
        condition: f.condition && f.condition.field ? f.condition : null };
    }), checks: ed.checks.filter(function (k) { return k.left || k.right; }), hiddenSections: ed.hiddenSections,
    assisted: ed.assisted, approved: ed.approved };
  }
  function edBusy(busy) {
    ed.saving = busy;
    $("editorSave").disabled = busy;
    $("editorSave").textContent = busy ? "Enregistrement…" : "Enregistrer le document";
  }
  function edSave() {
    if (ed.saving) { return; }
    var errs = edErrors();
    edShowErrors(errs);
    if (errs.length) { return; }
    edBusy(true);
    var payload = edPayload(), into = new URLSearchParams(location.search).get("secteur");
    if (!editedId && into) { payload.sector = into; }
    // EX-08-04 : la note de la version publiée par cet enregistrement.
    if (editedId && $("edNote").value.trim()) { payload.note = $("edNote").value.trim(); }
    if (!editedId) { edPublish(payload); return; }
    /* EX-08-10 : avant de publier, le serveur classe chaque modification
       avec la matrice de compatibilité. Un refus s'affiche avec les
       erreurs ; une justification à donner, ou des brouillons qui
       attendront leur auteur, ouvrent l'analyse d'impact. */
    post("/api/domains/" + encodeURIComponent(editedId) + "/check", payload).then(function (r) {
      if (r.offline) { edBusy(false); return; }
      if (r.error) { edBusy(false); edShowErrors([["", r.error]]); return; }
      if (r.refused) {
        edBusy(false);
        edShowErrors(r.changes.filter(function (c) { return c.result === "RP"; }).map(function (c) {
          return ["", "Refusé par la matrice de compatibilité : " + changeText(c) + "."];
        }));
        return;
      }
      if (!r.justification && !(r.impact && r.impact.confirm)) { edPublish(payload); return; }
      impactDialog(r, payload.note).then(function (note) {
        if (note === null) { edBusy(false); return; }
        if (note) { payload.note = note; }
        edPublish(payload);
      });
    });
  }
  function edPublish(payload) {
    post(editedId ? "/api/domains/" + encodeURIComponent(editedId) : "/api/domains", payload).then(function (r) {
      edBusy(false);
      if (r.offline) { return; }
      if (r.error) { edShowErrors([["", r.error]]); return; }
      ed.dirty = false;
      navigate(domainUrl(r.id) + "?ok=" + (editedId ? "modifie" : "cree"));
    });
  }
  var MATRIX_RESULTS = { "MA": "Migration automatique", "MA-avert": "Migration automatique, avec avertissement",
    "MC": "Migration avec confirmation", "RP": "Refusée" };
  // L'analyse d'impact : rend la justification (texte, peut-être vide), ou null (Annuler).
  function impactDialog(r, note) {
    return new Promise(function (resolve) {
      var dlg = $("modal"), i = r.impact || {};
      dlg.innerHTML = "<form method=\"dialog\" novalidate><div class=\"mh\"><h2 id=\"modal-title\">Analyse d’impact</h2>"
        + "<p>Cet enregistrement publiera la version " + ((r.version || 0) + 1) + " du document.</p></div><div class=\"mb\">"
        + "<ul class=\"impact-list\">" + r.changes.map(function (c) {
          return "<li><span class=\"badge" + (c.result === "MC" ? " warn" : "") + "\">" + esc(MATRIX_RESULTS[c.result] || c.result) + "</span> " + esc(changeText(c)) + "</li>";
        }).join("") + "</ul>"
        + "<p class=\"impact-sum\">Brouillons qui passeront seuls à cette version : " + (i.automatic || 0)
        + " · qui attendront la confirmation de leur auteur : " + (i.confirm || 0)
        + " · dossiers soumis ou clos, qui gardent leur version : " + (i.kept || 0) + "</p>"
        + (r.justification ? "<div class=\"fld\"><label for=\"m-justif\">Justification <span class=\"req\">*</span></label>"
          + "<textarea class=\"in\" id=\"m-justif\" name=\"justif\" maxlength=\"500\">" + esc(note || "") + "</textarea>"
          + "<p class=\"hint\">Obligatoire pour une modification à risque : elle devient la note de la version.</p></div>" : "")
        + "<p class=\"merr\" role=\"alert\"></p></div>"
        + "<div class=\"mf\"><button type=\"button\" class=\"ghost\" data-cancel>Annuler</button>"
        + "<button type=\"submit\" class=\"primary\">Publier</button></div></form>";
      var form = dlg.querySelector("form");
      function close(result) { dlg.close(); resolve(result); }
      form.querySelector("[data-cancel]").addEventListener("click", function () { close(null); });
      dlg.oncancel = function (e) { e.preventDefault(); close(null); };
      form.addEventListener("submit", function (e) {
        e.preventDefault();
        var text = r.justification ? form.elements.justif.value.trim() : (note || "");
        if (r.justification && !text) {
          form.querySelector(".merr").textContent = "Donnez une justification pour publier.";
          form.elements.justif.focus();
          return;
        }
        close(text);
      });
      dlg.showModal();
      (form.querySelector("textarea") || form.querySelector("button[type=submit]")).focus();
    });
  }
  function loadEditor() {
    var from = new URLSearchParams(location.search).get("depuis");
    var source = editedId || from;
    var calls = [get("/api/levels"), get("/api/models"), get("/api/currencies")];
    if (source) { calls.push(get("/api/models/" + encodeURIComponent(source) + "/definition")); }
    return Promise.all(calls).then(function (res) {
      if (res[0].offline) { return { offline: true }; }
      if (Array.isArray(res[0]) && res[0].length) { ed.levels = res[0]; }
      if (Array.isArray(res[1])) { ed.models = res[1]; }
      if (Array.isArray(res[2]) && res[2].length) { ed.currencies = res[2]; }
      var def = res[3];
      // Les champs des documents cités, avant le premier affichage.
      var cited = def && def.fields ? def.fields.filter(function (g) { return g.type === "reference" && g.reference; }) : [];
      return Promise.all(cited.map(function (g) { return edLoadTarget(g.reference); })).then(function () { return { def: def }; });
    }).then(function (loaded) {
      if (loaded.offline) { return; }
      var def = loaded.def;
      if (def && def.error) {
        $("editorForm").hidden = true;
        $("editorBar").hidden = true;
        $("editorErrors").hidden = true;
        $("editorTitle").textContent = "Domaine introuvable";
        $("editorSub").innerHTML = esc(def.error) + " <a href=\"/domaines\">Voir les domaines</a>";
        return;
      }
      if (editedId && def && def.kind !== "domaine") {
        location.replace("/nouveau-domaine?depuis=" + encodeURIComponent(editedId));
        return;
      }
      if (def) {
        ed.title = editedId ? def.title : def.title + " (copie)";
        ed.fields = def.fields.map(edFieldFrom);
        ed.checks = (def.checks || []).map(function (k) { return { left: k.left || "", op: k.op || "<=", right: k.right || "", message: k.message || "" }; });
        ed.hiddenSections = (def.hiddenSections || []).slice();
      } else {
        ed.fields = [emptyField()];
      }
      // EX-08-01 : modifier un document en publie la version suivante.
      $("edNoteBox").hidden = !editedId;
      $("edNote").value = "";
      if (editedId && def.publication && def.publication.number) {
        $("edVersionHint").textContent = "Le document est en version " + def.publication.number + ". Enregistrer publie la version " + (def.publication.number + 1)
          + ". Les dossiers en brouillon y passent ; les dossiers soumis, validés ou archivés gardent la leur.";
      }
      var heading = editedId ? "Modifier « " + def.title + " »" : (def ? "Dupliquer « " + def.title + " »" : "Nouveau document");
      $("editorTitle").textContent = heading;
      $("editorCrumb").textContent = heading;
      document.title = heading + " — AXΨL";
      if (editedId) {
        $("editorSub").textContent = "Les dossiers de ce document suivent la nouvelle description ; leurs valeurs sont gardées par libellé.";
        $("editorCancel").href = domainUrl(editedId);
      } else if (from) {
        $("editorSub").textContent = "Une copie modifiable : changez ce qu’il faut pour l’autre métier. L’original ne change pas.";
        $("editorCancel").href = domainUrl(from);
      }
      var into = new URLSearchParams(location.search).get("secteur");
      if (into && !editedId) { $("editorCancel").href = sectorUrl(into); }
      edRender();
    });
  }
  function edField(el) { return ed.fields[Number(el.getAttribute("data-i"))]; }
  // EX-04-03 : un champ renommé reste cité par les règles qui le citaient.
  // Une colonne de tableau ([Tableau].[colonne]) n'est pas un champ.
  function renameInFormula(text, from, to) {
    var out = "", i = 0, prev = "";
    while (i < text.length) {
      var ch = text.charAt(i), close = ch === "[" ? text.indexOf("]", i + 1) : -1;
      if (close > 0 && prev !== ".") {
        var name = text.slice(i + 1, close);
        out += "[" + (name.trim() === from ? to : name) + "]";
        prev = "]";
        i = close + 1;
      } else {
        out += ch;
        if (!/\s/.test(ch)) { prev = ch; }
        i += 1;
      }
    }
    return out;
  }
  function edRenameRefs(from, to) {
    ed.fields.forEach(function (g) {
      if (g.condition && g.condition.field === from) { g.condition.field = to; }
      if (g.type === "computed" && g.formula) { g.formula = renameInFormula(g.formula, from, to); }
      (g.copies || []).forEach(function (c) { if (c.to === from) { c.to = to; } });
    });
    ed.checks.forEach(function (k) {
      if (k.left === from) { k.left = to; }
      if (k.right === from) { k.right = to; }
    });
  }
  function edLabelChanged(el, f) {
    var was = el.getAttribute("data-old") || "", now = f.label.trim();
    el.setAttribute("data-old", now);
    if (!was || !now || was === now) { return; }
    // Un libellé repris par un autre champ désigne ce champ-là.
    if (ed.fields.some(function (g) { return g !== f && g.label.trim() === was; })) { return; }
    edRenameRefs(was, now);
    // Redessiné après coup, sur l'élément qui reçoit le focus.
    setTimeout(function () { var a = document.activeElement; edRender(a && a.id ? a.id : null); }, 0);
  }
  $("editorForm").addEventListener("input", function (e) {
    var el = e.target, k = el.getAttribute("data-k");
    ed.dirty = true;
    // Une case corrigée n'est plus signalée (le résumé reste jusqu'au prochain envoi).
    if (el.value.trim()) { el.removeAttribute("aria-invalid"); }
    if (el.id === "edTitle") { ed.title = el.value; return; }
    if (el.hasAttribute("data-sec") && el.tagName === "INPUT") {
      // Renommer une section : tous ses champs la suivent.
      var old = el.getAttribute("data-old"), now = el.value.trim();
      if (!now) { return; }
      ed.fields.forEach(function (g) { if (g.section.trim() === old) { g.section = now; } });
      ed.hiddenSections = ed.hiddenSections.map(function (s) { return s === old ? now : s; });
      el.setAttribute("data-old", now);
      ed.fields.forEach(function (g, n) { var inp = $("ed-section-" + n); if (inp && g.section === now) { inp.value = now; } });
      edPreview();
      return;
    }
    if (!k) { return; }
    var f = edField(el), i = el.getAttribute("data-i");
    if (k === "label") { f.label = el.value; $("ed-name-" + i).textContent = el.value.trim() ? " — " + el.value.trim() : ""; }
    else if (k === "section") { f.section = el.value; }
    else if (k === "description") { f.description = el.value; }
    else if (k === "options") { f.options = el.value.split("\n").map(function (o) { return o.trim(); }).filter(Boolean); }
    else if (k === "formula") { f.formula = el.value; }
    else if (k === "mask") {
      f.mask = el.value;
      var preset = $("ed-mpreset-" + el.getAttribute("data-i"));
      if (preset) { preset.value = MASKS.some(function (m) { return m[0] === el.value; }) ? el.value : ""; }
    }
    else if (k === "default" && el.tagName === "INPUT") { f.default = el.value.trim() === "" ? null : (f.type === "number" || f.type === "integer" || f.type === "money" ? Number(el.value) : el.value); }
    else if (k === "numbering") {
      f.numbering = el.value;
      var pv = $("ed-npreview-" + el.getAttribute("data-i"));
      if (pv) { pv.textContent = numberingPreview(el.value); }
    }
    else if (k.indexOf("col:") === 0) {
      var col = f.columns[Number(el.getAttribute("data-c"))], prop = k.slice(4);
      if (prop === "options") { col.options = el.value.split(",").map(function (o) { return o.trim(); }).filter(Boolean); }
      else if (prop !== "type") { col[prop] = el.value; }
    }
    else if (k.indexOf("x:") === 0) { f.explanations[k.slice(2)] = el.value; }
    else if (k === "rule:minLength" || k === "rule:maxLength") { f[k.slice(5)] = el.value === "" ? null : Math.max(0, Math.round(Number(el.value))); }
    else if (k === "rule:min" || k === "rule:max") { f[k.slice(5)] = el.value === "" ? null : (f.type === "date" ? el.value : Number(el.value)); }
    else if (k === "cond:value") { f.condition.value = el.value; }
    else if (k === "chk:message") { ed.checks[Number(el.getAttribute("data-c"))].message = el.value; }
    edPreview();
  });
  $("editorForm").addEventListener("change", function (e) {
    var el = e.target, k = el.getAttribute("data-k");
    if (el.hasAttribute("data-sechide")) {
      var s = el.getAttribute("data-sechide");
      ed.hiddenSections = ed.hiddenSections.filter(function (x) { return x !== s; });
      if (el.checked) { ed.hiddenSections.push(s); }
      ed.dirty = true;
      edPreview();
      return;
    }
    // Redessiné après coup : ce « change » peut venir du blur d'un champ que l'on retire.
    if (el.hasAttribute("data-sec")) { setTimeout(edSections, 0); return; }
    if (el.id === "edApprove") { ed.approved = el.checked; if (el.checked) { el.removeAttribute("aria-invalid"); } return; }
    if (!k) { return; }
    var f = edField(el);
    ed.dirty = true;
    if (k === "label") { edLabelChanged(el, f); }
    else if (k === "type") {
      f.type = el.value;
      f.default = null;
      if (f.type !== "string") { f.numbering = null; }
      if (f.type === "money") { f.currency = f.currency || "MGA"; }
      if (f.type !== "money" && f.type !== "computed") { f.currency = null; }
      if (f.type === "identifier" && !f.mask) { f.mask = MASKS[0][0]; }
      if (ATTACH[f.type]) { f.locked = false; }
      if (f.type === "table" && !f.columns.length) {
        f.columns = [{ label: "Désignation", type: "string", options: [], formula: "" }, { label: "Quantité", type: "number", options: [], formula: "" }];
      }
      edRender(el.id);
    } else if (k === "reference") {
      f.reference = el.value;
      f.display = [];
      f.copies = [];
      edLoadTarget(f.reference).then(function () { edRender(el.id); });
    } else if (k === "multiple") {
      f.multiple = el.value === "many";
      if (f.multiple) { f.copies = []; }
      edRender(el.id);
    } else if (k === "link") {
      f.link = el.value === "dynamique" ? "dynamique" : "copie";
      edRender(el.id);
    } else if (k === "display") {
      f.display = f.display.filter(function (l) { return l !== el.value; });
      if (el.checked) { f.display.push(el.value); }
    } else if (k === "copy:from" || k === "copy:to") {
      f.copies[Number(el.getAttribute("data-c"))][k.slice(5)] = el.value;
      if (el.value) { el.removeAttribute("aria-invalid"); }
    } else if (k === "col:type") {
      var ct = f.columns[Number(el.getAttribute("data-c"))];
      ct.type = el.value;
      ct.currency = el.value === "money" ? ct.currency || "MGA" : (el.value === "computed" ? ct.currency : null);
      edRender(el.id);
    } else if (k === "col:currency") {
      f.columns[Number(el.getAttribute("data-c"))].currency = el.value || null;
    } else if (k === "currency") {
      f.currency = el.value || null;
    } else if (k === "maskPreset") {
      if (el.value) { f.mask = el.value; edRender(el.id); } else { $("ed-mask-" + el.getAttribute("data-i")).focus(); }
    } else if (k === "default" && el.tagName === "SELECT") {
      f.default = el.value === "" ? null : (f.type === "boolean" ? el.value === "true" : el.value);
    } else if (k === "numberingOn") {
      f.numbering = el.checked ? (f.numbering || "N-{AAAA}-{0000}") : null;
      edRender(el.checked ? "ed-numbering-" + el.getAttribute("data-i") : el.id);
    } else if (k === "locked") { f.locked = el.checked;
    } else if (k === "rule:unique") { f.unique = el.checked;
    } else if (k === "cond:field") {
      f.condition = el.value ? Object.assign({ op: "rempli", value: "", effect: "visible" }, f.condition || {}, { field: el.value }) : (f.condition ? Object.assign(f.condition, { field: "" }) : null);
      edRender(el.id);
    } else if (k === "cond:op") { f.condition.op = el.value; edRender(el.id);
    } else if (k === "cond:effect") { f.condition = Object.assign({ field: "", op: "rempli", value: "" }, f.condition || {}, { effect: el.value });
    } else if (k.indexOf("chk:") === 0) { ed.checks[Number(el.getAttribute("data-c"))][k.slice(4)] = el.value;
    } else if (k === "level") { f.level = el.value; }
    else if (k === "required") { f.required = el.checked; edStatus(); }
    else if (k === "section") { edSections(); }
    else if (k === "width") { f.width = el.value === "large" ? "large" : "normal"; }
    else if (k === "active") { f.active = el.checked; edRender(el.id); }
    edPreview();
  });
  $("editorForm").addEventListener("submit", function (e) { e.preventDefault(); edSave(); });
  $("editorForm").addEventListener("click", function (e) {
    if (e.target.id === "edAddCheck") {
      ed.checks.push({ left: "", op: "<=", right: "", message: "" });
      ed.dirty = true;
      edRenderChecks();
      $("ed-chkleft-" + (ed.checks.length - 1)).focus();
      return;
    }
    var drop = e.target.closest("[data-dropcheck]");
    if (drop) {
      ed.checks.splice(Number(drop.getAttribute("data-dropcheck")), 1);
      ed.dirty = true;
      edRenderChecks();
      $("edAddCheck").focus();
      return;
    }
    var copyBtn = e.target.closest("[data-addcopy],[data-dropcopy]");
    if (copyBtn && !copyBtn.disabled) {
      var rf = edField(copyBtn);
      var ri = ed.fields.indexOf(rf);
      ed.dirty = true;
      if (copyBtn.hasAttribute("data-addcopy")) {
        rf.copies.push({ from: "", to: "" });
        edRender("ed-cpfrom-" + ri + "-" + (rf.copies.length - 1));
      } else {
        rf.copies.splice(Number(copyBtn.getAttribute("data-dropcopy")), 1);
        edRender("ed-ref-" + ri);
      }
      return;
    }
    var colBtn = e.target.closest("[data-addcol],[data-dropcol]");
    if (colBtn && !colBtn.disabled) {
      var tf = ed.fields[Number(colBtn.getAttribute(colBtn.hasAttribute("data-addcol") ? "data-addcol" : "data-i"))];
      ed.dirty = true;
      if (colBtn.hasAttribute("data-addcol")) {
        tf.columns.push({ label: "", type: "number", options: [], formula: "" });
        edRender("ed-clabel-" + ed.fields.indexOf(tf) + "-" + (tf.columns.length - 1));
      } else {
        tf.columns.splice(Number(colBtn.getAttribute("data-dropcol")), 1);
        edRender();
      }
      return;
    }
    var sm = e.target.closest("[data-secmove]");
    if (sm && !sm.disabled) { edMoveSection(Number(sm.getAttribute("data-sec")), Number(sm.getAttribute("data-secmove"))); return; }
    var pal = e.target.closest("[data-palette]");
    if (pal) { edInsert(pal.getAttribute("data-palette"), ed.fields.length); return; }
    var b = e.target.closest("[data-move],[data-drop]");
    if (!b || b.disabled) { return; }
    ed.dirty = true;
    if (b.hasAttribute("data-drop")) {
      var at = Number(b.getAttribute("data-drop"));
      var gone = ed.fields.splice(at, 1)[0];
      edRender("ed-label-" + Math.min(at, ed.fields.length - 1));
      toast("Champ « " + (gone.label || at + 1) + " » retiré. Il disparaît des dossiers à l’enregistrement du domaine.");
      return;
    }
    var i = Number(b.getAttribute("data-i")), j = i + Number(b.getAttribute("data-move"));
    var moved = ed.fields.splice(i, 1)[0];
    ed.fields.splice(j, 0, moved);
    var dir = b.getAttribute("data-move") === "-1" ? "-1" : "1";
    edRender();
    var again = document.querySelector("[data-move=\"" + dir + "\"][data-i=\"" + j + "\"]");
    (again && !again.disabled ? again : $("ed-label-" + j)).focus();
  });
  // M04 : la palette ; un clic ajoute à la fin, un glisser-déposer insère à l'endroit voulu.
  function edInsert(type, at) {
    var near = at > 0 ? ed.fields[at - 1] : null, f = emptyField();
    if (near) { f.section = near.section; f.level = near.level; }
    f.type = type;
    if (type === "money") { f.currency = "MGA"; }
    if (type === "identifier") { f.mask = MASKS[0][0]; }
    if (type === "table") { f.columns = [{ label: "Désignation", type: "string", options: [], formula: "" }, { label: "Quantité", type: "number", options: [], formula: "" }]; }
    ed.fields.splice(at, 0, f);
    ed.dirty = true;
    edRender("ed-label-" + at);
  }
  function edPalette() {
    $("edPalette").innerHTML = ED_TYPES.map(function (t) {
      return "<li><button type=\"button\" class=\"ghost small\" draggable=\"true\" data-palette=\"" + t[0] + "\">" + typeIcon(t[0], "pal-ic") + "<span>" + esc(t[1]) + "</span></button></li>";
    }).join("");
  }
  edPalette();
  var edDrag = null;
  $("editorForm").addEventListener("dragstart", function (e) {
    var p = e.target.closest && e.target.closest("[data-palette],[data-grip]");
    if (!p) { return; }
    edDrag = p.hasAttribute("data-palette") ? { type: p.getAttribute("data-palette") } : { from: Number(p.getAttribute("data-grip")) };
    e.dataTransfer.effectAllowed = "copyMove";
    e.dataTransfer.setData("text/plain", p.textContent);
  });
  function edDropIndex(e) {
    var card = e.target.closest && e.target.closest("[data-card]");
    if (!card) { return ed.fields.length; }
    var r = card.getBoundingClientRect(), k = Number(card.getAttribute("data-card"));
    return e.clientY > r.top + r.height / 2 ? k + 1 : k;
  }
  $("edFields").addEventListener("dragover", function (e) {
    if (!edDrag) { return; }
    e.preventDefault();
    document.querySelectorAll(".ed-target").forEach(function (c) { c.classList.remove("ed-target"); });
    var card = e.target.closest("[data-card]");
    if (card) { card.classList.add("ed-target"); }
  });
  $("edFields").addEventListener("drop", function (e) {
    if (!edDrag) { return; }
    e.preventDefault();
    var at = edDropIndex(e), d = edDrag;
    edDrag = null;
    if (d.type) { edInsert(d.type, at); return; }
    var moved = ed.fields.splice(d.from, 1)[0];
    if (at > d.from) { at -= 1; }
    ed.fields.splice(at, 0, moved);
    ed.dirty = true;
    edRender("ed-label-" + at);
  });
  document.addEventListener("dragend", function () {
    edDrag = null;
    document.querySelectorAll(".ed-target").forEach(function (c) { c.classList.remove("ed-target"); });
  });
  /* M15 : l'assistant propose un formulaire et relève les incohérences.
     Sa proposition remplit le studio, sans rien enregistrer : la personne
     la relit, la corrige, puis l'approuve avant d'enregistrer. */
  function edList(title, items, cls) {
    return items.length ? "<h3>" + esc(title) + "</h3><ul class=\"" + cls + "\">" + items.map(function (t) { return "<li>" + esc(t) + "</li>"; }).join("") + "</ul>" : "";
  }
  function edApplyProposal(r) {
    var p = r.proposal;
    ed.title = p.title || ed.title;
    ed.fields = (p.fields || []).map(edFieldFrom);
    ed.checks = (p.checks || []).map(function (k) { return { left: k.left || "", op: k.op || "<=", right: k.right || "", message: k.message || "" }; });
    ed.hiddenSections = (p.hiddenSections || []).slice();
    ed.assisted = true;
    ed.approved = false;
    ed.dirty = true;
    edRender();
    $("edAssistOut").innerHTML = "<p class=\"ed-assist-note\"><strong>Proposition de l’assistant :</strong> " + plural(ed.fields.length, "champ", "champs")
      + ", vérifiée par Pharo. Rien n’est enregistré : relisez les champs et l’aperçu, corrigez si besoin.</p>"
      + edList("Pourquoi ces champs", r.notes || [], "ed-notes")
      + edList("Points à vérifier", r.warnings || [], "ed-warnings")
      + "<label class=\"check\"><input type=\"checkbox\" id=\"edApprove\">J’ai relu cette proposition et je l’approuve</label>";
    $("edAssistOut").focus();
  }
  $("edAssistGo").addEventListener("click", function () {
    var text = $("edAssistText").value.trim();
    if (!text) { $("edAssistOut").innerHTML = "<p class=\"ed-assist-note\">Décrivez d’abord le formulaire en quelques mots.</p>"; $("edAssistText").focus(); return; }
    var filled = ed.fields.some(function (f) { return f.label.trim(); });
    (filled ? ask({ title: "Remplacer les champs actuels ?", text: "La proposition de l’assistant remplace les champs du studio (rien n’est encore enregistré).", submit: "Remplacer" }) : Promise.resolve(true)).then(function (ok) {
      if (!ok) { return; }
      $("edAssistGo").disabled = true;
      post("/api/assistant/propose", { description: text }).then(function (r) {
        $("edAssistGo").disabled = false;
        if (r.offline) { return; }
        if (r.error) { $("edAssistOut").innerHTML = "<p class=\"ed-assist-note err\">" + esc(r.error) + "</p>"; return; }
        edApplyProposal(r);
      });
    });
  });
  $("edReview").addEventListener("click", function () {
    post("/api/assistant/review", edPayload()).then(function (r) {
      if (r.offline) { return; }
      var warnings = r.error ? [r.error] : r.warnings || [];
      var keep = $("edApprove") ? $("edApprove").closest("label").outerHTML : "";
      $("edAssistOut").innerHTML = (warnings.length ? edList("Points à vérifier", warnings, "ed-warnings") : "<p class=\"ed-assist-note\">Aucune incohérence relevée.</p>") + keep;
      if ($("edApprove")) { $("edApprove").checked = ed.approved; }
    });
  });
  $("edAdd").addEventListener("click", function () {
    var last = ed.fields[ed.fields.length - 1], f = emptyField();
    if (last) { f.section = last.section; f.level = last.level; }
    ed.fields.push(f);
    ed.dirty = true;
    edRender("ed-label-" + (ed.fields.length - 1));
  });
  $("editorErrors").addEventListener("click", function (e) {
    var a = e.target.closest("[data-goto]");
    if (!a) { return; }
    e.preventDefault();
    var target = $(a.getAttribute("data-goto"));
    if (target) {
      var details = target.closest("details");
      if (details) { details.open = true; }
      target.focus();
    }
  });
  window.addEventListener("beforeunload", function (e) {
    if (editorView && ed.dirty) { e.preventDefault(); e.returnValue = ""; }
  });
  // EX-08-07 : archiver un document, ou le rouvrir.
  document.addEventListener("click", function (e) {
    if (!e.target.closest("#archiveDomain") || !domain) { return; }
    var archiving = !domain.archived;
    (archiving
      ? ask({ title: "Archiver le document « " + domain.title + " » ?", text: "On n’y crée plus de dossiers et sa description ne change plus. Ses dossiers restent lisibles, suivent leur circuit et s’exportent. Vous pourrez le désarchiver.", submit: "Archiver" })
      : Promise.resolve(true)).then(function (v) {
      if (!v) { return; }
      post("/api/domains/" + encodeURIComponent(domain.model) + "/archive", { archived: archiving }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        toast(archiving ? "Document « " + domain.title + " » archivé." : "Document « " + domain.title + " » désarchivé : on y crée de nouveau des dossiers.");
        loadDomain();
      });
    });
  });
  document.addEventListener("click", function (e) {
    if (!e.target.closest("#deleteDomain") || !domain) { return; }
    ask({ title: "Supprimer le document « " + domain.title + " » ?", text: "Sa description est supprimée. Ce n’est possible que s’il n’a plus de dossier.", submit: "Supprimer", danger: true }).then(function (v) {
      if (!v) { return; }
      send("DELETE", "/api/domains/" + encodeURIComponent(domain.model)).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); return; }
        navigate("/domaines");
      });
    });
  });


  /* En-tête imprimé d'un domaine : logo, organisation, informations. */
  var lh = { data: { name: "", lines: [], logo: null, logoPosition: "droite", infoPosition: "droite", footer: "", printTitle: "", hideEmpty: false, excluded: [], signatures: [] }, labels: [], title: "", dirty: false, saving: false };
  function lhRender() {
    var d = lh.data;
    $("lhName").value = d.name;
    $("lhLines").value = d.lines.join("\n");
    $(d.logoPosition === "gauche" ? "lhLogoLeft" : "lhLogoRight").checked = true;
    $(d.infoPosition === "gauche" ? "lhInfoLeft" : "lhInfoRight").checked = true;
    $("lhFooter").value = d.footer;
    $("lhLayoutBox").hidden = lhIsSector;
    $("lhPrintTitle").value = d.printTitle;
    $("lhHideEmpty").checked = d.hideEmpty;
    $("lhSignatures").value = d.signatures.join("\n");
    $("lhExcluded").innerHTML = lh.labels.length ? lh.labels.map(function (label, n) {
      return "<label class=\"check\"><input type=\"checkbox\" id=\"lhPrint-" + n + "\" data-print=\"" + esc(label) + "\"" + (d.excluded.indexOf(label) < 0 ? " checked" : "") + ">" + esc(label) + "</label>";
    }).join("") : "<p class=\"hint\">Aucun champ.</p>";
    lhPreview();
  }
  function lhPreview() {
    var d = lh.data;
    $("lhLogoBox").innerHTML = d.logo ? "<img src=\"" + esc(d.logo) + "\" alt=\"Logo choisi\">" : "<span>Aucun logo</span>";
    $("lhRemove").disabled = !d.logo;
    // La feuille d'aperçu n'existe que sur cette page (une seule .sheet par page).
    $("lhPaper").innerHTML = "<div class=\"sheet lh-sheet\" id=\"lhPreview\">" + sheetHead(d.printTitle || lh.title || "Titre du document",
      "Dossier <strong>exemple</strong><br>Niveau Simple<br>Imprimé le " + frDay(new Date()), d)
      + (d.footer ? "<p class=\"lh-foot-prev\">" + esc(d.footer).replace(/\n/g, "<br>") + "</p>" : "") + "</div>";
    $("lhStatus").className = "status" + (lh.dirty ? " warn" : "");
    $("lhStatus").textContent = lh.dirty ? "Modifications non enregistrées" : (hasLetterhead(d) ? "En-tête enregistré" : "Pas encore d’en-tête : la feuille montre seulement le titre");
  }
  function lhChanged() { lh.dirty = true; lhPreview(); }
  function readLogo(file) {
    return new Promise(function (resolve, reject) {
      if (!/^image\//.test(file.type)) { reject("Ce fichier n’est pas une image."); return; }
      var reader = new FileReader();
      reader.onerror = function () { reject("Image illisible."); };
      reader.onload = function () {
        var url = reader.result;
        if (file.type === "image/svg+xml") {
          if (url.length > 280000) { reject("Le logo SVG est trop lourd (200 Ko au plus)."); } else { resolve(url); }
          return;
        }
        var img = new Image();
        img.onerror = function () { reject("Ce fichier n’est pas une image lisible."); };
        img.onload = function () {
          // Réduit à 800 × 400 au plus : assez net à l'impression, léger à enregistrer.
          var scale = Math.min(1, 800 / img.naturalWidth, 400 / img.naturalHeight);
          var canvas = document.createElement("canvas");
          canvas.width = Math.max(1, Math.round(img.naturalWidth * scale));
          canvas.height = Math.max(1, Math.round(img.naturalHeight * scale));
          canvas.getContext("2d").drawImage(img, 0, 0, canvas.width, canvas.height);
          var out = canvas.toDataURL("image/png");
          if (out.length > 650000) { out = canvas.toDataURL("image/webp", 0.9); }
          if (out.length > 650000) { reject("Le logo est trop lourd, même réduit (500 Ko au plus)."); } else { resolve(out); }
        };
        img.src = url;
      };
      reader.readAsDataURL(file);
    });
  }
  function lhShowError(message) {
    var box = $("lhErrors");
    if (!message) { box.hidden = true; return; }
    box.innerHTML = "<h2>L’en-tête n’est pas enregistré</h2><ul><li>" + esc(message) + "</li></ul>";
    box.hidden = false;
    box.focus();
  }
  function loadLetterhead() {
    return Promise.all([get(lhIsSector ? "/api/sectors" : "/api/models"), get(lhApi()), get("/api/sectors")]).then(function (res) {
      if (res[0].offline || res[1].offline) { return; }
      var m = Array.isArray(res[0]) ? res[0].filter(function (x) { return (lhIsSector ? x.id : x.model) === lhModel; })[0] : null;
      if (!m || res[1].error) {
        $("lhForm").hidden = true;
        $("lhBar").hidden = true;
        $("lhTitle").textContent = "Domaine inconnu";
        lhShowError(res[1].error || "Domaine inconnu : " + lhModel);
        return;
      }
      lh.title = m.title;
      var sectors = Array.isArray(res[2]) ? res[2] : [];
      var owner = lhIsSector ? null : sectors.filter(function (x) { return x.id === m.sector; })[0];
      if (lhIsSector) {
        $("lhSub").textContent = "L’en-tête de tout le domaine : imprimé en haut de l’aperçu A4 de chacun de ses documents, sauf ceux qui ont le leur.";
        $("lhCrumbDomain").hidden = true; $("lhCrumbSep").hidden = true;
        $("lhCrumbSectorWrap").hidden = false;
        $("lhCrumbSector").textContent = m.title; $("lhCrumbSector").href = sectorUrl(lhModel);
        $("lhBack").href = sectorUrl(lhModel);
        $("lhBack").textContent = "Retour au domaine";
      } else if (owner) {
        $("lhSub").textContent = "L’en-tête de ce document seulement. Laissé vide, c’est celui du domaine « " + owner.title + " » qui s’imprime.";
        $("lhCrumbSectorWrap").hidden = false;
        $("lhCrumbSector").textContent = owner.title; $("lhCrumbSector").href = sectorUrl(owner.id);
      }
      lh.data = { name: res[1].name || "", lines: res[1].lines || [], logo: res[1].logo || null,
        logoPosition: res[1].logoPosition || "droite", infoPosition: res[1].infoPosition || "droite",
        footer: res[1].footer || "", printTitle: res[1].printTitle || "", hideEmpty: res[1].hideEmpty === true,
        excluded: (res[1].excluded || []).slice(), signatures: (res[1].signatures || []).slice() };
      lh.labels = [];
      $("lhTitle").textContent = "En-tête et logo — " + m.title;
      document.title = "En-tête et logo — " + m.title + " — AXΨL";
      $("lhCrumbDomain").textContent = m.title;
      $("lhCrumbDomain").href = domainUrl(lhModel);
      if (!lhIsSector) { $("lhBack").href = domainUrl(lhModel); $("lhBack").textContent = "Retour au document"; }
      if (lhIsSector) { lhRender(); return; }
      return get("/api/models/" + encodeURIComponent(lhModel) + "/definition").then(function (def) {
        lh.labels = def && Array.isArray(def.fields) ? def.fields.map(function (f) { return f.label; }) : [];
        lhRender();
      });
    });
  }
  $("lhPick").addEventListener("click", function () { $("lhFile").click(); });
  $("lhFile").addEventListener("change", function (e) {
    var file = e.target.files[0];
    if (!file) { return; }
    readLogo(file).then(function (url) { lh.data.logo = url; lhShowError(null); lhChanged(); }, function (message) { lhShowError(message); });
    e.target.value = "";
  });
  $("lhRemove").addEventListener("click", function () { lh.data.logo = null; lhChanged(); $("lhPick").focus(); });
  $("lhForm").addEventListener("input", function (e) {
    if (e.target.id === "lhName") { lh.data.name = e.target.value; }
    else if (e.target.id === "lhLines") { lh.data.lines = e.target.value.split("\n").map(function (l) { return l.trim(); }).filter(Boolean); }
    else if (e.target.name === "lhLogoPos") { lh.data.logoPosition = e.target.value; }
    else if (e.target.name === "lhInfoPos") { lh.data.infoPosition = e.target.value; }
    else if (e.target.id === "lhFooter") { lh.data.footer = e.target.value; }
    else if (e.target.id === "lhPrintTitle") { lh.data.printTitle = e.target.value; }
    else if (e.target.id === "lhHideEmpty") { lh.data.hideEmpty = e.target.checked; }
    else if (e.target.id === "lhSignatures") { lh.data.signatures = e.target.value.split("\n").map(function (l) { return l.trim(); }).filter(Boolean); }
    else if (e.target.hasAttribute("data-print")) {
      var label = e.target.getAttribute("data-print");
      lh.data.excluded = lh.data.excluded.filter(function (l) { return l !== label; });
      if (!e.target.checked) { lh.data.excluded.push(label); }
    }
    else { return; }
    lhChanged();
  });
  $("lhForm").addEventListener("submit", function (e) {
    e.preventDefault();
    if (lh.saving) { return; }
    lh.saving = true;
    $("lhSave").disabled = true;
    post(lhApi(), lh.data).then(function (r) {
      lh.saving = false;
      $("lhSave").disabled = false;
      if (r.offline) { return; }
      if (r.error) { lhShowError(r.error); return; }
      lhShowError(null);
      lh.dirty = false;
      lhPreview();
      toast(lhIsSector ? "En-tête enregistré : il s’imprime sur l’aperçu A4 des documents du domaine." : "En-tête enregistré : il s’imprime sur l’aperçu A4 de chaque dossier de ce document.");
    });
  });
  window.addEventListener("beforeunload", function (e) {
    if (lhModel && lh.dirty) { e.preventDefault(); e.returnValue = ""; }
  });


  /* ---- M10 : connexion, rôles, comptes ----
     La page demande d'abord qui est connecté (/api/session). Sans session :
     l'écran de connexion (ou, sans aucun compte, la première installation).
     Les droits viennent du serveur, qui les vérifie à chaque requête ; la
     page masque seulement ce que le rôle ne permet pas. */
  var me = null, authOn = false, sessionKnown = null;
  var PERMS = ["lecture", "creation", "modification", "suppression", "validation", "publication", "exportation", "administration"];
  function can(perm) { return !authOn || (!!me && me.permissions.indexOf(perm) >= 0); }
  function applyPermissions() {
    $("cmdkOpen").hidden = !document.body.classList.contains("is-app");
    PERMS.forEach(function (perm) { document.body.classList.toggle("no-" + perm, !can(perm)); });
    if (!me) { return; }
    $("userMenu").hidden = false;
    $("meName").textContent = me.name;
    $("meInitials").textContent = me.name.split(/\s+/).map(function (w) { return w.charAt(0); }).join("").slice(0, 2).toUpperCase();
    $("meRole").textContent = me.roleTitle + " · " + me.login;
    $("menuUsers").hidden = !can("administration");
    $("menuJournal").hidden = !can("administration");
    $("menuSettings").hidden = !can("administration");
    $("menuOrganisations").hidden = !me.platformAdmin;
    $("menuSite").hidden = !me.platformAdmin;
    $("menuRequests").hidden = !me.platformAdmin;
    // La même administration dans la barre latérale (grand écran).
    [["navUsers", "menuUsers"], ["navJournal", "menuJournal"], ["navSettings", "menuSettings"], ["navOrganisations", "menuOrganisations"],
      ["navRequests", "menuRequests"], ["navSite", "menuSite"]].forEach(function (p) { $(p[0]).hidden = $(p[1]).hidden; });
    $("navAdmin").hidden = !$("navAdmin").querySelector("a:not([hidden])");
    markAdminNav();
    if (me.platformAdmin) { get("/api/requests").then(function (d) { if (!d.offline && !d.error) { updateRequestCount(d.pending); } }); }
    get("/api/settings").then(function (p) { if (!p.offline && !p.error) { showOrganisation(p.organisation, p.logo); } });
  }
  // Un dossier qu'on ne peut pas modifier se lit, sans cases actives.
  // M09 : un dossier soumis, validé ou archivé aussi.
  function lockForm() {
    var note = $("readOnlyNote"), w = state.data && state.data.workflow;
    var flowLocked = !!(w && w.locked);
    document.body.classList.toggle("dossier-locked", flowLocked);
    if (!note || (can("modification") && !flowLocked)) { if (note) { note.hidden = true; } return; }
    note.hidden = false;
    note.textContent = flowLocked ? flowLockText(w)
      : "Lecture seule : votre rôle (" + me.roleTitle + ") ne permet pas de modifier ce dossier.";
    document.querySelectorAll("#sections input, #sections select, #sections textarea, #sections [data-addrow], #sections [data-delrow], #sections [data-unattach], #sections [data-sigclear], #sections [data-sigsave]")
      .forEach(function (el) { el.disabled = true; });
  }
  // Les chiffres du tableau de bord et de Mon espace se comptent jusqu'à leur valeur.
  /* Palette de commandes (Ctrl+K, comme Linear) : aller à une page, ouvrir
     un dossier, lancer une action, de n'importe où dans l'espace de travail. */
  var CMDK_ICONS = {
    page: "M9 18l6-6-6-6",
    dossier: "M14 3H7a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h10a2 2 0 0 0 2-2V8zM14 3v5h5",
    action: "M12 5v14M5 12h14",
    search: "M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14zM20 20l-4-4",
    theme: "M21 13A9 9 0 1 1 11 3a7 7 0 0 0 10 10z",
    lang: "M4 5h8M8 3v2M5 9c1.5 3 4 5 7 6M11 5c-1 4-3.5 7.5-7 9M13 21l4-9 4 9M14.5 18h5"
  };
  var cmdk = { items: [], active: 0, timer: 0, seq: 0, found: [] };
  function fold(s) { return String(s || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, ""); }
  function cmdkBase() {
    var out = [];
    document.querySelectorAll("#mainNav a.navlink").forEach(function (a) {
      if (a.hidden || a.closest("[hidden]")) { return; }
      out.push({ group: "Pages", icon: "page", title: a.textContent.trim(), url: a.getAttribute("href") });
    });
    if (can("creation")) { out.push({ group: "Actions", icon: "action", title: "Créer un dossier", sub: "Choisir un document et le remplir", url: "/domaines" }); }
    if (can("publication")) { out.push({ group: "Actions", icon: "action", title: "Nouveau document", sub: "Concevoir un formulaire", url: "/nouveau-domaine" }); }
    var dark = document.documentElement.getAttribute("data-theme") === "dark" || (!document.documentElement.getAttribute("data-theme") && matchMedia("(prefers-color-scheme: dark)").matches);
    out.push({ group: "Actions", icon: "theme", title: dark ? "Passer au thème clair" : "Passer au thème sombre", run: function () { $("theme").value = dark ? "light" : "dark"; $("theme").dispatchEvent(new Event("change", { bubbles: true })); } });
    out.push({ group: "Actions", icon: "lang", title: lang === "en" ? "Passer en français" : "Passer en anglais", run: function () { $("lang").value = lang === "en" ? "fr" : "en"; $("lang").dispatchEvent(new Event("change", { bubbles: true })); } });
    if (me) { out.push({ group: "Actions", icon: "action", title: "Changer le mot de passe", url: "/mot-de-passe" }); }
    return out;
  }
  function cmdkRender() {
    var q = $("cmdkInput").value.trim(), words = fold(tr(q)).split(/\s+/).filter(Boolean);
    var base = cmdkBase().filter(function (it) {
      var hay = fold(tr(it.title) + " " + (it.sub ? tr(it.sub) : "") + " " + it.title);
      return words.every(function (w) { return hay.indexOf(w) >= 0; });
    });
    var items = base.concat(cmdk.found);
    if (q) { items.push({ group: "Recherche", icon: "search", title: "Rechercher « " + q + " » dans les dossiers", url: "/recherche?q=" + encodeURIComponent(q) }); }
    cmdk.items = items;
    cmdk.active = Math.max(0, Math.min(cmdk.active, items.length - 1));
    var html = "", group = null, g = 0;
    items.forEach(function (it, i) {
      if (it.group !== group) {
        if (group !== null) { html += "</div>"; }
        group = it.group; g += 1;
        html += "<div role=\"group\" aria-labelledby=\"cmdkg-" + g + "\"><div class=\"cmdk-gt\" id=\"cmdkg-" + g + "\" role=\"presentation\">" + esc(group) + "</div>";
      }
      html += "<div class=\"cmdk-opt\" role=\"option\" id=\"cmdko-" + i + "\" data-cmdk=\"" + i + "\" aria-selected=\"" + (i === cmdk.active) + "\">"
        + "<span class=\"cmdk-ic\" aria-hidden=\"true\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"" + CMDK_ICONS[it.icon] + "\"/></svg></span>"
        + "<span class=\"cmdk-tx\"><span class=\"cmdk-t\">" + esc(it.title) + "</span>" + (it.sub ? "<span class=\"cmdk-s\">" + esc(it.sub) + "</span>" : "") + "</span></div>";
    });
    if (group !== null) { html += "</div>"; }
    $("cmdkList").innerHTML = html || "<p class=\"cmdk-empty\">Aucun résultat.</p>";
    cmdkMark();
  }
  function cmdkMark() {
    document.querySelectorAll("#cmdkList [role=option]").forEach(function (o) {
      o.setAttribute("aria-selected", String(Number(o.getAttribute("data-cmdk")) === cmdk.active));
    });
    var cur = $("cmdko-" + cmdk.active);
    if (cur) { $("cmdkInput").setAttribute("aria-activedescendant", cur.id); cur.scrollIntoView({ block: "nearest" }); } else { $("cmdkInput").removeAttribute("aria-activedescendant"); }
  }
  function cmdkOpen() {
    if ($("cmdk").open || !document.body.classList.contains("is-app")) { return; }
    $("cmdkInput").value = "";
    cmdk.found = []; cmdk.active = 0;
    cmdkRender();
    $("cmdk").showModal();
    $("cmdkInput").focus();
  }
  function cmdkChoose(i) {
    var it = cmdk.items[i];
    if (!it) { return; }
    $("cmdk").close();
    if (it.run) { it.run(); } else { navigate(it.url); }
  }
  // Les dossiers : cherchés sur le serveur pendant la frappe.
  function cmdkFetch() {
    var q = $("cmdkInput").value.trim(), seq = ++cmdk.seq;
    clearTimeout(cmdk.timer);
    if (q.length < 2) { cmdk.found = []; cmdkRender(); return; }
    cmdkRender();
    cmdk.timer = setTimeout(function () {
      get("/api/search?q=" + encodeURIComponent(q)).then(function (r) {
        if (seq !== cmdk.seq || !$("cmdk").open) { return; }
        cmdk.found = (r && r.dossiers ? r.dossiers : []).slice(0, 6).map(function (d) {
          return { group: "Dossiers", icon: "dossier", title: d.id, sub: [d.modelTitle, d.statusTitle].filter(Boolean).join(" · "), url: dossierUrl(d.id) };
        });
        cmdkRender();
      });
    }, 180);
  }
  $("cmdkOpen").addEventListener("click", cmdkOpen);
  $("cmdkClose").addEventListener("click", function () { $("cmdk").close(); });
  $("cmdkInput").addEventListener("input", function () { cmdk.active = 0; cmdkFetch(); });
  $("cmdkInput").addEventListener("keydown", function (e) {
    var n = cmdk.items.length;
    if (e.key === "ArrowDown") { e.preventDefault(); if (n) { cmdk.active = (cmdk.active + 1) % n; cmdkMark(); } }
    else if (e.key === "ArrowUp") { e.preventDefault(); if (n) { cmdk.active = (cmdk.active - 1 + n) % n; cmdkMark(); } }
    else if (e.key === "Home") { e.preventDefault(); cmdk.active = 0; cmdkMark(); }
    else if (e.key === "End") { e.preventDefault(); cmdk.active = Math.max(0, n - 1); cmdkMark(); }
    else if (e.key === "Enter") { e.preventDefault(); cmdkChoose(cmdk.active); }
  });
  $("cmdkList").addEventListener("click", function (e) {
    var o = e.target.closest("[data-cmdk]");
    if (o) { cmdkChoose(Number(o.getAttribute("data-cmdk"))); }
  });
  $("cmdkList").addEventListener("mousemove", function (e) {
    var o = e.target.closest("[data-cmdk]");
    if (o && Number(o.getAttribute("data-cmdk")) !== cmdk.active) { cmdk.active = Number(o.getAttribute("data-cmdk")); cmdkMark(); }
  });
  // Un clic hors de la boîte la ferme.
  $("cmdk").addEventListener("click", function (e) { if (e.target === $("cmdk")) { $("cmdk").close(); } });
  document.addEventListener("keydown", function (e) {
    if ((e.ctrlKey || e.metaKey) && !e.altKey && !e.shiftKey && (e.key === "k" || e.key === "K")) {
      if (!document.body.classList.contains("is-app")) { return; }
      e.preventDefault();
      if ($("cmdk").open) { $("cmdk").close(); } else { cmdkOpen(); }
    }
  });
  function countUp(el) {
    var end = Number(el.textContent);
    el.setAttribute("data-counted", "");
    // Une mise à jour en direct montre le nouveau nombre tout de suite, sans recompter depuis 0.
    if (!(end > 0) || live.quiet || matchMedia("(prefers-reduced-motion: reduce)").matches) { return; }
    var t0 = performance.now(), dur = Math.min(900, 300 + end * 40);
    (function step(now) {
      var k = Math.min(1, (now - t0) / dur);
      el.textContent = String(Math.round(end * (1 - Math.pow(1 - k, 3))));
      if (k < 1) { requestAnimationFrame(step); }
    })(t0);
  }
  ["dashboardView", "portalView"].forEach(function (id) {
    new MutationObserver(function () {
      $(id).querySelectorAll(".tile .n:not([data-counted])").forEach(countUp);
      // Les barres (part d'un total) : posées par le script, la politique de contenu interdit l'attribut style.
      var bars = $(id).querySelectorAll("[data-pct]:not([data-sized])");
      bars.forEach(function (b) { b.setAttribute("data-sized", ""); });
      if (bars.length) {
        requestAnimationFrame(function () { bars.forEach(function (b) { b.style.setProperty("--pct", b.getAttribute("data-pct") + "%"); }); });
      }
    }).observe($(id), { childList: true, subtree: true });
  });
  // Le lien d'administration de la page ouverte.
  function markAdminNav() {
    var path = location.pathname.replace(/\/$/, "");
    $("navAdmin").querySelectorAll("a").forEach(function (a) {
      if (a.getAttribute("href") === path) { a.setAttribute("aria-current", "page"); } else { a.removeAttribute("aria-current"); }
    });
  }
  function hideViews() {
    markAdminNav();
    ["homeView", "editorView", "letterheadView", "formView", "a4View", "usersView", "authView", "journalView", "versionsView", "dashboardView", "searchView", "settingsView", "organisationsView", "portalView", "portalEditView", "publicView", "siteEditView", "requestsView"].forEach(function (id) { $(id).hidden = true; });
    ["bar", "editorBar", "lhBar"].forEach(function (id) { $(id).hidden = true; });
    if (document.body.classList.contains("is-public")) { showPublicChrome(false); }
  }
  var lost = false;
  function sessionLost() {
    if (lost || !authOn) { return; }
    lost = true;
    me = null;
    $("userMenu").hidden = true;
    showAuth("login", "Votre session a pris fin : reconnectez-vous pour continuer.");
  }
  function authField(id, label, type, autocomplete, hint) {
    return "<div class=\"fld\"><label for=\"" + id + "\">" + esc(label) + "</label>"
      + (hint ? "<p class=\"hint\" id=\"" + id + "-hint\">" + esc(hint) + "</p>" : "")
      + "<input class=\"in\" id=\"" + id + "\" name=\"" + id + "\" type=\"" + type + "\" autocomplete=\"" + autocomplete + "\""
      + (hint ? " aria-describedby=\"" + id + "-hint\"" : "") + " required></div>";
  }
  /* mode : "login", "setup" (aucun compte : créer l'administrateur),
     "password" (changer le sien ; forced : avant toute autre chose). */
  function showAuth(mode, message, forced) {
    hideViews();
    var v = $("authView");
    v.hidden = false;
    var titles = { login: "Connexion", setup: "Installation d’AXΨL", password: "Changer votre mot de passe" };
    var intro = {
      login: "Connectez-vous pour ouvrir vos domaines et vos dossiers.",
      setup: "Aucun compte n’existe encore. Créez le compte administrateur : il pourra ensuite créer les comptes des autres personnes.",
      password: forced ? "Votre mot de passe a été donné par un administrateur : choisissez le vôtre avant de continuer." : "Votre nouveau mot de passe remplace l’actuel ; vos autres sessions sont fermées."
    }[mode];
    var fields = {
      login: authField("auLogin", "Identifiant", "text", "username") + authField("auPassword", "Mot de passe", "password", "current-password"),
      setup: authField("auName", "Votre nom", "text", "name") + authField("auLogin", "Identifiant", "text", "username", "Lettres minuscules sans accent, chiffres, . _ - ; par exemple : doris.")
        + authField("auPassword", "Mot de passe", "password", "new-password", "Au moins 12 caractères.") + authField("auConfirm", "Confirmer le mot de passe", "password", "new-password"),
      password: authField("auCurrent", "Mot de passe actuel", "password", "current-password")
        + authField("auPassword", "Nouveau mot de passe", "password", "new-password", "Au moins 12 caractères, différent de l’actuel.") + authField("auConfirm", "Confirmer le nouveau mot de passe", "password", "new-password")
    }[mode];
    var submit = { login: "Se connecter", setup: "Créer le compte administrateur", password: "Changer le mot de passe" }[mode];
    document.title = titles[mode] + " — AXΨL";
    v.setAttribute("aria-label", titles[mode]);
    v.innerHTML = "<section class=\"card auth-card\"><div class=\"auth-logo\" aria-hidden=\"true\">Ψ</div><h1>" + titles[mode] + "</h1>"
      + "<p class=\"sub\">" + esc(intro) + "</p>"
      + (message ? "<p class=\"auth-msg\" role=\"status\">" + esc(message) + "</p>" : "")
      + "<p class=\"auth-err\" id=\"authError\" role=\"alert\" tabindex=\"-1\" hidden></p>"
      + "<form id=\"authForm\" novalidate>" + fields
      + "<button type=\"submit\" class=\"primary wide\" id=\"authSubmit\">" + submit + "</button>"
      + (mode === "password" && !forced ? "<a class=\"ghost linkbtn wide\" href=\"/espace\">Annuler</a>" : "")
      + "</form>"
      // Sans compte, ou sans mot de passe : où s'adresser.
      + (mode === "login" ? "<p class=\"auth-alt\">Pas encore de compte ? <a href=\"/demande-de-compte\">Demander un compte</a></p>"
        + "<p class=\"auth-alt\">Mot de passe oublié ? Un administrateur de votre organisation peut le réinitialiser.</p>" : "")
      + "</section>";
    // Le bouton « Se connecter » de l'en-tête mènerait ici même.
    $("navLogin").hidden = true;
    var form = $("authForm");
    form.querySelector("input").focus();
    form.addEventListener("submit", function (e) {
      e.preventDefault();
      var val = function (id) { var el = $(id); return el ? el.value : ""; };
      var fail = function (text, id) {
        $("authError").textContent = text;
        $("authError").hidden = false;
        if (id && $(id)) { $(id).setAttribute("aria-invalid", "true"); $(id).focus(); } else { $("authError").focus(); }
      };
      form.querySelectorAll("[aria-invalid]").forEach(function (el) { el.removeAttribute("aria-invalid"); });
      var empty = Array.prototype.filter.call(form.querySelectorAll("input"), function (el) { return !el.value; })[0];
      if (empty) { return fail("À remplir : " + form.querySelector("label[for=\"" + empty.id + "\"]").textContent + ".", empty.id); }
      if ($("auConfirm") && val("auConfirm") !== val("auPassword")) { return fail("Les deux mots de passe ne sont pas identiques.", "auConfirm"); }
      var call = mode === "login" ? post("/api/session", { login: val("auLogin"), password: val("auPassword") })
        : mode === "setup" ? post("/api/setup", { name: val("auName"), login: val("auLogin"), password: val("auPassword") })
          : post("/api/me/password", { current: val("auCurrent"), password: val("auPassword") });
      $("authSubmit").disabled = true;
      call.then(function (r) {
        $("authSubmit").disabled = false;
        if (r.offline) { return fail("Pharo ne répond pas : réessayez dans un instant."); }
        if (r.error) { return fail(r.error, mode === "login" ? "auPassword" : (mode === "password" && /actuel/.test(r.error) ? "auCurrent" : "auPassword")); }
        if (mode === "password") {
          try { sessionStorage.setItem("axpl-toast", "Mot de passe changé."); } catch { /* stockage indisponible */ }
        }
        // Retour à la page demandée, désormais avec la session.
        var suite = new URLSearchParams(location.search).get("suite");
        if (/^\/(connexion|mot-de-passe)\/?$/.test(location.pathname)) { location.replace(suite && /^\/[^/]/.test(suite) ? suite : "/espace"); } else { location.reload(); }
      });
    });
  }
  $("logout").addEventListener("click", function () {
    send("DELETE", "/api/session").then(function () { location.href = "/connexion"; });
  });
  // Échap ou un clic ailleurs ferme le menu (celui du compte, ou un « Plus d’actions »).
  var OPEN_MENUS = "details.usermenu[open],details.more[open]";
  document.addEventListener("keydown", function (e) {
    if (e.key !== "Escape") { return; }
    document.querySelectorAll(OPEN_MENUS).forEach(function (d) {
      d.open = false;
      d.querySelector("summary").focus();
    });
  });
  document.addEventListener("click", function (e) {
    document.querySelectorAll(OPEN_MENUS).forEach(function (d) {
      // Un choix fait dans le menu le referme aussi.
      if (!d.contains(e.target) || e.target.closest(".menu a, .menu button")) { d.open = false; }
    });
  });

  /* Page Utilisateurs (administration) : comptes, rôles, sessions. */
  var adm = { users: [], roles: [], sectors: [], sessions: [], editing: null, created: null };
  function roleTitle(id) { var r = adm.roles.filter(function (x) { return x.id === id; })[0]; return r ? r.title : id; }
  function sectorTitles(ids) {
    if (!ids.length) { return "Tous les domaines"; }
    return ids.map(function (id) { var s = adm.sectors.filter(function (x) { return x.id === id; })[0]; return s ? s.title : id; }).join(", ");
  }
  function frStamp(iso) {
    if (!iso) { return "jamais"; }
    var d = new Date(iso);
    return isNaN(d) ? iso : frClock(d);
  }
  function shortAgent(a) {
    if (!a) { return "Appareil inconnu"; }
    var browser = /Edg\//.test(a) ? "Edge" : /Firefox\//.test(a) ? "Firefox" : /Chrome\//.test(a) ? "Chrome" : /Safari\//.test(a) ? "Safari" : "Navigateur";
    var os = /Android/.test(a) ? "Android" : /iPhone|iPad/.test(a) ? "iOS" : /Windows/.test(a) ? "Windows" : /Mac OS/.test(a) ? "macOS" : /Linux/.test(a) ? "Linux" : "";
    return browser + (os ? " · " + os : "");
  }
  function loadUsers() {
    hideViews();
    $("usersView").hidden = false;
    document.title = "Utilisateurs — AXΨL";
    return Promise.all([get("/api/users"), get("/api/sectors"), get("/api/sessions")]).then(function (res) {
      if (res.some(function (r) { return r.offline; })) { return; }
      var bad = res.filter(function (r) { return r.error; })[0];
      if (bad) { $("usersView").innerHTML = "<div class=\"empty\"><h1>Utilisateurs</h1><p>" + esc(bad.error) + "</p><a class=\"ghost linkbtn\" href=\"/domaines\">Retour aux domaines</a></div>"; return; }
      adm.users = res[0].users; adm.roles = res[0].roles; adm.sectors = res[1]; adm.sessions = res[2];
      adm.weakRandom = res[0].strongRandom === false;
      renderUsers();
    });
  }
  function userForm(u) {
    var isNew = !u;
    u = u || { login: "", name: "", role: "agent", sectors: [], active: true };
    var restricted = u.sectors.length > 0;
    return "<section class=\"card ed-card\" aria-labelledby=\"ufTitle\"><header><h2 id=\"ufTitle\">" + (isNew ? "Nouveau compte" : "Modifier « " + esc(u.name) + " »") + "</h2></header>"
      + "<form id=\"userForm\" class=\"ed-body\" novalidate>"
      + "<p class=\"err-summary\" id=\"ufError\" role=\"alert\" tabindex=\"-1\" hidden></p>"
      + "<div class=\"ed-fld\"><label for=\"ufName\">Nom</label><input class=\"in\" id=\"ufName\" type=\"text\" maxlength=\"80\" autocomplete=\"off\" value=\"" + esc(u.name) + "\"></div>"
      + (isNew ? "<div class=\"ed-fld\"><label for=\"ufLogin\">Identifiant</label><p class=\"hint\" id=\"ufLoginHint\">Lettres minuscules sans accent, chiffres, . _ -</p>"
        + "<input class=\"in\" id=\"ufLogin\" type=\"text\" maxlength=\"40\" autocomplete=\"off\" spellcheck=\"false\" aria-describedby=\"ufLoginHint\"></div>" : "")
      + "<div class=\"ed-fld\"><label for=\"ufRole\">Rôle</label><select class=\"in\" id=\"ufRole\" aria-describedby=\"ufRoleHint\">"
      + adm.roles.map(function (r) { return "<option value=\"" + esc(r.id) + "\"" + (r.id === u.role ? " selected" : "") + ">" + esc(r.title) + "</option>"; }).join("")
      + "</select><p class=\"hint below\" id=\"ufRoleHint\"></p></div>"
      + "<fieldset class=\"ed-fld wide uf-sectors\"><legend>Domaines accessibles</legend>"
      + "<label class=\"check\"><input type=\"radio\" name=\"ufScope\" value=\"all\"" + (restricted ? "" : " checked") + "> Tous les domaines</label>"
      + "<label class=\"check\"><input type=\"radio\" name=\"ufScope\" value=\"some\"" + (restricted ? " checked" : "") + (adm.sectors.length ? "" : " disabled") + "> Seulement certains domaines</label>"
      + "<div class=\"uf-list\" id=\"ufSectors\"" + (restricted ? "" : " hidden") + ">" + adm.sectors.map(function (sec) {
        return "<label class=\"check\"><input type=\"checkbox\" value=\"" + esc(sec.id) + "\"" + (u.sectors.indexOf(sec.id) >= 0 ? " checked" : "") + "> " + esc(sec.title) + "</label>";
      }).join("") + "</div></fieldset>"
      + (isNew ? "<div class=\"ed-fld\"><label for=\"ufPassword\">Mot de passe initial (facultatif)</label><p class=\"hint\" id=\"ufPwHint\">Laissez vide : AXΨL en tire un au hasard. La personne le change à sa première connexion.</p>"
        + "<input class=\"in\" id=\"ufPassword\" type=\"password\" autocomplete=\"new-password\" aria-describedby=\"ufPwHint\"></div>"
        : "<div class=\"ed-fld\"><label class=\"switch\"><input type=\"checkbox\" role=\"switch\" id=\"ufActive\"" + (u.active ? " checked" : "") + (me.login === u.login ? " disabled" : "") + ">Compte actif</label>"
          + (me.login === u.login ? "<p class=\"hint below\">Vous ne pouvez pas désactiver votre propre compte.</p>" : "") + "</div>")
      + "<div class=\"uf-actions\"><button type=\"button\" class=\"ghost\" id=\"ufCancel\">Annuler</button><button type=\"submit\" class=\"primary\" id=\"ufSave\">" + (isNew ? "Créer le compte" : "Enregistrer") + "</button></div>"
      + "</form></section>";
  }
  function renderUsers() {
    var v = $("usersView");
    var active = adm.users.filter(function (u) { return u.active; }).length;
    v.innerHTML = "<div class=\"crumb\"><a href=\"/espace\">Mon espace</a> <span aria-hidden=\"true\">/</span> <span>Utilisateurs</span></div>"
      + "<div class=\"head\"><div class=\"grow head-title\"><h1 id=\"usersTitle\">Utilisateurs</h1><p class=\"sub\">" + plural(adm.users.length, "compte", "comptes") + " · " + plural(active, "actif", "actifs")
      + " · " + plural(adm.sessions.length, "session ouverte", "sessions ouvertes") + "</p></div>"
      + "<div class=\"head-actions\"><button type=\"button\" class=\"primary\" id=\"newUser\"" + (adm.editing === "" ? " hidden" : "") + ">Nouveau compte</button></div></div>"
      + (adm.weakRandom ? "<p class=\"readonly-note\">Ce système n’offre pas /dev/urandom : les jetons de session sont tirés d’une source moins sûre.</p>" : "")
      + (adm.created ? "<div class=\"created-note\" role=\"status\" id=\"createdNote\" tabindex=\"-1\"><p><strong>" + esc(adm.created.text) + "</strong></p>"
        + "<p>Mot de passe temporaire : <code class=\"temp-pw\" id=\"tempPassword\">" + esc(adm.created.password) + "</code></p>"
        + "<p class=\"small\">Donnez-le à la personne : il ne sera plus affiché. Elle le changera à sa première connexion.</p></div>" : "")
      + (adm.editing !== null ? userForm(adm.editing === "" ? null : adm.users.filter(function (u) { return u.login === adm.editing; })[0]) : "")
      + "<section class=\"card\" aria-labelledby=\"accountsTitle\"><header><h2 id=\"accountsTitle\">Comptes</h2></header><ul class=\"ulist\">"
      + adm.users.map(function (u) {
        return "<li class=\"" + (u.active ? "" : "off") + "\"><div class=\"u-main\"><p class=\"u-name\">" + esc(u.name) + (u.login === me.login ? " <span class=\"badge\">vous</span>" : "") + "</p>"
          + "<p class=\"u-meta\"><span class=\"mono\">" + esc(u.login) + "</span> · " + esc(roleTitle(u.role)) + " · " + esc(sectorTitles(u.sectors)) + "</p>"
          + "<p class=\"u-meta\">" + (u.active ? "" : "<strong>Désactivé</strong> · ") + (u.mustChange ? "Mot de passe à changer · " : "") + "Dernière connexion : " + esc(frStamp(u.lastLogin)) + "</p></div>"
          + "<div class=\"u-actions\"><button type=\"button\" class=\"ghost small\" data-uedit=\"" + esc(u.login) + "\" aria-label=\"Modifier le compte de " + esc(u.name) + "\">Modifier</button>"
          + "<button type=\"button\" class=\"ghost small\" data-ureset=\"" + esc(u.login) + "\" aria-label=\"Réinitialiser le mot de passe de " + esc(u.name) + "\">Réinitialiser le mot de passe</button></div></li>";
      }).join("") + "</ul></section>"
      + "<section class=\"card\" aria-labelledby=\"sessionsTitle\"><header><h2 id=\"sessionsTitle\">Sessions ouvertes</h2></header>"
      + (adm.sessions.length ? "<ul class=\"ulist\">" + adm.sessions.map(function (x) {
        return "<li><div class=\"u-main\"><p class=\"u-name\">" + esc(x.name) + (x.current ? " <span class=\"badge\">cette session</span>" : "") + "</p>"
          + "<p class=\"u-meta\">" + esc(shortAgent(x.agent)) + " · connecté le " + esc(frStamp(x.created)) + " · dernière activité " + esc(frStamp(x.lastSeen)) + "</p></div>"
          + "<div class=\"u-actions\">" + (x.current ? "" : "<button type=\"button\" class=\"ghost small\" data-urevoke=\"" + esc(x.id) + "\" aria-label=\"Fermer la session de " + esc(x.name) + "\">Fermer la session</button>") + "</div></li>";
      }).join("") + "</ul>" : "<p class=\"small pad\">Aucune session ouverte.</p>") + "</section>"
      + "<section class=\"card\" aria-labelledby=\"rolesTitle\"><header><h2 id=\"rolesTitle\">Ce que permet chaque rôle</h2></header><dl class=\"roles\">"
      + adm.roles.map(function (r) { return "<dt>" + esc(r.title) + "</dt><dd>" + esc(r.description) + "</dd>"; }).join("") + "</dl></section>";
    if ($("ufRole")) { roleHint(); }
  }
  function roleHint() {
    var r = adm.roles.filter(function (x) { return x.id === $("ufRole").value; })[0];
    $("ufRoleHint").textContent = r ? r.description : "";
  }
  function usersAction(e) {
    var t = e.target;
    if (t.closest("#newUser")) { adm.editing = ""; adm.created = null; renderUsers(); $("ufName").focus(); return; }
    if (t.closest("#ufCancel")) { adm.editing = null; renderUsers(); $("newUser").focus(); return; }
    var b = t.closest("[data-uedit]");
    if (b) { adm.editing = b.getAttribute("data-uedit"); adm.created = null; renderUsers(); $("ufName").focus(); return; }
    b = t.closest("[data-ureset]");
    if (b) {
      var login = b.getAttribute("data-ureset"), u = adm.users.filter(function (x) { return x.login === login; })[0];
      ask({ title: "Réinitialiser le mot de passe de « " + u.name + " » ?", text: "Un mot de passe temporaire remplace le sien ; ses sessions sont fermées. Il le changera à sa prochaine connexion.", submit: "Réinitialiser", danger: true }).then(function (ok) {
        if (!ok) { return; }
        post("/api/users/" + encodeURIComponent(login) + "/password", {}).then(function (r) {
          if (r.error) { toast(r.error); return; }
          adm.created = { text: "Mot de passe de « " + u.name + " » réinitialisé.", password: r.temporaryPassword };
          loadUsers().then(function () { if ($("createdNote")) { $("createdNote").focus(); } });
        });
      });
      return;
    }
    b = t.closest("[data-urevoke]");
    if (b) {
      send("DELETE", "/api/sessions/" + encodeURIComponent(b.getAttribute("data-urevoke"))).then(function (r) {
        if (r.error) { toast(r.error); return; }
        toast("Session fermée.");
        loadUsers().then(function () { $("sessionsTitle").focus(); });
      });
    }
  }
  $("usersView").addEventListener("click", usersAction);
  $("usersView").addEventListener("change", function (e) {
    if (e.target.id === "ufRole") { roleHint(); }
    if (e.target.name === "ufScope") { $("ufSectors").hidden = e.target.value !== "some"; }
  });
  $("usersView").addEventListener("submit", function (e) {
    e.preventDefault();
    var isNew = adm.editing === "";
    var some = $("usersView").querySelector("input[name=ufScope][value=some]").checked;
    var sectors = some ? Array.prototype.map.call($("ufSectors").querySelectorAll("input:checked"), function (c) { return c.value; }) : [];
    var fail = function (text) { $("ufError").textContent = text; $("ufError").hidden = false; $("ufError").focus(); };
    if (some && !sectors.length) { return fail("Cochez au moins un domaine, ou choisissez « Tous les domaines »."); }
    var body = { name: $("ufName").value.trim(), role: $("ufRole").value, sectors: sectors };
    if (isNew) {
      body.login = $("ufLogin").value.trim();
      if (!body.login) { return fail("L’identifiant est à remplir."); }
      if ($("ufPassword").value) { body.password = $("ufPassword").value; }
    } else if ($("ufActive") && !$("ufActive").disabled) {
      body.active = $("ufActive").checked;
    }
    post(isNew ? "/api/users" : "/api/users/" + encodeURIComponent(adm.editing), body).then(function (r) {
      if (r.offline) { return; }
      if (r.error) { return fail(r.error); }
      adm.editing = null;
      adm.created = isNew && r.temporaryPassword && !body.password
        ? { text: "Compte « " + r.user.name + " » créé.", password: r.temporaryPassword } : null;
      toast(isNew ? "Compte « " + r.user.name + " » créé." : "Compte « " + r.user.name + " » enregistré.");
      loadUsers().then(function () { if ($("createdNote")) { $("createdNote").focus(); } else { $("accountsTitle").focus(); } });
    });
  });

  /* Thème : celui du système, ou clair / sombre choisi et mémorisé. */
  function applyTheme(choice) {
    if (choice === "light" || choice === "dark") { document.documentElement.setAttribute("data-theme", choice); }
    else { document.documentElement.removeAttribute("data-theme"); }
  }
  var savedTheme = "system";
  try { savedTheme = localStorage.getItem("axpl-theme") || "system"; } catch { savedTheme = "system"; }
  $("theme").value = savedTheme;
  applyTheme(savedTheme);
  $("theme").addEventListener("change", function (e) {
    applyTheme(e.target.value);
    try { localStorage.setItem("axpl-theme", e.target.value); } catch { /* stockage indisponible */ }
  });

  /* M13 — le journal : qui a fait quoi, quand, sur quoi, et le résultat. */
  var JOURNAL_KINDS = [["", "Toutes les actions"], ["connexion", "Connexions"], ["compte.", "Comptes"], ["session.", "Sessions"],
    ["dossier.", "Dossiers : saisies, enregistrements"], ["circuit.", "Circuit : soumissions, validations"], ["document.", "Documents"], ["domaine.", "Domaines"]];
  var JOURNAL_FIELDS = ["q", "by", "action", "result", "from", "to", "object"];
  function journalObject(e) {
    if (!e.object) { return ""; }
    // Ce qui a été supprimé n'a plus de page : son nom seul, sans lien.
    var gone = /\.supprimer$/.test(e.action || "");
    var href = gone ? null : e.objectType === "dossier" ? dossierUrl(e.object) : e.objectType === "document" ? domainUrl(e.object) : null;
    return href ? "<a href=\"" + esc(href) + "\">" + esc(e.object) + "</a>" : esc(e.object);
  }
  /* Le détail d'un événement, écrit par Pharo avec ses clés techniques
     (« title : Facture, role : agent, active : non ») : chaque clé connue
     devient un libellé de l'interface, et un rôle, son nom. */
  var JOURNAL_KEYS = { label: "Champ", oldLabel: "Ancien nom", newLabel: "Nouveau nom", title: "Titre", name: "Nom", role: "Rôle",
    active: "Actif", sectors: "Domaines", action: "Action", level: "Niveau", type: "Type", sector: "Domaine", model: "Document",
    template: "Modèle", organisation: "Organisation", country: "Pays", currency: "Monnaie", category: "Catégorie", state: "État" };
  var JOURNAL_VALUES = { administrateur: "Administrateur", concepteur: "Concepteur", valideur: "Valideur", agent: "Agent de saisie",
    lecteur: "Lecteur", oui: "Oui", non: "Non" };
  var JOURNAL_KEY_RE = new RegExp("(^|, |; )(" + Object.keys(JOURNAL_KEYS).join("|") + ") : ", "g");
  function journalDetail(text) {
    var marks = [], m;
    text = String(text);
    JOURNAL_KEY_RE.lastIndex = 0;
    while ((m = JOURNAL_KEY_RE.exec(text)) !== null) { marks.push({ sep: m[1], from: m.index + m[1].length, start: m.index + m[0].length, key: m[2] }); }
    if (!marks.length) { return esc(text); }
    var html = esc(text.slice(0, marks[0].from));
    marks.forEach(function (k, i) {
      var value = text.slice(k.start, i + 1 < marks.length ? marks[i + 1].from - marks[i + 1].sep.length : text.length);
      if ((k.key === "role" || k.key === "active") && JOURNAL_VALUES[value]) { value = JOURNAL_VALUES[value]; }
      html += (i ? k.sep : "") + "<span class=\"j-k\">" + JOURNAL_KEYS[k.key] + " :</span> " + esc(value);
    });
    return html;
  }
  function journalItem(e, withObject) {
    var who = e.name ? e.name + (e.by ? " (" + e.by + ")" : "") : (e.by || "Visiteur non connecté");
    // Une valeur vide n'est pas barrée ; une date seule s'écrit jj/mm/aaaa.
    var value = function (x, cls) {
      return x == null || x === "" ? "<span class=\"j-none\">(vide)</span>"
        : "<span class=\"" + cls + "\">" + esc(/^\d{4}-\d{2}-\d{2}$/.test(x) ? frDate(x) : x) + "</span>";
    };
    var change = e.before != null || e.after != null
      ? "<p class=\"j-change\">" + value(e.before, "j-old") + " <span aria-hidden=\"true\">→</span><span class=\"sr-only\">devient</span> " + value(e.after, "j-new") + "</p>" : "";
    return "<li" + (e.result === "refuse" ? " class=\"refused\"" : "") + "><p class=\"j-head\"><strong>" + esc(e.actionTitle || e.action) + "</strong>"
      + (withObject && e.object ? " <span class=\"muted\">· " + journalObject(e) + "</span>" : "")
      + (e.result === "refuse" ? " <span class=\"wf bad\">Refusé</span>" : "") + "</p>"
      + "<p class=\"ev-meta\">" + esc(who) + " · " + esc(frStamp(e.at)) + "</p>"
      + change
      + (e.detail ? "<p class=\"j-detail\">" + journalDetail(e.detail) + "</p>" : "")
      + (e.message ? "<p class=\"j-detail\">" + esc(e.message) + "</p>" : "") + "</li>";
  }
  function loadJournal() {
    hideViews();
    $("journalView").hidden = false;
    document.title = "Journal — AXΨL";
    var params = new URLSearchParams(location.search), f = {};
    JOURNAL_FIELDS.forEach(function (k) { f[k] = params.get(k) || ""; });
    var input = function (id, label, type, value, extra) {
      return "<div class=\"ed-fld\"><label for=\"" + id + "\">" + label + "</label><input class=\"in\" id=\"" + id + "\" name=\"" + id + "\" type=\"" + type + "\" value=\"" + esc(value) + "\"" + (extra || "") + "></div>";
    };
    $("journalView").innerHTML = "<div class=\"crumb\"><a href=\"/espace\">Mon espace</a> <span aria-hidden=\"true\">/</span> <span>Journal</span></div>"
      + "<div class=\"head\"><div class=\"grow head-title\"><h1>Journal</h1><p class=\"sub\">Ce qui a été fait, par qui, quand et avec quel résultat. Les mots de passe n’y figurent jamais.</p></div></div>"
      + "<form class=\"card jfilter\" id=\"journalFilter\" role=\"search\" aria-label=\"Filtrer le journal\" novalidate>"
      + input("jq", "Rechercher", "search", f.q, " autocomplete=\"off\"")
      + input("jBy", "Identifiant de la personne", "text", f.by, " autocomplete=\"off\" spellcheck=\"false\"")
      + "<div class=\"ed-fld\"><label for=\"jAction\">Type d’action</label><select class=\"in\" id=\"jAction\">" + JOURNAL_KINDS.map(function (k) {
        return "<option value=\"" + k[0] + "\"" + (k[0] === f.action ? " selected" : "") + ">" + esc(k[1]) + "</option>"; }).join("") + "</select></div>"
      + "<div class=\"ed-fld\"><label for=\"jResult\">Résultat</label><select class=\"in\" id=\"jResult\">"
      + [["", "Tous"], ["ok", "Faits"], ["refuse", "Refusés"]].map(function (k) {
        return "<option value=\"" + k[0] + "\"" + (k[0] === f.result ? " selected" : "") + ">" + k[1] + "</option>"; }).join("") + "</select></div>"
      + input("jFrom", "Du", "date", f.from) + input("jTo", "Au", "date", f.to)
      + "<div class=\"jf-actions\"><button type=\"button\" class=\"ghost\" id=\"jClear\">Effacer</button><button type=\"submit\" class=\"primary\">Filtrer</button></div></form>"
      + "<p class=\"sub\" id=\"journalCount\" role=\"status\"></p>"
      + "<section class=\"card\" aria-labelledby=\"journalListTitle\"><header><h2 id=\"journalListTitle\">Événements</h2></header><ol class=\"jlist\" id=\"journalList\"></ol></section>";
    fetchJournal(f);
  }
  function fetchJournal(f) {
    var q = new URLSearchParams();
    JOURNAL_FIELDS.forEach(function (k) { if (f[k]) { q.set(k, f[k]); } });
    history.replaceState(null, "", "/journal" + (q.toString() ? "?" + q.toString() : ""));
    $("journalCount").textContent = "Chargement…";
    get("/api/journal?" + q.toString()).then(function (events) {
      if (events.offline) { return; }
      if (events.error) { $("journalCount").textContent = events.error; $("journalList").innerHTML = ""; return; }
      $("journalCount").textContent = events.length ? plural(events.length, "événement", "événements") + (events.length >= 200 ? " (les 200 plus récents)" : "") : "Aucun événement ne correspond.";
      $("journalList").innerHTML = events.map(function (e) { return journalItem(e, true); }).join("");
    });
  }
  $("journalView").addEventListener("submit", function (e) {
    e.preventDefault();
    var f = { q: $("jq").value.trim(), by: $("jBy").value.trim().toLowerCase(), action: $("jAction").value, result: $("jResult").value,
      from: $("jFrom").value, to: $("jTo").value, object: new URLSearchParams(location.search).get("object") || "" };
    fetchJournal(f);
  });
  $("journalView").addEventListener("click", function (e) {
    if (e.target.id !== "jClear") { return; }
    history.replaceState(null, "", "/journal");
    loadJournal();
  });

  /* M13 — les versions d'un document décrit en données. */
  var PROP_FR = { type: "type", required: "obligatoire", level: "niveau", explanations: "explications", options: "choix", section: "section",
    "default": "valeur par défaut", locked: "verrouillage", numbering: "numérotation", currency: "devise", mask: "masque", columns: "colonnes",
    formula: "calcul", target: "document cité", label: "libellé" };
  function versionsDiff(d) {
    var parts = [];
    if (d.title) { parts.push("titre : « " + esc(d.title.before) + " » → « " + esc(d.title.after) + " »"); }
    if (d.added.length) { parts.push("ajoutés depuis : " + d.added.map(esc).join(", ")); }
    if (d.removed.length) { parts.push("retirés depuis : " + d.removed.map(esc).join(", ")); }
    if (d.changed.length) {
      parts.push("modifiés depuis : " + d.changed.map(function (c) {
        return esc(c.label) + " (" + c.properties.map(function (p) { return esc(PROP_FR[p] || p); }).join(", ") + ")";
      }).join(" ; "));
    }
    return parts.length ? "<ul class=\"v-diff\">" + parts.map(function (p) { return "<li>" + p + "</li>"; }).join("") + "</ul>"
      : "<p class=\"v-diff\">Identique à la description actuelle.</p>";
  }
  // EX-08-04 : qui a publié la version, quand (inconnu pour une version d'avant le suivi).
  function versionPublished(p) {
    if (!p) { return ""; }
    var by = p.byName || p.by;
    if (!p.at) { return by ? "Publiée par " + esc(by) : "Publiée à une date inconnue"; }
    return "Publiée le " + esc(frStamp(p.at)) + (by ? " par " + esc(by) : "");
  }
  var versionsOf = null;
  function loadVersions(id) {
    versionsOf = id;
    hideViews();
    $("versionsView").hidden = false;
    document.title = "Versions — AXΨL";
    get("/api/domains/" + encodeURIComponent(id) + "/versions").then(function (r) {
      if (r.offline) { return; }
      var v = $("versionsView");
      if (r.error) {
        v.innerHTML = "<div class=\"empty\"><h1>Versions</h1><p>" + esc(r.error) + "</p><a class=\"ghost linkbtn\" href=\"/domaines\">Retour aux domaines</a></div>";
        return;
      }
      document.title = "Versions de « " + r.title + " » — AXΨL";
      v.innerHTML = "<div class=\"crumb\"><a href=\"/domaines\">Domaines</a> <span aria-hidden=\"true\">/</span> <a href=\"" + esc(domainUrl(id)) + "\">" + esc(r.title) + "</a> <span aria-hidden=\"true\">/</span> <span>Versions</span></div>"
        + "<div class=\"head\"><div class=\"grow head-title\"><h1>Versions de « " + esc(r.title) + " »</h1>"
        + (r.version ? "<p class=\"sub v-current\">Version actuelle : <strong>" + r.version + "</strong>" + (r.publication ? " · " + versionPublished(r.publication) : "") + "</p>" : "")
        + "<p class=\"sub\">Description actuelle : " + plural(r.fields, "champ", "champs")
        + ". Chaque enregistrement du document publie une version numérotée, protégée par son empreinte : comparez une ancienne version, ou remettez-la en place. Les dossiers en brouillon suivent la version actuelle ; les dossiers soumis, validés ou archivés gardent la leur.</p>"
        + (r.intact === false ? "<p class=\"v-altered\" role=\"alert\">La description actuelle ne correspond plus à son empreinte : elle a été modifiée en dehors d’AXΨL.</p>" : "")
        + "</div></div>"
        + (r.versions.length ? "<ol class=\"vlist\">" + r.versions.map(function (ver) {
          return "<li class=\"card\"><div class=\"v-main\"><h2>Version " + ver.number + " · « " + esc(ver.title) + " », " + plural(ver.fields, "champ", "champs") + "</h2>"
            + "<p class=\"ev-meta\">" + (ver.publication ? versionPublished(ver.publication) + " · " : "") + "Remplacée le " + esc(frStamp(ver.replacedAt)) + (ver.replacedByName ? " par " + esc(ver.replacedByName) : "") + "</p>"
            + (ver.publication && ver.publication.note ? "<p class=\"ev-comment\">" + esc(ver.publication.note) + "</p>" : "")
            + (ver.intact === false ? "<p class=\"v-altered\" role=\"alert\">Cette version a été modifiée depuis sa publication (son empreinte SHA-256 ne correspond plus) : elle ne peut plus être restaurée.</p>" : "")
            + versionsDiff(ver.diff) + "</div>"
            + (ver.intact === false ? "" : "<button type=\"button\" class=\"ghost\" data-restore=\"" + ver.number + "\">Restaurer la version " + ver.number + "</button>") + "</li>";
        }).join("") + "</ol>"
          : "<div class=\"empty\"><p>Aucune version pour l’instant : la première sera gardée à la prochaine modification du document.</p></div>");
    });
  }
  $("versionsView").addEventListener("click", function (e) {
    var b = e.target.closest("[data-restore]");
    if (!b) { return; }
    var n = b.getAttribute("data-restore");
    ask({ title: "Restaurer la version " + n + " ?", text: "Elle redevient la description du document. La description actuelle est gardée comme nouvelle version : rien ne se perd.", submit: "Restaurer" })
      .then(function (ok) {
        if (!ok) { return; }
        post("/api/domains/" + encodeURIComponent(versionsOf) + "/versions/" + n + "/restore").then(function (r) {
          if (r.offline) { return; }
          if (r.error) { toast(r.error); return; }
          toast("Version " + n + " restaurée.");
          loadVersions(versionsOf);
        });
      });
  });

  /* M11 — tableau de bord et recherche. Les nombres et les listes viennent
     du serveur, qui ne compte que les dossiers que la personne peut voir. */
  var SEARCH_FIELDS = ["q", "model", "status", "by", "from", "to", "sort"];
  function setNav(id) {
    ["navHome", "navDomaines", "navDashboard", "navSearch"].forEach(function (n) {
      if (n === id) { $(n).setAttribute("aria-current", "page"); } else { $(n).removeAttribute("aria-current"); }
    });
  }
  function resultItem(r) {
    var who = r.changedByName || r.changedBy;
    return "<li><a class=\"rname\" href=\"" + esc(dossierUrl(r.id)) + "\">" + esc(r.id) + "</a>"
      + (r.statusTitle ? flowBadge(r.status, r.statusTitle) : "")
      + (r.unsaved ? "<span class=\"wf wait\">Non enregistré</span>" : "")
      + "<p class=\"ev-meta\">" + esc(r.modelTitle || r.model || "Document inconnu")
      + (r.updated ? " · modifié le " + esc(frStamp(r.updated)) + (who ? " par " + esc(who) : "") : "") + "</p></li>";
  }
  function resultList(rows, empty) {
    return rows.length ? "<ul class=\"rlist\">" + rows.map(resultItem).join("") + "</ul>"
      : "<ul class=\"rlist\"><li class=\"empty-line\">" + esc(empty) + "</li></ul>";
  }
  // Tableau de bord et accueil : une couleur par statut, une icône par carte.
  var STATUS_TONES = { brouillon: "draft", soumis: "sent", "en-correction": "bad", valide: "ok", rejete: "bad", archive: "arch" };
  var DASH_ICONS = {
    validate: "M9 12l2 2 4-4M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z",
    rejected: "M12 8v5M12 16.5v.5M10.3 3.9L2.6 17.3A2 2 0 0 0 4.3 20h15.4a2 2 0 0 0 1.7-2.7L13.7 3.9a2 2 0 0 0-3.4 0z",
    recent: "M12 7v5l3 2M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z",
    models: "M4 20V10M10 20V4M16 20v-7M22 20H2",
    activity: "M3 12h4l3-8 4 16 3-8h4"
  };
  function dashIcon(name) {
    return "<span class=\"hic\" aria-hidden=\"true\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"" + DASH_ICONS[name] + "\"/></svg></span>";
  }
  function pct(n, total) { return total ? Math.round(n * 1000 / total) / 10 : 0; }
  function statusTiles(byStatus, unsaved) {
    var total = byStatus.reduce(function (a, s) { return a + s.count; }, 0);
    return "<ul class=\"tiles stiles\" aria-label=\"Dossiers par statut\">" + byStatus.map(function (s) {
      return "<li><a class=\"tile tone-" + (STATUS_TONES[s.status] || "draft") + "\" href=\"/recherche?status=" + encodeURIComponent(s.status) + "\"><span class=\"n\">" + s.count + "</span>"
        + "<span class=\"t\"><span class=\"tdot\" aria-hidden=\"true\"></span>" + esc(s.title) + "</span>"
        + "<span class=\"tbar\" aria-hidden=\"true\"><i data-pct=\"" + pct(s.count, total) + "\"></i></span></a></li>";
    }).join("") + (unsaved ? "<li><span class=\"tile tone-wait\"><span class=\"n\">" + unsaved + "</span><span class=\"t\"><span class=\"tdot\" aria-hidden=\"true\"></span>Non enregistré</span></span></li>" : "") + "</ul>";
  }
  function dashCard(id, title, body, icon, count) {
    return "<section class=\"card dcard\" aria-labelledby=\"" + id + "\"><header>" + (icon ? dashIcon(icon) : "") + "<h2 id=\"" + id + "\">" + title + "</h2>"
      + (count ? "<span class=\"cpill\">" + count + "</span>" : "") + "</header>" + body + "</section>";
  }
  function loadDashboard() {
    hideViews();
    setNav("navDashboard");
    $("dashboardView").hidden = false;
    document.title = "Tableau de bord — AXΨL";
    $("dashboardView").innerHTML = "<div class=\"head\"><div class=\"grow head-title\"><h1>Tableau de bord</h1><p class=\"sub\" id=\"dashSub\">Chargement…</p></div></div><div id=\"dashBody\"></div>";
    get("/api/dashboard").then(function (d) {
      if (d.offline) { return; }
      if (d.error) { $("dashSub").textContent = d.error; return; }
      $("dashSub").textContent = d.total ? plural(d.total, "dossier", "dossiers") + " que vous pouvez consulter." : "Aucun dossier pour l’instant.";
      var main = [], side = [];
      if (d.canValidate) { main.push(dashCard("dashValidate", "À valider", resultList(d.toValidate, "Aucun dossier n’attend de validation."), "validate", d.toValidate.length)); }
      main.push(dashCard("dashRejected", "Vos dossiers à reprendre", resultList(d.rejected, "Aucun dossier rejeté ni à corriger."), "rejected", d.rejected.length));
      main.push(dashCard("dashRecent", "Modifiés récemment", resultList(d.recent, "Aucun dossier."), "recent"));
      var most = d.byModel.reduce(function (a, m) { return Math.max(a, m.count); }, 0);
      side.push(dashCard("dashModels", "Par document", d.byModel.length ? "<ul class=\"rlist mbars\">" + d.byModel.map(function (m) {
        return "<li><a class=\"rname\" href=\"/recherche?model=" + encodeURIComponent(m.model) + "\">" + esc(m.title) + "</a><span class=\"muted\">" + plural(m.count, "dossier", "dossiers") + "</span>"
          + "<span class=\"mbar\" aria-hidden=\"true\"><i data-pct=\"" + pct(m.count, most) + "\"></i></span></li>";
      }).join("") + "</ul>" : "<ul class=\"rlist\"><li class=\"empty-line\">Aucun dossier.</li></ul>", "models"));
      if (d.activity && d.activity.length) {
        side.push(dashCard("dashActivity", "Activité récente", "<ol class=\"jlist\">" + d.activity.map(function (e) { return journalItem(e, true); }).join("") + "</ol>"
          + "<p class=\"sub dash-more\"><a href=\"/journal\">Tout le journal</a></p>", "activity"));
      }
      $("dashBody").innerHTML = statusTiles(d.byStatus, d.unsaved) + "<div class=\"dash\"><div class=\"dash-col\">" + main.join("") + "</div><div class=\"dash-col\">" + side.join("") + "</div></div>";
    });
  }
  var searchOptions = null;
  function loadSearch() {
    hideViews();
    setNav("navSearch");
    $("searchView").hidden = false;
    document.title = "Recherche — AXΨL";
    var params = new URLSearchParams(location.search), f = {};
    SEARCH_FIELDS.forEach(function (k) { f[k] = params.get(k) || ""; });
    var opts = searchOptions ? Promise.resolve(searchOptions) : get("/api/dashboard").then(function (d) {
      if (d.offline || d.error) { return { byStatus: [], byModel: [] }; }
      searchOptions = d;
      return d;
    });
    opts.then(function (o) {
      var sel = function (id, label, list, value) {
        return "<div class=\"ed-fld\"><label for=\"" + id + "\">" + label + "</label><select class=\"in\" id=\"" + id + "\">" + list.map(function (k) {
          return "<option value=\"" + esc(k[0]) + "\"" + (k[0] === value ? " selected" : "") + ">" + esc(k[1]) + "</option>"; }).join("") + "</select></div>";
      };
      var input = function (id, label, type, value, extra) {
        return "<div class=\"ed-fld\"><label for=\"" + id + "\">" + label + "</label><input class=\"in\" id=\"" + id + "\" type=\"" + type + "\" value=\"" + esc(value) + "\"" + (extra || "") + "></div>";
      };
      var models = [["", "Tous"]].concat(o.byModel.map(function (m) { return [m.model, m.title]; }));
      if (f.model && !o.byModel.some(function (m) { return m.model === f.model; })) { models.push([f.model, f.model]); }
      $("searchView").innerHTML = "<div class=\"head\"><div class=\"grow head-title\"><h1>Recherche</h1><p class=\"sub\">Dans le nom des dossiers, leur document et la valeur de leurs champs.</p></div></div>"
        + "<form class=\"card jfilter\" id=\"searchForm\" role=\"search\" aria-label=\"Rechercher des dossiers\" novalidate>"
        + input("sq", "Rechercher", "search", f.q, " autocomplete=\"off\"")
        + sel("sModel", "Document", models, f.model)
        + sel("sStatus", "Statut", [["", "Tous"]].concat(o.byStatus.map(function (s) { return [s.status, s.title]; })), f.status)
        + input("sBy", "Créé ou modifié par (identifiant)", "text", f.by, " autocomplete=\"off\" spellcheck=\"false\"")
        + input("sFrom", "Modifié à partir du", "date", f.from) + input("sTo", "Modifié jusqu’au", "date", f.to)
        + sel("sSort", "Trier par", [["", "Dernière modification"], ["id", "Nom du dossier"], ["model", "Document"], ["status", "Statut"]], f.sort)
        + "<div class=\"jf-actions\"><button type=\"button\" class=\"ghost\" id=\"sClear\">Effacer</button><button type=\"submit\" class=\"primary\">Rechercher</button></div></form>"
        + "<div class=\"sresults-head\"><p class=\"sub\" id=\"searchCount\" role=\"status\"></p><a class=\"ghost linkbtn\" id=\"exportCsv\" href=\"/api/export.csv\" download>Exporter en CSV</a></div>"
        + "<section class=\"card\" aria-labelledby=\"searchListTitle\"><header><h2 id=\"searchListTitle\">Dossiers trouvés</h2></header><div id=\"searchList\"></div></section>";
      fetchSearch(f);
    });
  }
  var searchSeq = 0;
  function fetchSearch(f) {
    var seq = ++searchSeq;
    var q = new URLSearchParams();
    SEARCH_FIELDS.forEach(function (k) { if (f[k]) { q.set(k, f[k]); } });
    var qs = q.toString() ? "?" + q.toString() : "";
    history.replaceState(null, "", "/recherche" + qs);
    renderedKey = location.pathname + location.search;
    $("exportCsv").href = "/api/export.csv" + qs;
    $("exportCsv").title = f.model ? "Une colonne par champ du document choisi" : "Choisissez un document pour avoir aussi ses champs";
    $("searchCount").textContent = "Recherche…";
    get("/api/search" + qs).then(function (r) {
      // Une réponse plus ancienne que la dernière recherche est ignorée.
      if (r.offline || seq !== searchSeq) { return; }
      if (r.error) { $("searchCount").textContent = r.error; $("searchList").innerHTML = ""; return; }
      $("searchCount").textContent = r.total ? plural(r.total, "dossier trouvé", "dossiers trouvés") + (r.total > r.dossiers.length ? " (les " + r.dossiers.length + " premiers affichés)" : "") : "Aucun dossier ne correspond.";
      $("searchList").innerHTML = resultList(r.dossiers, "Aucun dossier ne correspond. Essayez moins de filtres.");
    });
  }
  $("searchView").addEventListener("submit", function (e) {
    e.preventDefault();
    fetchSearch({ q: $("sq").value.trim(), model: $("sModel").value, status: $("sStatus").value, by: $("sBy").value.trim().toLowerCase(),
      from: $("sFrom").value, to: $("sTo").value, sort: $("sSort").value });
  });
  // Les listes et les dates filtrent dès qu'on les change ; le texte, dès
  // qu'on s'arrête de taper.
  var searchTyping = 0;
  function searchNow() { var form = $("searchForm"); if (form) { form.requestSubmit(); } }
  $("searchView").addEventListener("change", function (e) {
    if (e.target.matches("select,input[type=date]")) { searchNow(); }
  });
  $("searchView").addEventListener("input", function (e) {
    if (!e.target.matches("#sq,#sBy")) { return; }
    clearTimeout(searchTyping);
    searchTyping = setTimeout(searchNow, 250);
  });
  $("searchView").addEventListener("click", function (e) {
    if (e.target.id !== "sClear") { return; }
    history.replaceState(null, "", "/recherche");
    loadSearch();
  });

  /* M14 — paramètres de l'organisation, sauvegarde et restauration, état
     du serveur (administrateur). */
  function octets(n) {
    if (n < 1024) { return n + " o"; }
    if (n < 1024 * 1024) { return (n / 1024).toLocaleString("fr-FR", { maximumFractionDigits: 1 }) + " Ko"; }
    return (n / 1024 / 1024).toLocaleString("fr-FR", { maximumFractionDigits: 1 }) + " Mo";
  }
  function loadSettings() {
    hideViews();
    setNav(null);
    $("settingsView").hidden = false;
    document.title = "Paramètres — AXΨL";
    get("/api/settings").then(function (p) {
      if (p.offline) { return; }
      var v = $("settingsView");
      if (p.error) { v.innerHTML = "<div class=\"empty\"><h1>Paramètres</h1><p>" + esc(p.error) + "</p></div>"; return; }
      var input = function (id, label, value, max) {
        return "<div class=\"ed-fld\"><label for=\"" + id + "\">" + label + "</label><input class=\"in\" id=\"" + id + "\" name=\"" + id + "\" value=\"" + esc(value) + "\" maxlength=\"" + max + "\" autocomplete=\"off\"></div>";
      };
      v.innerHTML = "<div class=\"crumb\"><a href=\"/espace\">Mon espace</a> <span aria-hidden=\"true\">/</span> <span>Paramètres</span></div>"
        + "<div class=\"head\"><div class=\"grow head-title\"><h1>Paramètres</h1><p class=\"sub\">L’organisation, la sauvegarde des données et l’état du serveur.</p></div></div>"
        + "<div class=\"settings\">"
        + "<form class=\"card set-card\" id=\"settingsForm\" aria-labelledby=\"setOrgTitle\" novalidate><header><h2 id=\"setOrgTitle\">Organisation</h2></header><div class=\"set-body\">"
        + input("setOrganisation", "Nom de l’organisation", p.organisation, 120)
        + "<div class=\"ed-fld\"><label for=\"setAddress\">Adresse</label><textarea class=\"in\" id=\"setAddress\" maxlength=\"300\">" + esc(p.address) + "</textarea></div>"
        + input("setCountry", "Pays", p.country, 60)
        + input("setPhone", "Téléphone", p.phone, 40)
        + input("setEmail", "Courriel", p.email, 120)
        + "<div class=\"ed-fld\"><label for=\"setLanguage\">Langue</label><select class=\"in\" id=\"setLanguage\" aria-describedby=\"setLanguageHint\">" + p.languages.map(function (l) {
          return "<option value=\"" + esc(l.id) + "\"" + (l.id === p.language ? " selected" : "") + ">" + esc(l.title) + "</option>"; }).join("") + "</select>"
        + "<p class=\"hint\" id=\"setLanguageHint\">La langue des documents de l’organisation. Chacun choisit la langue de son interface (FR/EN en haut de la page).</p></div>"
        + "<div class=\"ed-fld\"><label for=\"setLogo\">Logo</label><div class=\"set-logo\"><img id=\"setLogoPreview\" alt=\"Logo actuel\"" + (p.logo ? " src=\"" + esc(p.logo) + "\"" : " hidden") + ">"
        + "<input class=\"in\" id=\"setLogo\" type=\"file\" accept=\"image/png,image/jpeg,image/webp,image/svg+xml\" aria-describedby=\"setLogoHint\">"
        + "<button type=\"button\" class=\"ghost\" id=\"setLogoRemove\"" + (p.logo ? "" : " hidden") + ">Retirer le logo</button></div>"
        + "<p class=\"hint\" id=\"setLogoHint\">Affiché en haut de chaque page, à côté du nom (PNG, JPEG, WebP ou SVG, 500 Ko au plus).</p></div>"
        + "<div class=\"ed-fld\"><label for=\"setCurrency\">Devise par défaut</label><select class=\"in\" id=\"setCurrency\" aria-describedby=\"setCurrencyHint\">" + p.currencies.map(function (c) {
          return "<option value=\"" + esc(c.code) + "\"" + (c.code === p.currency ? " selected" : "") + ">" + esc(c.name + " (" + c.symbol + ")") + "</option>"; }).join("") + "</select>"
        + "<p class=\"hint\" id=\"setCurrencyHint\">Pour les nouveaux montants. Un document garde la devise choisie pour chacun de ses champs.</p></div>"
        + "<p class=\"merr\" id=\"settingsErr\" role=\"alert\"></p>"
        + "<div class=\"jf-actions\"><button type=\"submit\" class=\"primary\">Enregistrer</button></div></div></form>"
        // À droite, les cartes courtes l'une sous l'autre (l'organisation, longue, à gauche).
        + "<div class=\"set-col\"><form class=\"card set-card\" id=\"taxesForm\" aria-labelledby=\"setTaxTitle\" novalidate><header><h2 id=\"setTaxTitle\">Taux de taxe</h2></header><div class=\"set-body\">"
        + "<p class=\"hint\" id=\"taxHint\">Les calculs les citent entre accolades : <code>arrondi([Total HT] * {TVA}; 0)</code>. Changer un taux ici change le calcul de tous les documents, sans les modifier.</p>"
        + "<div id=\"taxRows\"></div>"
        + "<p><button type=\"button\" class=\"ghost\" id=\"addTax\">+ Ajouter un taux</button></p>"
        + "<p class=\"merr\" id=\"taxesErr\" role=\"alert\"></p>"
        + "<div class=\"jf-actions\"><button type=\"submit\" class=\"primary\">Enregistrer les taux</button></div></div></form>"
        + "<section class=\"card set-card\" aria-labelledby=\"setBackupTitle\"><header><h2 id=\"setBackupTitle\">Sauvegarde</h2></header><div class=\"set-body\">"
        + "<p class=\"hint\">Un seul fichier avec tous les dossiers (et leurs statuts), les documents décrits sur le web (avec leurs versions, en-têtes et domaines) et ces paramètres. Les comptes et le journal n’y sont pas.</p>"
        + "<p><a class=\"primary linkbtn\" id=\"backupLink\" href=\"/api/backup\" download>Télécharger une sauvegarde</a></p>"
        + "<h3 class=\"set-h3\">Restaurer</h3>"
        + "<p class=\"hint\">Remplace les dossiers, les documents et les paramètres actuels par ceux de la sauvegarde. L’état actuel est d’abord gardé sur le serveur.</p>"
        + "<div class=\"ed-fld\"><label for=\"restoreFile\">Fichier de sauvegarde (.json)</label><input class=\"in\" id=\"restoreFile\" type=\"file\" accept=\".json,application/json\"></div>"
        + "<p class=\"merr\" id=\"restoreErr\" role=\"alert\"></p>"
        + "<div class=\"jf-actions\"><button type=\"button\" class=\"danger\" id=\"restoreBtn\">Restaurer…</button></div></div></section>"
        + "<section class=\"card set-card\" aria-labelledby=\"setStatusTitle\"><header><h2 id=\"setStatusTitle\">État du serveur</h2></header><div class=\"set-body\" id=\"statusBody\"><p class=\"sub\">Chargement…</p></div></section>"
        + "</div></div>";
      taxRows(p.taxes || []);
      settingsLogo = p.logo || "";
      loadStatus();
    });
  }
  var settingsLogo = "";
  $("settingsView").addEventListener("change", function (e) {
    if (e.target.id !== "setLogo" || !e.target.files[0]) { return; }
    var file = e.target.files[0];
    if (file.size > 500 * 1024) { $("settingsErr").textContent = "Le logo est trop lourd (500 Ko au plus)."; e.target.value = ""; return; }
    var reader = new FileReader();
    reader.onload = function () {
      settingsLogo = String(reader.result);
      $("setLogoPreview").src = settingsLogo;
      $("setLogoPreview").hidden = false;
      $("setLogoRemove").hidden = false;
    };
    reader.readAsDataURL(file);
  });
  // M08 : les taux nommés, une ligne chacun (nom, pourcentage).
  function taxRows(taxes) {
    $("taxRows").innerHTML = taxes.length ? taxes.map(function (t, i) {
      return "<div class=\"tax-row\" data-tax=\"" + i + "\"><div class=\"ed-fld\"><label for=\"taxName-" + i + "\">Nom</label><input class=\"in\" id=\"taxName-" + i + "\" maxlength=\"30\" autocomplete=\"off\" value=\"" + esc(t.name) + "\"></div>"
        + "<div class=\"ed-fld\"><label for=\"taxRate-" + i + "\">Taux (%)</label><input class=\"in\" id=\"taxRate-" + i + "\" inputmode=\"decimal\" autocomplete=\"off\" value=\"" + esc(t.rate == null ? "" : String(t.rate).replace(".", ",")) + "\"></div>"
        + "<button type=\"button\" class=\"ghost\" data-droptax=\"" + i + "\" aria-label=\"Retirer le taux " + esc(t.name || String(i + 1)) + "\">Retirer</button></div>";
    }).join("") : "<p class=\"sub\">Aucun taux : un calcul qui cite {TVA} reste vide.</p>";
  }
  function taxValues() {
    return Array.prototype.map.call(document.querySelectorAll("#taxRows .tax-row"), function (row) {
      var i = row.getAttribute("data-tax");
      return { name: $("taxName-" + i).value.trim(), rate: $("taxRate-" + i).value.trim() };
    });
  }
  function loadStatus() {
    get("/api/status").then(function (s) {
      if (s.offline || !$("statusBody")) { return; }
      if (s.error) { $("statusBody").innerHTML = "<p>" + esc(s.error) + "</p>"; return; }
      var row = function (k, val) { return "<div><dt>" + k + "</dt><dd>" + val + "</dd></div>"; };
      $("statusBody").innerHTML = "<dl class=\"status-dl\">"
        + row("Démarré le", esc(s.startedAt ? frStamp(s.startedAt) : "—"))
        + row("Version de Pharo", esc(s.pharo))
        + row("Dossiers enregistrés", String(s.dossiers) + (s.unsaved ? " (+ " + s.unsaved + " non enregistré" + (s.unsaved > 1 ? "s" : "") + ")" : ""))
        + row("Documents", String(s.documents))
        + row("Comptes", String(s.accounts))
        + row("Événements au journal", String(s.journal))
        + row("Dernière sauvegarde", esc(s.lastBackup ? frStamp(s.lastBackup) : "aucune"))
        // Le dossier sur le disque, sur sa propre ligne sous l'espace et sa taille.
        + s.storage.map(function (d) {
          return "<div><dt>Espace : " + esc(d.title) + "</dt><dd>" + esc(octets(d.bytes)) + "</dd><dd class=\"status-path\">" + esc(d.path) + "</dd></div>";
        }).join("")
        + "</dl>";
    });
  }
  $("settingsView").addEventListener("submit", function (e) {
    if (e.target.id === "taxesForm") {
      e.preventDefault();
      $("taxesErr").textContent = "";
      post("/api/settings", { taxes: taxValues() }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { $("taxesErr").textContent = r.error; return; }
        taxRows(r.taxes || []);
        toast("Taux enregistrés.");
      });
      return;
    }
    if (e.target.id !== "settingsForm") { return; }
    e.preventDefault();
    $("settingsErr").textContent = "";
    post("/api/settings", { organisation: $("setOrganisation").value, address: $("setAddress").value, country: $("setCountry").value, currency: $("setCurrency").value,
      phone: $("setPhone").value, email: $("setEmail").value, language: $("setLanguage").value, logo: settingsLogo })
      .then(function (r) {
        if (r.offline) { return; }
        if (r.error) { $("settingsErr").textContent = r.error; return; }
        showOrganisation(r.organisation, r.logo);
        toast("Paramètres enregistrés.");
      });
  });
  $("settingsView").addEventListener("click", function (e) {
    if (e.target.id === "backupLink") { setTimeout(loadStatus, 1500); return; }
    if (e.target.id === "setLogoRemove") {
      settingsLogo = "";
      $("setLogoPreview").hidden = true;
      $("setLogoPreview").removeAttribute("src");
      e.target.hidden = true;
      $("setLogo").value = "";
      return;
    }
    if (e.target.id === "addTax") {
      var list = taxValues();
      list.push({ name: "", rate: "" });
      taxRows(list);
      $("taxName-" + (list.length - 1)).focus();
      return;
    }
    if (e.target.hasAttribute("data-droptax")) {
      var keep = taxValues();
      keep.splice(Number(e.target.getAttribute("data-droptax")), 1);
      taxRows(keep);
      $("addTax").focus();
      return;
    }
    if (e.target.id !== "restoreBtn") { return; }
    var file = $("restoreFile").files[0], err = $("restoreErr");
    err.textContent = "";
    if (!file) { err.textContent = "Choisissez d’abord un fichier de sauvegarde."; $("restoreFile").focus(); return; }
    file.text().then(function (text) {
      var data;
      try { data = JSON.parse(text); } catch { data = null; }
      if (!data || data.format !== "axpl-sauvegarde") { err.textContent = "Ce fichier n’est pas une sauvegarde AXΨL."; return; }
      var n = Object.keys(data.files || {}).length;
      ask({ title: "Restaurer cette sauvegarde ?", danger: true, submit: "Restaurer",
        text: "Sauvegarde du " + frStamp(data.createdAt) + (data.organisation ? " (" + data.organisation + ")" : "") + ", " + plural(n, "fichier", "fichiers")
          + ". Les dossiers, documents et paramètres actuels seront remplacés ; l’état actuel est gardé sur le serveur." })
        .then(function (ok) {
          if (!ok) { return; }
          post("/api/backup/restore", data).then(function (r) {
            if (r.offline) { return; }
            if (r.error) { err.textContent = r.error; return; }
            try { sessionStorage.setItem("axpl-toast", "Sauvegarde restaurée : " + plural(r.restored, "fichier", "fichiers") + ". L’état d’avant est gardé (" + r.kept + ")."); } catch { /* stockage indisponible */ }
            location.reload();
          });
        });
    });
  });
  function showOrganisation(name, logo) {
    $("orgName").textContent = name || "";
    $("orgName").hidden = !name;
    if (logo !== undefined) {
      $("orgLogo").innerHTML = logo ? "<img class=\"org-logo\" src=\"" + esc(logo) + "\" alt=\"" + (name ? "" : "Logo de l’organisation") + "\">" : "";
      $("orgLogo").hidden = !logo;
    }
  }

  /* M01 : les organisations (espaces de travail), pour les administrateurs
     de la plateforme. Chacune a ses données à elle : le serveur ne sert à
     un compte que celles de son organisation. */
  function loadOrganisations() {
    hideViews();
    setNav(null);
    $("organisationsView").hidden = false;
    document.title = "Organisations — AXΨL";
    get("/api/organisations").then(function (r) {
      if (r.offline) { return; }
      var v = $("organisationsView");
      var head = "<div class=\"crumb\"><a href=\"/espace\">Mon espace</a> <span aria-hidden=\"true\">/</span> <span>Organisations</span></div>"
        + "<div class=\"head\"><div class=\"grow head-title\"><h1>Organisations</h1><p class=\"sub\">"
        + (r.error ? "" : plural(r.organisations.length, "organisation", "organisations") + ". Chacune a ses propres dossiers, documents, paramètres, comptes et journal.") + "</p></div>"
        + (r.error ? "" : "<div class=\"head-actions\"><button type=\"button\" class=\"primary\" id=\"newOrganisation\">Nouvelle organisation</button></div>") + "</div>";
      if (r.error) { v.innerHTML = head + "<div class=\"empty\"><p>" + esc(r.error) + "</p></div>"; return; }
      orgsData = r;
      v.innerHTML = head + "<ul class=\"org-list\">" + r.organisations.map(function (o) {
        var admins = o.admins.length ? o.admins.map(function (a) { return esc(a.name || a.login) + " (" + esc(a.login) + ")"; }).join(", ") : "aucun";
        return "<li class=\"card org-card" + (o.state === "suspendu" ? " suspended" : "") + "\" data-org=\"" + esc(o.id) + "\"><div class=\"org-main\">"
          + "<h2 class=\"org-title\">" + esc(o.name) + (o.platform ? " <span class=\"badge\">Plateforme</span>" : "") + " <span class=\"badge" + (o.state === "suspendu" ? " warn" : "") + "\">" + esc(o.stateTitle) + "</span></h2>"
          + "<p class=\"sub\">" + plural(o.users, "compte", "comptes") + " · " + plural(o.dossiers, "dossier", "dossiers") + (o.created ? " · créée le " + esc(frStamp(o.created)) : "") + "</p>"
          + "<p class=\"org-admins\">Administrateurs : " + admins + "</p></div>"
          + "<div class=\"org-actions\"><button type=\"button\" class=\"ghost\" data-orgrename=\"" + esc(o.id) + "\">Renommer</button>"
          + "<button type=\"button\" class=\"ghost\" data-orgadmin=\"" + esc(o.id) + "\">Ajouter un administrateur</button>"
          + (o.platform ? "" : "<button type=\"button\" class=\"" + (o.state === "suspendu" ? "primary" : "danger") + "\" data-orgstate=\"" + esc(o.id) + "\">" + (o.state === "suspendu" ? "Réactiver" : "Suspendre") + "</button>")
          + "</div></li>";
      }).join("") + "</ul>";
    });
  }
  var orgsData = null;
  function orgById(id) { return orgsData.organisations.filter(function (o) { return o.id === id; })[0]; }
  function showPassword(title, r) {
    var text = r.temporaryPassword ? "Mot de passe temporaire de « " + r.user.login + " », à lui transmettre (il ne sera plus affiché) : " + r.temporaryPassword + ". Il le changera à sa première connexion."
      : "Le compte « " + r.user.login + " » changera son mot de passe à sa première connexion.";
    return ask({ title: title, text: text, submit: "J’ai noté" });
  }
  $("organisationsView").addEventListener("click", function (e) {
    var t = e.target;
    if (t.id === "newOrganisation") {
      ask({ title: "Nouvelle organisation", submit: "Créer", fields: [
        { name: "name", label: "Nom de l’organisation", required: true },
        { name: "currency", label: "Devise", kind: "select", value: "MGA", options: orgsData.currencies.map(function (c) { return [c.code, c.name + " (" + c.symbol + ")"]; }) },
        { name: "language", label: "Langue", kind: "select", value: "fr", options: orgsData.languages.map(function (l) { return [l.id, l.title]; }) },
        { name: "login", label: "Identifiant du premier administrateur", required: true },
        { name: "adminName", label: "Son nom", required: true },
        { name: "password", label: "Mot de passe (facultatif)", hint: "Vide : un mot de passe temporaire est tiré au hasard. Dans les deux cas, il le change à sa première connexion." }] })
        .then(function (v) {
          if (!v) { return; }
          post("/api/organisations", { name: v.name, currency: v.currency, language: v.language,
            admin: { login: v.login, name: v.adminName, password: v.password } }).then(function (r) {
            if (r.offline) { return; }
            if (r.error) { toast(r.error); return; }
            showPassword("Organisation créée", r).then(loadOrganisations);
          });
        });
    } else if (t.hasAttribute("data-orgrename")) {
      var o = orgById(t.getAttribute("data-orgrename"));
      ask({ title: "Renommer « " + o.name + " »", submit: "Renommer", fields: [{ name: "name", label: "Nom de l’organisation", value: o.name, required: true }] })
        .then(function (v) {
          if (!v) { return; }
          post("/api/organisations/" + encodeURIComponent(o.id), { name: v.name }).then(function (r) {
            if (r.offline) { return; }
            if (r.error) { toast(r.error); return; }
            toast("Organisation renommée.");
            loadOrganisations();
          });
        });
    } else if (t.hasAttribute("data-orgadmin")) {
      var oa = orgById(t.getAttribute("data-orgadmin"));
      ask({ title: "Administrateur de « " + oa.name + " »", submit: "Créer le compte", fields: [
        { name: "login", label: "Identifiant", required: true },
        { name: "name", label: "Nom", required: true },
        { name: "password", label: "Mot de passe (facultatif)", hint: "Vide : un mot de passe temporaire est tiré au hasard." }] })
        .then(function (v) {
          if (!v) { return; }
          post("/api/organisations/" + encodeURIComponent(oa.id) + "/admins", v).then(function (r) {
            if (r.offline) { return; }
            if (r.error) { toast(r.error); return; }
            showPassword("Administrateur ajouté", r).then(loadOrganisations);
          });
        });
    } else if (t.hasAttribute("data-orgstate")) {
      var os = orgById(t.getAttribute("data-orgstate"));
      var suspend = os.state !== "suspendu";
      ask({ title: (suspend ? "Suspendre" : "Réactiver") + " « " + os.name + " » ?", danger: suspend, submit: suspend ? "Suspendre" : "Réactiver",
        text: suspend ? "Ses comptes sont déconnectés et ne peuvent plus se connecter. Ses données restent intactes." : "Ses comptes peuvent de nouveau se connecter." })
        .then(function (ok) {
          if (!ok) { return; }
          post("/api/organisations/" + encodeURIComponent(os.id), { state: suspend ? "suspendu" : "actif" }).then(function (r) {
            if (r.offline) { return; }
            if (r.error) { toast(r.error); return; }
            toast(suspend ? "Organisation suspendue." : "Organisation réactivée.");
            loadOrganisations();
          });
        });
    }
  });

  function route() {
  if (lhModel) {
    $("letterheadView").hidden = false;
    $("lhBar").hidden = false;
    lhUsed = true;
    loadLetterhead();
  } else if (editorView) {
    $("editorView").hidden = false;
    $("editorBar").hidden = false;
    edUsed = true;
    loadEditor();
  } else if (a4View) {
    $("a4View").hidden = false;
    readA4Options();
    loadA4();
  } else if (dossierId) {
    $("formView").hidden = false;
    $("bar").hidden = false;
    $("crumbName").textContent = dossierId;
    var params = new URLSearchParams(location.search);
    state.level = params.get("level") || "simple";
    state.display = DISPLAYS[params.get("affichage")] ? params.get("affichage") : null;
    load();
  } else {
    $("homeView").hidden = false;
    $("domainArchived").hidden = true;
    if (sectorId) {
      loadSector();
    } else if (domainId) {
      $("homeCrumb").hidden = false;
      loadDomain();
    } else {
      $("navDomaines").setAttribute("aria-current", "page");
      document.title = "Domaines métier — AXΨL";
      loadDomains();
    }
  }
  }

  /* Portail d'accueil : des blocs prédéfinis, réglés par l'administrateur
     (/accueil/modifier), montrés à chacun selon son rôle et ses droits. */
  var MONTHS = ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."];
  function pMeta(item) {
    var parts = [];
    if (item.author) { parts.push(esc(item.author)); }
    if (item.date) { parts.push(esc(frDate(item.date))); }
    return parts.length ? "<p class=\"ev-meta\">" + parts.join(" · ") + "</p>" : "";
  }
  function pRows(rows, empty) {
    return rows && rows.length ? "<ul class=\"rlist\">" + rows.map(function (r) {
      return "<li><a class=\"rname\" href=\"" + esc(dossierUrl(r.id)) + "\">" + esc(r.id) + "</a>"
        + (r.statusTitle ? flowBadge(r.status, r.statusTitle) : "")
        + "<p class=\"ev-meta\">" + esc(r.modelTitle || "") + (r.updated ? " · modifié le " + esc(frStamp(r.updated)) : "") + "</p></li>";
    }).join("") + "</ul>" : "<p class=\"pempty\">" + esc(empty) + "</p>";
  }
  function portalBlock(b, k) {
    var id = "pb-" + k, head = "<header><h2 id=\"" + id + "\">" + esc(b.title) + "</h2></header>";
    var open = function (cls, inner) { return "<section class=\"card pblock " + cls + "\" aria-labelledby=\"" + id + "\" data-block=\"" + esc(b.type) + "\">" + inner + "</section>"; };
    if (b.type === "welcome") {
      return open("pwelcome wide", "<span class=\"pbeam\" aria-hidden=\"true\"></span><div class=\"pbody\"><p class=\"plabel\" id=\"" + id + "\">" + esc(b.title) + "</p>"
        + (b.heading ? "<p class=\"pheading\">" + esc(b.heading) + "</p>" : "") + (b.text ? "<p class=\"ptext\">" + esc(b.text) + "</p>" : "") + "</div>");
    }
    if (b.type === "announcements") {
      if (!b.items.length) { return ""; }
      return open("pannounces wide", head + "<ul class=\"plist\">" + b.items.map(function (a) {
        return "<li class=\"pannounce" + (a.level === "important" ? " important" : "") + "\">"
          + (a.level === "important" ? "<span class=\"wf wait\">Important</span> " : "") + "<strong>" + esc(a.title) + "</strong>"
          + (a.text ? "<p class=\"ptext\">" + esc(a.text) + "</p>" : "") + pMeta(a) + "</li>";
      }).join("") + "</ul>");
    }
    if (b.type === "news") {
      return open("pnews", head + (b.items.length ? "<ul class=\"plist\">" + b.items.map(function (n) {
        return "<li><h3>" + esc(n.title) + "</h3>" + (n.text ? "<p class=\"ptext\">" + esc(n.text) + "</p>" : "") + pMeta(n) + "</li>";
      }).join("") + "</ul>" : "<p class=\"pempty\">Aucune actualité pour l’instant.</p>"));
    }
    if (b.type === "quick") {
      return open("pquick wide", head + (b.items.length ? "<ul class=\"tiles pquick-list\">" + b.items.map(function (q) {
        return "<li><a class=\"tile qtile\" href=\"" + esc(q.url) + "\" data-quick=\"" + esc(q.id) + "\"><span class=\"qic\" aria-hidden=\"true\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"" + (QUICK_ICONS[q.id] || QUICK_ICONS.domains) + "\"/></svg></span>"
          + "<span class=\"qtx\"><span class=\"qt\">" + esc(q.title) + "</span><span class=\"t\">" + esc(q.text) + "</span></span><span class=\"qgo\" aria-hidden=\"true\">→</span></a></li>";
      }).join("") + "</ul>" : "<p class=\"pempty\">Aucun raccourci.</p>"));
    }
    if (b.type === "events") {
      return open("pevents", head + (b.items.length ? "<ul class=\"plist\">" + b.items.map(function (e) {
        var d = (e.day || "").split("-");
        return "<li class=\"pevent\"><span class=\"pday\" aria-hidden=\"true\"><span class=\"n\">" + esc(String(Number(d[2]))) + "</span>" + esc(MONTHS[Number(d[1]) - 1] || "") + "</span>"
          + "<div><h3>" + esc(e.title) + "</h3><p class=\"ev-meta\">" + esc(frDate(e.day)) + (e.time ? ", " + esc(e.time) : "") + (e.place ? " · " + esc(e.place) : "") + "</p>"
          + (e.text ? "<p class=\"ptext\">" + esc(e.text) + "</p>" : "") + "</div></li>";
      }).join("") + "</ul>" : "<p class=\"pempty\">Aucun événement à venir.</p>"));
    }
    if (b.type === "tasks") {
      var none = !(b.toValidate || []).length && !(b.rejected || []).length;
      return open("ptasks", head + (none ? "<p class=\"pempty\">Rien à faire pour l’instant.</p>"
        : ((b.toValidate || []).length ? "<h3 class=\"psub\">À valider</h3>" + pRows(b.toValidate, "") : "")
        + ((b.rejected || []).length ? "<h3 class=\"psub\">À corriger</h3>" + pRows(b.rejected, "") : "")));
    }
    if (b.type === "statistics") {
      var all = (b.byStatus || []).reduce(function (a, s) { return a + s.count; }, 0);
      return open("pstats", head + "<div class=\"pbody\"><p class=\"pbig\"><span class=\"n\">" + (b.total || 0) + "</span> " + ((b.total || 0) > 1 ? "dossiers au total" : "dossier au total") + "</p><ul class=\"srows\">"
        + (b.byStatus || []).map(function (s) {
          return "<li><a class=\"tone-" + (STATUS_TONES[s.status] || "draft") + "\" href=\"/recherche?status=" + encodeURIComponent(s.status) + "\"><span class=\"tdot\" aria-hidden=\"true\"></span>"
            + "<span class=\"st\">" + esc(s.title) + "</span><span class=\"mbar\" aria-hidden=\"true\"><i data-pct=\"" + pct(s.count, all) + "\"></i></span><span class=\"sn\">" + s.count + "</span></a></li>";
        }).join("") + "</ul></div>");
    }
    if (b.type === "documents") {
      return open("pdocs", head + "<h3 class=\"psub\">Modifiés récemment</h3>" + pRows(b.recent, "Aucun dossier.")
        + ((b.links || []).length ? "<h3 class=\"psub\">Liens utiles</h3><ul class=\"rlist\">" + b.links.map(function (l) {
          var external = /^https?:/.test(l.url);
          return "<li><a class=\"rname\" href=\"" + esc(l.url) + "\"" + (external ? " rel=\"noopener\" target=\"_blank\"" : "") + ">" + esc(l.title) + (external ? " <span class=\"sr-only\">(nouvel onglet)</span>" : "") + "</a></li>";
        }).join("") + "</ul>" : ""));
    }
    return "";
  }
  var QUICK_ICONS = {
    create: "M12 5v14M5 12h14",
    dossiers: "M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z",
    tasks: "M9 11l3 3 8-8M20 12v6a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h9",
    search: "M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM21 21l-4.3-4.3",
    domains: "M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z",
    studio: "M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z",
    users: "M16 19v-1a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v1M9 10a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM22 19v-1a4 4 0 0 0-3-3.9M16 4.1a3 3 0 0 1 0 5.8",
    settings: "M4 6h10M18 6h2M4 12h4M12 12h8M4 18h12M20 18h0M14 4v4M8 10v4M16 16v4"
  };
  // Les blocs larges prennent toute la ligne ; les autres se rangent en colonnes, sans trous.
  function portalHtml(d) {
    var out = "", run = [];
    var flush = function () { if (run.length) { out += "<div class=\"pcols\">" + run.join("") + "</div>"; run = []; } };
    d.blocks.forEach(function (b, k) {
      var html = portalBlock(b, k);
      if (!html) { return; }
      if (/^<section class="card pblock [^"]*\bwide\b/.test(html)) { flush(); out += html; } else { run.push(html); }
    });
    flush();
    return out ? "<div class=\"portal\">" + out + "</div>" : "<div class=\"empty\"><p>L’accueil n’a encore aucun bloc.</p></div>";
  }
  function loadPortal() {
    hideViews();
    setNav("navHome");
    var v = $("portalView");
    v.hidden = false;
    document.title = "Mon espace — AXΨL";
    v.innerHTML = "<div class=\"head\"><div class=\"grow head-title\"><h1 id=\"portalTitle\">Accueil</h1><p class=\"sub\" id=\"portalSub\">Chargement…</p></div></div><div id=\"portalBody\"></div>";
    get("/api/portal").then(function (d) {
      if (d.offline) { return; }
      if (d.error) { $("portalSub").textContent = d.error; return; }
      $("portalTitle").textContent = d.userName ? "Bonjour, " + d.userName : "Accueil";
      $("portalSub").textContent = "Le portail de votre organisation.";
      if (d.canEdit) {
        v.querySelector(".head").insertAdjacentHTML("beforeend", "<a class=\"ghost linkbtn\" id=\"editPortal\" href=\"/espace/modifier\">Modifier l’accueil</a>");
      }
      $("portalBody").innerHTML = portalHtml(d);
    });
  }
  // L'administration de l'accueil.
  var PE_KINDS = {
    announcements: { title: "Annonces importantes", one: "une annonce", fields: [["title", "Titre", "text"], ["level", "Niveau", "select", [["info", "Information"], ["important", "Important"]]],
      ["from", "Publiée du", "date"], ["until", "au", "date"], ["text", "Texte", "textarea"]] },
    news: { title: "Actualités", one: "une actualité", fields: [["title", "Titre", "text"], ["from", "Publiée du", "date"], ["until", "au", "date"], ["text", "Texte", "textarea"]] },
    events: { title: "Événements", one: "un événement", fields: [["title", "Titre", "text"], ["day", "Date", "date"], ["time", "Heure", "time"], ["place", "Lieu", "text"], ["text", "Description", "textarea"]] },
    links: { title: "Liens utiles (bloc « Documents »)", one: "un lien", fields: [["title", "Titre", "text"], ["url", "Adresse (/… ou https://…)", "text"]] }
  };
  var pe = null;
  function peField(kind, i, f, item) {
    var id = "pe-" + kind + "-" + i + "-" + f[0], at = " id=\"" + id + "\" data-kind=\"" + kind + "\" data-i=\"" + i + "\" data-f=\"" + f[0] + "\"", value = item[f[0]] == null ? "" : item[f[0]];
    var ctl = f[2] === "textarea" ? "<textarea class=\"in\" rows=\"2\"" + at + " maxlength=\"2000\">" + esc(value) + "</textarea>"
      : f[2] === "select" ? "<select class=\"in\"" + at + ">" + opts(f[3], value || f[3][0][0]) + "</select>"
        : "<input class=\"in\" type=\"" + f[2] + "\"" + at + (f[2] === "text" ? " maxlength=\"" + (f[0] === "url" ? 500 : 120) + "\" autocomplete=\"off\"" : "") + " value=\"" + esc(value) + "\">";
    return "<div class=\"ed-fld" + (f[2] === "textarea" ? " wide" : "") + "\"><label for=\"" + id + "\">" + esc(f[1]) + "</label>" + ctl + "</div>";
  }
  function peItems(kind) {
    var k = PE_KINDS[kind], list = pe.config[kind];
    return "<section class=\"card ed-card\" aria-labelledby=\"pe-h-" + kind + "\"><header><h2 id=\"pe-h-" + kind + "\">" + esc(k.title) + "</h2></header><div class=\"ed-body ed-wide\">"
      + list.map(function (item, i) {
        return "<fieldset class=\"pe-item\"><legend>" + esc(cap(k.one.replace(/^une? /, ""))) + " " + (i + 1) + "</legend><div class=\"ed-mgrid\">"
          + k.fields.map(function (f) { return peField(kind, i, f, item); }).join("") + "</div>"
          + "<button type=\"button\" class=\"ghost small\" data-pedrop=\"" + kind + "\" data-i=\"" + i + "\">Retirer</button></fieldset>";
      }).join("")
      + "<button type=\"button\" class=\"ghost small\" data-peadd=\"" + kind + "\">+ Ajouter " + esc(k.one) + "</button></div></section>";
  }
  function peBlocks() {
    var types = {};
    pe.blockTypes.forEach(function (t) { types[t.type] = t; });
    return pe.config.blocks.map(function (b, i) {
      var t = types[b.type] || { title: b.type, description: "" };
      return "<li class=\"pe-block\"><div class=\"pe-bhead\"><label class=\"check\"><input type=\"checkbox\" data-block=\"" + i + "\" data-bf=\"active\" id=\"pe-active-" + i + "\"" + (b.active ? " checked" : "") + ">" + esc(t.title) + "</label>"
        + "<span class=\"pe-bmove\"><button type=\"button\" class=\"ghost small\" data-bmove=\"-1\" data-i=\"" + i + "\"" + (i ? "" : " disabled") + " aria-label=\"Monter le bloc " + esc(t.title) + "\">↑</button>"
        + "<button type=\"button\" class=\"ghost small\" data-bmove=\"1\" data-i=\"" + i + "\"" + (i < pe.config.blocks.length - 1 ? "" : " disabled") + " aria-label=\"Descendre le bloc " + esc(t.title) + "\">↓</button></span></div>"
        + "<p class=\"hint\">" + esc(t.description) + "</p><div class=\"ed-mgrid\">"
        + "<div class=\"ed-fld\"><label for=\"pe-btitle-" + i + "\">Titre affiché</label><input class=\"in\" type=\"text\" id=\"pe-btitle-" + i + "\" data-block=\"" + i + "\" data-bf=\"title\" maxlength=\"60\" autocomplete=\"off\" value=\"" + esc(b.title) + "\"></div>"
        + "<fieldset class=\"ed-names\"><legend>Visible par <span class=\"opt\">(aucun coché : tout le monde)</span></legend><div class=\"ed-checks\">"
        + pe.roles.map(function (r) {
          return "<label class=\"check\"><input type=\"checkbox\" data-block=\"" + i + "\" data-bf=\"role\" value=\"" + esc(r.id) + "\"" + (b.roles.indexOf(r.id) >= 0 ? " checked" : "") + ">" + esc(r.title) + "</label>";
        }).join("") + "</div></fieldset></div></li>";
    }).join("");
  }
  function peRender(focusId) {
    var c = pe.config;
    $("peBody").innerHTML = "<section class=\"card ed-card\" aria-labelledby=\"pe-h-blocks\"><header><h2 id=\"pe-h-blocks\">Blocs de l’accueil</h2></header><div class=\"ed-body ed-wide\">"
      + "<p class=\"hint\">Activez, ordonnez et réservez chaque bloc à certains rôles.</p><ol class=\"pe-blocks\">" + peBlocks() + "</ol></div></section>"
      + "<section class=\"card ed-card\" aria-labelledby=\"pe-h-welcome\"><header><h2 id=\"pe-h-welcome\">Message de bienvenue</h2></header><div class=\"ed-body ed-wide\">"
      + "<div class=\"ed-fld\"><label for=\"pe-wtitle\">Titre</label><input class=\"in\" type=\"text\" id=\"pe-wtitle\" data-welcome=\"title\" maxlength=\"120\" autocomplete=\"off\" value=\"" + esc(c.welcome.title || "") + "\"></div>"
      + "<div class=\"ed-fld\"><label for=\"pe-wtext\">Texte</label><textarea class=\"in\" rows=\"3\" id=\"pe-wtext\" data-welcome=\"text\" maxlength=\"2000\">" + esc(c.welcome.text || "") + "</textarea></div></div></section>"
      + peItems("announcements") + peItems("news") + peItems("events")
      + "<section class=\"card ed-card\" aria-labelledby=\"pe-h-quick\"><header><h2 id=\"pe-h-quick\">Accès rapide</h2></header><div class=\"ed-body ed-wide\">"
      + "<fieldset class=\"ed-names\"><legend>Raccourcis proposés <span class=\"opt\">(chacun ne voit que ceux que ses droits permettent)</span></legend><div class=\"ed-checks\">"
      + pe.quickChoices.map(function (q) {
        return "<label class=\"check\"><input type=\"checkbox\" data-quick=\"" + esc(q.id) + "\"" + (c.quick.indexOf(q.id) >= 0 ? " checked" : "") + ">" + esc(q.title) + "</label>";
      }).join("") + "</div></fieldset></div></section>"
      + peItems("links");
    if (focusId && $(focusId)) { $(focusId).focus(); }
  }
  function peStatus(d) {
    $("peSub").textContent = (d.publishedAt ? "Publié le " + frDateTime(d.publishedAt) + (d.publishedBy ? " par " + d.publishedBy : "") + "." : "Jamais publié : chacun voit l’accueil par défaut.")
      + (d.unpublished ? " Des modifications ne sont pas encore publiées." : "");
  }
  function peError(text) {
    var box = $("peErrors");
    box.hidden = !text;
    box.textContent = text || "";
    if (text) { box.focus(); }
  }
  function peSave() {
    return post("/api/portal/draft", pe.config).then(function (r) {
      if (r.offline) { return false; }
      if (r.error) { peError(r.error); return false; }
      peError("");
      pe.config = r.draft;
      pe.dirty = false;
      peStatus(r);
      return true;
    });
  }
  function loadPortalEditor() {
    hideViews();
    setNav("navHome");
    var v = $("portalEditView");
    v.hidden = false;
    document.title = "Modifier l’accueil — AXΨL";
    if (!can("administration")) {
      v.innerHTML = "<div class=\"empty\"><h1>Modifier l’accueil</h1><p>Réservé à l’administrateur.</p><a class=\"ghost linkbtn\" href=\"/espace\">Retour à mon espace</a></div>";
      return;
    }
    v.innerHTML = "<div class=\"crumb\"><a href=\"/espace\">Mon espace</a> <span aria-hidden=\"true\">/</span> <span>Modifier l’accueil</span></div>"
      + "<div class=\"head\"><div class=\"grow head-title\"><h1>Modifier l’accueil</h1><p class=\"sub\" id=\"peSub\">Chargement…</p></div>"
      + "<div class=\"pe-actions\"><button type=\"button\" class=\"ghost\" id=\"peSave\">Enregistrer le brouillon</button><button type=\"button\" class=\"primary\" id=\"pePublish\">Publier</button></div></div>"
      + "<div class=\"err-summary\" id=\"peErrors\" role=\"alert\" tabindex=\"-1\" hidden></div>"
      + "<form id=\"peForm\" class=\"ed-fields\" novalidate><div id=\"peBody\" class=\"ed-fields\"></div></form>"
      + "<section class=\"card ed-card pe-preview\" aria-labelledby=\"pe-h-preview\"><header><h2 id=\"pe-h-preview\">Aperçu avant publication</h2></header><div class=\"ed-body ed-wide\">"
      + "<div class=\"pe-pvbar\"><div class=\"ed-fld\"><label for=\"pePreviewRole\">Vu par</label><select class=\"in\" id=\"pePreviewRole\"></select></div>"
      + "<button type=\"button\" class=\"ghost\" id=\"pePreviewGo\">Voir l’aperçu</button></div>"
      + "<p class=\"hint\">Les blocs de dossiers (tâches, indicateurs, récents) montrent ici vos propres dossiers.</p><div id=\"pePreview\" aria-live=\"polite\"></div></div></section>";
    get("/api/portal/draft").then(function (d) {
      if (d.offline) { return; }
      if (d.error) { $("peSub").textContent = d.error; return; }
      pe = { config: d.draft, blockTypes: d.blockTypes, roles: d.roles, quickChoices: d.quickChoices, dirty: false };
      $("pePreviewRole").innerHTML = "<option value=\"\">Tous les blocs actifs</option>" + d.roles.map(function (r) { return "<option value=\"" + esc(r.id) + "\">" + esc(r.title) + "</option>"; }).join("");
      peStatus(d);
      peRender();
    });
  }
  document.addEventListener("input", function (e) {
    if (!pe || !e.target.closest("#peForm")) { return; }
    var el = e.target;
    pe.dirty = true;
    if (el.hasAttribute("data-kind")) { pe.config[el.getAttribute("data-kind")][Number(el.getAttribute("data-i"))][el.getAttribute("data-f")] = el.value; }
    else if (el.hasAttribute("data-welcome")) { pe.config.welcome[el.getAttribute("data-welcome")] = el.value; }
    else if (el.getAttribute("data-bf") === "title") { pe.config.blocks[Number(el.getAttribute("data-block"))].title = el.value; }
  });
  document.addEventListener("change", function (e) {
    if (!pe || !e.target.closest("#peForm")) { return; }
    var el = e.target, bf = el.getAttribute("data-bf");
    pe.dirty = true;
    if (el.tagName === "SELECT" && el.hasAttribute("data-kind")) { pe.config[el.getAttribute("data-kind")][Number(el.getAttribute("data-i"))][el.getAttribute("data-f")] = el.value; }
    else if (bf === "active") { pe.config.blocks[Number(el.getAttribute("data-block"))].active = el.checked; }
    else if (bf === "role") {
      var b = pe.config.blocks[Number(el.getAttribute("data-block"))];
      b.roles = b.roles.filter(function (r) { return r !== el.value; });
      if (el.checked) { b.roles.push(el.value); }
    } else if (el.hasAttribute("data-quick")) {
      var id = el.getAttribute("data-quick");
      pe.config.quick = pe.config.quick.filter(function (q) { return q !== id; });
      if (el.checked) { pe.config.quick.push(id); }
    }
  });
  document.addEventListener("click", function (e) {
    if (!pe || !e.target.closest) { return; }
    var t = e.target;
    var add = t.closest("[data-peadd]"), drop = t.closest("[data-pedrop]"), move = t.closest("[data-bmove]");
    if (add) {
      var kind = add.getAttribute("data-peadd"), item = {};
      PE_KINDS[kind].fields.forEach(function (f) { item[f[0]] = f[2] === "select" ? f[3][0][0] : ""; });
      pe.config[kind].push(item);
      pe.dirty = true;
      peRender("pe-" + kind + "-" + (pe.config[kind].length - 1) + "-title");
    } else if (drop) {
      pe.config[drop.getAttribute("data-pedrop")].splice(Number(drop.getAttribute("data-i")), 1);
      pe.dirty = true;
      peRender("pe-h-" + drop.getAttribute("data-pedrop"));
    } else if (move && !move.disabled) {
      var i = Number(move.getAttribute("data-i")), j = i + Number(move.getAttribute("data-bmove"));
      var moved = pe.config.blocks.splice(i, 1)[0];
      pe.config.blocks.splice(j, 0, moved);
      pe.dirty = true;
      peRender();
      var again = document.querySelector("[data-bmove=\"" + move.getAttribute("data-bmove") + "\"][data-i=\"" + j + "\"]");
      (again && !again.disabled ? again : $("pe-active-" + j)).focus();
    } else if (t.id === "peSave") {
      peSave().then(function (ok) { if (ok) { toast("Brouillon enregistré : l’accueil publié ne change pas."); } });
    } else if (t.id === "pePublish") {
      peSave().then(function (ok) {
        if (!ok) { return; }
        post("/api/portal/publish", {}).then(function (r) {
          if (r.offline) { return; }
          if (r.error) { peError(r.error); return; }
          peStatus(r);
          toast("Accueil publié : chacun le voit désormais.");
        });
      });
    } else if (t.id === "pePreviewGo") {
      post("/api/portal/preview", { config: pe.config, role: $("pePreviewRole").value }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { peError(r.error); return; }
        peError("");
        $("pePreview").innerHTML = portalHtml(r);
      });
    }
  });
  /* La page publique d'AXΨL Platform : ce qu'un visiteur voit sans compte
     (/, /a-propos, /aide, /confidentialite, /contact, /demande-de-compte),
     son éditeur (/site/modifier) et les demandes reçues (/demandes).
     Le visiteur choisit la langue de l'interface (français ou anglais) ;
     le contenu écrit par l'administrateur reste tel qu'il l'a écrit. */
  var PUBLIC_PAGES = { "/a-propos": "about", "/aide": "help", "/confidentialite": "privacy" };
  var PUBLIC_PATHS = ["", "/a-propos", "/aide", "/confidentialite", "/contact", "/demande-de-compte"];
  var LANGS = {
    fr: {
      solutions: "Solutions", news: "Actualités", contact: "Contact", login: "Se connecter", publicNav: "Navigation publique",
      discover: "Découvrir la plateforme", ask: "Demander un compte", space: "Mon espace", announce: "Annonce", article: "Actualité",
      by: "Publié par ", more: "En savoir plus", newTab: " (nouvel onglet)", noNews: "Aucune actualité pour le moment.", at: " à ",
      info: "Informations", home: "Accueil", loading: "Chargement…", edit: "Modifier la page publique",
      contactTitle: "Nous contacter", contactIntro: "Une question sur la plateforme ? Écrivez-nous. Pour obtenir un accès, utilisez plutôt ",
      email: "E-mail", phone: "Téléphone", address: "Adresse", hours: "Horaires",
      askIntro: "Remplissez ce formulaire : l’administrateur étudie chaque demande et vous transmet vos identifiants. Aucun compte n’est créé automatiquement.",
      already: "Vous êtes déjà connecté : ", openSpace: "ouvrir mon espace",
      fName: "Nom et prénom", fEmail: "Adresse e-mail", fEmailHint: "Nous vous répondrons à cette adresse.", fPhone: "Téléphone", fOrg: "Organisation",
      fWhy: "Pourquoi souhaitez-vous un compte ?", fWhyHint: "Votre service, votre fonction, ce que vous souhaitez faire sur la plateforme.", fMsg: "Votre message",
      optional: "(facultatif)", trap: "Ne pas remplir", consent: "J’accepte que ces informations servent à me répondre (voir ", privacy: "Confidentialité",
      sendAsk: "Envoyer ma demande", sendMsg: "Envoyer le message", fill: "À remplir : ", badEmail: "Adresse e-mail invalide : par exemple nom@exemple.mg.",
      needConsent: "Cochez la case qui autorise l’usage de vos données pour vous répondre.", offline: "Le serveur ne répond pas : réessayez dans un instant.",
      askSent: "Demande envoyée", msgSent: "Message envoyé", askThanks: "Merci. L’administrateur étudie votre demande et vous transmettra vos identifiants à l’adresse indiquée.",
      msgThanks: "Merci. Nous vous répondrons à l’adresse indiquée.", back: "Retour à l’accueil",
      lang: "Langue", theme: "Thème", system: "Système", light: "Clair", dark: "Sombre",
      months: ["janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]
    },
    en: {
      solutions: "Solutions", news: "News", contact: "Contact", login: "Sign in", publicNav: "Public navigation",
      discover: "Discover the platform", ask: "Request an account", space: "My workspace", announce: "Announcement", article: "News",
      by: "Published by ", more: "Read more", newTab: " (new tab)", noNews: "No news at the moment.", at: " at ",
      info: "Information", home: "Home", loading: "Loading…", edit: "Edit the public page",
      contactTitle: "Contact us", contactIntro: "A question about the platform? Write to us. To get access, please use ",
      email: "Email", phone: "Phone", address: "Address", hours: "Opening hours",
      askIntro: "Fill in this form: the administrator reviews every request and sends you your credentials. No account is created automatically.",
      already: "You are already signed in: ", openSpace: "open my workspace",
      fName: "Full name", fEmail: "Email address", fEmailHint: "We will reply to this address.", fPhone: "Phone", fOrg: "Organisation",
      fWhy: "Why do you need an account?", fWhyHint: "Your department, your role, what you want to do on the platform.", fMsg: "Your message",
      optional: "(optional)", trap: "Leave empty", consent: "I agree that this information is used to reply to me (see ", privacy: "Privacy",
      sendAsk: "Send my request", sendMsg: "Send the message", fill: "Required: ", badEmail: "Invalid email address: for example name@example.com.",
      needConsent: "Tick the box that allows us to use your data to reply to you.", offline: "The server is not responding: try again in a moment.",
      askSent: "Request sent", msgSent: "Message sent", askThanks: "Thank you. The administrator will review your request and send your credentials to the address you gave.",
      msgThanks: "Thank you. We will reply to the address you gave.", back: "Back to home",
      lang: "Language", theme: "Theme", system: "System", light: "Light", dark: "Dark",
      months: ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    }
  };
  // Les titres proposés par défaut, traduits tant que l'administrateur ne les a pas changés.
  var DEFAULT_TITLES_EN = { "Nos solutions": "Our solutions", "Actualités et annonces": "News and announcements", "Événements publics": "Public events",
    "Nos secteurs d'activité": "Our sectors", "À propos": "About", "Aide": "Help", "Confidentialité": "Privacy" };
  function L(key) { return LANGS[lang][key]; }
  function defTitle(title) { return lang === "en" && DEFAULT_TITLES_EN[title] ? DEFAULT_TITLES_EN[title] : title; }
  function pubDate(iso) {
    var m = /^(\d{4})-(\d{2})-(\d{2})/.exec(iso || "");
    if (!m) { return iso || ""; }
    return lang === "en" ? Number(m[3]) + " " + L("months")[Number(m[2]) - 1] + " " + m[1] : m[3] + "/" + m[2] + "/" + m[1];
  }
  function spParas(text) {
    return String(text || "").split(/\n\s*\n/).map(function (p) { return p.trim(); }).filter(Boolean).map(function (p) {
      return "<p>" + esc(p).replace(/\n/g, "<br>") + "</p>";
    }).join("");
  }
  function spImg(name, cls) {
    return name ? "<img class=\"" + cls + "\" src=\"/api/public/images/" + encodeURIComponent(name) + "\" alt=\"\" loading=\"lazy\" decoding=\"async\">" : "";
  }
  function spLink(url, text) {
    var external = /^https?:/.test(url);
    return "<a href=\"" + esc(url) + "\"" + (external ? " rel=\"noopener\" target=\"_blank\"" : "") + ">" + esc(text) + (external ? "<span class=\"sr-only\">" + L("newTab") + "</span>" : "") + "</a>";
  }
  // Les icônes des solutions, chacune sur sa tuile de couleur (décoratives).
  var SP_ICONS = ["M7 3h7l5 5v13H7zM14 3v5h5M10 13h6M10 17h6", "M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z",
    "M6 20c0-3.3 2.7-6 6-6s6 2.7 6 6M12 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7", "M5 20v-9M11 20V5M17 20v-6M3 20h18",
    "M12 3l8 3v6c0 5-3.5 8-8 9-4.5-1-8-4-8-9V6zM9 12l2 2 4-4", "M13 2 4 14h7l-1 8 9-12h-7z"];
  // Une icône par métier, reconnue d'après son nom (français ou anglais).
  var SECTOR_ICONS = [
    [/educ|ecole|enseign|scol|univers|formation|school|training/, "M2 9l10-5 10 5-10 5zM6 11v5c0 1.7 2.7 3 6 3s6-1.3 6-3v-5M22 9v6"],
    [/sante|medic|hopit|clinique|soin|pharma|health|hospital|care/, "M9 3h6v6h6v6h-6v6H9v-6H3V9h6z"],
    [/commerce|vente|boutique|magasin|retail|shop|trade|sales/, "M5 8h14l-1 13H6zM9 8V6a3 3 0 0 1 6 0v2"],
    [/admin|public|gouvern|mairie|etat|collectiv|government/, "M3 10l9-6 9 6M5 10v8M9 10v8M15 10v8M19 10v8M3 21h18"],
    [/financ|banq|bank|compta|assur|account|insurance|microfin/, "M12 8c4.4 0 8-1.3 8-3s-3.6-3-8-3-8 1.3-8 3 3.6 3 8 3zM4 5v6c0 1.7 3.6 3 8 3s8-1.3 8-3V5M4 11v6c0 1.7 3.6 3 8 3s8-1.3 8-3v-6"],
    [/transport|logist|livraison|fret|delivery|shipping/, "M2 6h11v10H2zM13 9h4l3 3v4h-7M6 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM17 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4z"],
    [/agri|elevage|peche|farm|food|aliment/, "M5 21c0-9 5-15 15-16-1 10-7 15-15 16zM5 21l8-8"],
    [/industr|usine|btp|construct|batiment|manufact/, "M3 21V10l6 4V10l6 4V6h6v15zM3 21h18"],
    [/touris|hotel|voyage|travel|hospitality/, "M21 15l-9-4V5a1.5 1.5 0 0 0-3 0v6l-7 4v2l7-2v4l-2 1.5V22l3.5-1 3.5 1v-1.5L12 19v-4l9 2z"],
    [/droit|juridi|justice|avocat|notaire|legal|law/, "M12 3v18M5 21h14M6 7h12M6 7l-3 7a3 3 0 0 0 6 0zM18 7l-3 7a3 3 0 0 0 6 0z"],
    [/informat|numeri|tech|digital|telecom|software/, "M3 4h18v12H3zM8 20h8M12 16v4"],
    [/associa|ong|humanit|social|ngo|nonprofit|communaut/, "M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM2 21c0-3.9 3.1-7 7-7s7 3.1 7 7M16 3.5a4 4 0 0 1 0 7.5M18 14.5c2.4.8 4 3.1 4 6.5"],
    [/immobil|logement|real estate|housing/, "M3 11 12 4l9 7M5 10v10h14V10M10 20v-6h4v6"],
    [/energ|electri|mine|petrol|power/, "M13 2 4 14h7l-1 8 9-12h-7z"],
    [/rh|ressources humaines|emploi|recrut|human|hr\b/, "M16 7a4 4 0 1 1-8 0 4 4 0 0 1 8 0zM4 21c0-4.4 3.6-8 8-8s8 3.6 8 8"],
    [/art|cultur|media|communic|evenement|event/, "M4 4h16v12H8l-4 4zM8 9h8M8 12h5"]
  ];
  var SECTOR_DEFAULT = "M3 7h18v13H3zM8 7V4h8v3M3 12h18";
  function sectorIcon(name, i) {
    var key = String(name || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    var hit = SECTOR_ICONS.filter(function (s) { return s[0].test(key); })[0];
    return "<span class=\"sp-ic sp-ic-" + (i % 6) + "\" aria-hidden=\"true\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"" + (hit ? hit[1] : SECTOR_DEFAULT) + "\"/></svg></span>";
  }
  function spIcon(i) {
    return "<span class=\"sp-ic sp-ic-" + (i % 6) + "\" aria-hidden=\"true\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"" + SP_ICONS[i % 6] + "\"/></svg></span>";
  }
  /* Des captures animées de l'application (HTML et CSS, décoratives) :
     dans le bandeau sans image, un dossier qu'on remplit, qui se calcule,
     part en validation et revient validé ; sur chaque solution, une
     mini-capture choisie d'après son titre. Figées si l'utilisateur préfère
     moins d'animations. */
  function spHeroMock() {
    return "<div class=\"sp-mock\" aria-hidden=\"true\"><div class=\"mk-win\">"
      + "<div class=\"mk-bar\"><i></i><i></i><i></i><span class=\"mk-url\">axpl · Facture</span></div>"
      + "<div class=\"mk-body\"><div class=\"mk-side\"><b></b><b></b><b></b><b></b><b></b></div><div class=\"mk-main\">"
      + "<div class=\"mk-head\"><span class=\"mk-id\">FAC-2026-014</span><span class=\"mk-roll\"><span class=\"mk-rail\">"
      + "<span class=\"mk-st mk-draft\">Brouillon</span><span class=\"mk-st mk-sent\">Soumis</span><span class=\"mk-st mk-ok\">Validé</span></span></span></div>"
      + "<div class=\"mk-steps\"><i></i><i></i><i></i><i></i></div>"
      + "<div class=\"mk-f\"><span class=\"mk-l\">Client</span><span class=\"mk-in\"><span class=\"mk-t mk-t1\">Rakoto SARL</span></span></div>"
      + "<div class=\"mk-f\"><span class=\"mk-l\">Montant HT</span><span class=\"mk-in\"><span class=\"mk-t mk-t2\">1 250 000 Ar</span></span></div>"
      + "<div class=\"mk-f\"><span class=\"mk-l\">Total TTC</span><span class=\"mk-in mk-calc\"><span class=\"mk-t mk-t3\">1 500 000 Ar</span></span></div>"
      + "<span class=\"mk-btn\">Soumettre</span></div></div></div>"
      + "<div class=\"mk-float mk-chart\"><span class=\"mk-cap\">Dossiers du mois</span><span class=\"mk-bars\"><i></i><i></i><i></i><i></i><i></i><i></i></span></div>"
      + "<div class=\"mk-float mk-toast\"><span class=\"mk-check\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"M5 12l5 5 9-10\"/></svg></span>Dossier validé</div></div>";
  }
  var SP_SHOTS = [
    [/team|equipe|collabor|validation|approb/, "<span class=\"ms-team\"><span class=\"ms-av a1\">R</span><span class=\"ms-line\"><i></i></span><span class=\"ms-av a2\">H</span><span class=\"ms-line l2\"><i></i></span><span class=\"ms-av a3\">L</span>"
      + "<span class=\"ms-ok\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"M5 12l5 5 9-10\"/></svg></span></span>"],
    [/statist|indicat|chiffre|tableau de bord|dashboard|report|kpi/, "<span class=\"ms-chart\"><span class=\"ms-tiles\"><b></b><b></b><b></b></span><span class=\"ms-cols\"><i></i><i></i><i></i><i></i><i></i><i></i><i></i></span>"
      + "<svg class=\"ms-trend\" viewBox=\"0 0 100 40\" preserveAspectRatio=\"none\" focusable=\"false\"><path pathLength=\"100\" d=\"M0 34 L16 28 L32 30 L48 18 L64 22 L80 10 L100 6\"/></svg></span>"],
    [/document|factur|devis|formulaire|dossier|invoice|form/, "<span class=\"ms-doc\"><span class=\"ms-sheet\"><b class=\"w1\"></b><b class=\"w2\"></b><span class=\"ms-rows\"><i></i><i></i><i></i></span><b class=\"w3\"></b></span>"
      + "<span class=\"ms-stamp\"><svg viewBox=\"0 0 24 24\" focusable=\"false\"><path d=\"M5 12l5 5 9-10\"/></svg></span></span>"],
    [/applica|metier|processus|activit|studio|business|process/, "<span class=\"ms-app\"><span class=\"ms-pal\"><i></i><i></i><i></i></span><span class=\"ms-canvas\"><b></b><b></b><b class=\"ms-drop\"></b></span><i class=\"ms-drag\"></i></span>"]
  ];
  function spShot(s, i) {
    var key = (String(s.title || "") + " " + String(s.text || "")).toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    var title = String(s.title || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    var hit = SP_SHOTS.filter(function (x) { return x[0].test(title); })[0] || SP_SHOTS.filter(function (x) { return x[0].test(key); })[0];
    return hit ? "<span class=\"sp-shot sp-shot-" + (i % 6) + "\" aria-hidden=\"true\">" + hit[1] + "</span>" : spIcon(i);
  }
  // Le grand titre : ses derniers mots en dégradé (3 mots au moins).
  function spTitle(t) {
    // En anglais, la phrase entière d'abord traduite (coupée, elle ne le serait plus).
    if (lang === "en" && !I18N) { return esc(t); }
    t = tr(String(t || ""));
    var w = t.split(" ");
    if (w.length < 3) { return esc(t); }
    var n = w.length > 5 ? 3 : 2;
    return esc(w.slice(0, -n).join(" ")) + " <span class=\"sp-grad\">" + esc(w.slice(-n).join(" ")) + "</span>";
  }
  // Les cartes apparaissent en glissant quand elles arrivent à l'écran.
  function spReveal(root) {
    var items = root.querySelectorAll(".sp-card, .sp-events li, .sp-chips li, .sp-h");
    if (!("IntersectionObserver" in window) || matchMedia("(prefers-reduced-motion: reduce)").matches) { return; }
    var io = new IntersectionObserver(function (list) {
      list.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add("rv-in"); io.unobserve(e.target); } });
    }, { rootMargin: "0px 0px -40px 0px" });
    items.forEach(function (el, i) { el.classList.add("rv"); el.style.setProperty("--rv-d", (i % 6) * 70 + "ms"); io.observe(el); });
  }
  // Les blocs de la page ; h : le niveau du grand titre (1 sur la page, 3 dans l'aperçu).
  function siteBlocks(d, k, h) {
    var hs = "h" + Math.min(h + 1, 6), hc = "h" + Math.min(h + 2, 6);
    var has = function (type) { return d.blocks.some(function (b) { return b.type === type; }); };
    var account = d.signedIn ? "<a class=\"primary linkbtn\" href=\"/espace\">" + L("space") + "</a>"
      : "<a class=\"primary linkbtn\" href=\"/demande-de-compte\">" + L("ask") + "</a><a class=\"ghost linkbtn\" href=\"/connexion\">" + L("login") + "</a>";
    return d.blocks.map(function (b) {
      var id = k + "-" + b.type, head = "<" + hs + " id=\"" + id + "\" class=\"sp-h\">" + esc(defTitle(b.title)) + "</" + hs + ">";
      if (b.type === "hero") {
        return "<section class=\"sp-hero\" aria-labelledby=\"" + id + "\" data-block=\"hero\"><div class=\"sp-beam\" aria-hidden=\"true\"></div><div class=\"sp-in sp-hero-in" + (b.image ? " with-image" : " with-mock") + "\"><div class=\"sp-hero-text\">"
          + (b.eyebrow ? "<p class=\"sp-eyebrow\">" + esc(b.eyebrow) + "</p>" : "")
          + "<h" + h + " id=\"" + id + "\" class=\"sp-title\">" + spTitle(b.title) + "</h" + h + ">"
          + (b.text ? "<p class=\"sp-lead\">" + esc(b.text) + "</p>" : "")
          + "<div class=\"sp-actions\">" + (has("solutions") ? "<a class=\"primary linkbtn\" href=\"#solutions\">" + L("discover") + "</a>" : "")
          + (d.signedIn ? "<a class=\"ghost linkbtn\" href=\"/espace\">" + L("space") + "</a>" : "<a class=\"ghost linkbtn\" href=\"/demande-de-compte\">" + L("ask") + "</a>") + "</div></div>"
          + (b.image ? spImg(b.image, "sp-hero-img") : spHeroMock()) + "</div></section>";
      }
      if (b.type === "solutions") {
        if (!b.items.length) { return ""; }
        return "<section class=\"sp-sec\" id=\"" + (h === 1 ? "solutions" : id + "-s") + "\" aria-labelledby=\"" + id + "\" data-block=\"solutions\"><div class=\"sp-in\">" + head
          + "<ul class=\"sp-grid\">" + b.items.map(function (s, i) {
            return "<li class=\"sp-card sp-sol\">" + spShot(s, i) + "<" + hc + ">" + esc(s.title) + "</" + hc + ">" + (s.text ? "<p>" + esc(s.text) + "</p>" : "") + "</li>";
          }).join("") + "</ul></div></section>";
      }
      if (b.type === "news") {
        return "<section class=\"sp-sec sp-alt\" id=\"" + (h === 1 ? "actualites" : id + "-s") + "\" aria-labelledby=\"" + id + "\" data-block=\"news\"><div class=\"sp-in\">" + head
          + (b.items.length ? "<ul class=\"sp-grid sp-news\">" + b.items.map(function (n) {
            var meta = [n.author ? L("by") + esc(n.author) : "", n.date ? esc(pubDate(n.date)) : ""].filter(Boolean).join(" · ");
            return "<li class=\"sp-card sp-" + esc(n.kind) + "\">" + spImg(n.image, "sp-news-img")
              + "<span class=\"sp-badge\">" + (n.kind === "annonce" ? L("announce") : L("article")) + "</span>"
              + "<" + hc + ">" + esc(n.title) + "</" + hc + ">" + spParas(n.text)
              + (n.link ? "<p>" + spLink(n.link, L("more")) + "</p>" : "")
              + (meta ? "<p class=\"sp-meta\">" + meta + "</p>" : "") + "</li>";
          }).join("") + "</ul>" : "<p class=\"sp-empty\">" + L("noNews") + "</p>") + "</div></section>";
      }
      if (b.type === "events") {
        if (!b.items.length) { return ""; }
        return "<section class=\"sp-sec\" id=\"" + (h === 1 ? "evenements" : id + "-s") + "\" aria-labelledby=\"" + id + "\" data-block=\"events\"><div class=\"sp-in\">" + head
          + "<ul class=\"sp-events\">" + b.items.map(function (e) {
            var p = (e.day || "").split("-");
            return "<li class=\"pevent\"><span class=\"pday\" aria-hidden=\"true\"><span class=\"n\">" + esc(String(Number(p[2]))) + "</span>" + esc(L("months")[Number(p[1]) - 1] || "") + "</span>"
              + "<div><" + hc + ">" + esc(e.title) + "</" + hc + "><p class=\"sp-meta\">" + esc(pubDate(e.day)) + (e.time ? L("at") + esc(e.time) : "") + (e.place ? " · " + esc(e.place) : "") + "</p>"
              + (e.text ? "<p>" + esc(e.text) + "</p>" : "") + "</div></li>";
          }).join("") + "</ul></div></section>";
      }
      if (b.type === "sectors") {
        if (!b.items.length) { return ""; }
        return "<section class=\"sp-sec sp-alt sp-sectors\" aria-labelledby=\"" + id + "\" data-block=\"sectors\"><div class=\"sp-in\">" + head
          + "<ul class=\"sp-chips\">" + b.items.map(function (s, i) { return "<li>" + sectorIcon(s, i) + "<span>" + esc(s) + "</span></li>"; }).join("") + "</ul></div></section>";
      }
      if (b.type === "cta") {
        return "<section class=\"sp-cta\" aria-labelledby=\"" + id + "\" data-block=\"cta\"><div class=\"sp-in\"><" + hs + " id=\"" + id + "\" class=\"sp-h\">" + esc(b.title || "") + "</" + hs + ">"
          + (b.text ? "<p>" + esc(b.text) + "</p>" : "") + "<div class=\"sp-actions\">" + account + "</div></div></section>";
      }
      return "";
    }).join("");
  }
  function siteFooter(d) {
    var c = d.contact || {}, info = [];
    if (c.email) { info.push("<a href=\"mailto:" + esc(c.email) + "\">" + esc(c.email) + "</a>"); }
    if (c.phone) { info.push("<a href=\"tel:" + esc(c.phone.replace(/[^\d+]/g, "")) + "\">" + esc(c.phone) + "</a>"); }
    if (c.address) { info.push(esc(c.address)); }
    if (c.hours) { info.push(esc(c.hours)); }
    return "<footer class=\"sp-foot\"><div class=\"sp-in\"><nav aria-label=\"" + L("info") + "\"><ul class=\"sp-foot-links\">"
      + [["/a-propos", defTitle(d.pages.about.title)], ["/contact", L("contact")], ["/aide", defTitle(d.pages.help.title)], ["/confidentialite", defTitle(d.pages.privacy.title)]].map(function (l) {
        return "<li><a href=\"" + l[0] + "\">" + esc(l[1]) + "</a></li>";
      }).join("") + "</ul></nav>"
      + (info.length ? "<p class=\"sp-foot-info\">" + info.join(" · ") + "</p>" : "")
      + "<p class=\"sp-copy\">© " + new Date().getFullYear() + " " + esc(d.name) + "</p></div></footer>";
  }
  // L'en-tête d'une page publique : navigation, langue, thème, connexion.
  function showPublicChrome(onPublic) {
    var anonymous = authOn && !me;
    document.body.classList.toggle("is-public", !!onPublic);
    // L'espace de travail (barre latérale) : connecté, hors des pages publiques.
    document.body.classList.toggle("is-app", !onPublic && !anonymous);
    $("cmdkOpen").hidden = !!onPublic || anonymous;
    document.documentElement.lang = lang;
    $("mainNav").hidden = anonymous;
    $("publicNav").hidden = !anonymous;
    $("navLogin").hidden = !anonymous;
    chromeLabels();
  }
  // Les libellés de l'en-tête, dans la langue choisie.
  function chromeLabels() {
    var dict = LANGS[lang];
    $("publicNav").setAttribute("aria-label", dict.publicNav);
    $("navSolutions").textContent = dict.solutions;
    $("navNews").textContent = dict.news;
    $("navContact").textContent = dict.contact;
    $("navLogin").textContent = dict.login;
    $("langLabel").textContent = dict.lang;
    $("themeLabel").textContent = dict.theme;
    ["system", "light", "dark"].forEach(function (v) { $("theme").querySelector("option[value=\"" + v + "\"]").textContent = dict[v]; });
    $("lang").value = lang;
  }
  $("lang").value = lang;
  $("lang").addEventListener("change", function (e) { setLanguage(e.target.value); });
  function requestForm(kind) {
    var account = kind === "compte";
    var f = function (id, label, type, auto, hint, optional) {
      return "<div class=\"fld\"><label for=\"" + id + "\">" + label + (optional ? " <span class=\"opt\">" + L("optional") + "</span>" : "") + "</label>"
        + (hint ? "<p class=\"hint\" id=\"" + id + "Hint\">" + hint + "</p>" : "")
        + (type === "textarea" ? "<textarea class=\"in\" id=\"" + id + "\" rows=\"5\" maxlength=\"3000\"" + (hint ? " aria-describedby=\"" + id + "Hint\"" : "") + "></textarea>"
          : "<input class=\"in\" id=\"" + id + "\" type=\"" + type + "\" autocomplete=\"" + auto + "\" maxlength=\"" + (type === "tel" ? 40 : 200) + "\"" + (hint ? " aria-describedby=\"" + id + "Hint\"" : "") + ">")
        + "</div>";
    };
    return "<form id=\"rqForm\" class=\"card sp-form\" novalidate data-kind=\"" + kind + "\">"
      + "<p class=\"auth-err\" id=\"rqError\" role=\"alert\" tabindex=\"-1\" hidden></p>"
      + f("rqName", L("fName"), "text", "name") + f("rqEmail", L("fEmail"), "email", "email", L("fEmailHint"))
      + f("rqPhone", L("fPhone"), "tel", "tel", "", true) + f("rqOrg", L("fOrg"), "text", "organization", "", true)
      + f("rqMessage", account ? L("fWhy") : L("fMsg"), "textarea", "", account ? L("fWhyHint") : "")
      + "<div class=\"hp\" aria-hidden=\"true\"><label for=\"rqWebsite\">" + L("trap") + "</label><input id=\"rqWebsite\" type=\"text\" tabindex=\"-1\" autocomplete=\"off\"></div>"
      + "<label class=\"check sp-consent\"><input type=\"checkbox\" id=\"rqConsent\"> <span>" + L("consent") + "<a href=\"/confidentialite\">" + L("privacy") + "</a>).</span></label>"
      + "<button type=\"submit\" class=\"primary\" id=\"rqSubmit\">" + (account ? L("sendAsk") : L("sendMsg")) + "</button></form>";
  }
  function bindRequestForm() {
    var form = $("rqForm");
    if (!form) { return; }
    form.addEventListener("submit", function (e) {
      e.preventDefault();
      var kind = form.getAttribute("data-kind");
      var fail = function (text, id) {
        $("rqError").textContent = text;
        $("rqError").hidden = false;
        if (id) { $(id).setAttribute("aria-invalid", "true"); $(id).focus(); } else { $("rqError").focus(); }
      };
      form.querySelectorAll("[aria-invalid]").forEach(function (el) { el.removeAttribute("aria-invalid"); });
      var need = [["rqName", L("fName")], ["rqEmail", L("fEmail")], ["rqMessage", kind === "compte" ? L("fWhy") : L("fMsg")]];
      for (var i = 0; i < need.length; i++) {
        if (!$(need[i][0]).value.trim()) { return fail(L("fill") + need[i][1] + (lang === "fr" ? "." : ""), need[i][0]); }
      }
      if (!/^[^\s@<>",;]+@[^\s@<>",;]+\.[^\s@<>",;]+$/.test($("rqEmail").value.trim())) { return fail(L("badEmail"), "rqEmail"); }
      if (!$("rqConsent").checked) { return fail(L("needConsent"), "rqConsent"); }
      $("rqSubmit").disabled = true;
      post("/api/public/contact", { kind: kind, name: $("rqName").value, email: $("rqEmail").value.trim(), phone: $("rqPhone").value,
        organisation: $("rqOrg").value, message: $("rqMessage").value, consent: true, website: $("rqWebsite").value }).then(function (r) {
        $("rqSubmit").disabled = false;
        if (r.offline) { return fail(L("offline")); }
        if (r.error) { return fail(r.error); }
        form.outerHTML = "<div class=\"card sp-done\" id=\"rqDone\" role=\"status\" tabindex=\"-1\"><h2>" + (kind === "compte" ? L("askSent") : L("msgSent")) + "</h2>"
          + "<p>" + (kind === "compte" ? L("askThanks") : L("msgThanks")) + "</p><a class=\"ghost linkbtn\" href=\"/\">" + L("back") + "</a></div>";
        $("rqDone").focus();
      });
    });
  }
  var pubLast = null;
  function loadPublic(path) {
    hideViews();
    showPublicChrome(true);
    setNav("");
    var v = $("publicView");
    v.hidden = false;
    v.innerHTML = "<div class=\"sp-in\"><p class=\"sub\">" + L("loading") + "</p></div>";
    get("/api/public").then(function (d) {
      if (d.offline) { return; }
      if (d.error) { v.innerHTML = "<div class=\"sp-in\"><p class=\"sub\">" + esc(d.error) + "</p></div>"; return; }
      pubLast = { path: path, d: d };
      renderPublic(path, d);
    });
  }
  function renderPublic(path, d) {
    var v = $("publicView");
      var edit = d.canEdit ? "<div class=\"sp-in sp-editbar\"><a class=\"ghost linkbtn small\" id=\"editSite\" href=\"/site/modifier\">" + L("edit") + "</a></div>" : "";
      var page = function (title, body) {
        document.title = title + " — " + d.name;
        v.setAttribute("aria-label", title);
        return "<div class=\"sp-in sp-page\"><p class=\"crumb\"><a href=\"/\">" + L("home") + "</a> <span aria-hidden=\"true\">/</span> <span>" + esc(title) + "</span></p><h1>" + esc(title) + "</h1>" + body + "</div>";
      };
      var body;
      if (path === "") {
        document.title = d.name;
        v.setAttribute("aria-label", L("home"));
        body = siteBlocks(d, "sp", 1);
      } else if (PUBLIC_PAGES[path]) {
        var p = d.pages[PUBLIC_PAGES[path]];
        body = page(defTitle(p.title), "<div class=\"sp-prose\">" + spParas(p.text) + "</div>");
      } else if (path === "/contact") {
        var c = d.contact || {}, rows = [];
        if (c.email) { rows.push([L("email"), "<a href=\"mailto:" + esc(c.email) + "\">" + esc(c.email) + "</a>"]); }
        if (c.phone) { rows.push([L("phone"), esc(c.phone)]); }
        if (c.address) { rows.push([L("address"), esc(c.address)]); }
        if (c.hours) { rows.push([L("hours"), esc(c.hours)]); }
        body = page(L("contactTitle"), "<p class=\"sp-lead\">" + L("contactIntro") + "<a href=\"/demande-de-compte\">" + L("ask") + "</a>.</p>"
          + "<div class=\"sp-two\">" + requestForm("contact")
          + (rows.length ? "<dl class=\"card sp-coords\">" + rows.map(function (r) { return "<dt>" + r[0] + "</dt><dd>" + r[1] + "</dd>"; }).join("") + "</dl>" : "") + "</div>");
      } else {
        body = page(L("ask"), "<p class=\"sp-lead\">" + (d.signedIn ? L("already") + "<a href=\"/espace\">" + L("openSpace") + "</a>." : L("askIntro")) + "</p>"
          + (d.signedIn ? "" : requestForm("compte")));
      }
      v.innerHTML = edit + body + siteFooter(d);
      spReveal(v);
      bindRequestForm();
  }
  /* Après un changement de langue : l'en-tête, et la page publique refaite
     depuis ses données (sans les redemander), en gardant ce qui était saisi. */
  function languageChanged() {
    chromeLabels();
    var v = $("publicView");
    if (pubLast && !v.hidden) {
      var typed = {};
      v.querySelectorAll("input[id],textarea[id],select[id]").forEach(function (el) {
        typed[el.id] = el.type === "checkbox" ? el.checked : el.value;
      });
      var focused = document.activeElement && v.contains(document.activeElement) ? document.activeElement.id : null;
      var y = window.scrollY;
      renderPublic(pubLast.path, pubLast.d);
      Object.keys(typed).forEach(function (id) {
        var el = $(id);
        if (!el) { return; }
        if (el.type === "checkbox") { el.checked = typed[id]; } else { el.value = typed[id]; }
      });
      v.querySelectorAll(".rv").forEach(function (el) { el.classList.add("rv-in"); });
      if (focused && $(focused)) { $(focused).focus({ preventScroll: true }); }
      window.scrollTo(0, y);
    }
  }

  // L'éditeur de la page publique (administrateur de la plateforme).
  var SP_KINDS = {
    solutions: { title: "Nos solutions", one: "une solution", fields: [["title", "Titre", "text", 80], ["text", "Texte", "textarea", 300]] },
    news: { title: "Actualités et annonces", one: "une actualité", fields: [["kind", "Genre", "select", [["actualite", "Actualité"], ["annonce", "Annonce officielle"]]], ["title", "Titre", "text", 120],
      ["from", "Publiée du", "date"], ["until", "au", "date"], ["link", "Lien : vidéo, article (https://…)", "text", 500], ["text", "Texte", "textarea", 2000], ["image", "Image", "image"]] },
    events: { title: "Événements publics", one: "un événement", fields: [["title", "Titre", "text", 120], ["day", "Date", "date"], ["time", "Heure", "time"], ["place", "Lieu", "text", 120],
      ["from", "Annoncé à partir du", "date"], ["text", "Description", "textarea", 2000]] }
  };
  var sp = null;
  function spImageField(id, name, at) {
    return "<div class=\"ed-fld wide\"><label for=\"" + id + "\">Image <span class=\"opt\">(PNG, JPEG ou WebP, 500 Ko au plus)</span></label>"
      + (name ? "<div class=\"sp-thumb\">" + spImg(name, "sp-thumb-img") + "<button type=\"button\" class=\"ghost small\" data-spimgdrop" + at + ">Retirer l’image</button></div>" : "")
      + "<input class=\"in\" type=\"file\" id=\"" + id + "\" accept=\"image/png,image/jpeg,image/webp\" data-spimg" + at + "></div>";
  }
  function spInput(id, label, value, type, max, at) {
    var ctl = type === "textarea" ? "<textarea class=\"in\" rows=\"" + (max > 2000 ? 8 : 3) + "\" id=\"" + id + "\" maxlength=\"" + max + "\"" + at + ">" + esc(value || "") + "</textarea>"
      : "<input class=\"in\" type=\"" + type + "\" id=\"" + id + "\"" + (max ? " maxlength=\"" + max + "\" autocomplete=\"off\"" : "") + at + " value=\"" + esc(value || "") + "\">";
    return "<div class=\"ed-fld" + (type === "textarea" ? " wide" : "") + "\"><label for=\"" + id + "\">" + esc(label) + "</label>" + ctl + "</div>";
  }
  function spCard(key, title, inner) {
    return "<section class=\"card ed-card\" aria-labelledby=\"sp-h-" + key + "\"><header><h2 id=\"sp-h-" + key + "\">" + esc(title) + "</h2></header><div class=\"ed-body ed-wide\">" + inner + "</div></section>";
  }
  function spItems(kind) {
    var k = SP_KINDS[kind];
    return spCard(kind, k.title, sp.config[kind].map(function (item, i) {
      return "<fieldset class=\"pe-item\"><legend>" + esc(cap(k.one.replace(/^une? /, ""))) + " " + (i + 1) + "</legend><div class=\"ed-mgrid\">"
        + k.fields.map(function (f) {
          var id = "sp-" + kind + "-" + i + "-" + f[0], at = " data-skind=\"" + kind + "\" data-i=\"" + i + "\" data-f=\"" + f[0] + "\"";
          if (f[2] === "image") { return spImageField(id, item.image, at); }
          if (f[2] === "select") {
            return "<div class=\"ed-fld\"><label for=\"" + id + "\">" + esc(f[1]) + "</label><select class=\"in\" id=\"" + id + "\"" + at + ">" + opts(f[3], item[f[0]] || f[3][0][0]) + "</select></div>";
          }
          return spInput(id, f[1], item[f[0]], f[2], f[3], at);
        }).join("") + "</div><button type=\"button\" class=\"ghost small\" data-spdrop=\"" + kind + "\" data-i=\"" + i + "\">Retirer</button></fieldset>";
    }).join("") + "<button type=\"button\" class=\"ghost small\" data-spadd=\"" + kind + "\">+ Ajouter " + esc(k.one) + "</button>");
  }
  function spRender(focusId) {
    var c = sp.config, types = {};
    sp.blockTypes.forEach(function (t) { types[t.type] = t; });
    var at = function (path) { return " data-sp=\"" + path + "\""; };
    $("spBody").innerHTML = spCard("general", "Général", spInput("sp-name", "Nom de la plateforme", c.name, "text", 60, at("name")))
      + spCard("blocks", "Rubriques de la page", "<p class=\"hint\">Activez et ordonnez les rubriques. Le pied de page (À propos, Contact, Aide, Confidentialité) est toujours affiché.</p><ol class=\"pe-blocks\">"
        + c.blocks.map(function (b, i) {
          var t = types[b.type] || { title: b.type, description: "" };
          return "<li class=\"pe-block\"><div class=\"pe-bhead\"><label class=\"check\"><input type=\"checkbox\" data-sblock=\"" + i + "\" id=\"sp-active-" + i + "\"" + (b.active ? " checked" : "") + ">" + esc(t.title) + "</label>"
            + "<span class=\"pe-bmove\"><button type=\"button\" class=\"ghost small\" data-smove=\"-1\" data-i=\"" + i + "\"" + (i ? "" : " disabled") + " aria-label=\"Monter la rubrique " + esc(t.title) + "\">↑</button>"
            + "<button type=\"button\" class=\"ghost small\" data-smove=\"1\" data-i=\"" + i + "\"" + (i < c.blocks.length - 1 ? "" : " disabled") + " aria-label=\"Descendre la rubrique " + esc(t.title) + "\">↓</button></span></div>"
            + "<p class=\"hint\">" + esc(t.description) + "</p>"
            + (b.type === "hero" || b.type === "cta" ? "" : spInput("sp-btitle-" + i, "Titre affiché", b.title, "text", 60, " data-sbtitle=\"" + i + "\""))
            + "</li>";
        }).join("") + "</ol>")
      + spCard("hero", "Présentation (bandeau du haut)", "<div class=\"ed-mgrid two\">" + spInput("sp-hero-eyebrow", "Accroche", c.hero.eyebrow, "text", 80, at("hero.eyebrow"))
        + spInput("sp-hero-title", "Titre", c.hero.title, "text", 120, at("hero.title")) + spInput("sp-hero-text", "Texte", c.hero.text, "textarea", 600, at("hero.text"))
        + spImageField("sp-hero-image", c.hero.image, " data-sp=\"hero.image\"") + "</div>")
      + spItems("solutions") + spItems("news") + spItems("events")
      + spCard("sectors", "Nos secteurs d’activité", "<div class=\"ed-fld wide\"><label for=\"sp-sectors\">Un secteur par ligne</label><textarea class=\"in\" rows=\"6\" id=\"sp-sectors\" data-splines=\"sectors\">" + esc(c.sectors.join("\n")) + "</textarea></div>")
      + spCard("cta", "Appel à l’action", "<div class=\"ed-mgrid\">" + spInput("sp-cta-title", "Titre", c.cta.title, "text", 120, at("cta.title")) + spInput("sp-cta-text", "Texte", c.cta.text, "textarea", 400, at("cta.text")) + "</div>")
      + spCard("contact", "Coordonnées (page Contact et pied de page)", "<div class=\"ed-mgrid\">" + spInput("sp-contact-email", "Adresse e-mail", c.contact.email, "email", 200, at("contact.email"))
        + spInput("sp-contact-phone", "Téléphone", c.contact.phone, "tel", 40, at("contact.phone")) + spInput("sp-contact-address", "Adresse", c.contact.address, "text", 300, at("contact.address"))
        + spInput("sp-contact-hours", "Horaires", c.contact.hours, "text", 200, at("contact.hours")) + "</div>")
      + [["about", "Page « À propos »"], ["help", "Page « Aide »"], ["privacy", "Page « Confidentialité »"]].map(function (p) {
        return spCard("page-" + p[0], p[1], "<div class=\"ed-mgrid\">" + spInput("sp-page-" + p[0] + "-title", "Titre", c.pages[p[0]].title, "text", 80, at("pages." + p[0] + ".title"))
          + spInput("sp-page-" + p[0] + "-text", "Texte (une ligne vide sépare les paragraphes)", c.pages[p[0]].text, "textarea", 10000, at("pages." + p[0] + ".text")) + "</div>"
          + (p[0] === "privacy" ? "<p class=\"hint\">Texte juridique : à faire valider avant publication.</p>" : ""));
      }).join("");
    if (focusId && $(focusId)) { $(focusId).focus(); }
  }
  function spPath(path, value) {
    var parts = path.split("."), o = sp.config;
    for (var i = 0; i < parts.length - 1; i++) { o = o[parts[i]]; }
    if (arguments.length > 1) { o[parts[parts.length - 1]] = value; }
    return o[parts[parts.length - 1]];
  }
  function spStatus(d) {
    $("spSub").textContent = (d.publishedAt ? "Publiée le " + frDateTime(d.publishedAt) + (d.publishedBy ? " par " + d.publishedBy : "") + "." : "Jamais publiée : les visiteurs voient la page par défaut.")
      + (d.unpublished ? " Des modifications ne sont pas encore publiées." : "");
  }
  function spError(text) {
    var box = $("spErrors");
    box.hidden = !text;
    box.textContent = text || "";
    if (text) { box.focus(); }
  }
  function spSave() {
    return post("/api/public-site/draft", sp.config).then(function (r) {
      if (r.offline) { return false; }
      if (r.error) { spError(r.error); return false; }
      spError("");
      sp.config = r.draft;
      spStatus(r);
      return true;
    });
  }
  function loadSiteEditor() {
    hideViews();
    setNav("");
    var v = $("siteEditView");
    v.hidden = false;
    document.title = "Modifier la page publique — AXΨL";
    if (!(me ? me.platformAdmin : !authOn)) {
      v.innerHTML = "<div class=\"empty\"><h1>Modifier la page publique</h1><p>Réservé aux administrateurs de la plateforme (organisation principale).</p><a class=\"ghost linkbtn\" href=\"/\">Voir la page publique</a></div>";
      return;
    }
    v.innerHTML = "<div class=\"crumb\"><a href=\"/\">Page publique</a> <span aria-hidden=\"true\">/</span> <span>Modifier</span></div>"
      + "<div class=\"head\"><div class=\"grow head-title\"><h1>Modifier la page publique</h1><p class=\"sub\" id=\"spSub\">Chargement…</p></div>"
      + "<div class=\"pe-actions\"><button type=\"button\" class=\"ghost\" id=\"spSave\">Enregistrer le brouillon</button><button type=\"button\" class=\"primary\" id=\"spPublish\">Publier</button></div></div>"
      + "<p class=\"hint\">Tout ce qui est écrit ici est visible par n’importe qui, sans compte : n’y mettez rien d’interne.</p>"
      + "<div class=\"err-summary\" id=\"spErrors\" role=\"alert\" tabindex=\"-1\" hidden></div>"
      + "<form id=\"spForm\" class=\"ed-fields\" novalidate><div id=\"spBody\" class=\"ed-fields\"></div></form>"
      + "<section class=\"card ed-card pe-preview\" aria-labelledby=\"sp-h-preview\"><header><h2 id=\"sp-h-preview\">Aperçu avant publication</h2></header><div class=\"ed-body ed-wide\">"
      + "<button type=\"button\" class=\"ghost\" id=\"spPreviewGo\">Voir l’aperçu</button><div id=\"spPreview\" class=\"sp-preview\" aria-live=\"polite\"></div></div></section>";
    get("/api/public-site/draft").then(function (d) {
      if (d.offline) { return; }
      if (d.error) { $("spSub").textContent = d.error; return; }
      sp = { config: d.draft, blockTypes: d.blockTypes };
      spStatus(d);
      spRender();
    });
  }
  document.addEventListener("input", function (e) {
    if (!sp || !e.target.closest("#spForm")) { return; }
    var el = e.target;
    if (el.hasAttribute("data-skind") && el.type !== "file") { sp.config[el.getAttribute("data-skind")][Number(el.getAttribute("data-i"))][el.getAttribute("data-f")] = el.value; }
    else if (el.hasAttribute("data-sp") && el.type !== "file") { spPath(el.getAttribute("data-sp"), el.value); }
    else if (el.hasAttribute("data-splines")) { sp.config.sectors = el.value.split("\n").map(function (s) { return s.trim(); }).filter(Boolean); }
    else if (el.hasAttribute("data-sbtitle")) { sp.config.blocks[Number(el.getAttribute("data-sbtitle"))].title = el.value; }
  });
  document.addEventListener("change", function (e) {
    if (!sp || !e.target.closest("#spForm")) { return; }
    var el = e.target;
    if (el.tagName === "SELECT" && el.hasAttribute("data-skind")) { sp.config[el.getAttribute("data-skind")][Number(el.getAttribute("data-i"))][el.getAttribute("data-f")] = el.value; }
    else if (el.hasAttribute("data-sblock")) { sp.config.blocks[Number(el.getAttribute("data-sblock"))].active = el.checked; }
    else if (el.hasAttribute("data-spimg") && el.files && el.files[0]) {
      var file = el.files[0], reader = new FileReader();
      if (file.size > 500 * 1024) { spError("Image trop lourde : 500 Ko au plus."); el.value = ""; return; }
      reader.onload = function () {
        post("/api/public-site/images", { data: reader.result }).then(function (r) {
          if (r.offline) { return; }
          if (r.error) { spError(r.error); el.value = ""; return; }
          spError("");
          if (el.hasAttribute("data-skind")) { sp.config.news[Number(el.getAttribute("data-i"))].image = r.image; } else { spPath("hero.image", r.image); }
          spRender(el.id);
        });
      };
      reader.readAsDataURL(file);
    }
  });
  document.addEventListener("click", function (e) {
    if (!sp || !e.target.closest) { return; }
    var t = e.target;
    var add = t.closest("[data-spadd]"), drop = t.closest("[data-spdrop]"), move = t.closest("[data-smove]"), imgDrop = t.closest("[data-spimgdrop]");
    if (add) {
      var kind = add.getAttribute("data-spadd"), item = {};
      SP_KINDS[kind].fields.forEach(function (f) { item[f[0]] = f[2] === "select" ? f[3][0][0] : (f[2] === "image" ? null : ""); });
      sp.config[kind].push(item);
      spRender("sp-" + kind + "-" + (sp.config[kind].length - 1) + "-" + (kind === "news" ? "kind" : "title"));
    } else if (drop) {
      sp.config[drop.getAttribute("data-spdrop")].splice(Number(drop.getAttribute("data-i")), 1);
      spRender("sp-h-" + drop.getAttribute("data-spdrop"));
    } else if (imgDrop) {
      if (imgDrop.hasAttribute("data-skind")) { sp.config.news[Number(imgDrop.getAttribute("data-i"))].image = null; } else { spPath("hero.image", null); }
      var input = imgDrop.closest(".ed-fld").querySelector("input[type=file]");
      spRender(input && input.id);
    } else if (move && !move.disabled) {
      var i = Number(move.getAttribute("data-i")), j = i + Number(move.getAttribute("data-smove"));
      sp.config.blocks.splice(j, 0, sp.config.blocks.splice(i, 1)[0]);
      spRender();
      var again = document.querySelector("[data-smove=\"" + move.getAttribute("data-smove") + "\"][data-i=\"" + j + "\"]");
      (again && !again.disabled ? again : $("sp-active-" + j)).focus();
    } else if (t.id === "spSave") {
      spSave().then(function (ok) { if (ok) { toast("Brouillon enregistré : la page publique ne change pas encore."); } });
    } else if (t.id === "spPublish") {
      spSave().then(function (ok) {
        if (!ok) { return; }
        post("/api/public-site/publish", {}).then(function (r) {
          if (r.offline) { return; }
          if (r.error) { spError(r.error); return; }
          spStatus(r);
          toast("Page publique publiée : tous les visiteurs la voient.");
        });
      });
    } else if (t.id === "spPreviewGo") {
      post("/api/public-site/preview", { config: sp.config }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { spError(r.error); return; }
        spError("");
        r.signedIn = false;
        $("spPreview").innerHTML = "<div class=\"sp-site\">" + siteBlocks(r, "spv", 3) + "</div>";
      });
    }
  });

  // Les demandes reçues (administrateur de la plateforme).
  function suggestLogin(name) {
    var parts = String(name || "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/[^a-z0-9 ]/g, " ").trim().split(/\s+/).filter(Boolean);
    return parts.length > 1 ? parts[parts.length - 1] + "." + parts[0] : (parts[0] || "");
  }
  function requestCard(r, roles) {
    var account = r.kind === "compte", open = r.status === "nouvelle", id = esc(r.id);
    return "<li class=\"card rq-card\" data-request=\"" + id + "\"><div class=\"rq-head\"><span class=\"wf" + (open ? " wait" : "") + "\">" + esc(r.statusTitle) + "</span> "
      + "<strong>" + (account ? "Demande de compte" : "Message") + "</strong> · " + esc(frStamp(r.date)) + "</div>"
      + "<h3>" + esc(r.name) + (r.organisation ? " <span class=\"opt\">— " + esc(r.organisation) + "</span>" : "") + "</h3>"
      + "<p class=\"ev-meta\"><a href=\"mailto:" + esc(r.email) + "\">" + esc(r.email) + "</a>" + (r.phone ? " · " + esc(r.phone) : "") + "</p>"
      + "<div class=\"rq-msg\">" + spParas(r.message) + "</div>"
      + (!open ? "<p class=\"ev-meta\">" + esc(r.statusTitle) + (r.handledBy ? " par " + esc(r.handledBy) : "") + (r.handledAt ? " le " + esc(frStamp(r.handledAt)) : "") + (r.login ? " · compte « " + esc(r.login) + " »" : "") + "</p>"
        : account ? "<div class=\"rq-accept ed-mgrid\"><div class=\"ed-fld\"><label for=\"rq-login-" + id + "\">Identifiant du compte</label><input class=\"in\" id=\"rq-login-" + id + "\" autocomplete=\"off\" value=\"" + esc(suggestLogin(r.name)) + "\"></div>"
          + "<div class=\"ed-fld\"><label for=\"rq-role-" + id + "\">Rôle</label><select class=\"in\" id=\"rq-role-" + id + "\">" + opts(roles.map(function (x) { return [x.id, x.title]; }), "lecteur") + "</select></div></div>"
          + "<div class=\"rq-actions\"><button type=\"button\" class=\"primary\" data-rqaccept=\"" + id + "\">Accepter et créer le compte</button><button type=\"button\" class=\"ghost danger\" data-rqrefuse=\"" + id + "\">Refuser</button></div>"
          : "<div class=\"rq-actions\"><button type=\"button\" class=\"ghost\" data-rqdone=\"" + id + "\">Marquer comme traité</button></div>")
      + "</li>";
  }
  function loadRequests(notice) {
    hideViews();
    setNav("");
    var v = $("requestsView");
    v.hidden = false;
    document.title = "Demandes — AXΨL";
    if (!(me ? me.platformAdmin : !authOn)) {
      v.innerHTML = "<div class=\"empty\"><h1>Demandes</h1><p>Réservé aux administrateurs de la plateforme (organisation principale).</p></div>";
      return;
    }
    get("/api/requests").then(function (d) {
      if (d.offline) { return; }
      if (d.error) { v.innerHTML = "<div class=\"empty\"><h1>Demandes</h1><p>" + esc(d.error) + "</p></div>"; return; }
      var waiting = d.requests.filter(function (r) { return r.status === "nouvelle"; }), done = d.requests.filter(function (r) { return r.status !== "nouvelle"; });
      v.innerHTML = "<div class=\"head\"><div class=\"grow head-title\"><h1>Demandes</h1><p class=\"sub\">Les messages et les demandes de compte envoyés depuis la page publique. "
        + plural(waiting.length, "en attente", "en attente") + ".</p></div></div>"
        + (notice ? "<div class=\"card rq-notice\" id=\"rqNotice\" role=\"status\" tabindex=\"-1\">" + notice + "</div>" : "")
        + "<section aria-labelledby=\"rqWaiting\"><h2 id=\"rqWaiting\">En attente</h2>"
        + (waiting.length ? "<ul class=\"rq-list\">" + waiting.map(function (r) { return requestCard(r, d.roles); }).join("") + "</ul>" : "<p class=\"pempty\">Aucune demande en attente.</p>") + "</section>"
        + (done.length ? "<section aria-labelledby=\"rqDoneHead\"><h2 id=\"rqDoneHead\">Déjà traitées</h2><ul class=\"rq-list\">" + done.map(function (r) { return requestCard(r, d.roles); }).join("") + "</ul></section>" : "");
      if (notice) { $("rqNotice").focus(); }
      updateRequestCount(d.pending);
    });
  }
  function updateRequestCount(n) {
    var link = $("menuRequests");
    if (link) { link.textContent = n ? "Demandes (" + n + ")" : "Demandes"; }
    var side = $("navRequests").querySelector(".nav-text");
    side.textContent = "Demandes";
    if (n) { var c = document.createElement("span"); c.className = "nav-count"; c.textContent = n; side.append(" ", c); }
  }
  document.addEventListener("click", function (e) {
    var t = e.target.closest && e.target.closest("[data-rqaccept],[data-rqrefuse],[data-rqdone]");
    if (!t || !t.closest("#requestsView")) { return; }
    var id = t.getAttribute("data-rqaccept") || t.getAttribute("data-rqrefuse") || t.getAttribute("data-rqdone");
    var path = "/api/requests/" + encodeURIComponent(id) + "/";
    if (t.hasAttribute("data-rqaccept")) {
      post(path + "accept", { login: $("rq-login-" + id).value.trim(), role: $("rq-role-" + id).value }).then(function (r) {
        if (r.offline) { return; }
        if (r.error) { toast(r.error); $("rq-login-" + id).focus(); return; }
        loadRequests("Compte « " + esc(r.user.login) + " » créé. Mot de passe temporaire, à lui transmettre (il ne sera plus affiché) : <strong class=\"rq-pw\">" + esc(r.temporaryPassword) + "</strong>. Il le changera à sa première connexion.");
      });
    } else if (t.hasAttribute("data-rqrefuse")) {
      ask({ title: "Refuser cette demande de compte ?", text: "Aucun compte ne sera créé. Pensez à prévenir la personne.", submit: "Refuser", danger: true }).then(function (ok) {
        if (!ok) { return; }
        post(path + "refuse", {}).then(function (r) { if (!r.offline && !r.error) { loadRequests("Demande refusée."); } else if (r.error) { toast(r.error); } });
      });
    } else {
      post(path + "done", {}).then(function (r) { if (!r.offline && !r.error) { loadRequests("Message marqué comme traité."); } else if (r.error) { toast(r.error); } });
    }
  });

  /* Navigation instantanée : un lien de l'application ne recharge plus la
     page. L'adresse change (historique compris), chaque écran revient à son
     état d'origine (relevé au démarrage), puis l'écran demandé se charge.
     Pharo ne renvoie que les données. Restent des chargements complets : la
     connexion, les fichiers, et quitter le studio ou l'en-tête (ils gardent
     leur avertissement « modifications non enregistrées »). */
  var edUsed = false, lhUsed = false;
  var viewSnap = [], viewTitle = document.title, sessionReady = false, renderedKey = location.pathname + location.search;
  function snapshotViews() {
    viewTitle = document.title;
    var roots = Array.prototype.slice.call(document.querySelectorAll("main[id]")).concat([$("bar"), $("editorBar"), $("lhBar")]);
    roots.forEach(function (root) {
      [root].concat(Array.prototype.slice.call(root.querySelectorAll("*"))).forEach(function (el) {
        var s = { el: el, attrs: [] };
        for (var i = 0; i < el.attributes.length; i++) { s.attrs.push([el.attributes[i].name, el.attributes[i].value]); }
        if (/^(INPUT|TEXTAREA)$/.test(el.nodeName)) {
          if (/^(checkbox|radio)$/.test(el.type)) { s.checked = el.checked; } else { s.value = el.value; }
        } else if (el.id && !el.querySelector("[id]")) { s.html = el.innerHTML; if (el.nodeName === "SELECT") { s.value = el.value; } }
        viewSnap.push(s);
      });
    });
  }
  function restoreViews() {
    // D'abord le contenu des éléments sans descendant nommé, puis les attributs de tous.
    viewSnap.forEach(function (s) { if (s.html !== undefined && s.el.innerHTML !== s.html) { s.el.innerHTML = s.html; } });
    viewSnap.forEach(function (s) {
      var el = s.el, keep = {};
      if (!el.isConnected) { return; }
      s.attrs.forEach(function (a) { keep[a[0]] = true; if (el.getAttribute(a[0]) !== a[1]) { el.setAttribute(a[0], a[1]); } });
      Array.prototype.slice.call(el.attributes).forEach(function (a) { if (!keep[a.name]) { el.removeAttribute(a.name); } });
      if (s.value !== undefined) { el.value = s.value; }
      if (s.checked !== undefined) { el.checked = s.checked; }
    });
    document.title = viewTitle;
  }
  var FILE_PATH = /^\/(api|i18n)\/|\.[a-z0-9]{2,5}$/i;
  function canSoftNav(u) {
    if (u.origin !== location.origin || !sessionReady || lost || FILE_PATH.test(u.pathname)) { return false; }
    var p = u.pathname.replace(/\/$/, "");
    if (p === "/connexion" || p === "/mot-de-passe" || (me && me.mustChange)) { return false; }
    if (authOn && !me && PUBLIC_PATHS.indexOf(p) < 0) { return false; }
    // Le studio et l'en-tête : quittés avec des modifications non enregistrées,
    // un vrai chargement (et son avertissement) ; rouverts, un état neuf.
    if ((editorView && ed.dirty) || (lhModel && lh.dirty)) { return false; }
    if ((edUsed && /^\/(nouveau-domaine|domaines\/[^/]+\/modifier)$/.test(p)) || (lhUsed && /\/en-tete$/.test(p))) { return false; }
    // Une ancre vers une autre page : le navigateur sait y défiler une fois chargée.
    if (u.hash && u.pathname !== location.pathname) { return false; }
    return true;
  }
  function navigate(url, opts) {
    opts = opts || {};
    var u = new URL(url, location.href);
    if (!canSoftNav(u)) {
      if (opts.pop) { location.reload(); } else if (opts.replace) { location.replace(u.href); } else { location.assign(u.href); }
      return;
    }
    var t0 = performance.now();
    if (!opts.pop) {
      history.replaceState({ y: window.scrollY }, "");
      history[opts.replace ? "replaceState" : "pushState"]({ y: 0 }, "", u.pathname + u.search + u.hash);
    }
    renderedKey = location.pathname + location.search;
    navGen++;
    live.pending = null;
    psiBefore = [];
    if ($("modal").open) { $("modal").close(); }
    if ($("cmdk").open) { $("cmdk").close(); }
    parseLocation();
    state = freshState();
    lastWrite = Promise.resolve();
    tableQueue = Promise.resolve();
    domain = null;
    pubLast = null;
    document.body.classList.remove("dossier-locked");
    restoreViews();
    hideViews();
    setNav("");
    if (me) { applyPermissions(); }
    dispatch();
    var y = opts.pop && history.state && history.state.y || 0;
    window.scrollTo(0, y);
    // Le lecteur d'écran annonce le nouvel écran (son nom), comme un chargement.
    var view = document.querySelector("main:not([hidden])");
    if (view && !u.hash) { view.setAttribute("tabindex", "-1"); view.focus({ preventScroll: true }); }
    if (u.hash) { var target = document.getElementById(u.hash.slice(1)); if (target) { target.scrollIntoView(); } }
    document.documentElement.setAttribute("data-nav-ms", String(Math.round(performance.now() - t0)));
    navReady(t0, navGen);
  }
  // Le temps jusqu'à l'écran rempli (les données de Pharo arrivées).
  function navReady(t0, gen) {
    requestAnimationFrame(function check() {
      if (gen !== navGen) { return; }
      if (busy > 0) { requestAnimationFrame(check); return; }
      document.documentElement.setAttribute("data-nav-ready-ms", String(Math.round(performance.now() - t0)));
    });
  }
  window.addEventListener("click", function (e) {
    if (e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) { return; }
    var a = e.target.closest && e.target.closest("a[href]");
    if (!a || (a.target && a.target !== "_self") || a.hasAttribute("download")) { return; }
    var u = new URL(a.href, location.href);
    if (u.pathname === location.pathname && u.search === location.search && u.hash) { return; }
    if (!canSoftNav(u)) { return; }
    e.preventDefault();
    navigate(u.href);
  });
  if ("scrollRestoration" in history) { history.scrollRestoration = "manual"; }
  window.addEventListener("popstate", function () {
    if (location.pathname + location.search === renderedKey) { return; }
    navigate(location.href, { pop: true });
  });

  // M10 : d'abord, qui est connecté ?
  snapshotViews();
  sessionKnown = get("/api/session");
  sessionKnown.then(function (s) {
    if (s.offline || s.error) { route(); return; }
    authOn = !!s.authentication;
    me = s.user;
    // La langue gardée avec le compte l'emporte sur celle du navigateur.
    // Elle s'applique sur place, sans recharger la page.
    if (me && me.language && me.language !== lang) { applyLanguage(me.language); }
    if (authOn && !me) {
      if (!s.setup && PUBLIC_PATHS.indexOf(path) >= 0) { loadPublic(path); return; }
      showPublicChrome();
      showAuth(s.setup ? "setup" : "login");
      return;
    }
    if (me && me.mustChange) { showAuth("password", null, true); return; }
    applyPermissions();
    sessionReady = true;
    dispatch();
    liveStart();
  });
  /* Le canal en direct. Pharo prévient la page dès que quelque chose
     change : une autre personne, un autre onglet, ou vous-même dans le
     Playground (moteur Ψ, code recompilé, AXPLLive changed). L'écran se
     remet à jour seul, sans clic et sans recharger la page. Pendant une
     saisie (champ actif, fenêtre ouverte, modification pas enregistrée),
     il attend qu'elle soit finie : on ne touche pas à ce que vous tapez.
     Un onglet caché n'écoute pas (le navigateur limite les connexions) :
     il rattrape tout en revenant. */
  var live = { v: -1, epoch: null, ctl: null, pending: null, timer: 0, failures: 0, gen: 0 };
  // Les pages qui sont des éditeurs : on ne les remplace pas sous vos yeux.
  var LIVE_EDITORS = ["/espace/modifier", "/site/modifier", "/parametres"];
  function liveStart() {
    if (live.ctl || document.visibilityState === "hidden" || lost || (authOn && !me)) { return; }
    var ctl = live.ctl = new AbortController();
    fetch("/api/live?since=" + live.v, { signal: ctl.signal, cache: "no-store", headers: { "X-AXPL-Tab": TAB } }).then(function (r) {
      if (!r.ok) { throw r.status; }
      return r.json();
    }).then(function (r) {
      live.ctl = null;
      live.failures = 0;
      var first = live.epoch === null, restarted = !first && r.epoch !== live.epoch;
      live.v = r.version;
      live.epoch = r.epoch;
      document.documentElement.setAttribute("data-live", "on");
      if (!first) {
        if (restarted || r.missed) { liveQueue({ kind: "pharo" }); }
        (r.events || []).forEach(function (e) { if (e.origin !== TAB) { liveQueue(e); } });
      }
      // La première réponse donne la version ; l'écoute commence quand la
      // page a fini de charger (rien n'est perdu : elle reprend à cette version).
      if (first) { setTimeout(liveStart, 1500); } else { liveStart(); }
    }, function (err) {
      live.ctl = null;
      if (ctl.signal.aborted) { return; }
      document.documentElement.setAttribute("data-live", "off");
      // 401 : la session a pris fin (géré ailleurs) ; 404 : un Pharo sans canal en direct.
      if (err === 401 || err === 404) { return; }
      live.failures++;
      setTimeout(liveStart, Math.min(30000, 500 * Math.pow(2, live.failures)));
    });
  }
  document.addEventListener("visibilitychange", function () {
    if (document.visibilityState === "hidden") {
      if (live.ctl) { live.ctl.abort(); live.ctl = null; }
    } else if (sessionReady) {
      liveStart();
    }
  });
  // Cet événement concerne-t-il l'écran ouvert ?
  function liveRelevant(e) {
    if (e.kind !== "web" || !e.path) { return true; }
    if (dossierId) {
      var m = /^\/api\/dossiers\/([^/]+)/.exec(e.path);
      if (m) { return m[1] === dossierId; }
      return /^\/api\/(domains|models|sectors|settings|currencies)\b/.test(e.path);
    }
    return true;
  }
  function liveQueue(e) {
    if (!liveRelevant(e)) { return; }
    (live.pending = live.pending || []).push(e);
    liveApply();
  }
  function liveBlocked() {
    if ($("modal").open || $("cmdk").open || busy > 0) { return true; }
    if ((editorView && ed.dirty) || (lhModel && lh.dirty)) { return true; }
    var a = document.activeElement;
    return !!(a && a.closest && a.closest("main") && a.matches("input,textarea,select,[contenteditable=true]"));
  }
  function liveApply() {
    clearTimeout(live.timer);
    if (!live.pending) { return; }
    if (liveBlocked()) { live.timer = setTimeout(liveApply, 300); return; }
    var events = live.pending, last = events[events.length - 1];
    live.pending = null;
    if (LIVE_EDITORS.indexOf(path) >= 0) { return; }
    // Le dossier ouvert vient d'être supprimé ailleurs : on le dit, sans le redemander à Pharo.
    var gone = dossierId && events.filter(function (e) { return e.method === "DELETE" && e.path === "/api/dossiers/" + dossierId; })[0];
    if (gone) {
      if (a4View) { $("a4View").innerHTML = ""; $("a4View").hidden = true; $("formView").hidden = false; }
      showMissing(gone.by ? "Ce dossier vient d’être supprimé par " + gone.by + "." : "Ce dossier vient d’être supprimé.");
      return;
    }
    var t0 = performance.now(), y = window.scrollY, gen = navGen;
    // Le bouton qui avait le focus le retrouve, s'il existe encore.
    var focusId = document.activeElement && document.activeElement !== document.body ? document.activeElement.id : "";
    live.quiet = true;
    if (PUBLIC_PATHS.indexOf(path) >= 0 || LIVE_DISPATCH.indexOf(path) >= 0 || /^\/domaines\/[^/]+\/versions$/.test(path)) {
      dispatch();
    } else {
      reloadView();
    }
    requestAnimationFrame(function done() {
      if (gen !== navGen) { live.quiet = false; return; }
      if (busy > 0) { requestAnimationFrame(done); return; }
      live.quiet = false;
      if (Math.abs(window.scrollY - y) > 2) { window.scrollTo(0, y); }
      if (focusId && (!document.activeElement || document.activeElement === document.body) && $(focusId)) { $(focusId).focus({ preventScroll: true }); }
      document.documentElement.setAttribute("data-live-ms", String(Math.round(performance.now() - t0)));
      document.documentElement.setAttribute("data-live-v", String(last.v || live.v));
      liveNote(last.text ? "Pharo, en direct : " + last.text
        : last.by ? "Mis à jour en direct : modification de " + last.by + "."
        : "Mis à jour en direct depuis Pharo.");
    });
  }
  // Une pastille discrète, à part des messages : elle ne les remplace pas.
  // text : un texte, ou plusieurs (chacun traduit à part).
  function liveNote(text) {
    var n = $("liveNote");
    n.innerHTML = [].concat(text).filter(Boolean).map(function (t) { return "<span>" + esc(t) + "</span>"; }).join(" ");
    n.hidden = false;
    clearTimeout(liveNote.timer);
    liveNote.timer = setTimeout(function () { n.hidden = true; }, 3500);
  }
  // Les écrans de dispatch() qui se rechargent tels quels.
  var LIVE_DISPATCH = ["/espace", "/demandes", "/utilisateurs", "/journal", "/tableau-de-bord", "/recherche", "/organisations"];

  // L'écran de l'adresse courante (au chargement, puis à chaque navigation sur place).
  function dispatch() {
    try {
      var t = sessionStorage.getItem("axpl-toast");
      if (t) { sessionStorage.removeItem("axpl-toast"); toast(t); }
    } catch { /* stockage indisponible */ }
    if (authOn && !me) { loadPublic(path); return; }
    if (path === "/connexion") { location.replace("/espace"); return; }
    if (path === "/mot-de-passe") { showAuth("password"); return; }
    if (PUBLIC_PATHS.indexOf(path) >= 0) { loadPublic(path); return; }
    if (path === "/espace") { loadPortal(); return; }
    if (path === "/espace/modifier") { loadPortalEditor(); return; }
    if (path === "/site/modifier") { loadSiteEditor(); return; }
    if (path === "/demandes") { loadRequests(); return; }
    if (path === "/utilisateurs") { loadUsers(); return; }
    if (path === "/journal") { loadJournal(); return; }
    if (path === "/tableau-de-bord") { loadDashboard(); return; }
    if (path === "/recherche") { loadSearch(); return; }
    if (path === "/parametres") { loadSettings(); return; }
    if (path === "/organisations") { loadOrganisations(); return; }
    var versionsMatch = /^\/domaines\/([^/]+)\/versions$/.exec(path);
    if (versionsMatch) { loadVersions(decodeURIComponent(versionsMatch[1])); return; }
    route();
  }
})();
