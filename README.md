# pingvin-share-x-railway

Deployment wrapper that runs [Pingvin Share X](https://github.com/smp46/pingvin-share-x)
— a self-hosted file sharing platform — on [Railway](https://railway.com).

It builds on the published `smp46/pingvin-share-x` image and changes nothing about
the application itself. Three Railway-specific gaps are closed here:

| Gap | Fix |
|---|---|
| The bundled Caddyfile reads `$PORT` as the *frontend* upstream, so Railway's `PORT` convention makes Caddy proxy to itself | `railway/boot.sh` renders a Caddyfile that listens on `$PORT` and proxies `/api/*` to the backend, everything else to the frontend |
| Settings live in the database and are edited in the admin UI; a `config.yaml` would set them declaratively but permanently disables that UI | `railway/bootstrap.js` writes the public URL, storage backend and first admin straight to the config table, leaving every setting editable |
| Railway allows one volume per service, and admin-uploaded branding is written outside the data directory | `/opt/app/frontend/public/img` is symlinked into the data directory |

## Environment variables

| Variable | Default | Purpose |
|---|---|---|
| `PORT` | `3000` | Port Caddy listens on. Railway sets this. |
| `APP_URL` | – | Public URL the app builds share links from. Applied on every boot. |
| `ADMIN_EMAIL` / `ADMIN_PASSWORD` | – | First admin account, created once on first boot. |
| `ADMIN_USERNAME` | `admin` | Username of that account. |
| `ALLOW_REGISTRATION` | `false` | Seeded once; change it later in the admin UI. |
| `ALLOW_UNAUTHENTICATED_SHARES` | `false` | Seeded once; change it later in the admin UI. |
| `SECURE_COOKIES` | `true` | Railway serves every public domain over HTTPS. |
| `S3_ENABLED` | `false` | Store files in object storage instead of the volume. |
| `S3_ENDPOINT` / `S3_REGION` / `S3_BUCKET_NAME` / `S3_BUCKET_PATH` / `S3_KEY` / `S3_SECRET` | – | Bucket credentials, applied on every boot while `S3_ENABLED=true`. |
| `S3_USE_CHECKSUM` | `false` | Send checksums only when the API requires them. |
| `CLAMAV_HOST` / `CLAMAV_PORT` | – | Optional ClamAV scanner. Uploads are simply not scanned when it is unreachable. |
| `TRUST_PROXY` | `true` | Read the client address from `X-Forwarded-For`. |

The database is SQLite and the volume mounts at `/opt/app/backend/data`.

## Licence

Pingvin Share X is licensed by its authors; this repository only contains the
Railway deployment wrapper.
