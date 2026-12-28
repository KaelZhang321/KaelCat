/*
 * KaelCat Official English Website — Single Configuration File
 *
 * Edit ONLY this file after you create your products on Dodo Payments and Waffo:
 * 1. Paste your LIVE checkout / payment links into `checkout` below (keep https://...).
 *    - Dodo: Product -> Payment Links (hosted link, e.g. https://checkout.dodopayments.com/...)
 *    - Waffo: Products -> Copy Link (e.g. https://pancake.waffo.ai/store/.../product/... WITHOUT ?test=true)
 *    - Paddle: (optional, later) checkout URL from Paddle Live
 * 2. Set `checkoutLive: true` once at least one live link is ready.
 * 3. Fill `supportEmail` with the private support email you put on your store profile/receipts
 *    (avoid QQ/163 addresses for better overseas deliverability; a domain email is best).
 * 4. Update `priceDisplay` if you choose a different launch price.
 * 5. If you bind a custom domain, update `publicSiteUrl` (used for canonical URL and Open Graph tags).
 *
 * After editing, run: python3 scripts/sync_legal_and_site.py
 * This regenerates the legal HTML and syncs `site/` into `docs/en/` for GitHub Pages.
 */
window.KAELCAT_SITE_CONFIG = {
  productName: "KaelCat",
  productVersion: "1.3",
  priceDisplay: "US$14.99",
  priceSubtext: "One-time purchase · Free 1.x updates · Up to 3 personal Macs",

  // Set true after pasting live checkout URLs above/below.
  checkoutLive: false,

  // Local development/testing only: keep false for the public website.
  allowTestLinks: false,

  checkout: {
    dodo: "",   // Example: "https://checkout.dodopayments.com/buy/pdt_xxxxxxxxxx"
    waffo: "",  // Example: "https://pancake.waffo.ai/store/your-store/product/your-product"
    paddle: ""  // Optional: Paddle checkout URL (used later when Paddle approves you)
  },

  // Private customer support email (shown on page; never commit a personal private email you don't want public).
  supportEmail: "",

  // Public canonical URL of this English site (no trailing slash issues; keep trailing slash).
  publicSiteUrl: "https://kaelzhang321.github.io/KaelCat/en/",

  githubUrl: "https://github.com/KaelZhang321/KaelCat",
  githubReleasesUrl: "https://github.com/KaelZhang321/KaelCat/releases/tag/v1.3"
};
