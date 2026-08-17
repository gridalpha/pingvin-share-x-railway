#!/bin/sh
# Runs as the app user. Same boot sequence as the upstream image, with the
# migrations and the bootstrap moved ahead of the listeners so no request can be
# served before the first admin account exists.
set -e

PORT="${PORT:-3000}"
BACKEND_PORT="${BACKEND_PORT:-8080}"
FRONTEND_PORT="${FRONTEND_PORT:-3333}"
DATA_DIRECTORY="${DATA_DIRECTORY:-/opt/app/backend/data}"

# Caddy keeps its state under XDG paths; the app user's home is not guaranteed.
export XDG_CONFIG_HOME=/tmp/caddy XDG_DATA_HOME=/tmp/caddy

# Default branding lives in the image, the volume shadows it on first boot.
mkdir -p "$DATA_DIRECTORY/images"
cp -rn /tmp/img/* "$DATA_DIRECTORY/images/" 2>&1 || true
echo "boot: branding on volume: $(ls -A "$DATA_DIRECTORY/images" | tr '\n' ' ')"
echo "boot: public/img -> $(readlink /opt/app/frontend/public/img)"

# Railway terminates TLS at its edge, routes by domain -> target port, and has no
# path-based routing, so the bundled Caddy is what serves /api from the backend and
# everything else from the frontend on a single origin.
cat > /tmp/Caddyfile <<EOF
{
	admin off
	auto_https off
	servers {
		trusted_proxies static 100.64.0.0/10 fd00::/8
	}
}

:${PORT} {
	reverse_proxy /api/* http://127.0.0.1:${BACKEND_PORT}
	reverse_proxy http://127.0.0.1:${FRONTEND_PORT}
}
EOF

cd /opt/app/backend
./node_modules/.bin/prisma migrate deploy
node dist/prisma/seed/config.seed.js
node /railway/bootstrap.js

cd /opt/app
caddy validate --adapter caddyfile --config /tmp/Caddyfile
echo "boot: caddy listening on :${PORT} (frontend ${FRONTEND_PORT}, backend ${BACKEND_PORT})"
caddy run --adapter caddyfile --config /tmp/Caddyfile &

PORT="${FRONTEND_PORT}" HOSTNAME=0.0.0.0 node frontend/server.js &

cd /opt/app/backend
exec node dist/src/main
