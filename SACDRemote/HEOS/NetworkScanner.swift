import Foundation
import Network
import Darwin

struct DiscoveredDevice: Identifiable, Hashable {
    let host: String
    let name: String
    let model: String

    var id: String { host }
}

/// 같은 서브넷의 호스트들에 TCP 1255 로 접속해 HEOS 기기를 찾는다.
/// (SSDP 멀티캐스트는 Apple 의 별도 권한 승인이 필요하므로 사용하지 않는다.)
@MainActor
@Observable
final class NetworkScanner {
    private(set) var isScanning = false
    private(set) var progress: Double = 0
    private(set) var devices: [DiscoveredDevice] = []
    private(set) var message: String?

    func scan() async {
        guard !isScanning else { return }
        guard let local = LocalNetwork.wifiIPv4() else {
            message = "Wi-Fi 주소를 확인할 수 없습니다."
            return
        }
        let hosts = LocalNetwork.hosts(address: local.address, netmask: local.netmask)
        guard !hosts.isEmpty else {
            message = "검색할 주소가 없습니다."
            return
        }

        isScanning = true
        progress = 0
        devices = []
        message = "\(LocalNetwork.format(local.address)) 네트워크 검색 중…"

        let batchSize = 32
        var done = 0
        for start in stride(from: 0, to: hosts.count, by: batchSize) {
            let batch = Array(hosts[start..<min(start + batchSize, hosts.count)])
            await withTaskGroup(of: DiscoveredDevice?.self) { group in
                for host in batch {
                    group.addTask { await HEOSProbe(host: host).run() }
                }
                for await device in group {
                    if let device { devices.append(device) }
                }
            }
            done += batch.count
            progress = Double(done) / Double(hosts.count)
        }

        devices.sort { $0.host.compare($1.host, options: .numeric) == .orderedAscending }
        isScanning = false
        message = devices.isEmpty ? "HEOS 기기를 찾지 못했습니다." : nil
    }
}

/// 한 호스트에 접속해 `player/get_players` 응답이 오는지 확인한다.
final class HEOSProbe: @unchecked Sendable {
    private let host: String
    private let timeout: Double
    private let queue: DispatchQueue
    private let connection: NWConnection
    private var buffer = Data()
    private var finished = false
    private var continuation: CheckedContinuation<DiscoveredDevice?, Never>?

    init(host: String, timeout: Double = 2.0) {
        self.host = host
        self.timeout = timeout
        self.queue = DispatchQueue(label: "heos.probe.\(host)")
        let tcp = NWProtocolTCP.Options()
        tcp.connectionTimeout = 2
        self.connection = NWConnection(
            host: NWEndpoint.Host(host),
            port: NWEndpoint.Port(rawValue: HEOSConnection.port)!,
            using: NWParameters(tls: nil, tcp: tcp)
        )
    }

    func run() async -> DiscoveredDevice? {
        await withCheckedContinuation { continuation in
            queue.async {
                self.continuation = continuation
                self.start()
            }
        }
    }

    private func start() {
        connection.stateUpdateHandler = { [self] state in
            switch state {
            case .ready:
                let line = HEOSCommand.build("player/get_players", [])
                connection.send(content: Data(line.utf8), completion: .idempotent)
                receive()
            case .failed, .waiting, .cancelled:
                finish(nil)
            default:
                break
            }
        }
        queue.asyncAfter(deadline: .now() + timeout) { [self] in finish(nil) }
        connection.start(queue: queue)
    }

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [self] data, _, isComplete, error in
            if let data { buffer.append(data) }
            while let newline = buffer.firstIndex(of: 0x0A) {
                let lineData = buffer[buffer.startIndex..<newline]
                buffer = Data(buffer[buffer.index(after: newline)...])
                if let line = String(data: lineData, encoding: .utf8),
                   let response = HEOSResponse(line: line.trimmingCharacters(in: .whitespacesAndNewlines)),
                   response.command == "player/get_players" {
                    let players = response.payloadArray.compactMap(HEOSPlayer.init)
                    let player = players.first { $0.ip == host } ?? players.first
                    finish(DiscoveredDevice(host: host, name: player?.name ?? "HEOS 기기", model: player?.model ?? ""))
                    return
                }
            }
            if error != nil || isComplete {
                finish(nil)
            } else {
                receive()
            }
        }
    }

    /// queue 에서만 호출된다.
    private func finish(_ device: DiscoveredDevice?) {
        guard !finished else { return }
        finished = true
        connection.stateUpdateHandler = nil
        connection.cancel()
        continuation?.resume(returning: device)
        continuation = nil
    }
}

enum LocalNetwork {
    /// Wi-Fi(en0) 의 IPv4 주소와 넷마스크 (호스트 바이트 순서)
    static func wifiIPv4() -> (address: UInt32, netmask: UInt32)? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return nil }
        defer { freeifaddrs(ifaddr) }

        var fallback: (address: UInt32, netmask: UInt32)?
        for pointer in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let ifa = pointer.pointee
            guard let addr = ifa.ifa_addr, let mask = ifa.ifa_netmask,
                  addr.pointee.sa_family == UInt8(AF_INET) else { continue }
            let flags = Int32(bitPattern: ifa.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_LOOPBACK == 0 else { continue }

            let address = addr.withMemoryRebound(to: sockaddr_in.self, capacity: 1) {
                UInt32(bigEndian: $0.pointee.sin_addr.s_addr)
            }
            let netmask = mask.withMemoryRebound(to: sockaddr_in.self, capacity: 1) {
                UInt32(bigEndian: $0.pointee.sin_addr.s_addr)
            }
            let name = String(cString: ifa.ifa_name)
            if name == "en0" { return (address, netmask) }
            if fallback == nil, name.hasPrefix("en") { fallback = (address, netmask) }
        }
        return fallback
    }

    /// 검색 대상 주소 목록. 서브넷이 /24 보다 크면 내 주소가 속한 /24 만 검색한다.
    static func hosts(address: UInt32, netmask: UInt32) -> [String] {
        var network = address & netmask
        var broadcast = network | ~netmask
        if broadcast &- network > 256 {
            network = address & 0xFFFF_FF00
            broadcast = network | 0xFF
        }
        guard broadcast > network &+ 1 else { return [] }
        return ((network + 1)...(broadcast - 1))
            .filter { $0 != address }
            .map(format)
    }

    static func format(_ value: UInt32) -> String {
        "\(value >> 24 & 0xFF).\(value >> 16 & 0xFF).\(value >> 8 & 0xFF).\(value & 0xFF)"
    }
}
