# AllRoads Roadmap

## Now

Validate actionable inactivity reminders and centered confirmations during normal use.

## Completed validation

The Version 1 feature set has been validated during normal driving:

- Recording with the phone locked and AllRoads in the background
- Pause and resume behavior
- Recovery after the app is interrupted or relaunched
- Route accuracy, distance, duration, and battery use on a longer drive
- Saving, editing, and deleting completed trips

## Future directions

- **Shared trip web prototype:** The iPhone app can publish a finished-drive snapshot to the `web/` companion and revoke it. Before a public release, test the real Neon/Blob deployment and iPhone upload flow, replace the schematic route with a street map, add photo selection and home-location masking, and clean up abandoned drafts. Decide whether viewer accounts are actually needed after testing secret links.
- **Product focus:** Keep the drive itself at the center: the roads taken, the route on a map, and the photos and notes attached to that drive. Explore “Keep the roads you drove” as a positioning line. Planning, social feeds, and destination guides are outside this focus unless real use shows a need.
- **Compare with existing apps:** Record the same real drive in AllRoads and Polarsteps. Afterward, compare how easily each app shows the exact roads taken, locates a photo along the route, and helps find and revisit the drive months later. Use the results to identify a meaningful advantage before adding features.
- **Protect trip history:** Add a way to export and restore complete trips, including routes, notes, and photos, before asking public testers to rely on AllRoads as a long-term journal.
- **Public release decision:** After normal-use validation, invite a small group of drivers to test several trips and learn whether they prefer AllRoads for remembering drives. Choose and clear a distinctive public name before investing in App Store artwork or marketing; review the current AllRoads name alongside similar names and existing road-related uses.
- **CarPlay:** A minimal Driving Task experience is a strong product fit, but Apple requires a paid Developer Program membership and an approved managed entitlement. Defer while AllRoads remains a private personal app.

Future features should be chosen after Version 1 validation reveals what is actually useful in day-to-day driving.

## Completed

- Recorded each photo's last successful Photos export so the history remains visible after reopening a trip; re-export stays available.
- New trip photos retain a full-resolution JPEG when needed; Photos export uses it, while older photos remain compatible with their saved display-size files.
- Added a trip-level **Save All to Photos** action that copies every photo in one Photos library operation.
- Added individual **Save Copy to Photos** export with the photo's capture date and saved location, using add-only library access.
- Added **Keep Recording** and **Finish Drive** actions to inactivity notifications. An unanswered reminder never changes the drive.
- Replaced anchored confirmation dialogs with consistent centered alerts for finishing, discarding, and deleting.
- Added a List/Map trip browser with a muted coverage overview, viewport loading, route selection, and a visible-trips drawer.
- Added app-owned trip photos with in-drive camera capture, location-aware thumbnail pins, a trip gallery, and individual photo deletion.
- Added a native share sheet that exports a completed trip as an image containing its saved route, title, date, distance, duration, and notes.
- Validated the recorder-driven live location indicator while turn-by-turn navigation is active in another app.
- Added a soft white outline beneath the green route overlay to preserve AllRoads' color while improving contrast across varied map terrain.
- Added an inactivity reminder that asks **“Are you still recording?”** after 10 minutes without meaningful vehicle movement. The reminder opens AllRoads and is canceled when the drive is paused, finished, or discarded.
- Added the standard iOS swipe-to-delete action to rows in the Trips list, using the same confirmation behavior as deletion from a trip's detail view.
