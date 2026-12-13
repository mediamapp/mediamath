#!/usr/bin/env bash
# Build the home-screen site from the newest media-math_NN.html into ./site (numbered files untouched).
set -euo pipefail
SRC_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$(dirname "$0")/site}"
LATEST=$(ls "$SRC_DIR"/media-math_*.html | sed 's/.*media-math_\([0-9]*\).html/\1/' | sort -n | tail -1)
mkdir -p "$OUT"
python3 -I - "$SRC_DIR/media-math_$LATEST.html" "$OUT" "$LATEST" <<'PY'
import sys, re, base64, json, pathlib
src, out, ver = sys.argv[1], pathlib.Path(sys.argv[2]), sys.argv[3]
html = open(src, encoding="utf-8").read()
for k in ("TMDB_KEY_IN_FILE","OMDB_KEY_IN_FILE"):
    html = re.sub(k+r'\s*=\s*"[^"]*"', k+' = ""', html)  # never publish API keys
m = re.search(r'<link rel="apple-touch-icon" href="data:image/png;base64,([^"]+)"', html)
if m: (out/"icon-180.png").write_bytes(base64.b64decode(m.group(1)))
(out/"manifest.webmanifest").write_text(json.dumps({
  "name":"Media Math","short_name":"Media Math","start_url":"./","scope":"./",
  "display":"standalone","background_color":"#0d1418","theme_color":"#0d1418",
  "icons":[{"src":"icon-180.png","sizes":"180x180","type":"image/png"}]}, indent=1))
(out/"sw.js").write_text(f"""// Media Math v{ver}: always fetch fresh (skip the browser cache), saved copy only when offline
const C='mm-v{ver}';
self.addEventListener('install',e=>{{self.skipWaiting();e.waitUntil(caches.open(C).then(c=>c.addAll(['./','./manifest.webmanifest','./icon-180.png'])))}});
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x!==C).map(x=>caches.delete(x)))).then(()=>self.clients.claim())));
self.addEventListener('fetch',e=>{{const u=new URL(e.request.url);if(e.request.method!=='GET'||u.origin!==location.origin)return;
e.respondWith(fetch(e.request,{{cache:'no-store'}}).then(r=>{{const cp=r.clone();caches.open(C).then(c=>c.put(e.request,cp));return r}}).catch(()=>caches.match(e.request)))}});
""")
extra = ('<link rel="manifest" href="manifest.webmanifest">\n<meta name="robots" content="noindex,nofollow">\n'
         '<script>if("serviceWorker"in navigator)navigator.serviceWorker.register("sw.js");</script>\n')
html = html.replace("</head>", extra + "</head>", 1)
(out/"index.html").write_text(html, encoding="utf-8")
print("built v"+ver)
PY
