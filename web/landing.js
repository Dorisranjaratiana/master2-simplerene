/* Landing page d'AXΨL Platform (GET /decouvrir) : langue (la même que
   l'application, clé axpl-lang), thème, menu sur téléphone, maquette
   animée des trois niveaux. */
(function () {
  "use strict";
  var root = document.documentElement;
  try {
    var t = localStorage.getItem("axpl-theme");
    if (t === "light" || t === "dark") { root.setAttribute("data-theme", t); }
  } catch { /* stockage indisponible */ }
  var reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  var EN = {
    skip: "Skip to content", menu: "Menu", navLabel: "Page sections", navPillars: "Principle", navUses: "Examples", navPlans: "Plans", navFaq: "FAQ",
    langSwitch: " — read in French", langShort: "FR", signIn: "Sign in", demo: "Request a demo", how: "See how it works",
    heroTitle: "Every user sees the form for their level.",
    heroLead: "AXΨL shows each person the fields of their level (Simple, Base or Expert), explains why each field is asked, and lets an expert change the form while the application runs.",
    heroNote: "Free software (MIT licence), in French and English, installed on your own server.",
    mockTitle: "Patient record", mockLevels: "Example level", lvSimple: "Simple", lvBase: "Base", lvExpert: "Expert",
    fName: "Last name", fFirst: "First name", fBirth: "Date of birth", fBirthWhy: "Why? To compute doses by age.",
    fAddress: "Address", fInsurance: "Health insurance no.", fAllergies: "Allergies", fBlood: "Blood type", added: "added live",
    fieldsShown: "fields shown", mockCaption: "The same record at three levels. Pick a level.",
    pillarsTitle: "Four problems with business forms, four answers", pillarsSub: "Each field is described once. The four answers come from that description.",
    aTitle: "Adaptation", aPb: "A beginner sees every field the expert sees.", aText: "With AXΨL, everyone sees the fields of their level, or only the required ones when in a hurry.",
    xTitle: "Explanation", xPb: "Nobody knows why a field is asked.", xText: "Each field gives its reason, in words suited to the level. A hidden field also says why it is hidden.",
    psiTitle: "Live changes", psiPb: "Adding a field waits for a developer.", psiText: "An expert adds, renames or makes a field required while the application runs. Every change is logged and can be undone.",
    lTitle: "Low-code", lPb: "Every new document turns into an IT project.", lText: "Documents and their approval workflows are created in the browser.",
    howTitle: "From description to form",
    s1t: "Describe the fields", s1: "Name, type, level, rule and explanation, in the studio by drag and drop or from a template in the library.",
    s2t: "Open a record", s2: "The form follows the level and role of the signed-in person, on desktop as on phone.",
    s3t: "Change it live", s3: "A Ψ change shows up at once for every user and stays in the log.",
    usesTitle: "Three examples shipped with AXΨL",
    u1t: "Patient record", u1: "The front desk enters the essentials, the doctor sees the full record. During an epidemic, an expert adds “Blood type” without stopping the service.",
    u2t: "Student record", u2: "The student fills in a short enrolment; the registrar sees the full record and approves it.",
    u3t: "Administrative documents", u3: "Requests, invoices and certificates follow their workflow, print on A4 and keep their versions.",
    featTitle: "Around the forms",
    f1t: "Records and workflows", f1: "Submit, approve and reject, as a table or a kanban board.",
    f2t: "A4 preview", f2: "Every document ready to print or save as PDF.",
    f3t: "Roles and log", f3: "Every route is protected by a permission; every action is written to the audit log.",
    f4t: "Search and export", f4: "Filters, dashboard and CSV export.",
    f5t: "Two languages", f5: "French and English, as each user chooses.",
    f6t: "One Pharo server", f6: "Installed on your machines, with backup and restore.",
    plansTitle: "Plans", plansSub: "The software is free. Paid plans add setup and support; their price is quoted.",
    planFree: "Free, MIT licence", c1: "Adaptive, self-explaining forms", c2: "Live Ψ changes", c3: "You install it", planStart: "How to install it",
    planQuote: "On quotation", pr1: "Everything in Community", pr2: "Studio, template library, workflows", pr3: "Setup and support",
    e1: "Everything in Professional", e2: "Several organisations", e3: "Dedicated deployment and integrations", planContact: "Contact us",
    faqTitle: "Frequently asked questions",
    q1: "Where is our data hosted?", a1: "On your own server. AXΨL is a Pharo server you install in-house: your records never leave your organisation.",
    q2: "Do we need to know how to code?", a2: "No. Forms, documents and workflows are created in the browser. Pharo developers can also describe their own business objects.",
    q3: "What if a Ψ change is a mistake?", a3: "It is undone in one click. The log keeps who made it, when, and what changed.",
    q4: "How do we install it?", a4: "In a Pharo 13 image, load the project with Metacello, then start the web server. The step-by-step guide is in the project repository.",
    q5: "Is the interface accessible?", a5: "It works with the keyboard and a screen reader, and has a dark theme. Every version goes through an automatic accessibility check (axe and Lighthouse).",
    finalTitle: "See AXΨL on your own records", finalText: "Describe a form you use; we show it to you at three levels.",
    footTag: "Platform: adaptive, explainable forms you can change live.", footNav: "Footer links",
    footAbout: "About", footPrivacy: "Privacy", footContact: "Contact", footTop: "Back to top", footCopy: "MIT licence · ENI Fianarantsoa · 2026"
  };
  var TITLE = { fr: document.title, en: "AXΨL Platform — adaptive, explainable forms" };
  var FR = {};

  function ready(fn) {
    if (document.readyState === "loading") { document.addEventListener("DOMContentLoaded", fn); } else { fn(); }
  }

  ready(function () {
    var texts = document.querySelectorAll("[data-i18n]");
    var labels = document.querySelectorAll("[data-i18n-aria]");
    texts.forEach(function (el) { FR["t:" + el.getAttribute("data-i18n")] = el.textContent; });
    labels.forEach(function (el) { FR["a:" + el.getAttribute("data-i18n-aria")] = el.getAttribute("aria-label"); });
    var lang = "fr";
    try { lang = localStorage.getItem("axpl-lang") === "en" ? "en" : "fr"; } catch { lang = "fr"; }

    function applyLang(next) {
      lang = next;
      root.lang = lang;
      document.title = TITLE[lang];
      texts.forEach(function (el) {
        var k = el.getAttribute("data-i18n");
        el.textContent = lang === "en" && EN[k] ? EN[k] : FR["t:" + k];
      });
      labels.forEach(function (el) {
        var k = el.getAttribute("data-i18n-aria");
        el.setAttribute("aria-label", lang === "en" && EN[k] ? EN[k] : FR["a:" + k]);
      });
    }
    if (lang === "en") { applyLang("en"); }
    document.getElementById("lpLang").addEventListener("click", function () {
      var next = lang === "en" ? "fr" : "en";
      try { localStorage.setItem("axpl-lang", next); } catch { /* stockage indisponible */ }
      applyLang(next);
    });

    // Menu sur téléphone et tablette.
    var menu = document.getElementById("lpMenu"), nav = document.getElementById("lpNav");
    function setMenu(open) {
      nav.classList.toggle("open", open);
      menu.setAttribute("aria-expanded", String(open));
    }
    menu.addEventListener("click", function () { setMenu(menu.getAttribute("aria-expanded") !== "true"); });
    nav.addEventListener("click", function (e) { if (e.target.closest("a")) { setMenu(false); } });
    document.addEventListener("keydown", function (e) {
      if (e.key === "Escape" && menu.getAttribute("aria-expanded") === "true") { setMenu(false); menu.focus(); }
    });

    // Maquette : Simple → Base → Expert, en boucle tant qu'on n'a pas choisi.
    var list = document.getElementById("lpFields"), count = document.getElementById("lpCount");
    var buttons = document.querySelectorAll(".lp-seg button");
    var level = 1, timer = null;
    function show(n, animate) {
      var before = level;
      level = n;
      list.setAttribute("data-level", String(n));
      buttons.forEach(function (b) { b.setAttribute("aria-pressed", String(Number(b.getAttribute("data-level")) === n)); });
      var shown = 0;
      list.querySelectorAll("li").forEach(function (li) {
        var lv = li.classList.contains("lv3") ? 3 : li.classList.contains("lv2") ? 2 : 1;
        if (lv <= n) { shown++; }
        li.classList.remove("lp-in");
        if (animate && lv <= n && lv > before) { void li.offsetWidth; li.classList.add("lp-in"); }
      });
      count.textContent = String(shown);
    }
    buttons.forEach(function (b) {
      b.addEventListener("click", function () {
        clearInterval(timer);
        timer = null;
        show(Number(b.getAttribute("data-level")), !reduce);
      });
    });
    if (reduce) {
      show(3, false);
    } else {
      show(1, false);
      timer = setInterval(function () { show(level === 3 ? 1 : level + 1, true); }, 3200);
      document.addEventListener("visibilitychange", function () {
        if (document.hidden && timer) { clearInterval(timer); timer = null; }
      });
    }
  });
}());
