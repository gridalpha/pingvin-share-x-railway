# Pingvin Share X on Railway.
#
# The published image already contains everything the app needs; this wrapper only
# adds the three things Railway requires and the image cannot express on its own:
#
#   1. a Caddyfile that listens on $PORT (the image's bundled Caddyfile substitutes
#      $PORT as the *frontend* upstream, so Railway's PORT convention would make
#      Caddy proxy to itself),
#   2. a boot-time bootstrap for the DB-backed settings a template deployer cannot
#      be asked to click through (public URL, storage backend, first admin), and
#   3. one persistent directory: Railway allows a single volume per service, so the
#      admin-uploaded branding directory is symlinked into the data directory.
FROM smp46/pingvin-share-x:latest

USER root

# Keep uploaded logos/favicon on the volume instead of the container layer.
RUN rm -rf /opt/app/frontend/public/img \
    && ln -s /opt/app/backend/data/images /opt/app/frontend/public/img

COPY railway/ /railway/
RUN chmod +x /railway/entrypoint.sh /railway/boot.sh

ENV DATABASE_URL="file:/opt/app/backend/data/pingvin-share.db?connection_limit=1" \
    DATA_DIRECTORY="/opt/app/backend/data" \
    BACKEND_PORT="8080" \
    FRONTEND_PORT="3333" \
    TRUST_PROXY="true"

EXPOSE 3000

ENTRYPOINT ["sh", "/railway/entrypoint.sh"]
