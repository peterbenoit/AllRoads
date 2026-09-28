#!/usr/bin/env bash
set -euo pipefail

# Run from anywhere. Vercel's project root is "web", but its CLI must receive the
# repository root so it does not try to resolve "web/web".
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo_root"

mode="${1:-check}"
if [[ "$mode" != "check" && "$mode" != "prod" ]]; then
  echo "Usage: scripts/deploy-web.sh [check|prod]" >&2
  exit 2
fi

vercel_bin="$(command -v vercel || true)"
if [[ -z "$vercel_bin" ]]; then
  echo "Vercel CLI is not installed." >&2
  exit 1
fi

project_json="$(mktemp)"
dry_json="$(mktemp)"
env_json="$(mktemp)"
publish_key_file="$(mktemp)"
trap 'rm -f "$project_json" "$dry_json" "$env_json" "$publish_key_file"' EXIT

"$vercel_bin" api /v11/projects/allroads-shared-trips --scope peterbenoits-projects --raw > "$project_json"
node - "$project_json" <<'NODE'
const fs = require('node:fs');
const project = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
if (project.name !== 'allroads-shared-trips' ||
    project.rootDirectory !== 'web' ||
    project.framework !== 'nextjs' ||
    project.sourceFilesOutsideRootDirectory !== false) {
  console.error('Vercel project settings changed. Expected Next.js with Root Directory web and outside-source access disabled.');
  process.exit(1);
}
console.log('Vercel project: allroads-shared-trips; root: web');
NODE

"$vercel_bin" deploy --dry --json --project allroads-shared-trips --scope peterbenoits-projects --yes > "$dry_json"
node - "$dry_json" <<'NODE'
const fs = require('node:fs');
const dry = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const files = dry.files.filter(file => (file.mode & 0o170000) !== 0o040000).map(file => file.path);
const unexpected = files.filter(file => !file.startsWith('web/') || file.startsWith('web/.local-data/') || file.startsWith('web/.next/') || file.startsWith('web/node_modules/') || file.startsWith('web/.env'));
if (!files.includes('web/package.json') || !files.includes('web/next.config.mjs') || unexpected.length) {
  console.error('Refusing deployment: unexpected Vercel upload files:', unexpected);
  process.exit(1);
}
console.log(`Verified ${files.length} upload files; every file is inside web/.`);
NODE

if [[ "$mode" == "prod" ]]; then
  # Production deployments use the same key the iPhone owner keeps locally.
  # Pass it through stdin so it never appears in command arguments or logs.
  node > "$publish_key_file" <<'NODE'
const fs = require('node:fs');
const path = 'web/.env.local';
if (!fs.existsSync(path)) {
  console.error('Missing web/.env.local. Add PUBLISH_KEY there before a production deployment.');
  process.exit(1);
}
const line = fs.readFileSync(path, 'utf8').split(/\r?\n/).find(line => line.startsWith('PUBLISH_KEY='));
const raw = line?.slice('PUBLISH_KEY='.length).trim() ?? '';
const key = raw.replace(/^(['"])(.*)\1$/, '$2');
if (key.length < 32 || /[\r\n]/.test(key)) {
  console.error('web/.env.local needs a single-line PUBLISH_KEY of at least 32 characters.');
  process.exit(1);
}
process.stdout.write(key);
NODE
  "$vercel_bin" env add PUBLISH_KEY production --sensitive --force --yes --project allroads-shared-trips --scope peterbenoits-projects < "$publish_key_file"
  echo 'Synced PUBLISH_KEY from web/.env.local to Vercel Production.'

  "$vercel_bin" env ls production --json --project allroads-shared-trips --scope peterbenoits-projects > "$env_json"
  node - "$env_json" <<'NODE'
const fs = require('node:fs');
const response = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const entries = Array.isArray(response) ? response : response.envs ?? response.env ?? [];
const keys = new Set(entries.map(entry => entry.key));
const missing = ['PUBLISH_KEY', 'BLOB_READ_WRITE_TOKEN'].filter(key => !keys.has(key));
if (!keys.has('DATABASE_URL') && !keys.has('ALL_ROADS_DATABASE_URL')) {
  missing.push('DATABASE_URL or ALL_ROADS_DATABASE_URL');
}
if (missing.length) {
  console.error(`Refusing production deployment: missing Vercel production variables: ${missing.join(', ')}`);
  process.exit(1);
}
console.log('Required production variable names are configured.');
NODE
fi

(cd web && npm run build)

if [[ "$mode" == "prod" ]]; then
  "$vercel_bin" deploy --prod --project allroads-shared-trips --scope peterbenoits-projects --yes
else
  echo "Check passed. No deployment was created. Run scripts/deploy-web.sh prod when ready."
fi
