import SwiftUI
import UIKit

/// 실물 리모컨과 같은 배치의 메인 화면.
struct RemoteView: View {
    /// 넓은 화면(아이패드)에서 위아래로 비워 둘 공간. 넣는 앱의 제목 줄·탭 줄 몫.
    var wideInsets = EdgeInsets()
    @Environment(HEOSClient.self) private var heos
    @Environment(MarantzControl.self) private var ip
    @Environment(WiiMClient.self) private var wiim
    @AppStorage(VolumeTarget.storageKey) private var volumeTargetRaw = VolumeTarget.amp.rawValue
    @AppStorage(PlaybackTarget.storageKey) private var playbackTargetRaw = PlaybackTarget.sacd30n.rawValue
    @State private var sheet: ActiveSheet?
    /// 넓은 화면에서 축소 전 리모컨 크기
    @State private var wideNaturalSize: CGSize = .zero
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// 아이패드처럼 가로 공간이 넓으면 리모컨을 좌우 두 열로 펼친다.
    /// (Split View 등으로 좁아지면 자동으로 한 열로 돌아간다)
    private var isWide: Bool { horizontalSizeClass == .regular }

    enum ActiveSheet: String, Identifiable {
        case settings
        var id: String { rawValue }
    }

    private var volumeTarget: VolumeTarget { VolumeTarget(rawValue: volumeTargetRaw) ?? .amp }
    private var dispatcher: RemoteDispatcher {
        RemoteDispatcher(heos: heos, ip: ip, volumeTarget: volumeTarget, wiim: wiim,
                         target: PlaybackTarget(rawValue: playbackTargetRaw) ?? .sacd30n)
    }

    var body: some View {
        Group {
            if isWide {
                fittedRemote
            } else {
                ScrollView {
                    remoteBody
                        .frame(maxWidth: 420)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 32)
                        .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
        }
        .background(Color(white: 0.05).ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .sheet(item: $sheet) { item in
            switch item {
            case .settings: SettingsView()
            }
        }
        .alert("알림", isPresented: Binding(
            get: { heos.lastError != nil },
            set: { if !$0 { heos.lastError = nil } }
        )) {
            Button("확인", role: .cancel) {}
        } message: {
            Text(heos.lastError ?? "")
        }
        .onAppear {
            if heos.status == .notConfigured { sheet = .settings }
        }
    }

    // MARK: - 넓은 화면: 한 화면에 맞추기

    /// 넓은 화면에서 리모컨을 원래 크기로 그린 뒤, 화면 높이·폭에 맞게 통째로 줄인다.
    /// 아이패드 가로 화면이나 탭바가 있는 앱 안에서도 스크롤 없이 전체가 보인다.
    private var fittedRemote: some View {
        GeometryReader { geo in
            let margin: CGFloat = 20
            // 넣는 앱이 비워 둔 위아래 줄(wideInsets)을 뺀 공간에 맞춘다.
            // (두 앱에서는 이 공간이 아이패드 화면 높이의 약 70% 가 된다)
            let available = CGSize(width: max(geo.size.width - margin * 2, 1),
                                   height: max(geo.size.height - margin * 2, 1))
            let scale = Self.fitScale(natural: wideNaturalSize, available: available)
            remoteBody
                .frame(width: Self.wideNaturalWidth)
                .fixedSize(horizontal: false, vertical: true)
                // 축소 전 크기를 잰다. (scaleEffect 는 레이아웃 크기를 바꾸지 않으므로 값이 되먹임되지 않는다)
                .onGeometryChange(for: CGSize.self) { proxy in
                    proxy.size
                } action: { size in
                    if size != wideNaturalSize { wideNaturalSize = size }
                }
                .scaleEffect(scale)
                .frame(width: geo.size.width, height: geo.size.height)
                // 크기를 재기 전 첫 프레임에 원래 크기로 넘쳐 보이지 않게 한다.
                .opacity(wideNaturalSize == .zero ? 0 : 1)
        }
        .clipped()
        .padding(.top, wideInsets.top)
        .padding(.bottom, wideInsets.bottom)
    }

    /// 원래 크기를 주어진 공간에 맞추는 배율 (최대 1.25배)
    static func fitScale(natural: CGSize, available: CGSize) -> CGFloat {
        guard natural.width > 0, natural.height > 0 else { return 1 }
        return min(1.25, available.width / natural.width, available.height / natural.height)
    }

    /// 넓은 화면에서 리모컨을 그리는 기준 폭 (실제 표시는 화면에 맞게 확대·축소)
    private static let wideNaturalWidth: CGFloat = 880

    // MARK: - 리모컨 본체

    private var remoteBody: some View {
        VStack(spacing: isWide ? 14 : 22) {
            StatusHeader(
                onSettings: { sheet = .settings }
            )
            if isWide {
                // 왼쪽: 전원·소스·재생·AMP / 오른쪽: 메뉴·휠·번호 키
                HStack(alignment: .top, spacing: 40) {
                    VStack(spacing: 14) {
                        topRow
                        sourcePanel
                        transport
                        ampPanel
                    }
                    .frame(maxWidth: .infinity)

                    Rectangle()
                        .fill(Color.white.opacity(0.06))
                        .frame(width: 1)

                    VStack(spacing: 14) {
                        menuRow
                        cursorPad
                        backSetupRow
                        numberPad
                    }
                    .frame(maxWidth: .infinity)
                }
                .fixedSize(horizontal: false, vertical: true)
            } else {
                topRow
                sourcePanel
                transport
                ampPanel
                menuRow
                cursorPad
                backSetupRow
                numberPad
            }
            bottomLogo
        }
        .padding(.horizontal, isWide ? 32 : 18)
        .padding(.vertical, isWide ? 18 : 24)
        .background(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .fill(LinearGradient(colors: [Color(white: 0.24), Color(white: 0.13)],
                                     startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.7), radius: 12, y: 6)
        )
    }

    private var topRow: some View {
        HStack {
            captioned("CD") { iconKey(.cdPower, "power", size: 50) }
            Spacer()
            captioned(" ") { iconKey(.eject, "eject.fill", size: 50, iconSize: 15) }
            Spacer()
            captioned(sleepCaption) { textKey(.sleep, "SLEEP", size: 50) }
            Spacer()
            captioned("AMP") { iconKey(.ampPower, "power", size: 50) }
        }
        .padding(.horizontal, 6)
    }

    private var sleepCaption: String {
        guard let minutes = ip.sleepMinutes, minutes > 0 else { return " " }
        return "\(minutes)분"
    }

    private var sourcePanel: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 16) {
            GridRow {
                sourceKey(.internetRadio, "INTERNET\nRADIO")
                sourceKey(.usb, "USB", active: ip.source == "USB")
                sourceKey(.musicServers, "MUSIC\nSERVERS")
            }
            GridRow {
                sourceKey(.optical, "OPTICAL", active: ip.source?.hasPrefix("OPTICAL") == true)
                sourceKey(.coaxial, "COAXIAL", active: ip.source == "COAXIAL")
                sourceKey(.usbDac, "USB-DAC", active: ip.source == "PC")
            }
            GridRow {
                sourceKey(.cd, "CD", active: ip.source == "CD")
                sourceKey(.bluetooth, "Bluetooth", active: ip.source == "BT")
                sourceKey(.favorites, "FAVORITES")
            }
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(PanelOutline())
    }

    private func sourceKey(_ key: RemoteKey, _ title: String, active: Bool = false) -> some View {
        textKey(key, title, size: 58, active: active)
            .frame(maxWidth: .infinity)
    }

    private var transport: some View {
        VStack(spacing: 14) {
            HStack {
                iconKey(.previous, "backward.end.alt.fill", size: 58, iconSize: 17)
                    .frame(maxWidth: .infinity)
                iconKey(.playPause, "playpause.fill", size: 58, iconSize: 18)
                    .frame(maxWidth: .infinity)
                iconKey(.next, "forward.end.alt.fill", size: 58, iconSize: 17)
                    .frame(maxWidth: .infinity)
            }
            iconKey(.stop, "stop.fill", size: 58, iconSize: 15)
        }
    }

    /// 실물 리모컨의 AMP 블록. MODEL 30 은 SACD 30n 리모컨 버스(IRTX)로 제어한다.
    /// INPUT ∧∨ 는 CD → LINE 1 → LINE 2 → RECORDER → PHONO 순서로 앰프 입력을 바꾼다.
    private var ampPanel: some View {
        Grid(horizontalSpacing: 0, verticalSpacing: 6) {
            GridRow {
                iconKey(.inputUp, "chevron.up", size: 66, iconSize: 22)
                captioned("TONE/BALANCE") { plainKey(.toneBalance, size: 50) }
                iconKey(.volumeUp, "plus", size: 66, iconSize: 24)
            }
            GridRow {
                VStack(spacing: 2) {
                    Text("INPUT").panelCaption()
                    Text(MarantzControl.ampInputs[ip.ampInputIndex].name)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(Color(red: 1.0, green: 0.74, blue: 0.32))
                    Text(MarantzControl.ampInputs[ip.ampInputIndex].device)
                        .font(.system(size: 8, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.5))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                Color.clear.frame(height: 1)
                Text("VOLUME").panelCaption()
            }
            GridRow {
                iconKey(.inputDown, "chevron.down", size: 66, iconSize: 22)
                iconKey(.mute, isMuted ? "speaker.slash.fill" : "speaker.slash", size: 50, iconSize: 16,
                        active: isMuted)
                iconKey(.volumeDown, "minus", size: 66, iconSize: 24)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(PanelOutline(title: volumeTarget == .amp ? "AMP" : "SACD 30n"))
    }

    private var isMuted: Bool {
        volumeTarget == .player && (ip.muted ?? heos.isMuted)
    }

    private var menuRow: some View {
        HStack(alignment: .top) {
            VStack(spacing: 4) {
                Text("QUEUE").keyCaption()
                plainKey(.queueProgram, size: 46)
                Text("PROGRAM").keyCaption()
            }
            Spacer()
            VStack(spacing: 4) {
                Text("OPTION").keyCaption()
                plainKey(.option, size: 46)
            }
        }
        .padding(.horizontal, 22)
    }

    private var cursorPad: some View {
        CursorPad(
            isEnabled: dispatcher.isAvailable(.enter),
            action: { key in press(key) }
        )
    }

    private var backSetupRow: some View {
        HStack {
            VStack(spacing: 4) {
                Text("BACK").keyCaption()
                plainKey(.back, size: 46)
            }
            Spacer()
            VStack(spacing: 4) {
                Text("SETUP").keyCaption()
                plainKey(.setup, size: 46)
            }
        }
        .padding(.horizontal, 22)
    }

    private var numberPad: some View {
        let letters = ["@./", "ABC", "DEF", "GHI", "JKL", "MNO", "PQRS", "TUV", "WXYZ"]
        return Grid(horizontalSpacing: 0, verticalSpacing: 12) {
            GridRow {
                ForEach(1...4, id: \.self) { n in
                    numberKey(n, letters[n - 1])
                }
            }
            GridRow {
                ForEach(5...8, id: \.self) { n in
                    numberKey(n, letters[n - 1])
                }
            }
            GridRow {
                numberKey(9, letters[8])
                numberKey(0, "")
                captioned(" ") { textKey(.plus10, "a/A", size: 48) }.frame(maxWidth: .infinity)
                captioned(" ") { textKey(.clear, "CLEAR", size: 48) }.frame(maxWidth: .infinity)
            }
            GridRow {
                captioned("RANDOM") { iconKey(.random, "shuffle", size: 44, iconSize: 14) }.frame(maxWidth: .infinity)
                captioned("REPEAT") { iconKey(.repeatMode, "repeat", size: 44, iconSize: 14) }.frame(maxWidth: .infinity)
                captioned("INFO") { plainKey(.info, size: 44) }.frame(maxWidth: .infinity)
                captioned("DIMMER") { plainKey(.dimmer, size: 44) }.frame(maxWidth: .infinity)
            }
        }
    }

    /// 실물 리모컨 아래쪽 글자 (개인용 앱이라 실물과 같게 둔다. App Store 배포 시에는 바꿀 것)와 제작자 표시.
    private var bottomLogo: some View {
        VStack(spacing: 10) {
            Text("marantz")
                .font(.system(size: 26, weight: .heavy, design: .serif))
                .tracking(2)
                .foregroundStyle(
                    LinearGradient(colors: [Color(red: 0.93, green: 0.80, blue: 0.58),
                                            Color(red: 0.70, green: 0.55, blue: 0.34)],
                                   startPoint: .top, endPoint: .bottom)
                )
            // 실물 리모컨 모델명 (뒷면 표기)
            Text("RC002PMND")
                .font(.system(size: 10, weight: .medium))
                .tracking(1)
                .foregroundStyle(Color.white.opacity(0.45))
                .padding(.top, -4)
            Text(Self.creditText)
                .font(.system(size: 9))
                .foregroundStyle(Color.white.opacity(0.35))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.top, isWide ? 12 : 56)
        .padding(.bottom, isWide ? 0 : 8)
    }

    /// 예: "Developed by JaiSung NOH MD., 2026  ver.1.0  build 13"
    private static var creditText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Developed by JaiSung NOH MD., 2026  ver.\(version)  build \(build)"
    }

    private func numberKey(_ n: Int, _ letters: String) -> some View {
        captioned(letters.isEmpty ? " " : letters) {
            key(.digit(n), size: 48) {
                Text("\(n)").font(.system(size: 20, weight: .medium))
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 키 생성 도우미

    private func press(_ key: RemoteKey) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        dispatcher.press(key)
    }

    private func key<Label: View>(_ key: RemoteKey, size: CGFloat, active: Bool = false,
                                  @ViewBuilder label: () -> Label) -> some View {
        Button { press(key) } label: { label() }
            .buttonStyle(RoundKeyStyle(size: size, active: active))
            .disabled(!dispatcher.isAvailable(key))
    }

    private func textKey(_ key: RemoteKey, _ title: String, size: CGFloat, active: Bool = false) -> some View {
        self.key(key, size: size, active: active) {
            Text(title)
                .font(.system(size: title.count > 8 ? 9 : 11, weight: .semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 4)
        }
    }

    private func iconKey(_ key: RemoteKey, _ symbol: String, size: CGFloat, iconSize: CGFloat = 16,
                         active: Bool = false) -> some View {
        self.key(key, size: size, active: active) {
            Image(systemName: symbol).font(.system(size: iconSize, weight: .semibold))
        }
    }

    private func plainKey(_ key: RemoteKey, size: CGFloat) -> some View {
        self.key(key, size: size) { Color.clear }
    }

    private func captioned<Content: View>(_ caption: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 5) {
            Text(caption).keyCaption()
            content()
        }
    }
}

// MARK: - 연결 상태 (리모컨 본체 안 맨 위 작은 글씨)

private struct StatusHeader: View {
    @Environment(HEOSClient.self) private var heos
    @Environment(MarantzControl.self) private var ip
    @AppStorage(PlaybackTarget.storageKey) private var playbackTargetRaw = PlaybackTarget.sacd30n.rawValue
    let onSettings: () -> Void

    private var target: PlaybackTarget { PlaybackTarget(rawValue: playbackTargetRaw) ?? .sacd30n }

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(dotColor)
                .frame(width: 7, height: 7)
            Text(statusText)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.7))
                .lineLimit(1)
            Spacer()
            // 재생 키(⏮ ⏯ ⏭ ⏹ ⏏ CD 전원 RANDOM REPEAT)가 조종할 기기
            Menu {
                Picker("재생 대상", selection: $playbackTargetRaw) {
                    ForEach(PlaybackTarget.allCases) { t in
                        Text(t.label).tag(t.rawValue)
                    }
                }
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "play.circle")
                    Text(target.label)
                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color(red: 1.0, green: 0.74, blue: 0.32))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.white.opacity(0.06)))
            }
            Button(action: onSettings) { Image(systemName: "gearshape") }
        }
        .font(.footnote)
        .foregroundStyle(.white.opacity(0.7))
        .padding(.horizontal, 4)
    }

    private var name: String { heos.currentPlayer?.name ?? "SACD 30n" }

    private var statusText: String {
        if ip.isConnected || heos.isConnected {
            var text = "\(name) 연결됨"
            if ip.power == false { text += " · 대기" }
            if let source = ip.sourceLabel, ip.power != false { text += " · \(source)" }
            return text
        }
        if ip.status == .connecting || heos.status == .connecting { return "\(name) 연결 중…" }
        if heos.status == .notConfigured { return "설정에서 기기 IP를 입력하세요" }
        return "\(name) 연결 안 됨"
    }

    private var dotColor: Color {
        if ip.isConnected || heos.isConnected { return .green }
        if ip.status == .connecting || heos.status == .connecting { return .orange }
        return .red
    }
}

// MARK: - 원형 커서 패드

private struct CursorPad: View {
    let isEnabled: Bool
    let action: (RemoteKey) -> Void

    private let gold = Color(red: 0.80, green: 0.64, blue: 0.36)
    private let diameter: CGFloat = 230

    var body: some View {
        ZStack {
            Circle()
                .fill(RadialGradient(colors: [Color(white: 0.10), Color(white: 0.03)],
                                     center: .center, startRadius: 10, endRadius: diameter / 2))
                .overlay(Circle().stroke(
                    LinearGradient(colors: [gold, gold.opacity(0.4), gold],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 3))
                .shadow(color: .black.opacity(0.6), radius: 6, y: 3)

            direction(.cursorUp, glyph: Capsule().frame(width: 2, height: 16), offset: CGSize(width: 0, height: -82))
            direction(.cursorDown, glyph: Capsule().frame(width: 2, height: 16), offset: CGSize(width: 0, height: 82))
            direction(.cursorLeft, glyph: Capsule().frame(width: 16, height: 2), offset: CGSize(width: -82, height: 0))
            direction(.cursorRight, glyph: Capsule().frame(width: 16, height: 2), offset: CGSize(width: 82, height: 0))

            Button { action(.enter) } label: {
                Text("ENTER").font(.system(size: 14, weight: .semibold))
            }
            .buttonStyle(RoundKeyStyle(size: 88, active: false))
        }
        .frame(width: diameter, height: diameter)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.5)
    }

    private func direction<G: View>(_ key: RemoteKey, glyph: G, offset: CGSize) -> some View {
        Button { action(key) } label: {
            glyph
                .foregroundStyle(.white.opacity(0.8))
                .frame(width: 64, height: 64)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressHighlightStyle())
        .offset(offset)
    }
}

// MARK: - 스타일

private struct RoundKeyStyle: ButtonStyle {
    let size: CGFloat
    let active: Bool

    func makeBody(configuration: Configuration) -> some View {
        RoundKey(configuration: configuration, size: size, active: active)
    }

    private struct RoundKey: View {
        let configuration: ButtonStyleConfiguration
        let size: CGFloat
        let active: Bool
        @Environment(\.isEnabled) private var isEnabled

        private let gold = Color(red: 0.86, green: 0.70, blue: 0.40)

        var body: some View {
            configuration.label
                .foregroundStyle(.white.opacity(isEnabled ? 0.92 : 0.35))
                .frame(width: size, height: size)
                .background(
                    Circle().fill(LinearGradient(
                        colors: [Color(white: configuration.isPressed ? 0.30 : 0.20), Color(white: 0.06)],
                        startPoint: .top, endPoint: .bottom))
                )
                .overlay(Circle().stroke(active ? gold : Color.white.opacity(0.07), lineWidth: active ? 2 : 1))
                .shadow(color: .black.opacity(0.65), radius: configuration.isPressed ? 1 : 3,
                        y: configuration.isPressed ? 1 : 3)
                .scaleEffect(configuration.isPressed ? 0.94 : 1)
                .contentShape(Circle())
                .animation(.easeOut(duration: 0.08), value: configuration.isPressed)
        }
    }
}

private struct PressHighlightStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Circle().fill(Color.white.opacity(configuration.isPressed ? 0.12 : 0)))
    }
}

private struct PanelOutline: View {
    var title: String? = nil
    private let gold = Color(red: 0.80, green: 0.68, blue: 0.48)

    var body: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .stroke(gold.opacity(0.45), lineWidth: 1)
            .overlay(alignment: .bottom) {
                if let title {
                    Text(title)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(gold.opacity(0.9))
                        .padding(.horizontal, 8)
                        .background(Color(white: 0.14))
                        .offset(y: 7)
                }
            }
    }
}

private extension Text {
    func keyCaption() -> some View {
        self.font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Color.white.opacity(0.55))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    func panelCaption() -> some View {
        self.font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Color(red: 0.80, green: 0.68, blue: 0.48).opacity(0.7))
    }
}

#Preview {
    RemoteView()
        .environment(HEOSClient())
        .environment(MarantzControl())
        .environment(WiiMClient())
}
