import SwiftUI

struct SettingsView: View {
    @Environment(HEOSClient.self) private var client
    @Environment(MarantzControl.self) private var ip
    @Environment(WiiMClient.self) private var wiim
    @State private var wiimHostText = ""
    @State private var wiimTesting = false
    @AppStorage(VolumeTarget.storageKey) private var volumeTarget = VolumeTarget.amp.rawValue
    @Environment(\.dismiss) private var dismiss
    @State private var hostText = ""
    @State private var scanner = NetworkScanner()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("예: 192.168.0.50", text: $hostText)
                        .keyboardType(.numbersAndPunctuation)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit(applyHost)
                    Button("연결", action: applyHost)
                        .disabled(hostText.trimmingCharacters(in: .whitespaces).isEmpty)
                } header: {
                    Text("SACD 30n IP 주소")
                } footer: {
                    Text("기기 메뉴의 네트워크 정보나 공유기 관리 화면에서 확인할 수 있습니다. 공유기에서 고정 IP(DHCP 예약)를 지정해 두면 편합니다.")
                }

                Section {
                    Button {
                        Task { await scanner.scan() }
                    } label: {
                        HStack {
                            Text(scanner.isScanning ? "검색 중…" : "네트워크에서 찾기")
                            Spacer()
                            if scanner.isScanning { ProgressView() }
                        }
                    }
                    .disabled(scanner.isScanning)

                    if scanner.isScanning {
                        ProgressView(value: scanner.progress)
                    }
                    if let message = scanner.message, !scanner.isScanning {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                    }
                    ForEach(scanner.devices) { device in
                        Button {
                            hostText = device.host
                            applyHost()
                        } label: {
                            VStack(alignment: .leading) {
                                Text(device.name)
                                Text("\(device.model)  \(device.host)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: {
                    Text("자동 검색")
                }

                if client.players.count > 1 {
                    Section("제어할 기기") {
                        ForEach(client.players) { player in
                            Button {
                                client.selectPlayer(player.pid)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(player.name)
                                        Text(player.model).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if player.pid == client.selectedPid {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                }

                Section {
                    Picker("볼륨·음소거 키", selection: $volumeTarget) {
                        ForEach(VolumeTarget.allCases) { target in
                            Text(target.label).tag(target.rawValue)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("볼륨·음소거 키 대상")
                } footer: {
                    Text("Marantz MODEL 30은 네트워크 제어가 없어서, SACD 30n의 REMOTE CONTROL 단자(리모컨 버스)를 거쳐 볼륨·음소거와 입력(CD, LINE 1, LINE 2, RECORDER, PHONO)만 보냅니다.")
                }

                Section {
                    LabeledContent("상태", value: ip.status.label)
                    if let power = ip.power {
                        LabeledContent("전원", value: power ? "켜짐" : "대기")
                    }
                    if let source = ip.sourceLabel {
                        LabeledContent("입력", value: source)
                    }
                    if let message = ip.lastMessage {
                        LabeledContent("마지막 응답", value: message)
                    }
                    Button("다시 연결") { ip.connect(host: client.host, force: true) }
                        .disabled(client.host.isEmpty)
                } header: {
                    Text("IP 제어 (포트 23) — 리모컨 키")
                } footer: {
                    Text("전원, 트레이, SLEEP, 커서, 숫자 키 등은 이 연결로 보냅니다. 기기는 이 연결을 한 번에 하나만 허용할 수 있으므로, Home Assistant 같은 다른 제어기가 23번 포트를 쓰고 있으면 연결이 끊길 수 있습니다. 기기 설정에서 네트워크 제어(Network Control)를 '항상 켜짐'으로 두면 대기 상태에서도 전원을 켤 수 있습니다.")
                }

                Section {
                    TextField("예: 192.168.0.60", text: $wiimHostText)
                        .keyboardType(.numbersAndPunctuation)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .onSubmit { wiim.setHost(wiimHostText) }
                    Button {
                        wiim.setHost(wiimHostText)
                        wiimTesting = true
                        Task {
                            _ = await wiim.send("getStatusEx")
                            wiimTesting = false
                        }
                    } label: {
                        HStack {
                            Text("저장하고 연결 확인")
                            Spacer()
                            if wiimTesting { ProgressView() }
                        }
                    }
                    .disabled(wiimHostText.trimmingCharacters(in: .whitespaces).isEmpty || wiimTesting)
                    if let response = wiim.lastResponse {
                        Text(response)
                            .font(.caption2.monospaced())
                            .foregroundStyle(.secondary)
                            .lineLimit(3)
                    }
                } header: {
                    Text("WiiM Mini")
                } footer: {
                    Text("리모컨 맨 위의 재생 대상을 WiiM Mini로 고르면 ⏮ ⏯ ⏭ ⏹ 키가 WiiM Mini로 갑니다. IP는 WiiM Home 앱의 기기 정보에서 확인할 수 있습니다.")
                }

                Section {
                    Text("SACD 30n의 REMOTE CONTROL OUT → MODEL 30 IN, MODEL 30 OUT → SA-15S1 IN 으로 연결하고, SA-15S1 뒷면 스위치를 EXT 로 둡니다. 재생 대상을 SA-15S1로 고르면 ⏮ ⏯ ⏭ ⏹ ⏏, CD 전원, RANDOM, REPEAT 키가 SA-15S1로 갑니다.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text("SA-15S1")
                }

                Section("HEOS (포트 1255) — 재생 정보") {
                    LabeledContent("연결", value: client.status.label)
                    if let player = client.currentPlayer {
                        LabeledContent("이름", value: player.name)
                        LabeledContent("모델", value: player.model)
                        LabeledContent("IP", value: player.ip)
                        LabeledContent("펌웨어", value: player.version)
                    }
                    Button("다시 연결") { client.connect(force: true) }
                        .disabled(client.host.isEmpty)
                }
            }
            .navigationTitle("설정")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") { dismiss() }
                }
            }
            .onAppear {
                hostText = client.host
                wiimHostText = wiim.host
            }
        }
    }

    private func applyHost() {
        let host = hostText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !host.isEmpty else { return }
        client.setHost(host)
        client.connect(force: true)
        ip.connect(host: host, force: true)
    }
}
