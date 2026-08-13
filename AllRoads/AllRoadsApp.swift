import SwiftUI

@main
struct AllRoadsApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = TripStore()
    @StateObject private var recorder = DriveRecorder()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(recorder)
        }
    }
}
