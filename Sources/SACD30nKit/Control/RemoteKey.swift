import Foundation

/// 실물 리모컨(RC003PMCD 계열)의 키.
enum RemoteKey: Hashable {
    // 상단
    case cdPower, eject, sleep, ampPower
    // 소스
    case internetRadio, usb, musicServers, optical, coaxial, usbDac, cd, bluetooth, favorites
    // 재생
    case previous, playPause, next, stop
    // AMP 블록 (Model 30 은 SACD 30n 리모컨 버스로만 제어된다)
    case inputUp, inputDown, toneBalance, volumeUp, volumeDown, mute
    // 메뉴
    case queueProgram, option, cursorUp, cursorDown, cursorLeft, cursorRight, enter, back, setup
    // 숫자 및 하단
    case digit(Int), plus10, clear, random, repeatMode, info, dimmer
}

/// 볼륨/음소거 키가 제어할 대상.
enum VolumeTarget: String, CaseIterable, Identifiable {
    /// 실물 리모컨과 같이 Marantz 앰프를 제어 (SACD 30n의 REMOTE CONTROL 단자로 연결된 경우)
    case amp
    /// SACD 30n 자체의 가변 출력(헤드폰 / 가변 라인아웃)
    case player

    static let storageKey = "sacd30n.volumeTarget"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .amp: return "AMP (리모컨 단자로 연결된 앰프)"
        case .player: return "SACD 30n 가변 출력"
        }
    }
}

/// 재생 키(⏮ ⏯ ⏭ ⏹, 트레이, CD 전원, RANDOM, REPEAT)가 조종할 기기.
enum PlaybackTarget: String, CaseIterable, Identifiable {
    case sacd30n
    /// SACD 30n → MODEL 30 → SA-15S1 리모컨 버스 (SA-15S1 뒷면 스위치 EXT)
    case sa15s1
    /// WiiM Mini HTTP API
    case wiim

    static let storageKey = "sacd30n.playbackTarget"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .sacd30n: return "SACD 30n"
        case .sa15s1: return "SA-15S1"
        case .wiim: return "WiiM Mini"
        }
    }

    /// 재생 대상이 바뀌는 키
    static func routes(_ key: RemoteKey) -> Bool {
        switch key {
        case .previous, .playPause, .next, .stop, .eject, .cdPower, .random, .repeatMode: return true
        default: return false
        }
    }
}

/// 키 입력을 IP 제어 명령(포트 23)으로 바꾸고, IP 제어가 안 될 때는 가능한 키만 HEOS 로 대신 보낸다.
@MainActor
struct RemoteDispatcher {
    let heos: HEOSClient
    let ip: MarantzControl
    let volumeTarget: VolumeTarget
    let wiim: WiiMClient
    let target: PlaybackTarget

    func press(_ key: RemoteKey) {
        if target == .wiim, PlaybackTarget.routes(key) {
            guard let command = wiimCommand(for: key) else { return }
            let heos = heos
            let wiim = wiim
            Task { if let error = await wiim.send(command) { heos.lastError = error } }
            return
        }
        if target == .sa15s1, PlaybackTarget.routes(key) {
            guard ip.isConnected, let command = sa15Command(for: key) else {
                heos.lastError = "SA-15S1 은 SACD 30n IP 제어(23번 포트) 연결이 필요합니다."
                return
            }
            updateSA15State(after: key)
            ip.send(command)
            return
        }
        if ip.isConnected, let index = ampInputIndex(for: key) {
            ip.setAmpInput(index)
            ip.send(MarantzControl.ampInputs[index].code)
            return
        }
        if ip.isConnected, let command = ipCommand(for: key) {
            ip.send(command)
        } else if let action = heosFallback(for: key) {
            action()
        } else {
            heos.lastError = "이 키는 IP 제어(23번 포트) 연결이 필요합니다.\n설정에서 IP 제어 상태를 확인하세요."
        }
    }

    func isAvailable(_ key: RemoteKey) -> Bool {
        if target == .wiim, PlaybackTarget.routes(key) { return wiim.isConfigured && wiimCommand(for: key) != nil }
        if target == .sa15s1, PlaybackTarget.routes(key) { return ip.isConnected && sa15Command(for: key) != nil }
        if ip.isConnected { return ipCommand(for: key) != nil }
        return heosFallback(for: key) != nil
    }

    /// 앰프 입력 키를 눌렀을 때 선택될 입력 번호 (MarantzControl.ampInputs 기준).
    private func ampInputIndex(for key: RemoteKey) -> Int? {
        let count = MarantzControl.ampInputs.count
        switch key {
        case .inputUp: return (ip.ampInputIndex + 1) % count
        case .inputDown: return (ip.ampInputIndex + count - 1) % count
        default: return nil
        }
    }

    /// SA-15S1: ND8006 protocol 의 "CD:" IRTX 코드 (RC-5 시스템 20). SACD 30n 은 자기가 내보낸 코드에 반응하지 않는다.
    private func sa15Command(for key: RemoteKey) -> String? {
        switch key {
        case .cdPower: return ip.sa15Power ? "IRTX2001202" : "IRTX2001201"
        case .eject: return "IRTX20045"
        case .previous: return "IRTX20033"
        case .next: return "IRTX20032"
        case .playPause: return ip.sa15Playing ? "IRTX20048" : "IRTX20053"
        case .stop: return "IRTX20054"
        case .repeatMode: return "IRTX20029"
        case .random: return "IRTX20028"
        default: return nil
        }
    }

    private func updateSA15State(after key: RemoteKey) {
        switch key {
        case .cdPower:
            ip.sa15Power.toggle()
            if !ip.sa15Power { ip.sa15Playing = false }
        case .playPause:
            ip.sa15Playing.toggle()
            ip.sa15Power = true
        case .stop, .eject:
            ip.sa15Playing = false
        default:
            break
        }
    }

    /// WiiM HTTP API 의 setPlayerCmd 명령.
    private func wiimCommand(for key: RemoteKey) -> String? {
        switch key {
        case .playPause: return "setPlayerCmd:onepause"
        case .previous: return "setPlayerCmd:prev"
        case .next: return "setPlayerCmd:next"
        case .stop: return "setPlayerCmd:stop"
        default: return nil
        }
    }

    /// ND8006 protocol v1.1.0 의 RCRC5(리모컨 코드 에뮬레이션)·SI·PW·MV·MU·BD 명령.
    func ipCommand(for key: RemoteKey) -> String? {
        switch key {
        case .cdPower:
            switch ip.power {
            case .some(true): return "PWSTANDBY"
            case .some(false): return "PWON"
            case .none: return "RCRC52501200"
            }
        case .eject: return "BDOPEN/CLOSE"
        case .sleep: return "RCRC52503801"
        case .ampPower: return "RCRC516012"

        case .internetRadio: return "RCRC52506351"
        case .usb: return "RCRC52506321"
        case .musicServers: return "RCRC52506350"
        case .optical: return "SIOPTICAL1"
        case .coaxial: return "SICOAXIAL"
        case .usbDac: return "SIPC"
        case .cd: return "SICD"
        case .bluetooth: return "SIBT"
        case .favorites: return "RCRC52511921"

        case .previous: return "RCRC52503300"
        case .playPause: return "RCRC52505300"
        case .next: return "RCRC52503200"
        case .stop: return "RCRC52505400"

        // MODEL 30 입력 (IRTX, ND8006 protocol 의 AMP 입력 코드) — 배선 순서는 MarantzControl.ampInputs
        case .inputUp, .inputDown:
            return ampInputIndex(for: key).map { MarantzControl.ampInputs[$0].code }
        // MODEL 30 의 TONE/BALANCE 는 톤·밸런스 회로 켜기/끄기 토글 = Marantz 앰프의 Source Direct (ND8006 protocol "AMP: Source Direct")
        case .toneBalance: return "IRTX1634"
        // AMP 키는 음소거(IRTX1613)가 동작하는 것과 같은 IRTX 경로로 보낸다.
        case .volumeUp: return volumeTarget == .amp ? "IRTX1616" : "MVUP"
        case .volumeDown: return volumeTarget == .amp ? "IRTX1617" : "MVDOWN"
        case .mute:
            if volumeTarget == .amp { return "IRTX1613" }
            return ip.muted == true ? "MUOFF" : "MUON"

        case .queueProgram: return ip.source == "CD" ? "RCRC52503600" : "RCRC52503610"
        case .option: return "RCRC52508220"
        case .cursorUp: return "RCRC52508000"
        case .cursorDown: return "RCRC52508100"
        case .cursorLeft: return "RCRC52508500"
        case .cursorRight: return "RCRC52508600"
        case .enter: return "RCRC52508700"
        case .back: return "RCRC52508710"
        case .setup: return "RCRC52508200"

        case .digit(let n): return "RCRC5250\(String(format: "%02d", n))00"
        case .plus10: return "RCRC52501000"
        case .clear: return "RCRC52504900"
        case .random: return "RCRC52502800"
        case .repeatMode: return "RCRC52502900"
        case .info: return "RCRC52501100"
        case .dimmer: return "RCRC52507100"
        }
    }

    /// IP 제어가 끊겼을 때 HEOS CLI 로 대신할 수 있는 키.
    private func heosFallback(for key: RemoteKey) -> (() -> Void)? {
        guard heos.isConnected else { return nil }
        let client = heos
        switch key {
        case .playPause: return { client.togglePlayPause() }
        case .next: return { client.next() }
        case .previous: return { client.previous() }
        case .stop: return { client.stop() }
        case .volumeUp where volumeTarget == .player: return { client.volumeUp() }
        case .volumeDown where volumeTarget == .player: return { client.volumeDown() }
        case .mute where volumeTarget == .player: return { client.toggleMute() }
        case .optical: return { client.playInput(HEOSInput(mid: "inputs/optical_in_1")) }
        case .coaxial: return { client.playInput(HEOSInput(mid: "inputs/coax_in_1")) }
        case .usbDac: return { client.playInput(HEOSInput(mid: "inputs/usbdac")) }
        default: return nil
        }
    }
}
