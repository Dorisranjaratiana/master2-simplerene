(function () {
  "use strict";
  var EYE = "<svg aria-hidden=\"true\" width=\"16\" height=\"16\" viewBox=\"0 0 24 24\" fill=\"none\" stroke=\"currentColor\" stroke-width=\"2\" stroke-linecap=\"round\" stroke-linejoin=\"round\"><path d=\"M3 3l18 18\"/><path d=\"M10.6 10.6a2 2 0 0 0 2.8 2.8\"/><path d=\"M9.4 5.2A9.9 9.9 0 0 1 12 5c6.5 0 10 7 10 7a17 17 0 0 1-3.1 3.9\"/><path d=\"M6.1 6.1C3.4 7.9 2 12 2 12s3.5 7 10 7a9.6 9.6 0 0 0 5.9-2.1\"/></svg>";
  var TYPES = { string: "Texte", number: "Nombre", boolean: "Oui / Non", date: "Date", select: "Liste", password: "Mot de passe" };
  var state = { level: null, requiredOnly: false, data: null, focus: null, errors: {} };
  var $ = function (id) { return document.getElementById(id); };

  function esc(s) {
    return String(s == null ? "" : s).replace(/[&<>"]/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", "\"": "&quot;" }[c];
    });
  }
  function cap(s) { return s ? s.charAt(0).toUpperCase() + s.slice(1) : ""; }
  function toast(text) {
    var t = $("toast");
    t.textContent = text;
    t.hidden = false;
    clearTimeout(toast.timer);
    toast.timer = setTimeout(function () { t.hidden = true; }, 4500);
  }
  function post(path, body) {
    return fetch(path, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body || {}) })
      .then(function (r) { return r.json(); });
  }

  function load() {
    var url = "form?level=" + encodeURIComponent(state.level) + "&requiredOnly=" + state.requiredOnly;
    return fetch(url).then(function (r) { return r.json(); }).then(function (data) {
      if (data.error) { toast(data.error); return; }
      state.data = data;
      state.errors = {};
      var labels = data.fields.map(function (f) { return f.label; });
      if (labels.indexOf(state.focus) < 0) { state.focus = labels[0] || null; }
      render();
    }).catch(function () { toast("Le serveur Pharo ne répond pas."); });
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
    var n = Object.keys(state.errors).length;
    var s = $("status");
    s.className = "status" + (n ? " bad" : "");
    s.textContent = n ? n + " saisie(s) refusée(s) (" + Object.keys(state.errors).join(", ") + ")" : "Toutes les valeurs sont valides";
    $("save").disabled = n > 0;
  }

  function render() {
    var d = state.data;
    $("levels").innerHTML = d.levels.map(function (lv) {
      return "<button type=\"button\" data-level=\"" + lv + "\" aria-pressed=\"" + (lv === d.level) + "\">" + esc(cap(lv)) + "</button>";
    }).join("");
    $("requiredOnly").checked = state.requiredOnly;
    $("count").textContent = d.context + " · " + d.fields.length + " champs affichés, " + d.hidden.length + " masqués";
    $("obj").textContent = d.object;
    $("title").textContent = d.title;
    document.title = d.title + " — AXΨL";
    $("sections").innerHTML = renderSections();
    $("side").innerHTML = renderSide();
    renderStatus();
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
    post("field", { label: label, value: value }).then(function (r) {
      if (r.error) { state.errors[label] = r.error; } else { delete state.errors[label]; f.value = value; }
      var cell = el.closest(".cell");
      var old = cell.querySelector(".error, .help");
      if (old) { old.remove(); }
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
    post(path, body).then(function (r) {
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
      post("psi/undo").then(function (r) {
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
  $("save").addEventListener("click", function () {
    post("save").then(function (r) {
      if (r.error) { toast(r.error); return; }
      toast(r.invalid && r.invalid.length
        ? "Impossible d’enregistrer, champs invalides :\n" + r.invalid.map(function (i) { return "– " + i.label + " : " + i.message; }).join("\n")
        : "Dossier valide : toutes les valeurs sont dans l’objet Pharo.");
    });
  });
  $("reset").addEventListener("click", function () {
    ask({ title: "Réinitialiser ?", text: "Repartir d’un objet vide, sans les saisies ni les modifications Ψ.", submit: "Réinitialiser", danger: true })
      .then(function (v) { if (v) { post("reset").then(function () { load(); toast("Réinitialisé."); }); } });
  });

  state.level = new URLSearchParams(location.search).get("level") || "simple";
  load();
})();
