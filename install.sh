#!/usr/bin/env bash
# BlizzByte Status installer for Debian/Ubuntu. Usage: sudo bash install.sh GITHUB_USER/REPO
set -euo pipefail
REPO="${1:?Give your repository as USER/REPO}"
DIR=/opt/blizzbyte-status

apt-get update -qq
apt-get install -y -qq git curl openssl ca-certificates >/dev/null
if ! command -v node >/dev/null || [ "$(node -p 'parseInt(process.versions.node)')" -lt 18 ]; then
  curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
  apt-get install -y -qq nodejs >/dev/null
fi

if [ -d "$DIR/app/.git" ]; then
  git -C "$DIR/app" pull --ff-only
else
  mkdir -p "$DIR"
  git clone --depth 1 "https://github.com/$REPO.git" "$DIR/app"
fi

id blizzstatus >/dev/null 2>&1 || useradd -r -s /usr/sbin/nologin blizzstatus
if [ ! -f "$DIR/key.pem" ]; then
  openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj /CN=localhost \
    -keyout "$DIR/key.pem" -out "$DIR/cert.pem" 2>/dev/null
fi
chown blizzstatus "$DIR/key.pem" "$DIR/cert.pem"
chmod 600 "$DIR/key.pem"

cat > "$DIR/server.mjs" <<'JS'
import https from 'node:https';
import { readFileSync } from 'node:fs';
import check from './app/netlify/functions/status.mjs';

const here = (f) => new URL(f, import.meta.url);
const files = { '/': ['app/public/index.html', 'text/html; charset=utf-8'], '/logo.png': ['app/public/logo.png', 'image/png'] };
let cache, at = 0;

https.createServer({ key: readFileSync(here('key.pem')), cert: readFileSync(here('cert.pem')) }, async (req, res) => {
  try {
    const path = req.url.split('?')[0];
    if (path === '/api/status') {
      if (Date.now() - at > 25000) { at = Date.now(); cache = check().then((r) => r.text()); }
      const body = await cache;
      res.writeHead(200, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
      return res.end(body);
    }
    if (!Object.hasOwn(files, path)) { res.writeHead(404); return res.end('Not found'); }
    res.writeHead(200, { 'Content-Type': files[path][1], 'Cache-Control': 'no-cache' });
    res.end(readFileSync(here(files[path][0])));
  } catch (e) {
    console.error(e);
    res.writeHead(500);
    res.end('Error');
  }
}).listen(8443, '127.0.0.1');
JS

cat > /etc/systemd/system/blizzbyte-status.service <<UNIT
[Unit]
Description=BlizzByte Status
After=network-online.target
Wants=network-online.target

[Service]
User=blizzstatus
ExecStart=$(command -v node) $DIR/server.mjs
Restart=always

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable -q blizzbyte-status
systemctl restart blizzbyte-status
sleep 2
curl -ksf https://localhost:8443/api/status >/dev/null && echo "Running on https://localhost:8443" || { echo "Failed. Run: journalctl -u blizzbyte-status -n 30"; exit 1; }
