# AllRoads Roadmap

## Now

Validate photo moments during normal driving, then build the all-routes map.

## Completed validation

The Version 1 feature set has been validated during normal driving:

- Recording with the phone locked and AllRoads in the background
- Pause and resume behavior
- Recovery after the app is interrupted or relaunched
- Route accuracy, distance, duration, and battery use on a longer drive
- Saving, editing, and deleting completed trips

## Future directions

- **Unanswered inactivity reminders:** Consider whether a reminder should offer **Finish Drive** and **Keep Recording** actions, send a later follow-up, or eventually end a trip automatically. Treat no response as ambiguous: iOS does not report that a notification was ignored, background timing is not exact, and automatically ending could split a legitimate trip during a long stop.
- **CarPlay:** Start, view, and finish a drive without handling the phone. Define the smallest safe CarPlay experience and confirm Apple's applicable app-category and entitlement requirements before designing it.
- **Photo export:** Optionally export trip photos to the iPhone photo library. Revisit original-resolution storage if AllRoads becomes a source for photo exports.
- **All-routes map:** Show the broader area covered by saved drives, combining visited routes into one explorable map. Explore ways to distinguish overlapping trips—individual colors, time-based colors, selection highlighting, or a coverage-style visualization—without making the map noisy.

Future features should be chosen after Version 1 validation reveals what is actually useful in day-to-day driving.

## Completed

- Added app-owned trip photos with in-drive camera capture, location-aware thumbnail pins, a trip gallery, and individual photo deletion.
- Added a native share sheet that exports a completed trip as an image containing its saved route, title, date, distance, duration, and notes.
- Validated the recorder-driven live location indicator while turn-by-turn navigation is active in another app.
- Added a soft white outline beneath the green route overlay to preserve AllRoads' color while improving contrast across varied map terrain.
- Added an inactivity reminder that asks **“Are you still recording?”** after 10 minutes without meaningful vehicle movement. The reminder opens AllRoads and is canceled when the drive is paused, finished, or discarded.
- Added the standard iOS swipe-to-delete action to rows in the Trips list, using the same confirmation behavior as deletion from a trip's detail view.
