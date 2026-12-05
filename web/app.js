(function () {
  "use strict";
  var EYE = "<svg aria-hidden=\"true\" width=\"16\" height=\"16\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 3l18 18\"/><path d=\"M10.6 10.6a2 2 0 0 0 2.8 2.8\"/><path d=\"M9.4 5.2A9.9 9.9 0 0 1 12 5c6.5 0 10 7 10 7a17 17 0 0 1-3.1 3.9\"/><path d=\"M6.1 6.1C3.4 7.9 2 12 2 12s3.5 7 10 7a9.6 9.6 0 0 0 5.9-2.1\"/></svg>";
  var TYPES = { string: "Texte", number: "Nombre", boolean: "Oui / Non", date: "Date", select: "Liste", password: "Mot de passe" };
  var state = { level: null, requiredOnly: false, data: null, focus: null, errors: {} };
  var $ = function (id) { return document.getElementById(id); };
  // Adresse de la page : /  (les dossiers)  ou  /dossiers/<nom>  (un dossier).
  // Adresses : /  (les domaines métier)  ·  /domaines/<Classe>  (ses dossiers)  ·  /dossiers/<nom>
  var match = /^\/dossiers\/([^/]+)\/?$/.exec(location.pathname);
  var a4Match = /^\/dossiers\/([^/]+)\/a4\/?$/.exec(location.pathname);
  var a4View = !!a4Match;
  var dossierId = match ? decodeURIComponent(match[1]) : (a4Match ? decodeURIComponent(a4Match[1]) : null);
  var domainMatch = /^\/domaines\/([^/]+)\/?$/.exec(location.pathname);
  var domainId = domainMatch ? decodeURIComponent(domainMatch[1]) : null;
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
    var ctl = new AbortController();
    var timer = setTimeout(function () { ctl.abort(); }, 10000);
    var opts = { method: method, signal: ctl.signal };
    if (body !== undefined) { opts.headers = { "Content-Type": "application/json" }; opts.body = JSON.stringify(body); }
    setBusy(1);
    return fetch(path, opts).then(function (r) {
      goOnline();
      // Dire quelle adresse a échoué : un 404 vient souvent d'une page plus
      // récente (ou plus ancienne) que le code AXΨL chargé dans Pharo.
      return r.json().catch(function () {
        return { error: "Réponse inattendue de Pharo (" + r.status + ") pour " + method + " " + path.split("?")[0]
          + (r.status === 404 ? ". Rechargez la page (Ctrl+Maj+R) ; si cela continue, rechargez AXΨL dans Pharo." : ".") };
      });
    }, function () {
      goOffline();
      return { offline: true, error: OFFLINE };
    }).finally(function () { clearTimeout(timer); setBusy(-1); });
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

  function inputFor(f, id) {
    var err = state.errors[f.label] ? " err" : "";
    var v = f.value == null ? "" : f.value;
    if (f.type === "boolean") {
      return "<label class=\"check\"><input id=\"" + id + "\" type=\"checkbox\" data-label=\"" + esc(f.label) + "\"" + (f.value === true ? " checked" : "") + ">Oui</label>";
    }
    if (f.type === "select") {
      var opts = "<option value=\"\">Choisir…</option>" + f.options.map(function (o) {
        return "<option" + (o === f.value ? " selected" : "") + ">" + esc(o) + "</option>";
      }).join("");
      return "<select class=\"in" + err + "\" id=\"" + id + "\" data-label=\"" + esc(f.label) + "\">" + opts + "</select>";
    }
    var type = { number: "number", date: "date", password: "password" }[f.type] || "text";
    return "<input class=\"in" + err + "\" id=\"" + id + "\" type=\"" + type + "\" value=\"" + esc(v) + "\" data-label=\"" + esc(f.label) + "\""
      + (f.required ? " placeholder=\"Obligatoire\"" : "") + (err ? " aria-invalid=\"true\"" : "") + ">";
  }

  function renderSections() {
    var d = state.data, simple = d.level === d.levels[0];
    return d.sections.map(function (title) {
      var fields = d.fields.filter(function (f) { return (f.section || d.defaultSection) === title; });
      var hidden = d.hidden.filter(function (h) { return (h.section || d.defaultSection) === title; });
      if (!fields.length && !hidden.length) { return ""; }
      var total = fields.length + hidden.length;
      var count = hidden.length ? fields.length + " sur " + total : total + (total > 1 ? " champs" : " champ");
      var cells = fields.map(function (f) {
        var i = d.fields.indexOf(f), id = "f" + i, sel = f.label === state.focus;
        var expl = f.explanations[d.level] || "";
        var below = state.errors[f.label]
          ? "<p class=\"error\" role=\"alert\">" + esc(state.errors[f.label]) + "</p>"
          : (simple && expl ? "<p class=\"help\">" + esc(expl) + "</p>" : "");
        return "<div class=\"cell" + (sel ? " sel" : "") + "\" data-focus=\"" + esc(f.label) + "\">"
          + "<div class=\"lrow\"><label for=\"" + id + "\">" + esc(f.label) + "</label>"
          + (f.required ? "<span class=\"req\" title=\"Obligatoire\">*</span>" : "")
          + "<button type=\"button\" class=\"why\" data-why=\"" + esc(f.label) + "\" aria-expanded=\"" + sel + "\">Pourquoi ?</button></div>"
          + inputFor(f, id) + below
          + "<div class=\"inline\"><strong>" + esc(cap(d.level)) + " :</strong> " + esc(expl || "Pas d’explication pour ce niveau.") + "</div>"
          + "</div>";
      }).join("");
      var groups = {};
      hidden.forEach(function (h) { (groups[h.reason] = groups[h.reason] || []).push(h.label); });
      var notes = Object.keys(groups).map(function (r) {
        return "<p class=\"note\">" + EYE + "<span><b>" + esc(groups[r].join(", ")) + "</b> — " + esc(r) + "</span></p>";
      }).join("");
      return "<section class=\"card\" aria-label=\"" + esc(title) + "\"><header><h2>" + esc(title) + "</h2><span class=\"count\">" + count + "</span></header>"
        + (cells ? "<div class=\"grid\">" + cells + "</div>" : "")
        + (notes ? "<div class=\"hidden-notes" + (cells ? " sep" : "") + "\">" + notes + "</div>" : "")
        + "</section>";
    }).join("");
  }

  function renderSide() {
    var d = state.data, f = field(state.focus);
    var psiOn = d.psi;
    var html = "";
    if (f) {
      var badges = "<span class=\"badge" + (f.required ? " req" : "") + "\">" + (f.required ? "Obligatoire" : "Facultatif") + "</span>"
        + "<span class=\"badge\">" + esc(TYPES[f.type] || f.type) + "</span>"
        + "<span class=\"badge\">Dès le niveau " + esc(cap(f.requiredLevel)) + "</span>"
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
      + (psiOn ? "" : "<p class=\"small\">Réservé au niveau " + esc(cap(d.levels[d.levels.length - 1])) + ".</p>")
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
    $("count").textContent = d.context + " · " + d.fields.length + " champs affichés, " + d.hidden.length + " masqués";
    renderDossierState(d.dossier);
    $("a4Link").href = dossierUrl(dossierId) + "/a4?level=" + encodeURIComponent(d.level);
    if (d.dossier && d.dossier.model) {
      $("crumbDomain").textContent = d.title;
      $("crumbDomain").href = domainUrl(d.dossier.model);
    }
    $("title").textContent = d.title;
    document.title = d.title + " — AXΨL";
    $("sections").innerHTML = renderSections();
    $("side").innerHTML = renderSide();
    renderStatus();
    // Tout apparaît d'un coup, à la place des blocs de chargement : rien ne bouge.
    $("formLoading").hidden = true;
    $("formContent").hidden = false;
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

  function write(el) {
    var label = el.getAttribute("data-label"), f = field(label), value;
    if (el.type === "checkbox") { value = el.checked; }
    else if (f.type === "number") { value = el.value === "" ? null : Number(el.value); }
    else if (f.type === "select" || f.type === "date") { value = el.value === "" ? null : el.value; }
    else { value = el.value; }
    post(api("field"), { label: label, value: value }).then(function (r) {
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
      if (r.error) { state.errors[label] = r.error; } else { delete state.errors[label]; f.value = value; markUnsaved(); }
      el.classList.toggle("err", !!r.error);
      if (r.error) {
        el.setAttribute("aria-invalid", "true");
        var p = document.createElement("p");
        p.className = "error"; p.setAttribute("role", "alert"); p.textContent = r.error;
        el.closest(".check") ? el.closest(".check").after(p) : el.after(p);
      } else {
        el.removeAttribute("aria-invalid");
        var expl = f.explanations[state.data.level];
        if (state.data.level === state.data.levels[0] && expl) {
          var h = document.createElement("p"); h.className = "help"; h.textContent = expl;
          el.closest(".check") ? el.closest(".check").after(h) : el.after(h);
        }
      }
      renderStatus();
    });
  }

  function psi(path, body, done) {
    post(api(path), body).then(function (r) {
      if (r.error) { toast("Ψ refusé : " + r.error); return; }
      if (done) { toast(done); }
      load();
    });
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
        if (v && v.label !== f.label) { state.focus = v.label; psi("psi/rename", { oldLabel: f.label, newLabel: v.label }, "Ψ : « " + f.label + " » s’appelle maintenant « " + v.label + " »."); }
      });
    } else if (cmd === "level") {
      ask({ title: "Changer le niveau", text: "À partir de quel niveau « " + f.label + " » est-il visible ?", submit: "Changer",
        fields: [{ name: "level", label: "Visible à partir du niveau", kind: "select", options: levelChoices(), value: f.requiredLevel }] }).then(function (v) {
        if (v && v.level !== f.requiredLevel) { psi("psi/set-level", { label: f.label, level: v.level }, "Ψ : « " + f.label + " » est visible à partir du niveau " + cap(v.level) + "."); }
      });
    } else if (cmd === "explain") {
      ask({ title: "Modifier l’explication", text: "« Pourquoi ce champ ? » pour « " + f.label + " ».", submit: "Enregistrer",
        fields: [
          { name: "level", label: "Pour le niveau", kind: "select", options: levelChoices().concat([["*", "Tous les niveaux"]]), value: d.level },
          { name: "text", label: "Explication", kind: "textarea", value: f.explanations[d.level] || "" }] }).then(function (v) {
        if (!v) { return; }
        var body = { label: f.label, text: v.text };
        if (v.level !== "*") { body.level = v.level; }
        psi("psi/explain", body, "Ψ : explication mise à jour.");
      });
    } else if (cmd === "remove") {
      ask({ title: "Supprimer « " + f.label + " » ?", text: "Ψ retire ce champ du modèle. Vous pourrez l’annuler avec « Annuler la dernière modification ».", submit: "Supprimer", danger: true })
        .then(function (v) { if (v) { psi("psi/remove-field", { label: f.label }, "Ψ : champ « " + f.label + " » supprimé."); } });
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
        psi("psi/create-field", body, "Ψ : champ « " + v.label + " » créé.");
      });
    } else if (cmd === "undo") {
      post(api("psi/undo")).then(function (r) {
        if (r.error) { toast(r.error); return; }
        toast("Ψ annulé : " + r.undone);
        load();
      });
    }
  }

  document.addEventListener("click", function (e) {
    var t = e.target.closest("[data-level],[data-why],[data-cmd],[data-focus]");
    if (!t) { return; }
    if (t.hasAttribute("data-level")) { state.level = t.getAttribute("data-level"); load(); }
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
    else if (e.target.hasAttribute("data-label")) { write(e.target); }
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
        location.assign(dossierUrl(r.id) + "?level=" + encodeURIComponent(state.level));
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
    var ok = info.saved && !info.unsaved;
    box.querySelector(".dot").classList.toggle("ok", ok);
    $("dossierText").textContent = ok ? "Enregistré" : (info.saved ? "Modifications non enregistrées" : "Pas encore enregistré");
  }
  function markUnsaved() {
    if (state.data && state.data.dossier) { state.data.dossier.unsaved = true; renderDossierState(state.data.dossier); }
  }
  function showMissing(message) {
    $("formView").innerHTML = "<div class=\"empty\"><p>" + esc(message) + "</p><a class=\"primary linkbtn\" href=\"/\">Voir les dossiers</a></div>";
    $("bar").hidden = true;
  }

  /* Accueil : la liste des dossiers. */
  /* Domaines métier : les classes qui déclarent descriptionForAXPL (les
     « modèles » du serveur). On choisit le domaine avant de créer un dossier. */
  function stateBadge(d) {
    return d.saved && !d.unsaved ? "<span class=\"state\">Enregistré</span>"
      : "<span class=\"state warn\">" + (d.saved ? "Modifié" : "Non enregistré") + "</span>";
  }
  function plural(n, one, many) { return n + " " + (n > 1 ? many : one); }

  function loadDomains() {
    return Promise.all([get("/api/models"), get("/api/dossiers")]).then(function (res) {
      var models = res[0], list = res[1];
      if (models.offline || list.offline) { $("homeCount").textContent = "Pharo ne répond pas"; return; }
      if (models.error || list.error) { toast(models.error || list.error); return; }
      $("homeCount").textContent = models.length
        ? plural(models.length, "domaine", "domaines") + " · choisissez-en un pour voir ou créer ses dossiers"
        : "Aucune classe ne déclare descriptionForAXPL";
      var unread = list.filter(function (d) { return !d.model; }).length;
      $("dossierList").innerHTML = "<ul class=\"domains\">" + models.map(function (m) {
        var count = list.filter(function (d) { return d.model === m.model; }).length;
        return "<li><a class=\"domain\" href=\"" + esc(domainUrl(m.model)) + "\"><span class=\"dtitle\">" + esc(m.title) + "</span>"
          + "<span class=\"dclass\">" + esc(m.model) + "</span>"
          + "<span class=\"dmeta\">" + plural(m.fields, "champ", "champs") + " · " + plural(count, "dossier", "dossiers") + "</span></a></li>";
      }).join("") + "</ul>"
        + (unread ? "<p class=\"note-unread\">" + plural(unread, "dossier n’a", "dossiers n’ont") + " pas pu être lu(s) (classe absente de cette image).</p>" : "");
    });
  }

  var domain = null;
  function loadDomain() {
    return Promise.all([get("/api/models"), get("/api/dossiers")]).then(function (res) {
      var models = res[0], list = res[1];
      if (models.offline || list.offline) { $("homeCount").textContent = "Pharo ne répond pas"; return; }
      if (models.error || list.error) { toast(models.error || list.error); return; }
      domain = models.filter(function (m) { return m.model === domainId; })[0] || null;
      if (!domain) {
        $("homeTitle").textContent = "Domaine inconnu";
        $("homeCount").textContent = domainId;
        $("newDossier").hidden = true;
        $("dossierList").innerHTML = "<div class=\"empty\"><p>Aucune classe « " + esc(domainId) + " » ne déclare descriptionForAXPL dans cette image.</p>"
          + "<a class=\"primary linkbtn\" href=\"/\">Voir les domaines</a></div>";
        return;
      }
      var shown = list.filter(function (d) { return d.model === domain.model; });
      $("homeTitle").textContent = domain.title;
      $("homeCrumbName").textContent = domain.title;
      document.title = domain.title + " — AXΨL";
      $("homeCount").textContent = domain.model + " · " + (shown.length ? plural(shown.length, "dossier", "dossiers") : "aucun dossier pour l’instant");
      $("newDossier").hidden = false;
      $("dossierList").innerHTML = shown.length
        ? "<ul class=\"dlist\">" + shown.map(function (d) {
            return "<li><a class=\"dname\" href=\"" + esc(dossierUrl(d.id)) + "\">" + esc(d.id) + "</a>" + stateBadge(d)
              + "<button type=\"button\" class=\"ghost small\" data-delete=\"" + esc(d.id) + "\" aria-label=\"Supprimer le dossier " + esc(d.id) + "\">Supprimer</button></li>";
          }).join("") + "</ul>"
        : "<div class=\"empty\"><p>Créez le premier dossier de ce domaine.</p><button type=\"button\" class=\"primary\" data-new>Nouveau dossier</button></div>";
    });
  }
  function reloadView() {
    if (a4View) { return loadA4(); }
    if (dossierId) { return load(); }
    return domainId ? loadDomain() : loadDomains();
  }
  function newDossier() {
    if (!domain) { return; }
    ask({ title: "Nouveau dossier", text: "Domaine : " + domain.title + ". Un formulaire vide, que vous enregistrerez ensuite.", submit: "Créer",
      fields: [{ name: "name", label: "Nom du dossier", required: true, hint: "Par exemple : dupont-2026. Pas de / \\ : dans le nom." }] }).then(function (v) {
      if (!v) { return; }
      post("/api/dossiers", { name: v.name, model: domain.model }).then(function (r) {
        if (r.error) { toast(r.error); return; }
        location.assign(dossierUrl(r.id));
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
  var a4 = { level: "simple", blank: false, expl: true, trace: false, sign: true };
  function readA4Options() {
    var q = new URLSearchParams(location.search);
    a4.level = q.get("level") || "simple";
    a4.blank = q.get("vierge") === "1";
    a4.expl = q.get("explications") !== "0";
    a4.trace = q.get("trace") === "1";
    a4.sign = q.get("signature") !== "0";
  }
  function writeA4Options() {
    var q = new URLSearchParams();
    q.set("level", a4.level);
    if (a4.blank) { q.set("vierge", "1"); }
    if (!a4.expl) { q.set("explications", "0"); }
    if (a4.trace) { q.set("trace", "1"); }
    if (!a4.sign) { q.set("signature", "0"); }
    history.replaceState(null, "", location.pathname + "?" + q.toString());
  }
  function frDate(iso) {
    var m = /^(\d{4})-(\d{2})-(\d{2})/.exec(iso || "");
    return m ? m[3] + "/" + m[2] + "/" + m[1] : iso;
  }
  function frDateTime(text) {
    var d = new Date(text);
    return isNaN(d.getTime()) ? text : d.toLocaleString("fr-FR", { dateStyle: "short", timeStyle: "short" });
  }
  function a4Value(f) {
    var v = f.value;
    if (a4.blank) {
      if (f.type === "boolean") { return "<span class=\"box\">☐ Oui</span><span class=\"box\">☐ Non</span>"; }
      if (f.type === "select") { return f.options.map(function (o) { return "<span class=\"box\">☐ " + esc(o) + "</span>"; }).join(" "); }
      if (f.type === "date") { return "____ / ____ / ________"; }
      return "<span class=\"line\"><span class=\"sr-only\">À remplir</span></span>";
    }
    if (f.type === "boolean") { return v === true ? "<span class=\"box\">☑ Oui</span><span class=\"box\">☐ Non</span>" : "<span class=\"box\">☐ Oui</span><span class=\"box\">☑ Non</span>"; }
    if (v === null || v === undefined || v === "") { return "<span class=\"empty-val\">Non renseigné</span>"; }
    if (f.type === "date") { return esc(frDate(v)); }
    if (f.type === "password") { return "••••••"; }
    return esc(v);
  }
  function renderA4(d, trace) {
    var today = new Date().toLocaleDateString("fr-FR");
    var info = d.dossier || {};
    var status = a4.blank ? "Formulaire vierge" : (info.saved && !info.unsaved ? "Dossier enregistré" : "Dossier non enregistré");
    var sections = d.sections.map(function (title) {
      var fields = d.fields.filter(function (f) { return (f.section || d.defaultSection) === title; });
      var hidden = d.hidden.filter(function (h) { return (h.section || d.defaultSection) === title; });
      if (!fields.length) { return ""; }
      var rows = fields.map(function (f) {
        var expl = a4.expl && f.explanations[d.level] ? "<span class=\"a4expl\">" + esc(f.explanations[d.level]) + "</span>" : "";
        return "<tr><th scope=\"row\">" + esc(f.label) + (f.required ? " <span class=\"lvl\">obligatoire</span>" : "") + expl + "</th><td>" + a4Value(f) + "</td></tr>";
      }).join("");
      var note = hidden.length ? "<p class=\"hidden-line\">Non imprimés à ce niveau : " + esc(hidden.map(function (h) { return h.label; }).join(", ")) + ".</p>" : "";
      return "<section><h2>" + esc(title) + "</h2><table>" + rows + "</table>" + note + "</section>";
    }).join("");
    var sign = a4.sign ? "<div class=\"sign\"><div class=\"place\">Fait à ______________________, le ____ / ____ / ________</div>"
      + "<div>Signature de la personne concernée</div><div>Signature du responsable</div></div>" : "";
    var annex = "";
    if (a4.trace) {
      annex = "<section class=\"annex\"><h2>Annexe — modifications du modèle (Ψ)</h2>" + (trace.length
        ? "<table><tr><th scope=\"col\">Date</th><th scope=\"col\">Modification</th></tr>" + trace.map(function (t) {
            return "<tr><td>" + esc(frDateTime(t.timestamp)) + "</td><td>" + esc(t.action) + "</td></tr>";
          }).join("") + "</table>"
        : "<p>Aucune modification du modèle : le formulaire est celui déclaré par la classe.</p>") + "</section>";
    }
    $("paper").innerHTML = "<article class=\"sheet\" aria-label=\"Feuille A4\">"
      + "<h1>" + esc(d.title) + "</h1>"
      + "<p class=\"meta\">" + (a4.blank ? "" : "Dossier : <strong>" + esc(dossierId) + "</strong> · ") + "Niveau " + esc(cap(d.level))
      + " · " + status + " · Imprimé le " + today + "</p><hr class=\"rule\">"
      + sections + sign
      + "<p class=\"foot\">Document produit par AXΨL à partir de la description du domaine " + esc(d.object) + "."
      + (a4.blank ? "" : " " + d.fields.length + " champ(s) imprimé(s), " + d.hidden.length + " masqué(s) à ce niveau.") + "</p>"
      + annex + "</article>";
  }
  function loadA4() {
    writeA4Options();
    $("a4Levels").innerHTML = ["simple", "base", "expert"].map(function (lv) {
      return "<button type=\"button\" data-a4level=\"" + lv + "\" aria-pressed=\"" + (lv === a4.level) + "\">" + cap(lv) + "</button>";
    }).join("");
    $("a4Blank").checked = a4.blank;
    $("a4Expl").checked = a4.expl;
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
      document.title = "Aperçu A4 — " + dossierId + " — AXΨL";
      $("a4CrumbDossier").textContent = dossierId;
      $("a4CrumbDossier").href = dossierUrl(dossierId) + "?level=" + encodeURIComponent(a4.level);
      $("a4Back").href = dossierUrl(dossierId) + "?level=" + encodeURIComponent(a4.level);
      if (d.dossier && d.dossier.model) {
        $("a4CrumbDomain").textContent = d.title;
        $("a4CrumbDomain").href = domainUrl(d.dossier.model);
      }
      renderA4(d, trace);
    });
  }
  function showMissingIn(id, message) {
    $(id).innerHTML = "<div class=\"empty\"><p>" + esc(message) + "</p><a class=\"primary linkbtn\" href=\"/\">Voir les domaines</a></div>";
  }
  document.addEventListener("click", function (e) {
    var b = e.target.closest("[data-a4level]");
    if (b) { a4.level = b.getAttribute("data-a4level"); loadA4(); }
  });
  [["a4Blank", "blank"], ["a4Expl", "expl"], ["a4Trace", "trace"], ["a4Sign", "sign"]].forEach(function (pair) {
    $(pair[0]).addEventListener("change", function (e) { a4[pair[1]] = e.target.checked; loadA4(); });
  });
  $("a4Print").addEventListener("click", function () { window.print(); });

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

  if (a4View) {
    $("a4View").hidden = false;
    readA4Options();
    loadA4();
  } else if (dossierId) {
    $("formView").hidden = false;
    $("bar").hidden = false;
    $("crumbName").textContent = dossierId;
    state.level = new URLSearchParams(location.search).get("level") || "simple";
    load();
  } else {
    $("homeView").hidden = false;
    if (domainId) {
      $("homeCrumb").hidden = false;
      loadDomain();
    } else {
      $("navDomaines").setAttribute("aria-current", "page");
      document.title = "Domaines métier — AXΨL";
      loadDomains();
    }
  }
})();
