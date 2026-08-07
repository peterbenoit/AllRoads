import SwiftUI

@main
struct AllRoadsApp: App {
    @StateObject private var store = TripStore()
    @StateObject private var recorder = DriveRecorder()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(recorder)
                .task {
                    recorder.connect(to: store)
                    await store.load()
                    recorder.restore(store.activeDrive)
                }
        }
    }
}

