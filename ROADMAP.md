# AllRoads Roadmap

## Now: Version 1 validation

The Version 1 feature set is implemented. Before adding more features, validate the current build during normal driving:

- Recording with the phone locked and AllRoads in the background
- Pause and resume behavior
- Recovery after the app is interrupted or relaunched
- Route accuracy, distance, duration, and battery use on a longer drive
- Saving, editing, and deleting completed trips

## Backlog

- Validate the recorder-driven live location indicator while turn-by-turn navigation is active in another app. The active-drive marker now uses the same Core Location updates saved to the route, making it possible to distinguish a display-only problem from interrupted location delivery; this remains a non-blocking device test.
- Explore route overlay colors with stronger contrast against green map terrain. Keep green unless another color is clearly easier to follow across light, dark, urban, and rural map areas.
- Share a completed trip's saved map and summary. The first version could be a generated image or standard iOS share sheet; defer the exact format until this becomes a priority.

## Future directions

- **Unanswered inactivity reminders:** Consider whether a reminder should offer **Finish Drive** and **Keep Recording** actions, send a later follow-up, or eventually end a trip automatically. Treat no response as ambiguous: iOS does not report that a notification was ignored, background timing is not exact, and automatically ending could split a legitimate trip during a long stop.
- **CarPlay:** Start, view, and finish a drive without handling the phone. Define the smallest safe CarPlay experience and confirm Apple's applicable app-category and entitlement requirements before designing it.
- **Media on maps:** Attach meaningful media or moments to places along a route. This needs product exploration: photos, audio, music listened to during the drive, annotations, or something else could each lead to a very different feature.
- **All-routes map:** Show the broader area covered by saved drives, combining visited routes into one explorable map. Explore ways to distinguish overlapping trips—individual colors, time-based colors, selection highlighting, or a coverage-style visualization—without making the map noisy.

Future features should be chosen after Version 1 validation reveals what is actually useful in day-to-day driving.

## Completed

- Added an inactivity reminder that asks **“Are you still recording?”** after 10 minutes without meaningful vehicle movement. The reminder opens AllRoads and is canceled when the drive is paused, finished, or discarded.
- Added the standard iOS swipe-to-delete action to rows in the Trips list, using the same confirmation behavior as deletion from a trip's detail view.
