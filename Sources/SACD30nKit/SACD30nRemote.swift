import SwiftUI

/// SACD 30n 리모컨의 연결 상태를 담는 객체.
///
/// 다른 앱에 넣을 때 연결을 앱 수명과 맞추고 싶으면 이 객체를 직접 만들어
/// `SACD30nRemoteView(controller:)` 에 넘긴다. 넘기지 않으면 화면이 스스로 만든다.
@MainActor
@Observable
public final class SACD30nController {
    let heos = HEOSClient()
    let ip = MarantzControl()
    let wiim = WiiMClient()

    public init() {}

    /// 저장된 IP 로 HEOS(1255)와 IP 제어(23)에 연결한다. 이미 연결되어 있으면 아무것도 하지 않는다.
    public func connect() {
        heos.connect()
        ip.connect(host: heos.host)
    }

    /// 두 연결을 모두 끊는다.
    public func disconnect() {
        heos.disconnect()
        ip.disconnect()
    }

    /// 기기 IP 를 코드에서 지정한다 (설정 화면에서 입력하는 것과 같다).
    public func setHost(_ host: String) {
        heos.setHost(host)
        heos.connect(force: true)
        ip.connect(host: host, force: true)
    }

    public var host: String { heos.host }
    public var isConnected: Bool { heos.isConnected || ip.isConnected }
}

/// SACD 30n 리모컨 화면 전체. 다른 앱의 탭이나 시트에 그대로 넣어 쓸 수 있다.
///
/// ```swift
/// import SACD30nKit
///
/// TabView {
///     SACD30nRemoteView()
///         .tabItem { Label("SACD 30n", systemImage: "opticaldisc") }
/// }
/// ```
///
/// 넣는 앱의 Info.plist 에는 `NSLocalNetworkUsageDescription` 이 있어야 한다.
public struct SACD30nRemoteView: View {
    /// 넣는 앱이 직접 넘긴 컨트롤러
    private let external: SACD30nController?
    /// 넘기지 않았을 때 화면이 처음 나타날 때 한 번만 만든다.
    /// (`State(initialValue:)` 로 만들면 부모 화면이 다시 그려질 때마다 새 객체가 생겼다 버려진다)
    @State private var owned: SACD30nController?
    @Environment(\.scenePhase) private var scenePhase
    private let wideInsets: EdgeInsets

    /// - Parameters:
    ///   - controller: 연결을 앱 수명에 맞추고 싶을 때 넘긴다. 없으면 화면이 만든다.
    ///   - wideInsets: 아이패드처럼 넓은 화면에서 리모컨 위아래로 비워 둘 공간.
    ///     넣는 앱의 제목 줄·탭 줄이 리모컨과 겹치지 않도록 지정한다. (아이폰 화면에는 영향 없음)
    public init(controller: SACD30nController? = nil, wideInsets: EdgeInsets = EdgeInsets()) {
        external = controller
        self.wideInsets = wideInsets
    }

    public var body: some View {
        if let controller = external ?? owned {
            RemoteView(wideInsets: wideInsets)
                .environment(controller.heos)
                .environment(controller.ip)
                .environment(controller.wiim)
                .task { controller.connect() }
                .onChange(of: scenePhase) { _, phase in
                    switch phase {
                    case .active:
                        controller.connect()
                        controller.ip.refresh()
                    case .background:
                        controller.disconnect()
                    default:
                        break
                    }
                }
        } else {
            Color(white: 0.05)
                .ignoresSafeArea()
                .onAppear { owned = SACD30nController() }
        }
    }
}
