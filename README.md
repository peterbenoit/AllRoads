# Went This Way

Went This Way is a private iPhone driving journal. Start a drive deliberately, record it in the background, and finish with a permanent map of the route.

## Version 1

- Manual start, pause, resume, and stop controls
- Background location recording
- Continuous on-device persistence and interrupted-drive recovery
- Automatically saved trip summaries
- Apple Maps route display
- Local trip history with editable titles and notes
- App-owned trip photos with map pins, capture details, and a gallery
- Save individual or all trip photo copies to the iPhone Photos library
- See when each trip photo was last exported, with the option to save another copy
- New captures retain a full-resolution JPEG for Photos export while Went This Way uses smaller display images
- Shareable trip images with the saved route and summary
- No account, cloud service, or network connection required for recording

## Requirements

- Xcode 26 or newer
- iOS 17 or newer
- A physical iPhone for meaningful background-location testing

Open `AllRoads.xcodeproj`, select your development team, connect your iPhone, and run. The Xcode project, bundle identifier, and on-device storage paths retain their original AllRoads identifiers so existing installs keep their trips and saved sharing credentials.

## Shared trip prototype

The app also has an opt-in **Share as Web Page** flow for completed drives. Its separate Vercel companion lives in [`web/`](web/README.md). A published page is a snapshot reached through a secret link; there is no live tracking or viewer account. The owner can stop sharing from the iPhone app. Publishing requires a configured HTTPS deployment, Postgres database, private Blob store, and publishing key. The original drive remains on the phone.

For the web deployment, run `bash scripts/deploy-web.sh check` from the repository root. The checked production command is `bash scripts/deploy-web.sh prod`; it refuses to deploy if Vercel would upload any file outside `web/`.

Location behavior should be tested on a device. The simulator can supply a simulated route, but it cannot reproduce real-world GPS reception or battery behavior.
