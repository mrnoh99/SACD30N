import SwiftUI

@main
struct SACDRemoteApp: App {
    @State private var client = HEOSClient()
    @State private var ip = MarantzControl()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RemoteView()
                .environment(client)
                .environment(ip)
                .task { connectAll() }
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .active:
                connectAll()
                ip.refresh()
            case .background:
                client.disconnect()
                ip.disconnect()
            default:
                break
            }
        }
    }

    private func connectAll() {
        client.connect()
        ip.connect(host: client.host)
    }
}
