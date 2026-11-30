import Foundation
import Network

/// Marantz/Denon IP 제어 프로토콜 (TCP 23, ASCII 명령 + CR).
///
/// 형식: `PWON\r`, `SI?\r`, `RCRC52505300\r` …
/// 기기는 상태가 바뀌면 같은 형식의 이벤트(`PWON`, `SICD`, `MV45` 등)를 보낸다.
/// 참고: Marantz ND8006 protocol v1.1.0 (같은 세대 네트워크 플레이어)
@MainActor
@Observable
final class MarantzControl {
    enum Status: Equatable {
        case disconnected
        case connecting
        case connected
        case failed(String)

        var label: String {
            switch self {
            case .disconnected: return "연결 안 됨"
            case .connecting: return "연결 중…"
            case .connected: return "연결됨"
            case .failed(let message): return "실패: \(message)"
            }
        }
    }

    nonisolated static let port: UInt16 = 23

    private(set) var status: Status = .disconnected
    /// PW: true = 켜짐, false = 대기
    private(set) var power: Bool?
    /// SI: CD, NET, BT, PC, COAXIAL, OPTICAL1 …
    private(set) var source: String?
    /// MV: 가변 출력 볼륨 (0.5 단위)
    private(set) var volume: Double?
    private(set) var muted: Bool?
    /// SLP: 0 = 꺼짐, 그 외 남은 분
    private(set) var sleepMinutes: Int?
    private(set) var lastMessage: String?

    var isConnected: Bool { status == .connected }

    /// MODEL 30 입력 (SACD 30n 리모컨 버스로 보내는 IRTX 코드). 실제 배선 순서대로만 둔다.
    /// 앰프는 상태를 알려 주지 않으므로 마지막으로 고른 입력을 기억해 INPUT ∧∨ 의 기준으로 쓴다.
    nonisolated static let ampInputs: [(code: String, name: String, device: String)] = [
        // RC-5 시스템 17 = TUNER. ND8006 문서의 LINE 1 / TUNER 표기는 실제 MODEL 30 과 반대였다.
        ("IRTX20063", "CD", "SACD 30n"),
        ("IRTX17063", "TUNER", "Inkel TD-2010"),
        ("IRTX1706310", "LINE 1", "SA-15S1"),
        ("IRTX21063", "PHONO", "Denon DP-37F"),
    ]
    nonisolated private static let ampInputKey = "sacd30n.ampInput.v5"
    private(set) var ampInputIndex: Int = min(max(UserDefaults.standard.integer(forKey: MarantzControl.ampInputKey), 0),
                                              MarantzControl.ampInputs.count - 1)

    /// SA-15S1 (SACD 30n 리모컨 버스로 연결된 세컨드 SACD). 상태를 알려 주지 않으므로 앱에서 누른 기준으로 기억한다.
    var sa15Power = false
    var sa15Playing = false

    func setAmpInput(_ index: Int) {
        guard Self.ampInputs.indices.contains(index) else { return }
        ampInputIndex = index
        UserDefaults.standard.set(index, forKey: Self.ampInputKey)
    }

    private var host = ""
    private var wantsConnection = false
    private var connection: NWConnection?
    private var buffer = Data()
    private var outbox: [String] = []
    private var pumpTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?

    // MARK: - 연결

    func connect(host newHost: String, force: Bool = false) {
        let trimmed = newHost.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        wantsConnection = true
        if !force, trimmed == host, status == .connected || status == .connecting { return }
        host = trimmed
        reconnectTask?.cancel()
        reconnectTask = nil
        open()
    }

    func disconnect() {
        wantsConnection = false
        reconnectTask?.cancel()
        reconnectTask = nil
        teardown()
        status = .disconnected
    }

    private func open() {
        teardown()
        let tcp = NWProtocolTCP.Options()
        tcp.connectionTimeout = 5
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 30
        tcp.noDelay = true

        let conn = NWConnection(
            host: NWEndpoint.Host(host),
            port: NWEndpoint.Port(rawValue: Self.port)!,
            using: NWParameters(tls: nil, tcp: tcp)
        )
        connection = conn
        status = .connecting
        conn.stateUpdateHandler = { [weak self, weak conn] state in
            MainActor.assumeIsolated {
                guard let self, let conn, self.connection === conn else { return }
                self.handle(state)
            }
        }
        conn.start(queue: .main)
    }

    private func handle(_ state: NWConnection.State) {
        switch state {
        case .ready:
            status = .connected
            receive()
            refresh()
        case .waiting(let error), .failed(let error):
            fail(error.localizedDescription)
        default:
            break
        }
    }

    private func fail(_ message: String) {
        teardown()
        status = .failed(message)
        scheduleReconnect()
    }

    private func teardown() {
        if let conn = connection {
            connection = nil
            conn.stateUpdateHandler = nil
            conn.cancel()
        }
        buffer.removeAll()
        outbox.removeAll()
    }

    private func scheduleReconnect() {
        guard wantsConnection, reconnectTask == nil else { return }
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.reconnectTask = nil
            if self.wantsConnection, self.status != .connected { self.open() }
        }
    }

    // MARK: - 송신

    /// 명령을 큐에 넣는다. 기기가 놓치지 않도록 80ms 간격으로 보낸다.
    func send(_ command: String) {
        guard connection != nil else { return }
        outbox.append(command)
        pump()
    }

    /// 전원, 입력, 볼륨, 음소거, 슬립 상태를 다시 읽는다.
    func refresh() {
        for query in ["PW?", "SI?", "MV?", "MU?", "SLP?"] { send(query) }
    }

    private func pump() {
        guard pumpTask == nil else { return }
        pumpTask = Task { [weak self] in
            while true {
                guard let self, !Task.isCancelled, let conn = self.connection, !self.outbox.isEmpty else { break }
                let command = self.outbox.removeFirst()
                conn.send(content: Data((command + "\r").utf8), completion: .contentProcessed { _ in })
                try? await Task.sleep(nanoseconds: 80_000_000)
            }
            self?.pumpTask = nil
        }
    }

    // MARK: - 수신

    private func receive() {
        guard let conn = connection else { return }
        conn.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self, weak conn] data, _, isComplete, error in
            MainActor.assumeIsolated {
                guard let self, let conn, self.connection === conn else { return }
                if let data, !data.isEmpty {
                    self.buffer.append(data)
                    self.processBuffer()
                }
                if let error {
                    self.fail(error.localizedDescription)
                    return
                }
                if isComplete {
                    self.fail("기기가 연결을 종료했습니다.")
                    return
                }
                self.receive()
            }
        }
    }

    private func processBuffer() {
        while let end = buffer.firstIndex(where: { $0 == 0x0D || $0 == 0x0A }) {
            let lineData = buffer[buffer.startIndex..<end]
            buffer = Data(buffer[buffer.index(after: end)...])
            let line = String(decoding: lineData, as: UTF8.self).trimmingCharacters(in: .whitespaces)
            if !line.isEmpty { parse(line) }
        }
    }

    private func parse(_ line: String) {
        lastMessage = line
        if line.hasPrefix("PW") {
            if line == "PWON" { power = true }
            if line == "PWSTANDBY" { power = false }
        } else if line.hasPrefix("MVMAX") {
            return
        } else if line.hasPrefix("MV") {
            let value = line.dropFirst(2).trimmingCharacters(in: .whitespaces)
            if let number = Int(value) {
                volume = value.count == 3 ? Double(number) / 10 : Double(number)
            }
        } else if line.hasPrefix("MU") {
            muted = line == "MUON"
        } else if line.hasPrefix("SLP") {
            let value = line.dropFirst(3).trimmingCharacters(in: .whitespaces)
            sleepMinutes = value == "OFF" ? 0 : Int(value)
        } else if line.hasPrefix("SI") {
            source = line.dropFirst(2).trimmingCharacters(in: .whitespaces)
        }
    }

    // MARK: - 표시용

    var sourceLabel: String? {
        guard let source else { return nil }
        switch source {
        case "CD": return "CD"
        case "NET": return "NETWORK"
        case "BT": return "Bluetooth"
        case "PC": return "USB-DAC"
        case "COAXIAL": return "COAXIAL"
        case "OPTICAL1": return "OPTICAL"
        case "OPTICAL2": return "OPTICAL 2"
        case "USB": return "USB"
        default: return source
        }
    }
}
