#!/usr/bin/env python3
"""Generate KaelCat's English legal pages from canonical text files and publish `site/` to `docs/en/`.

Source of truth:
  - Site templates & assets: site/
  - Legal plain-text sources: legal/*.en.txt, LICENSE, NOTICE.txt
  - Live site URL & checkout config: site/assets/site-config.js

Outputs:
  - site/legal/{eula,privacy,refund,open-source-notice}/index.html
  - site/legal/*.txt raw downloads, site/sitemap.xml, site/robots.txt
  - docs/en/ (exact mirror of site/ for GitHub Pages under /KaelCat/en/)

Also runs a strict local link + anchor validator across all generated HTML files.
Uses only the Python 3 standard library.
"""

from __future__ import annotations

import html
import json
import re
import shutil
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlparse

ROOT = Path(__file__).resolve().parent.parent
SITE = ROOT / "site"
DOCS_EN = ROOT / "docs" / "en"

POLICIES = [
    ("eula", "End-User License Agreement", "legal/EULA.en.txt", "EULA.en.txt"),
    ("privacy", "Privacy Policy", "legal/PRIVACY_POLICY.en.txt", "PRIVACY_POLICY.en.txt"),
    ("refund", "Refund Policy", "legal/REFUND_POLICY.en.txt", "REFUND_POLICY.en.txt"),
]

BASE_CSS_REL = "../../"


def slugify(text: str) -> str:
    s = re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")
    return s or "section"


def read_public_site_url() -> str:
    cfg = (SITE / "assets" / "site-config.js").read_text(encoding="utf-8")
    m = re.search(r'publicSiteUrl:\s*"([^"]+)"', cfg)
    if not m:
        raise SystemExit("Could not find publicSiteUrl in site/assets/site-config.js")
    url = m.group(1).strip()
    if not url.endswith("/"):
        url += "/"
    return url


def page_shell(*, title: str, description: str, canonical: str, body: str, asset_prefix: str = "") -> str:
    return f"""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>{html.escape(title)}</title>
  <meta name="description" content="{html.escape(description)}">
  <link rel="canonical" href="{html.escape(canonical)}">
  <link rel="icon" type="image/png" href="{asset_prefix}assets/images/icon.png">
  <link rel="stylesheet" href="{asset_prefix}assets/site.css">
</head>
<body>
<header class="site-header">
  <div class="wrap nav">
    <a class="brand" href="{asset_prefix}"><img src="{asset_prefix}assets/images/icon.png" alt="KaelCat icon"> KaelCat</a>
    <nav class="nav-links" aria-label="Legal navigation">
      <a href="{asset_prefix}">Home</a>
      <a class="hide-mobile" href="{asset_prefix}legal/eula/">EULA</a>
      <a class="hide-mobile" href="{asset_prefix}legal/privacy/">Privacy</a>
      <a class="hide-mobile" href="{asset_prefix}legal/refund/">Refunds</a>
      <a href="{asset_prefix}#pricing" class="btn btn-primary btn-sm">Buy KaelCat</a>
    </nav>
  </div>
</header>

<main>
  <section class="legal-hero">
    <div class="wrap">
{body}
    </div>
  </section>
</main>

<footer class="site-footer">
  <div class="wrap footer-grid">
    <div>
      <div class="footer-links">
        <a href="{asset_prefix}legal/eula/">EULA</a>
        <a href="{asset_prefix}legal/privacy/">Privacy Policy</a>
        <a href="{asset_prefix}legal/refund/">Refund Policy</a>
        <a href="{asset_prefix}legal/open-source-notice/">Open-Source Notices (MIT)</a>
      </div>
      <div class="footer-small">
        © 2026 KaelCat contributors. Upstream code from miniongk/PawCursor remains under the MIT License; original KaelCat modules and branding are governed by the commercial EULA.
      </div>
    </div>
  </div>
</footer>
</body>
</html>
"""


def render_text_blocks(text: str) -> tuple[str, list[tuple[str, str]]]:
    lines = text.replace("\r\n", "\n").split("\n")
    body_parts: list[str] = []
    toc: list[tuple[str, str]] = []
    used_ids: set[str] = set()
    bullet_buf: list[str] = []
    callout_buf: list[str] = []

    def flush_bullets() -> None:
        nonlocal bullet_buf
        if bullet_buf:
            body_parts.append("<ul>" + "".join(f"<li>{html.escape(x)}</li>" for x in bullet_buf) + "</ul>")
            bullet_buf = []

    def flush_callout() -> None:
        nonlocal callout_buf
        if callout_buf:
            inner = "".join(f"<p>{html.escape(x)}</p>" for x in callout_buf)
            body_parts.append(f'<div class="doc-callout">{inner}</div>')
            callout_buf = []

    # Skip document title + version/effective header lines (rendered in hero block).
    body_start = 0
    for idx, ln in enumerate(lines[:8]):
        if ln.startswith("IMPORTANT —") or ln.startswith("SUMMARY"):
            body_start = idx
            break

    for raw in lines[body_start:]:
        line = raw.rstrip()
        stripped = line.strip()
        if not stripped:
            flush_bullets()
            flush_callout()
            continue

        m_head = re.match(r"^(\d+)\.\s+(.+)$", stripped)
        is_top_heading = bool(
            m_head
            and len(stripped) <= 140
            and m_head.group(2).upper() == m_head.group(2)
            and sum(c.isalpha() for c in m_head.group(2)) >= 2
        )
        if is_top_heading:
            flush_bullets()
            flush_callout()
            sid = slugify(stripped)
            if sid in used_ids:
                sid = f"{sid}-{len(used_ids)}"
            used_ids.add(sid)
            toc.append((sid, stripped))
            body_parts.append(f'<h2 id="{sid}">{html.escape(stripped)}</h2>')
            continue

        # Bullet lines
        if re.match(r"^[-•]\s+", stripped):
            flush_callout()
            bullet_buf.append(re.sub(r"^[-•]\s+", "", stripped))
            continue

        flush_bullets()

        # Top summary block before first numbered section -> highlighted callout
        if not toc and body_parts == [] or (not toc and all(p.startswith('<div class="doc-callout"') for p in body_parts)):
            callout_buf.append(stripped)
            continue

        # Subclauses (a), (b), (i), (ii) or numbered X.Y clauses
        if re.match(r"^(\([a-z]\)|\([ivx]+\))\s+", stripped):
            body_parts.append(f'<p class="subitem">{html.escape(stripped)}</p>')
        elif re.match(r"^\d+\.\d+\s+", stripped):
            m = re.match(r"^(\d+\.\d+)\s+(.*)$", stripped)
            assert m
            label, rest = m.group(1), m.group(2)
            # Bold label up to first colon when the lead-in is a short title label
            if ":" in rest and rest.index(":") <= 55:
                lead, tail = rest.split(":", 1)
                rendered = f"<strong>{html.escape(label + ' ' + lead)}:</strong>{html.escape(tail)}"
            else:
                rendered = f"<strong>{html.escape(label)}</strong> {html.escape(rest)}"
            body_parts.append(f"<p>{rendered}</p>")
        else:
            if stripped.endswith(":") and len(stripped) <= 45 and not stripped[0].isdigit():
                body_parts.append(f'<p style="font-weight:700;margin-bottom:4px;">{html.escape(stripped)}</p>')
            else:
                body_parts.append(f"<p>{html.escape(stripped)}</p>")

    flush_bullets()
    flush_callout()
    return "\n".join(body_parts), toc


def build_policy_pages(public_url: str) -> None:
    for slug, title, src_rel, raw_name in POLICIES:
        text = (ROOT / src_rel).read_text(encoding="utf-8")
        lines = text.splitlines()
        ver = next((l for l in lines[:6] if l.startswith("Version:")), "")
        eff = next((l for l in lines[:6] if l.startswith("Effective Date:")), "")
        rendered, toc = render_text_blocks(text)

        toc_html = "".join(f'<a href="#{sid}">{html.escape(label)}</a>' for sid, label in toc)
        raw_href = f"../{raw_name}"
        other_links = [
            f'<a class="btn btn-secondary btn-sm" href="../{s}/">{html.escape(t)}</a>'
            for s, t, _, _ in POLICIES if s != slug
        ]
        body = f"""
      <span class="eyebrow">KaelCat 1.3 · Legal</span>
      <h1>{html.escape(title)}</h1>
      <div class="legal-meta"><span>{html.escape(ver)}</span><span>{html.escape(eff)}</span><span>Applies to official KaelCat Commercial Builds</span></div>
      <div class="raw-links">
        <a class="btn btn-primary btn-sm" href="{raw_href}">Download plain-text version</a>
        {''.join(other_links)}
        <a class="btn btn-secondary btn-sm" href="../open-source-notice/">Open-Source Notices</a>
      </div>
      <div class="legal-layout">
        <aside class="toc-card" aria-label="Table of contents">
          <strong>On this page</strong>
          {toc_html}
        </aside>
        <article class="legal-doc">
          {rendered}
        </article>
      </div>"""
        page = page_shell(
            title=f"{title} — KaelCat",
            description=f"Official KaelCat {title} for the macOS desktop companion (version 1.3).",
            canonical=f"{public_url}legal/{slug}/",
            body=body,
            asset_prefix=BASE_CSS_REL,
        )
        out = SITE / "legal" / slug / "index.html"
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(page, encoding="utf-8")

    # Open-source notices page (exact MIT LICENSE + NOTICE.txt in <pre>, raw files downloadable)
    lic = (ROOT / "LICENSE").read_text(encoding="utf-8").strip()
    notice = (ROOT / "NOTICE.txt").read_text(encoding="utf-8").strip()
    oss_body = f"""
      <span class="eyebrow">Open-Source &amp; Third-Party Notices</span>
      <h1>MIT License &amp; Third-Party Notices</h1>
      <div class="legal-meta"><span>KaelCat 1.3</span><span>Upstream: miniongk/PawCursor (tag v2.3.0)</span></div>
      <div class="raw-links">
        <a class="btn btn-primary btn-sm" href="../LICENSE.txt">Download LICENSE</a>
        <a class="btn btn-secondary btn-sm" href="../NOTICE.txt">Download NOTICE.txt</a>
        <a class="btn btn-secondary btn-sm" href="../eula/">Back to Commercial EULA</a>
      </div>
      <article class="legal-doc">
        <div class="doc-callout">
          <p><strong>Dual-track licensing notice:</strong> KaelCat contains code derived from <a href="https://github.com/miniongk/PawCursor" target="_blank" rel="noopener">miniongk/PawCursor</a> licensed under the MIT License. The MIT License permits commercial use and sale, and requires that the copyright and permission notice be included in all copies or substantial portions.</p>
          <p>Both notices ship inside every KaelCat application bundle (<code>KaelCat.app/Contents/Resources/LICENSE</code> and <code>NOTICE.txt</code>) and are reproduced verbatim below. KaelCat's original proprietary modules are governed by our commercial EULA, which does not restrict your MIT rights in the MIT-licensed portions.</p>
        </div>
        <h2 id="mit-license">1. MIT License (LICENSE)</h2>
        <pre>{html.escape(lic)}</pre>
        <h2 id="notices">2. Third-Party Notices &amp; Attribution (NOTICE.txt)</h2>
        <pre>{html.escape(notice)}</pre>
      </article>"""
    oss_page = page_shell(
        title="Open-Source Notices & MIT License — KaelCat",
        description="MIT License text and third-party attribution notices bundled with KaelCat for macOS.",
        canonical=f"{public_url}legal/open-source-notice/",
        body=oss_body,
        asset_prefix=BASE_CSS_REL,
    )
    (SITE / "legal" / "open-source-notice" / "index.html").write_text(oss_page, encoding="utf-8")


def copy_raw_legal() -> None:
    legal_out = SITE / "legal"
    for _, _, src_rel, raw_name in POLICIES:
        shutil.copyfile(ROOT / src_rel, legal_out / raw_name)
    shutil.copyfile(ROOT / "LICENSE", legal_out / "LICENSE.txt")
    shutil.copyfile(ROOT / "NOTICE.txt", legal_out / "NOTICE.txt")


def update_canonical_and_sitemap(public_url: str) -> None:
    index_path = SITE / "index.html"
    html_text = index_path.read_text(encoding="utf-8")
    html_text = re.sub(r'(<link rel="canonical" href=")[^"]+(")', rf"\g<1>{public_url}\g<2>", html_text)
    html_text = re.sub(r'(<meta property="og:url" content=")[^"]+(")', rf"\g<1>{public_url}\g<2>", html_text)
    html_text = re.sub(r'(<meta property="og:image" content=")[^"]+(")', rf"\g<1>{public_url}assets/images/studio-pointer-yarn-en.png\g<2>", html_text)
    index_path.write_text(html_text, encoding="utf-8")

    pages = ["", "legal/eula/", "legal/privacy/", "legal/refund/", "legal/open-source-notice/"]
    urls = "\n".join(
        f"  <url><loc>{html.escape(public_url + p)}</loc></url>" for p in pages
    )
    sitemap = f'<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n{urls}\n</urlset>\n'
    (SITE / "sitemap.xml").write_text(sitemap, encoding="utf-8")
    (SITE / "robots.txt").write_text(f"User-agent: *\nAllow: /\n\nSitemap: {public_url}sitemap.xml\n", encoding="utf-8")


class LinkExtractor(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.links: list[tuple[str, str]] = []
        self.ids: set[str] = set()

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        d = dict(attrs)
        if d.get("id"):
            self.ids.add(str(d["id"]))
        for key in ("href", "src"):
            val = d.get(key)
            if val:
                self.links.append((tag, str(val)))


def validate_links(site_root: Path) -> int:
    errors: list[str] = []
    html_files = sorted(site_root.rglob("*.html"))
    parsed: dict[Path, LinkExtractor] = {}
    for f in html_files:
        p = LinkExtractor()
        p.feed(f.read_text(encoding="utf-8"))
        parsed[f] = p

    checked = 0
    for f, parser in parsed.items():
        for _tag, link in parser.links:
            link = link.strip()
            if not link or link.startswith(("http://", "https://", "mailto:", "tel:", "data:", "javascript:")):
                continue
            if link.startswith("//"):
                continue
            parsed_url = urlparse(link)
            rel_path = unquote(parsed_url.path)
            frag = parsed_url.fragment
            checked += 1
            if rel_path == "":
                target_file = f
            else:
                base_dir = site_root if link.startswith("/") else f.parent
                resolved = (base_dir / rel_path).resolve()
                # Ensure target stays inside site_root (security / mirror safety)
                try:
                    resolved.relative_to(site_root.resolve())
                except ValueError:
                    errors.append(f"{f.relative_to(site_root)}: link escapes site root: {link}")
                    continue
                if rel_path.endswith("/") or (resolved.exists() and resolved.is_dir()):
                    target_file = resolved / "index.html"
                else:
                    target_file = resolved

            if not target_file.exists():
                errors.append(f"{f.relative_to(site_root)}: broken link {link} -> missing {target_file.relative_to(site_root) if target_file.is_relative_to(site_root) else target_file}")
            elif frag and target_file.suffix == ".html":
                target_parser = parsed.get(target_file)
                if target_parser is None:
                    target_parser = LinkExtractor()
                    target_parser.feed(target_file.read_text(encoding="utf-8"))
                if frag not in target_parser.ids:
                    errors.append(f"{f.relative_to(site_root)}: anchor #{frag} not found in {target_file.relative_to(site_root)}")

            # Guard against unfinished or bogus domain strings
            if any(bad in link for bad in ("yourdomain.com", "support@example.com", "example.com")):
                errors.append(f"{f.relative_to(site_root)}: placeholder URL left in link: {link}")

    if errors:
        for e in errors:
            print("LINK ERROR:", e)
        raise SystemExit(f"Link validation failed with {len(errors)} error(s).")

    # Also check raw legal .txt files for unintended placeholder URLs
    for txt in site_root.rglob("*.txt"):
        content = txt.read_text(encoding="utf-8")
        for bad in ("support@yourdomain.com", "example.com/sitemap"):
            if bad in content and txt.name != "robots.txt":
                print(f"Placeholder warning ({bad}) in {txt.relative_to(site_root)}")
    return checked


def main() -> None:
    public_url = read_public_site_url()
    copy_raw_legal()
    build_policy_pages(public_url)
    update_canonical_and_sitemap(public_url)
    # Ensure CNAME.example comment has a clean placeholder domain
    cname_example = SITE / "CNAME.example"
    cname_example.write_text(
        "# Copy this file to `CNAME` (without .example) ONLY after you buy a custom domain.\n"
        "# Put your bare domain on a single line, for example:\n# kaelcat.example.com\n",
        encoding="utf-8",
    )

    checked_site = validate_links(SITE)
    (SITE / ".nojekyll").touch()

    # Mirror site/ verbatim into docs/en/ so GitHub Pages serves it immediately at /KaelCat/en/.
    if DOCS_EN.exists():
        shutil.rmtree(DOCS_EN)
    DOCS_EN.parent.mkdir(parents=True, exist_ok=True)
    shutil.copytree(SITE, DOCS_EN, ignore=shutil.ignore_patterns("CNAME.example"))
    (ROOT / "docs" / ".nojekyll").touch()
    checked_pages = validate_links(DOCS_EN)

    print(json.dumps({
        "status": "ok",
        "publicSiteUrl": public_url,
        "legalPagesGenerated": 4,
        "linksCheckedInSite": checked_site,
        "linksCheckedInDocsEn": checked_pages,
        "mirror": str(DOCS_EN),
    }, indent=2))


if __name__ == "__main__":
    main()
