# AllRoads

AllRoads is a private iPhone driving journal. Start a drive deliberately, record it in the background, and finish with a permanent map of the route.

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
- New captures retain a full-resolution JPEG for Photos export while AllRoads uses smaller display images
- Shareable trip images with the saved route and summary
- No account, cloud service, or network connection required for recording

## Requirements

- Xcode 26 or newer
- iOS 17 or newer
- A physical iPhone for meaningful background-location testing

Open `AllRoads.xcodeproj`, select your development team, connect your iPhone, and run.

Location behavior should be tested on a device. The simulator can supply a simulated route, but it cannot reproduce real-world GPS reception or battery behavior.
