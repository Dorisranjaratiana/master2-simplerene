/* Landing page d'AXΨL Platform (GET /decouvrir) : langue (la même que
   l'application, clé axpl-lang), thème, menu sur téléphone, maquette
   animée des trois niveaux, apparition des sections au défilement. */
(function () {
  "use strict";
  var root = document.documentElement;
  try {
    var t = localStorage.getItem("axpl-theme");
    if (t === "light" || t === "dark") { root.setAttribute("data-theme", t); }
  } catch { /* stockage indisponible */ }
  var reduce = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
  if (!reduce) { root.classList.add("js"); }

  var EN = {
    skip: "Skip to content", menu: "Menu", navLabel: "Page sections", navPillars: "Features", navUses: "Use cases", navPlans: "Plans", navFaq: "FAQ",
    langSwitch: " — read in French", langShort: "FR", signIn: "Sign in", demo: "Request a demo", how: "See how it works",
    eyebrow: "Low-code platform for business forms",
    heroTitle: "Forms that adapt, explain themselves and evolve — without a developer.",
    heroLead: "AXΨL shows each person the fields of their level, explains why each one is asked, and lets your experts change the form while the application runs.",
    proof1: "Three levels: Simple, Base, Expert", proof2: "French and English", proof3: "Open source (MIT)",
    mockTitle: "Patient record", mockLevels: "Example level", lvSimple: "Simple", lvBase: "Base", lvExpert: "Expert",
    fName: "Last name", fFirst: "First name", fBirth: "Date of birth", fBirthWhy: "Why? To compute doses by age.",
    fAddress: "Address", fInsurance: "Health insurance no.", fAllergies: "Allergies", fBlood: "Blood type", added: "added live",
    fieldsShown: "fields shown", mockCaption: "The same record, seen at three levels. Pick a level to watch the form adapt.",
    problemTitle: "One form fits nobody",
    p1t: "Too long for beginners", p1: "A front-desk agent sees 40 fields but fills in 5.",
    p2t: "Fields nobody understands", p2: "No one knows why a piece of information is asked, so it is filled in badly.",
    p3t: "Every change waits for a developer", p3: "Adding an urgent field takes days instead of minutes.",
    pillarsKicker: "The four pillars", pillarsTitle: "A, X, Ψ, L: four answers, one description", pillarsSub: "You describe each field once. AXΨL derives everything else.",
    aTitle: "Adaptation", aText: "Each user sees the fields of their level — Simple, Base or Expert — and only the required ones when in a hurry.",
    xTitle: "Explanation", xText: "Each field says why it is asked, in words suited to the level. A hidden field also explains why it is hidden.",
    psiTitle: "Live evolution", psiText: "An expert adds, renames or makes a field required while the application runs. Every change is logged and can be undone.",
    lTitle: "Low-code", lText: "Create your documents and approval workflows in the browser, without writing code.",
    howKicker: "How it works", howTitle: "Three steps, from description to form",
    s1t: "Describe your fields", s1: "Name, type, level, rule and explanation: in the studio, by drag and drop, or from a template in the library.",
    s2t: "Everyone gets their form", s2: "The form follows the level and role of the signed-in person, on desktop as on phone.",
    s3t: "Evolve it live", s3: "A Ψ change shows up at once for every user, with its trace in the audit log.",
    usesKicker: "Use cases", usesTitle: "Built for organisations that run on records",
    u1t: "Healthcare", u1: "Patient record: the front desk enters the essentials, the doctor sees the full record, and a “Blood type” field is added in the middle of an epidemic.",
    u2t: "Education", u2: "Student record: simple enrolment for the student, full tracking for the registrar, with an approval workflow.",
    u3t: "Public administration", u3: "Requests, invoices and certificates: each document follows its workflow, prints on A4 and keeps its version history.",
    featKicker: "The platform", featTitle: "Everything you need around forms",
    f1t: "Records and workflows", f1: "Submit, approve, reject, as a table or a kanban board.",
    f2t: "A4 preview", f2: "Every document ready to print or save as PDF.",
    f3t: "Roles and permissions", f3: "Every route is protected; every action is written to the audit log.",
    f4t: "Search and export", f4: "Filters, dashboard and CSV export.",
    f5t: "Bilingual", f5: "French and English, as each user chooses.",
    f6t: "100% Pharo", f6: "A single server, on your machines, with backup and restore.",
    plansKicker: "Plans", plansTitle: "Start freely, grow with us",
    planFree: "Free, MIT licence", c1: "Adaptive, self-explaining forms", c2: "Live Ψ changes", c3: "Install on your own server", planStart: "How to install it",
    planPopular: "Most requested", planQuote: "On quotation", pr1: "Everything in Community", pr2: "Studio, template library, workflows", pr3: "Setup and support",
    e1: "Everything in Professional", e2: "Several organisations", e3: "Dedicated deployment and integrations", planContact: "Contact us",
    faqTitle: "Frequently asked questions",
    q1: "Where is our data hosted?", a1: "On your own server. AXΨL is a Pharo server you install in-house: your records never leave your organisation.",
    q2: "Do we need to know how to code?", a2: "No. Forms, documents and workflows are created in the browser. Pharo developers can also describe their own business objects.",
    q3: "What if a Ψ change is a mistake?", a3: "It is undone in one click. Every change is logged: who, when, what.",
    q4: "How do we install it?", a4: "In a Pharo 13 image, load the project with Metacello, then start the web server. The step-by-step guide is in the project repository.",
    q5: "Is the interface accessible?", a5: "Yes: keyboard navigation, screen readers, checked contrast and a dark theme. Every version is checked automatically.",
    finalTitle: "Ready to give everyone the form that suits them?", finalText: "A 30-minute demo on your own records.",
    footTag: "Platform — adaptive, explainable and reflective forms.", footNav: "Footer links",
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

    // Apparition des cartes au défilement.
    var items = document.querySelectorAll(".rv");
    if (reduce || !("IntersectionObserver" in window)) {
      items.forEach(function (el) { el.classList.add("rv-in"); });
    } else {
      var io = new IntersectionObserver(function (entries) {
        entries.forEach(function (en) {
          if (en.isIntersecting) { en.target.classList.add("rv-in"); io.unobserve(en.target); }
        });
      }, { rootMargin: "0px 0px -8% 0px" });
      items.forEach(function (el) { io.observe(el); });
    }
  });
}());
