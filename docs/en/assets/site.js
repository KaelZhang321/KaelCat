/* KaelCat official site configuration binder (static, no tracking, no network calls). */
(function () {
  "use strict";
  const cfg = window.KAELCAT_SITE_CONFIG || {};

  document.querySelectorAll("[data-price]").forEach(function (el) {
    el.textContent = cfg.priceDisplay || "US$14.99";
  });
  document.querySelectorAll("[data-price-sub]").forEach(function (el) {
    el.textContent = cfg.priceSubtext || "";
  });
  document.querySelectorAll("[data-version]").forEach(function (el) {
    el.textContent = cfg.productVersion || "1.3";
  });
  document.querySelectorAll("[data-github]").forEach(function (el) {
    el.setAttribute("href", cfg.githubUrl || "https://github.com/KaelZhang321/KaelCat");
  });

  // Support contact rendering (graceful fallback to receipt email).
  const support = (cfg.supportEmail || "").trim();
  document.querySelectorAll("[data-support-contact]").forEach(function (el) {
    if (support) {
      const a = document.createElement("a");
      a.href = "mailto:" + support + "?subject=" + encodeURIComponent("KaelCat Support");
      a.textContent = support;
      el.textContent = "";
      el.appendChild(a);
    } else {
      el.textContent = "the support email shown on your purchase receipt";
    }
  });

  function isSafeCheckoutUrl(raw) {
    if (!raw || typeof raw !== "string") return false;
    let u;
    try { u = new URL(raw); } catch (e) { return false; }
    if (u.protocol !== "https:") return false;
    if (u.searchParams.get("test") === "true" && !cfg.allowTestLinks) return false;
    return true;
  }

  const box = document.getElementById("checkout-buttons");
  if (!box) return;

  const providers = [
    { key: "dodo", name: "Buy with Dodo Payments", sub: "Cards, Apple Pay & local wallets · Instant download" },
    { key: "waffo", name: "Buy with Waffo", sub: "Visa, Mastercard, Apple Pay & Google Pay" },
    { key: "paddle", name: "Buy with Paddle", sub: "Secure global checkout" }
  ];
  const links = cfg.checkout || {};
  const valid = providers.filter(function (p) { return isSafeCheckoutUrl(links[p.key]); });
  const live = Boolean(cfg.checkoutLive);

  function el(tag, cls, text) {
    const e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text) e.textContent = text;
    return e;
  }

  if (live && valid.length > 0) {
    valid.forEach(function (p, idx) {
      const a = el("a", "btn " + (idx === 0 ? "btn-primary" : "btn-secondary"), p.name + "  →");
      a.setAttribute("href", links[p.key]);
      a.setAttribute("rel", "noopener");
      if (valid.length === 1) {
        box.appendChild(a);
        const sub = el("div", "checkout-note", p.sub + " · Secure checkout hosted by our Merchant of Record.");
        box.appendChild(sub);
      } else {
        box.appendChild(a);
      }
    });
  } else {
    const note = el("div", "notice-inline");
    note.appendChild(el("strong", "", "Checkout links are being finalized. "));
    note.appendChild(document.createTextNode(
      "Official sales will open here via Dodo Payments and Waffo as Merchant of Record. " +
      "Meanwhile, you can inspect the open-source notices, documentation, and official build history on GitHub."
    ));
    box.appendChild(note);

    const a = el("a", "btn btn-primary", "View Official Build & Docs on GitHub  →");
    a.setAttribute("href", cfg.githubReleasesUrl || cfg.githubUrl || "https://github.com/KaelZhang321/KaelCat");
    a.setAttribute("rel", "noopener");
    box.appendChild(a);
  }

  const checkoutNote = document.querySelector("[data-checkout-note]");
  if (checkoutNote && live && valid.length > 0) {
    checkoutNote.textContent = "Payments, VAT/GST/sales tax, and digital delivery are handled by the checkout provider shown above as Merchant of Record. 14-day refund guarantee applies — see our Refund Policy.";
  }
})();
