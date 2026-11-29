import SwiftUI

@main
struct SACDRemoteApp: App {
    @State private var client = HEOSClient()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RemoteView()
                .environment(client)
                .task { client.connect() }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active: client.connect()
            case .background: client.disconnect()
            default: break
            }
        }
    }
}
