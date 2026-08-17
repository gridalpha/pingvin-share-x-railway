/**
 * Boot-time bootstrap for Railway.
 *
 * Pingvin Share X keeps its settings in the database and edits them through the
 * admin UI. A config.yaml would let us set them declaratively but permanently
 * disables that UI (ConfigService.isEditAllowed()), so this writes the same rows
 * directly instead: the deployment comes up already knowing its public URL, its
 * storage backend and its first admin, and every one of those settings stays
 * editable afterwards.
 *
 * Runs after `prisma migrate deploy` and the app's own config seed, before the
 * backend starts listening.
 */
const MODULES = "/opt/app/backend/node_modules/";
const { PrismaClient } = require(MODULES + "@prisma/client");
const argon = require(MODULES + "argon2");

const prisma = new PrismaClient();

const env = (key) => {
  const value = process.env[key];
  return value === undefined || value === "" ? undefined : value;
};

/**
 * `force: false` seeds a value only while nobody has set one, so anything changed
 * later in the admin UI wins. `force: true` is for values the platform owns —
 * the public URL and the bucket credentials — which must follow the environment.
 */
async function setConfig(category, name, value, force = false) {
  if (value === undefined) return;
  const where = { name_category: { name, category } };
  const row = await prisma.config.findUnique({ where });
  if (!row) {
    console.log(`bootstrap: config ${category}.${name} does not exist in this version, skipped`);
    return;
  }
  if (!force && row.value !== null) return;
  if (row.value === String(value)) return;
  await prisma.config.update({ where, data: { value: String(value) } });
  console.log(`bootstrap: set ${category}.${name}`);
}

async function configureStorage() {
  const endpoint = env("S3_ENDPOINT");
  const bucketName = env("S3_BUCKET_NAME");
  const key = env("S3_KEY");
  const secret = env("S3_SECRET");
  const enabled = env("S3_ENABLED") === "true";

  if (!enabled) {
    await setConfig("s3", "enabled", "false");
    return;
  }
  if (!endpoint || !bucketName || !key || !secret) {
    console.log("bootstrap: S3_ENABLED is true but endpoint/bucket/key/secret are incomplete — keeping local storage");
    return;
  }

  await setConfig("s3", "endpoint", endpoint, true);
  await setConfig("s3", "region", env("S3_REGION") || "auto", true);
  await setConfig("s3", "bucketName", bucketName, true);
  await setConfig("s3", "bucketPath", env("S3_BUCKET_PATH") || "", true);
  await setConfig("s3", "key", key, true);
  await setConfig("s3", "secret", secret, true);
  // Railway's bucket rejects the SDK's default trailing checksums on presigned
  // part uploads, so compatibility mode is the default here.
  await setConfig("s3", "useChecksum", env("S3_USE_CHECKSUM") || "false", true);
  await setConfig("s3", "enabled", "true", true);
}

async function createAdmin() {
  const admins = await prisma.user.count({ where: { isAdmin: true } });
  if (admins > 0) {
    console.log("bootstrap: an admin account already exists, nothing to create");
    return;
  }

  const email = env("ADMIN_EMAIL");
  const password = env("ADMIN_PASSWORD");
  if (!email || !password) {
    console.log("bootstrap: ADMIN_EMAIL/ADMIN_PASSWORD are unset — the first account created in the UI becomes the admin");
    return;
  }

  const username = env("ADMIN_USERNAME") || "admin";
  await prisma.user.create({
    data: {
      email: email.toLowerCase().trim(),
      username,
      password: await argon.hash(password),
      isAdmin: true,
      isActivated: true,
    },
  });
  console.log(`bootstrap: created admin account ${username} <${email}>`);
}

async function main() {
  // Railway serves every public domain over HTTPS and the app builds share links
  // from this value, so it follows the platform rather than the UI.
  await setConfig("general", "appUrl", env("APP_URL"), true);
  await setConfig("general", "secureCookies", env("SECURE_COOKIES") || "true", true);

  await setConfig("share", "allowRegistration", env("ALLOW_REGISTRATION") || "false");
  await setConfig("share", "allowUnauthenticatedShares", env("ALLOW_UNAUTHENTICATED_SHARES") || "false");

  await configureStorage();
  await createAdmin();
}

main()
  .then(() => prisma.$disconnect())
  .catch(async (e) => {
    console.error("bootstrap failed:", e);
    await prisma.$disconnect();
    process.exit(1);
  });
