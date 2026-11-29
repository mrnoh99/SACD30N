import SwiftUI
import SACD30nKit

@main
struct SACDRemoteApp: App {
    var body: some Scene {
        WindowGroup {
            SACD30nRemoteView()
        }
    }
}
