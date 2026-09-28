# Went This Way shared trips

A small web companion for finished drives. The iPhone app uploads a snapshot only when the owner chooses **Share as Web Page**. Viewers receive a secret URL; there are no viewer accounts or live location updates. The URL is a bearer credential: anyone who has it can view or forward the page.

## What works

- Publisher key required to create a draft trip.
- Route, notes, and photo metadata are validated before storage.
- Photos are uploaded separately to a private Blob store; the page stays hidden until all selected photos arrive.
- A random 256-bit URL opens the finished snapshot. Uploaded photos are served through a route that checks the trip is still published.
- The iPhone keeps a separate revocation secret in its Keychain. **Stop Sharing** disables the page, deletes uploaded photos, and clears the online trip content.
- Local file storage is available for development only. A Vercel deployment uses Neon Postgres and private Vercel Blob.

## Deploy to Vercel

1. The `allroads-shared-trips` Vercel project has <https://www.wentthisway.com> assigned as its production domain, with <https://wentthisway.com> set to redirect to `www`. Confirm both SSL certificates have finished generating before using the custom domain for real sharing. The original <https://allroads-shared-trips.vercel.app> address remains assigned to the project. Its **Root Directory** is `web`, framework is Next.js, and access to source files outside `web` is disabled. Deployments currently use the CLI script below; the project is not connected to GitHub for automatic deployments.
2. Neon is connected through Vercel Marketplace and the tables in [`schema.sql`](schema.sql) have been created. Neon supplied `ALL_ROADS_DATABASE_URL`; the web app uses it automatically.
3. The private `allroads-trip-photos` Vercel Blob store is connected to the project for production and preview. Vercel supplied `BLOB_READ_WRITE_TOKEN` automatically. Its files require server authorization; the public trip page serves photos through a route that checks the share link.
4. Put your `PUBLISH_KEY` (at least 32 characters, generated randomly) in the ignored `web/.env.local` for local use and enter the same key in the iPhone app. Do not put a real key in the tracked `web/.env.example`. Leave `STORAGE_BACKEND` unset in production.
5. From the repository root, run `bash scripts/deploy-web.sh check`. It verifies the remote Root Directory, audits the CLI upload file list, and builds the web app without deploying. When ready, run `bash scripts/deploy-web.sh prod`. The production command syncs `PUBLISH_KEY` from `web/.env.local` to Vercel as a sensitive variable, checks for Neon and Blob configuration, then deploys.
6. The iPhone app uses the deployed URL automatically. Enter the same publishing key in its **Share as Web Page** screen the first time; the app saves it in the iPhone Keychain after a successful publish.

Do not run `vercel` from inside `web/`: with this project's Root Directory set to `web`, the CLI tries to resolve `web/web`. A bare `vercel --prod` from the repository root uses `.vercelignore` to exclude native app files, but the checked script is the supported path.

For local development, Next.js reads `web/.env.local` automatically. The local adapter only needs `PUBLISH_KEY` and `STORAGE_BACKEND=local`; it does not need Neon or Blob credentials. `web/.env.example` is a list of available variable names, not a file to fill with secrets or copy wholesale. Vercel uses its own project Environment Variables when deployed.

The publishing key is a single-owner credential for this prototype. It is stored in the iPhone Keychain, but anyone who obtains it could create pages on your deployment. Rotate it if exposed. The revocation secret is device-only; losing the phone can leave a published page that must be removed using the database and Blob dashboard. Multi-device account management is future work.

## Local test

```bash
npm ci --ignore-scripts
npm run build
STORAGE_BACKEND=local PUBLISH_KEY=testing-publish-key-0123456789abcdef npm run start -- -p 3211
```

In another terminal:

```bash
sips -s format jpeg ../AllRoads/Assets.xcassets/AppIcon.appiconset/WentThisWayIcon.png --out /private/tmp/allroads-test.jpg
node tests/e2e.mjs
```

The test covers unauthorized creation, hidden drafts, photo upload, page rendering, secret checking, and revocation. Local files go into ignored `.local-data/`.

## Deliberate limits

- The route graphic is schematic, with photo positions. Street-map tiles and a useful road-level map are a next step.
- The page is a frozen snapshot. Editing a trip afterward does not change it.
- Publishing currently includes the full route, every photo, and all notes. There is a confirmation screen, but no photo selection or automatic home-location masking yet.
- Failed, unfinished drafts are hidden but need a cleanup job in production.
- Viewer sign-in, named invitations, and account recovery are not included. Those require an identity and permissions system.
- This has been tested with the local storage adapter. A production deployment still needs a live Neon/Blob integration test and a real-device iPhone test.
