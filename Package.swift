// swift-tools-version:5.9
import PackageDescription

// SACD 30n 리모컨 (HEOS CLI + Marantz IP 제어) 을 다른 앱에 넣어 쓰기 위한 패키지.
// 이 저장소의 SACDRemote 앱도 이 패키지를 그대로 사용한다.
let package = Package(
    name: "SACD30nKit",
    platforms: [.iOS(.v17), .macCatalyst(.v17)],
    products: [
        .library(name: "SACD30nKit", targets: ["SACD30nKit"]),
    ],
    targets: [
        .target(name: "SACD30nKit", path: "Sources/SACD30nKit"),
    ]
)
