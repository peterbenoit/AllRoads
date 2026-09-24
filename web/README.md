# AllRoads shared trips

A small web companion for finished drives. The iPhone app uploads a snapshot only when the owner chooses **Share as Web Page**. Viewers receive a secret URL; there are no viewer accounts or live location updates. The URL is a bearer credential: anyone who has it can view or forward the page.

## What works

- Publisher key required to create a draft trip.
- Route, notes, and photo metadata are validated before storage.
- Photos are uploaded separately to a private Blob store; the page stays hidden until all selected photos arrive.
- A random 256-bit URL opens the finished snapshot. Uploaded photos are served through a route that checks the trip is still published.
- The iPhone keeps a separate revocation secret in its Keychain. **Stop Sharing** disables the page, deletes uploaded photos, and clears the online trip content.
- Local file storage is available for development only. A Vercel deployment uses Neon Postgres and private Vercel Blob.

## Deploy to Vercel

1. The `allroads-shared-trips` Vercel project already exists in `peterbenoits-projects`. Its **Root Directory** is `web`, framework is Next.js, and access to source files outside `web` is disabled. Connect it to the `peterbenoit/AllRoads` GitHub repository when ready to deploy. No deployment has been made yet.
2. Add a Neon Postgres database through Vercel Marketplace. Run [`schema.sql`](schema.sql) in its SQL editor.
3. Create a **private** Vercel Blob store for the project.
4. Set `PUBLISH_KEY` to a long random value (for example, `openssl rand -base64 48`). Vercel's storage integrations should provide `DATABASE_URL` and `BLOB_READ_WRITE_TOKEN`. Leave `STORAGE_BACKEND` unset in production.
5. Deploy, then enter the HTTPS deployment URL and the same publishing key in the iPhone app's **Share as Web Page** screen.

The publishing key is a single-owner credential for this prototype. It is stored in the iPhone Keychain, but anyone who obtains it could create pages on your deployment. Rotate it if exposed. The revocation secret is device-only; losing the phone can leave a published page that must be removed using the database and Blob dashboard. Multi-device account management is future work.

## Local test

```bash
npm ci --ignore-scripts
npm run build
STORAGE_BACKEND=local PUBLISH_KEY=testing-publish-key-0123456789abcdef npm run start -- -p 3211
```

In another terminal:

```bash
sips -s format jpeg ../AllRoads/Assets.xcassets/AppIcon.appiconset/AllRoadsIcon.png --out /private/tmp/allroads-test.jpg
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
