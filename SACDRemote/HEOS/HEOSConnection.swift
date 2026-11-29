import Foundation
import Network

/// HEOS CLI(TCP 1255) 연결 하나를 관리한다.
/// 모든 콜백은 메인 큐에서 실행되므로 MainActor 로 격리한다.
@MainActor
final class HEOSConnection {
    enum State: Equatable {
        case disconnected
        case connecting
        case ready
        case failed(String)
    }

    nonisolated static let port: UInt16 = 1255

    var onStateChange: ((State) -> Void)?
    var onEvent: ((HEOSResponse) -> Void)?

    private(set) var state: State = .disconnected {
        didSet {
            if oldValue != state { onStateChange?(state) }
        }
    }

    private var connection: NWConnection?
    private var buffer = Data()
    private var pending: [Pending] = []

    private struct Pending {
        let id: UUID
        let command: String
        let continuation: CheckedContinuation<HEOSResponse, Error>
    }

    // MARK: - 연결

    func connect(host: String) {
        teardown(error: HEOSError.connectionClosed)

        let tcp = NWProtocolTCP.Options()
        tcp.enableKeepalive = true
        tcp.keepaliveIdle = 30
        tcp.connectionTimeout = 5
        tcp.noDelay = true
        let parameters = NWParameters(tls: nil, tcp: tcp)

        let conn = NWConnection(
            host: NWEndpoint.Host(host),
            port: NWEndpoint.Port(rawValue: Self.port)!,
            using: parameters
        )
        connection = conn
        state = .connecting

        conn.stateUpdateHandler = { [weak self, weak conn] newState in
            MainActor.assumeIsolated {
                guard let self, let conn, self.connection === conn else { return }
                self.handle(newState)
            }
        }
        conn.start(queue: .main)
    }

    func disconnect() {
        teardown(error: HEOSError.connectionClosed)
        state = .disconnected
    }

    private func handle(_ newState: NWConnection.State) {
        switch newState {
        case .ready:
            state = .ready
            receive()
        case .waiting(let error):
            fail(error.localizedDescription)
        case .failed(let error):
            fail(error.localizedDescription)
        case .cancelled:
            teardown(error: HEOSError.connectionClosed)
            state = .disconnected
        default:
            break
        }
    }

    private func fail(_ message: String) {
        teardown(error: HEOSError.connectionClosed)
        state = .failed(message)
    }

    private func teardown(error: Error) {
        if let conn = connection {
            connection = nil
            conn.stateUpdateHandler = nil
            conn.cancel()
        }
        buffer.removeAll()
        let waiting = pending
        pending.removeAll()
        for item in waiting {
            item.continuation.resume(throwing: error)
        }
    }

    // MARK: - 수신

    private func receive() {
        guard let conn = connection else { return }
        conn.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self, weak conn] data, _, isComplete, error in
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

    /// 응답은 "\r\n" 으로 구분된다.
    private func processBuffer() {
        while let newline = buffer.firstIndex(of: 0x0A) {
            let lineData = buffer[buffer.startIndex..<newline]
            buffer = Data(buffer[buffer.index(after: newline)...])
            guard var line = String(data: lineData, encoding: .utf8) else { continue }
            line = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if !line.isEmpty { handleLine(line) }
        }
    }

    private func handleLine(_ line: String) {
        guard let response = HEOSResponse(line: line) else { return }
        if response.isEvent {
            onEvent?(response)
            return
        }
        if response.isUnderProcess { return }
        guard let index = pending.firstIndex(where: { $0.command == response.command }) else { return }
        let item = pending.remove(at: index)
        item.continuation.resume(returning: response)
    }

    // MARK: - 송신

    /// 명령을 보내고 같은 command 이름의 응답을 기다린다.
    @discardableResult
    func send(_ command: String, _ params: [(String, String)] = [], timeout: Double = 8) async throws -> HEOSResponse {
        guard let conn = connection, state == .ready else { throw HEOSError.notConnected }
        let line = HEOSCommand.build(command, params)
        let id = UUID()

        let response: HEOSResponse = try await withCheckedThrowingContinuation { continuation in
            pending.append(Pending(id: id, command: command, continuation: continuation))
            conn.send(content: Data(line.utf8), completion: .contentProcessed { [weak self] error in
                guard let error else { return }
                MainActor.assumeIsolated {
                    self?.resolve(id: id, with: .failure(error))
                }
            })
            Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                self?.resolve(id: id, with: .failure(HEOSError.timeout(command)))
            }
        }

        guard response.isSuccess else {
            throw HEOSError.failed(command: command, message: response.message["text"] ?? response.rawMessage)
        }
        return response
    }

    private func resolve(id: UUID, with result: Result<HEOSResponse, Error>) {
        guard let index = pending.firstIndex(where: { $0.id == id }) else { return }
        let item = pending.remove(at: index)
        item.continuation.resume(with: result)
    }
}
