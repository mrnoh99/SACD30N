import Foundation
import Observation

/// 화면에서 사용하는 리모컨 상태와 동작.
@MainActor
@Observable
final class HEOSClient {
    enum Status: Equatable {
        case notConfigured
        case disconnected
        case connecting
        case connected
        case error(String)

        var label: String {
            switch self {
            case .notConfigured: return "기기 IP를 설정하세요"
            case .disconnected: return "연결 안 됨"
            case .connecting: return "연결 중…"
            case .connected: return "연결됨"
            case .error(let message): return "연결 실패: \(message)"
            }
        }
    }

    private enum Keys {
        // 다른 앱에 넣어도 키가 겹치지 않도록 접두어를 붙인다.
        static let host = "sacd30n.host"
        static let pid = "sacd30n.pid"
        static let legacyHost = "heos.host"
    }

    // MARK: - 상태

    private(set) var host: String
    private(set) var status: Status = .disconnected
    private(set) var players: [HEOSPlayer] = []
    private(set) var selectedPid: Int?

    private(set) var playState: PlayState = .unknown
    private(set) var volume: Double = 0
    private(set) var isMuted = false
    private(set) var nowPlaying: NowPlaying?
    private(set) var positionMs = 0
    private(set) var durationMs = 0

    private(set) var inputs: [HEOSInput] = HEOSInput.defaults
    private(set) var inputsFromDevice = false
    private(set) var favorites: [HEOSFavorite] = []
    private(set) var isLoadingFavorites = false

    var lastError: String?
    /// 슬라이더를 움직이는 동안에는 기기에서 온 볼륨 이벤트를 무시한다.
    var isAdjustingVolume = false

    var currentPlayer: HEOSPlayer? { players.first { $0.pid == selectedPid } }
    var isConnected: Bool { status == .connected }

    // MARK: - 내부

    private let connection = HEOSConnection()
    private var wantsConnection = false
    private var heartbeatTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var volumeTask: Task<Void, Never>?

    init() {
        host = UserDefaults.standard.string(forKey: Keys.host)
            ?? UserDefaults.standard.string(forKey: Keys.legacyHost)
            ?? ""
        if UserDefaults.standard.object(forKey: Keys.pid) != nil {
            selectedPid = UserDefaults.standard.integer(forKey: Keys.pid)
        }
        if host.isEmpty { status = .notConfigured }

        connection.onStateChange = { [weak self] state in
            self?.connectionStateChanged(state)
        }
        connection.onEvent = { [weak self] event in
            self?.handleEvent(event)
        }
    }

    // MARK: - 연결 관리

    func setHost(_ newHost: String) {
        let trimmed = newHost.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != host else { return }
        host = trimmed
        UserDefaults.standard.set(trimmed, forKey: Keys.host)
        players = []
        selectedPid = nil
        UserDefaults.standard.removeObject(forKey: Keys.pid)
    }

    /// 앱이 활성화될 때 호출. 이미 연결 중이면 아무것도 하지 않는다.
    func connect(force: Bool = false) {
        guard !host.isEmpty else {
            status = .notConfigured
            return
        }
        wantsConnection = true
        if !force, status == .connected || status == .connecting { return }
        reconnectTask?.cancel()
        reconnectTask = nil
        connection.connect(host: host)
    }

    func disconnect() {
        wantsConnection = false
        reconnectTask?.cancel()
        reconnectTask = nil
        heartbeatTask?.cancel()
        heartbeatTask = nil
        connection.disconnect()
        status = host.isEmpty ? .notConfigured : .disconnected
    }

    private func connectionStateChanged(_ state: HEOSConnection.State) {
        switch state {
        case .connecting:
            status = .connecting
        case .ready:
            status = .connected
            startHeartbeat()
            Task { await onConnected() }
        case .failed(let message):
            status = .error(message)
            heartbeatTask?.cancel()
            heartbeatTask = nil
            scheduleReconnect()
        case .disconnected:
            heartbeatTask?.cancel()
            heartbeatTask = nil
            if !wantsConnection {
                status = host.isEmpty ? .notConfigured : .disconnected
            }
        }
    }

    private func scheduleReconnect() {
        guard wantsConnection, reconnectTask == nil else { return }
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.reconnectTask = nil
            if self.wantsConnection, self.status != .connected {
                self.connection.connect(host: self.host)
            }
        }
    }

    /// CLI 모듈이 대기 상태로 돌아가지 않도록 주기적으로 heart_beat 를 보낸다.
    private func startHeartbeat() {
        heartbeatTask?.cancel()
        heartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                guard let self, !Task.isCancelled else { return }
                _ = try? await self.connection.send("system/heart_beat")
            }
        }
    }

    private func onConnected() async {
        do {
            try await connection.send("system/register_for_change_events", [("enable", "on")])
            try await refreshPlayers()
        } catch {
            lastError = error.localizedDescription
            return
        }
        await refreshPlayerState()
        await loadInputs()
    }

    // MARK: - 플레이어

    func refreshPlayers() async throws {
        let response = try await connection.send("player/get_players")
        let list = response.payloadArray.compactMap(HEOSPlayer.init)
        players = list
        if let pid = selectedPid, list.contains(where: { $0.pid == pid }) { return }
        let preferred = list.first { $0.ip == host }
            ?? list.first { $0.model.localizedCaseInsensitiveContains("SACD") }
            ?? list.first
        selectedPid = preferred?.pid
        if let pid = selectedPid { UserDefaults.standard.set(pid, forKey: Keys.pid) }
    }

    func selectPlayer(_ pid: Int) {
        guard pid != selectedPid else { return }
        selectedPid = pid
        UserDefaults.standard.set(pid, forKey: Keys.pid)
        nowPlaying = nil
        favorites = []
        Task {
            await refreshPlayerState()
            await loadInputs()
        }
    }

    func refreshPlayerState() async {
        guard let pid = selectedPid else { return }
        let p = [("pid", String(pid))]
        if let r = try? await connection.send("player/get_play_state", p) {
            playState = PlayState(rawValue: r.message["state"] ?? "") ?? .unknown
        }
        if let r = try? await connection.send("player/get_volume", p),
           let level = r.message["level"].flatMap(Double.init) {
            volume = level
        }
        if let r = try? await connection.send("player/get_mute", p) {
            isMuted = r.message["state"] == "on"
        }
        await fetchNowPlaying()
    }

    private func fetchNowPlaying() async {
        guard let pid = selectedPid else { return }
        if let r = try? await connection.send("player/get_now_playing_media", [("pid", String(pid))]) {
            let media = NowPlaying(r.payloadDict)
            nowPlaying = media.isEmpty ? nil : media
            positionMs = 0
            durationMs = 0
        }
    }

    // MARK: - 이벤트

    private func handleEvent(_ event: HEOSResponse) {
        let m = event.message
        let isCurrent = m["pid"].flatMap(Int.init) == selectedPid

        switch event.command {
        case "event/player_state_changed":
            if isCurrent, let s = m["state"] { playState = PlayState(rawValue: s) ?? .unknown }
        case "event/player_volume_changed":
            guard isCurrent else { return }
            if !isAdjustingVolume, volumeTask == nil, let level = m["level"].flatMap(Double.init) {
                volume = level
            }
            if let mute = m["mute"] { isMuted = mute == "on" }
        case "event/player_now_playing_changed":
            if isCurrent { Task { await fetchNowPlaying() } }
        case "event/player_now_playing_progress":
            guard isCurrent else { return }
            positionMs = Int(m["cur_pos"] ?? "") ?? 0
            durationMs = Int(m["duration"] ?? "") ?? 0
        case "event/players_changed":
            Task { try? await refreshPlayers() }
        case "event/player_playback_error":
            if isCurrent { lastError = m["error"] ?? "재생 오류" }
        default:
            break
        }
    }

    // MARK: - 재생 제어

    func togglePlayPause() {
        let target: PlayState = playState == .play ? .pause : .play
        playState = target
        run("player/set_play_state", [("state", target.rawValue)])
    }

    func stop() {
        playState = .stop
        run("player/set_play_state", [("state", "stop")])
    }

    func next() { run("player/play_next") }
    func previous() { run("player/play_previous") }

    // MARK: - 볼륨

    /// 슬라이더 값 변경. 짧게 디바운스해서 보낸다.
    func setVolume(_ level: Double) {
        volume = level
        volumeTask?.cancel()
        volumeTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard let self, !Task.isCancelled else { return }
            await self.perform("player/set_volume", [("level", String(Int(level.rounded())))])
            if !Task.isCancelled { self.volumeTask = nil }
        }
    }

    func volumeUp() { run("player/volume_up", [("step", "2")]) }
    func volumeDown() { run("player/volume_down", [("step", "2")]) }
    func toggleMute() {
        isMuted.toggle()
        run("player/toggle_mute")
    }

    // MARK: - 입력

    /// AUX 입력 소스(sid=1027)를 탐색해 기기가 노출하는 입력 목록을 얻는다.
    func loadInputs() async {
        var found: [HEOSInput] = []
        if let root = try? await connection.send("browse/browse", [("sid", "1027")], timeout: 10) {
            let items = root.payloadArray
            found = items.compactMap(HEOSInput.init)

            if found.isEmpty {
                let name = currentPlayer?.name
                let target = items.first { ($0["name"] as? String) == name } ?? items.first
                if let target, let sid = heosInt(target["sid"]) {
                    var params = [("sid", String(sid))]
                    if let cid = target["cid"] as? String { params.append(("cid", cid)) }
                    if let sub = try? await connection.send("browse/browse", params, timeout: 10) {
                        found = sub.payloadArray.compactMap(HEOSInput.init)
                    }
                }
            }
        }
        inputsFromDevice = !found.isEmpty
        inputs = found.isEmpty ? HEOSInput.defaults : found
    }

    func playInput(_ input: HEOSInput) {
        run("browse/play_input", [("input", input.mid)])
    }

    // MARK: - 즐겨찾기 (HEOS Favorites)

    func loadFavorites() async {
        isLoadingFavorites = true
        defer { isLoadingFavorites = false }
        do {
            let r = try await connection.send("browse/browse", [("sid", "1028")], timeout: 10)
            favorites = r.payloadArray.enumerated().map { index, item in
                HEOSFavorite(
                    index: index + 1,
                    name: item["name"] as? String ?? "즐겨찾기 \(index + 1)",
                    imageURL: (item["image_url"] as? String).flatMap { $0.isEmpty ? nil : URL(string: $0) }
                )
            }
        } catch {
            lastError = "즐겨찾기를 불러오지 못했습니다. HEOS 계정 로그인이 필요할 수 있습니다.\n\(error.localizedDescription)"
        }
    }

    func playFavorite(_ favorite: HEOSFavorite) {
        run("browse/play_preset", [("preset", String(favorite.index))])
    }

    // MARK: - 재생 대기열

    private(set) var queue: [HEOSQueueItem] = []
    private(set) var isLoadingQueue = false

    func loadQueue() async {
        guard let pid = selectedPid else { return }
        isLoadingQueue = true
        defer { isLoadingQueue = false }
        do {
            let r = try await connection.send("player/get_queue", [("pid", String(pid)), ("range", "0,199")], timeout: 10)
            queue = r.payloadArray.compactMap(HEOSQueueItem.init)
        } catch {
            lastError = "대기열을 불러오지 못했습니다.\n\(error.localizedDescription)"
        }
    }

    func playQueueItem(_ item: HEOSQueueItem) {
        run("player/play_queue", [("qid", String(item.qid))])
    }

    // MARK: - 공통

    private func run(_ command: String, _ extra: [(String, String)] = []) {
        Task { await perform(command, extra) }
    }

    private func perform(_ command: String, _ extra: [(String, String)] = []) async {
        guard let pid = selectedPid else {
            lastError = HEOSError.notConnected.localizedDescription
            return
        }
        do {
            try await connection.send(command, [("pid", String(pid))] + extra)
        } catch {
            lastError = error.localizedDescription
            if command == "player/set_play_state" || command == "player/toggle_mute" {
                await refreshPlayerState()
            }
        }
    }
}
