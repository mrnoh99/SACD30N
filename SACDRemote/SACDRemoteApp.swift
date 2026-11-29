import SwiftUI
import SACD30nKit

@main
struct SACDRemoteApp: App {
    /// CI 스크린샷용: `-fitTestHeight 500` 으로 실행하면 높이가 제한된 화면(넣는 앱 안)처럼 보여 준다.
    private let fitTestHeight = UserDefaults.standard.double(forKey: "fitTestHeight")

    var body: some Scene {
        WindowGroup {
            if fitTestHeight > 0 {
                VStack(spacing: 0) {
                    Color.blue.frame(height: 50)
                    SACD30nRemoteView(wideInsets: EdgeInsets(top: 56, leading: 0, bottom: 64, trailing: 0))
                        .frame(height: fitTestHeight)
                    Color.blue.frame(height: 50)
                }
            } else {
                SACD30nRemoteView()
            }
        }
    }
}
