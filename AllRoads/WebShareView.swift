import SwiftUI

struct WebShareView: View {
    let trip: Trip
    @Environment(\.dismiss) private var dismiss
    @State private var serverURL = WebShareService.serverURL
    @State private var publisherKey = WebShareService.publisherKey
    @State private var published: PublishedTrip?
    @State private var working = false
    @State private var errorMessage: String?
    @State private var showRevokeConfirmation = false

    init(trip: Trip) {
        self.trip = trip
        _published = State(initialValue: WebShareService.publishedTrip(for: trip.id))
    }

    var body: some View {
        NavigationStack {
            Form {
                if let published {
                    Section("Shared page") {
                        Link(published.url.absoluteString, destination: published.url)
                            .lineLimit(2)
                        ShareLink(item: published.url) {
                            Label("Share Link", systemImage: "square.and.arrow.up")
                        }
                        Button("Stop Sharing", role: .destructive) { showRevokeConfirmation = true }
                            .disabled(working)
                    }
                    Section {
                        Text("This is a snapshot. Changes to the drive in AllRoads will not update the shared page.")
                    }
                } else {
                    Section("About this page") {
                        Text("Publish a snapshot of this finished drive as a private web page. Anyone with the link can see it and forward it.")
                        Text("The complete route, notes, and all \(trip.photos.count) photos will be uploaded. Review the drive before publishing, especially if it starts or ends at home.")
                    }
                    Section("Publishing server") {
                        TextField("https://your-site.vercel.app", text: $serverURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                        SecureField("Publishing key", text: $publisherKey)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    Section {
                        Button {
                            publish()
                        } label: {
                            if working { ProgressView("Publishing…") }
                            else { Label("Publish Drive", systemImage: "globe") }
                        }
                        .disabled(working || serverURL.isEmpty || publisherKey.isEmpty)
                    } footer: {
                        Text("The publishing key stays in this iPhone's Keychain. The shared page can be revoked from here later.")
                    }
                }
            }
            .navigationTitle("Share Web Page")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .alert("Unable to Share", isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(errorMessage ?? "Please try again.") }
            .confirmationDialog("Stop sharing this drive?", isPresented: $showRevokeConfirmation) {
                Button("Stop Sharing", role: .destructive) { revoke() }
            } message: {
                Text("The link will stop working and the uploaded photos will be deleted. Your drive in AllRoads stays on this phone.")
            }
        }
    }

    private func publish() {
        working = true
        Task {
            defer { working = false }
            do { published = try await WebShareService.publish(trip, serverURL: serverURL, key: publisherKey) }
            catch { errorMessage = error.localizedDescription }
        }
    }

    private func revoke() {
        guard let published else { return }
        working = true
        Task {
            defer { working = false }
            do {
                try await WebShareService.revoke(published, tripID: trip.id)
                self.published = nil
            } catch { errorMessage = error.localizedDescription }
        }
    }
}
