#!/usr/bin/env bash
# Usage: sudo bash seo.sh status.yourdomain.com
set -euo pipefail
D="${1:?Give your status domain, e.g. status.blizzbyte.xyz}"
D="${D#https://}"; D="${D%/}"
cd "${BASE:-/opt/blizzbyte-status}"

python3 - "$D" <<'PY'
import re, sys, base64, json
url = 'https://' + sys.argv[1] + '/'
title = 'BlizzByte Status | Live Website and Node Status'
desc = 'Check the live status of BlizzByte hosting: website, control panel and server nodes, including outages and maintenance.'

p = 'app/public/index.html'; s = open(p, encoding='utf-8').read()
s = re.sub(r'\n<!-- seo -->.*?<!-- /seo -->', '', s, flags=re.S)
s = re.sub(r'<meta name="description"[^>]*>\n?', '', s)
s = re.sub(r'<title>.*?</title>', lambda m: '<title>' + title + '</title>', s, count=1)
ld = json.dumps({'@context': 'https://schema.org', '@type': 'WebSite', 'name': 'BlizzByte Status', 'url': url})
tags = f'''
<!-- seo -->
<meta name="description" content="{desc}">
<link rel="canonical" href="{url}">
<meta name="robots" content="index, follow">
<meta property="og:type" content="website">
<meta property="og:site_name" content="BlizzByte Status">
<meta property="og:title" content="{title}">
<meta property="og:description" content="{desc}">
<meta property="og:url" content="{url}">
<meta property="og:image" content="{url}logo.png">
<meta name="twitter:card" content="summary">
<link rel="apple-touch-icon" href="/favicon.png">
<script type="application/ld+json">{ld}</script>
<!-- /seo -->'''
s = s.replace('</title>', '</title>' + tags, 1)
open(p, 'w', encoding='utf-8').write(s)

icon = re.search(r'data:image/png;base64,([A-Za-z0-9+/=]+)', s)
png = base64.b64decode(icon.group(1)) if icon else open('app/public/logo.png', 'rb').read()
open('app/public/favicon.png', 'wb').write(png)
open('app/public/robots.txt', 'w').write(f'User-agent: *\nAllow: /\nSitemap: {url}sitemap.xml\n')
open('app/public/sitemap.xml', 'w').write(f'<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"><url><loc>{url}</loc></url></urlset>\n')

p = 'server.mjs'; s = open(p).read()
if "'/robots.txt'" not in s:
    extra = "".join(f"'/{n}': ['app/public/{f}', '{t}'], " for n, f, t in [
        ('favicon.png', 'favicon.png', 'image/png'), ('favicon.ico', 'favicon.png', 'image/png'),
        ('robots.txt', 'robots.txt', 'text/plain'), ('sitemap.xml', 'sitemap.xml', 'application/xml')])
    assert 'const files = { ' in s, 'server.mjs has an unexpected format'
    s = s.replace('const files = { ', 'const files = { ' + extra, 1)
    open(p, 'w').write(s)
PY

[ -n "${BASE:-}" ] || systemctl restart blizzbyte-status
echo "SEO and favicon added for https://$D/"
