#!/bin/sh
# Runs as root: prepare the volume, then hand the app back to an unprivileged user.
# Mirrors the upstream image's create-user.sh, with the data layout created before
# the privilege drop so the freshly mounted (root-owned, empty) Railway volume is
# writable by the app user.
set -e

PUID="${PUID:-1000}"
PGID="${PGID:-1000}"
DATA_DIRECTORY="${DATA_DIRECTORY:-/opt/app/backend/data}"

if [ "$(id -u)" -ne 0 ]; then
  echo "boot: already unprivileged (uid=$(id -u))"
  exec sh /railway/boot.sh
fi

getent group "$PGID" >/dev/null 2>&1 || addgroup -g "$PGID" pingvin-share-group
if ! getent passwd "$PUID" >/dev/null 2>&1; then
  adduser -u "$PUID" -G "$(getent group "$PGID" | cut -d: -f1)" -D pingvin-share
fi

mkdir -p "$DATA_DIRECTORY/images" "$DATA_DIRECTORY/uploads/_temp"
chown -R "$PUID:$PGID" "$DATA_DIRECTORY"
chown -R "$PUID:$PGID" /opt/app/frontend/public 2>/dev/null || true
chown -h "$PUID:$PGID" /opt/app/frontend/public/img

APP_USER="$(getent passwd "$PUID" | cut -d: -f1)"
APP_HOME="$(getent passwd "$PUID" | cut -d: -f6)"
mkdir -p "$APP_HOME" && chown "$PUID:$PGID" "$APP_HOME"

echo "boot: dropping privileges to ${APP_USER} (uid=${PUID} gid=${PGID})"
exec su-exec "$PUID:$PGID" env HOME="$APP_HOME" sh /railway/boot.sh
