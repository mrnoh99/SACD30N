# SACD 리모컨 (Marantz SACD 30n용 iPhone 앱)

무거운 HEOS 앱 대신 쓰는 **가벼운 리모컨 앱**입니다. 화면은 실물 리모컨과 같은 배치입니다.
같은 Wi-Fi 네트워크에서 두 가지 연결을 함께 씁니다.

| 연결 | 포트 | 용도 |
|---|---|---|
| Marantz IP 제어 | TCP 23 | 리모컨 키 전부 (리모컨 코드 에뮬레이션 `RCRC5…`, `PW`, `SI`, `MV`, `MU`, `SLP`, `BD`) |
| HEOS CLI | TCP 1255 | 기기 이름·연결 확인. 23번 포트가 끊겼을 때 재생·입력 키 대체 |

## 키와 명령

| 키 | 명령 | 키 | 명령 |
|---|---|---|---|
| CD 전원 | `PWON` / `PWSTANDBY` | ⏏ | `BDOPEN/CLOSE` |
| SLEEP | `RCRC52503801` | AMP 전원 | `RCRC516012` |
| INTERNET RADIO | `RCRC52506351` | USB | `RCRC52506321` |
| MUSIC SERVERS | `RCRC52506350` | OPTICAL | `SIOPTICAL1` |
| COAXIAL | `SICOAXIAL` | USB-DAC | `SIPC` |
| CD | `SICD` | Bluetooth | `SIBT` |
| FAVORITES | `RCRC52511921` | ⏮ ⏯ ⏭ ⏹ | `RCRC52503300` `RCRC52505300` `RCRC52503200` `RCRC52505400` |
| VOLUME + − (AMP) | `IRTX1616` / `IRTX1617` | 음소거 (AMP) | `IRTX1613` |
| INPUT ∧ ∨ (AMP) | CD `IRTX20063` (SACD 30n) → LINE 1 `IRTX17063` (SA-15S1) → TUNER `IRTX1706310` (Inkel) → PHONO `IRTX21063` (턴테이블) | | |
| 커서 ↑↓←→ / ENTER | `RCRC52508000` `8100` `8500` `8600` / `RCRC52508700` | TONE/BALANCE (AMP) | `IRTX1634` (Source Direct 토글 = 톤·밸런스 회로 켜기/끄기) |
| 볼륨/음소거 (SACD 30n 선택 시) | `MVUP` `MVDOWN` `MUON` `MUOFF` | | |
| QUEUE / PROGRAM | `RCRC52503610` / CD일 때 `RCRC52503600` | OPTION | `RCRC52508220` |
| BACK / SETUP | `RCRC52508710` / `RCRC52508200` | | |
| 1–9, 0 | `RCRC52500100` … `RCRC52500900`, `RCRC52500000` | a/A (+10) / CLEAR | `RCRC52501000` / `RCRC52504900` |
| RANDOM / REPEAT | `RCRC52502800` / `RCRC52502900` | INFO / DIMMER | `RCRC52501100` / `RCRC52507100` |

### 재생 대상 (리모컨 맨 위 메뉴)
⏮ ⏯ ⏭ ⏹ ⏏, CD 전원, RANDOM, REPEAT 키가 조종할 기기를 고릅니다.

| 대상 | 경로 | 명령 |
|---|---|---|
| SACD 30n | IP 제어 | 위 표 |
| SA-15S1 | SACD 30n → MODEL 30 → SA-15S1 리모컨 버스 (SA-15S1 스위치 EXT) | 전원 `IRTX2001201`/`IRTX2001202`, 재생 `IRTX20053`, 일시정지 `IRTX20048`, 정지 `IRTX20054`, 이전/다음 `IRTX20033`/`IRTX20032`, 트레이 `IRTX20045`, 반복 `IRTX20029`, 셔플 `IRTX20028` |
| WiiM Mini | HTTP API (`https://IP/httpapi.asp?command=`) | `setPlayerCmd:onepause` `prev` `next` `stop` |

명령 출처: Marantz ND8006 IP 제어 프로토콜 v1.1.0 (SACD 30n과 같은 세대 네트워크 플레이어).
AMP 키는 SACD 30n과 Marantz MODEL 30이 **REMOTE CONTROL 단자**로 연결되어 있어야 동작합니다.
MODEL 30은 네트워크 제어가 없어서 앱에서는 볼륨·음소거·입력만 동작합니다. INPUT ∧∨는 마지막으로 고른 입력을 기억해서 그다음 입력으로 넘깁니다 (TONE/BALANCE는 톤 회로 켜기/끄기 토글).
설정에서 볼륨·음소거 키 대상을 **SACD 30n 가변 출력**으로 바꿀 수 있습니다.

## 기능
- 재생 / 일시정지 / 정지 / 이전 / 다음
- 볼륨 슬라이더, ±2 단계 버튼, 음소거
- 현재 재생 정보(곡명·아티스트·앨범·앨범아트·진행 시간), 실시간 이벤트 반영
- 입력 전환(동축·광·USB-DAC 등. 기기에서 입력 목록을 자동으로 읽어 옴)
- IP 직접 입력 또는 네트워크 자동 검색
- 연결 유지(heart_beat)와 끊겼을 때 자동 재연결

## 빌드 방법 (Mac 필요)
1. **Xcode 16 이상**을 설치합니다.
2. 저장소를 받아 `SACDRemote.xcodeproj`를 엽니다.
   ```bash
   git clone https://github.com/mrnoh99/SACD30N.git
   ```
   ```bash
   open SACD30N/SACDRemote.xcodeproj
   ```
3. 프로젝트 → Target **SACDRemote** → **Signing & Capabilities**:
   - **Team**에 본인 Apple ID를 선택합니다 (Xcode → Settings → Accounts에서 추가).
   - 번들 ID 충돌 오류가 나면 `com.sacd30n.remote`를 원하는 값(예: `com.내이름.sacdremote`)으로 바꿉니다.
4. iPhone을 USB로 연결하고, 상단에서 기기를 선택한 뒤 ▶︎(Run)를 누릅니다.
5. iPhone에서 처음 실행할 때
   - **설정 → 일반 → VPN 및 기기 관리**에서 개발자 앱을 신뢰합니다.
   - iOS 16 이상은 **설정 → 개인정보 보호 및 보안 → 개발자 모드**를 켜야 합니다.
   - 앱이 **로컬 네트워크 접근**을 요청하면 반드시 **허용**합니다.

> 무료 Apple ID로 설치한 앱은 7일 후 만료되므로 다시 Run 하면 됩니다.
> 유료 개발자 계정(연 $99)은 1년 동안 유지되고 TestFlight로도 설치할 수 있습니다.

## 사용 방법
1. 앱을 처음 실행하면 설정 화면이 열립니다.
2. SACD 30n의 IP를 입력하거나 **네트워크에서 찾기**를 누릅니다.
   - 공유기에서 SACD 30n에 **고정 IP(DHCP 예약)**를 지정해 두면 편합니다.
3. 연결되면 메인 화면에서 바로 제어할 수 있습니다.

## 빌드 번호
커밋할 때마다 빌드 번호를 1씩 올립니다. 직접 올리거나 지정할 때는 아래처럼 실행합니다.
```bash
scripts/bump-build.sh
```
```bash
scripts/bump-build.sh 12
```

## 연결 테스트 (앱 없이)
같은 네트워크의 Mac 터미널에서 접속합니다.
```bash
nc 192.168.0.50 1255
```
접속한 뒤 아래 명령을 한 줄씩 입력하고 Enter를 누릅니다.
```
heos://player/get_players
heos://player/get_now_playing_media?pid=<위에서 받은 pid>
heos://browse/browse?sid=1027
```

## 다른 앱에 넣기 (SACD30nKit)

리모컨 전체가 Swift 패키지 **`SACD30nKit`**로 분리되어 있어서, FWPlayerRemote나 PhoneToPad 같은 앱에 화면 하나로 넣을 수 있습니다.
요구 사항은 iOS 17 이상이고, 외부 의존성은 없습니다.

1. Xcode → **File → Add Package Dependencies…** 에서 `https://github.com/mrnoh99/SACD30N`을 입력하고 **SACD30nKit**을 추가합니다.
   - XcodeGen(`project.yml`)을 쓰는 경우:
     ```yaml
     packages:
       SACD30nKit:
         url: https://github.com/mrnoh99/SACD30N
         branch: main
     targets:
       FWPlayerRemote:
         dependencies:
           - package: SACD30nKit
     ```
2. 원하는 위치에 화면을 넣습니다.
   ```swift
   import SACD30nKit

   TabView {
       // 기존 화면들 …
       SACD30nRemoteView()
           .tabItem { Label("SACD 30n", systemImage: "opticaldisc") }
   }
   ```
3. 넣는 앱의 Info.plist에 `NSLocalNetworkUsageDescription`(로컬 네트워크 권한 문구)이 있어야 합니다.
   - 앨범아트가 `http://` 주소로 오는 서비스가 있으므로, 앨범아트가 안 보이면 `NSAppTransportSecurity`에 `NSAllowsArbitraryLoads`를 추가하세요.

- 아이패드에서 넣는 앱의 위쪽 제목 줄이나 아래쪽 탭 줄과 겹치지 않게 하려면 위아래 여백을 지정합니다.
  ```swift
  SACD30nRemoteView(wideInsets: EdgeInsets(top: 56, leading: 0, bottom: 64, trailing: 0))
  ```
- 연결을 앱 전체 수명과 맞추고 싶으면 `SACD30nController`를 직접 만들어 `SACD30nRemoteView(controller:)`에 넘기면 됩니다.
- 저장 값은 `sacd30n.` 접두어를 쓰므로 넣는 앱의 설정과 겹치지 않습니다.

## 구조
```
Package.swift                  SACD30nKit 패키지 정의
SACDRemote/
├── SACDRemoteApp.swift        앱 진입점 (SACD30nRemoteView 하나만 표시)
└── Assets.xcassets            앱 아이콘
Sources/SACD30nKit/
├── SACD30nRemote.swift        공개 API: SACD30nRemoteView, SACD30nController
├── Control/
│   ├── MarantzControl.swift   IP 제어(TCP 23) 연결, 전원·입력·볼륨 상태
│   └── RemoteKey.swift        리모컨 키 → 명령 매핑
├── HEOS/
│   ├── HEOSProtocol.swift     명령 문자열 생성 / 응답 JSON 파싱
│   ├── HEOSConnection.swift   NWConnection TCP 1255, 요청-응답 매칭, 이벤트 분리
│   ├── HEOSClient.swift       리모컨 상태와 동작 (@Observable)
│   ├── HEOSModels.swift       플레이어, 재생 정보, 입력, 즐겨찾기 모델
│   └── NetworkScanner.swift   서브넷 검색 (SSDP 대신 TCP 1255 탐색)
└── Views/
    ├── RemoteView.swift       실물 리모컨 배치의 메인 화면
    ├── SettingsView.swift     IP 설정, 검색, 볼륨 대상, 연결 상태
    └── (리모컨 화면 외 별도 목록 화면 없음)
```

## 알려진 제한
- 23번 포트 명령은 ND8006 문서 기준입니다. SACD 30n에서 일부 키가 반응하지 않으면 설정 화면의 "마지막 응답"과 함께 알려 주세요.
- 23번 포트는 한 번에 하나의 제어기만 연결될 수 있습니다 (Home Assistant 등과 동시 사용 시 주의).
- 볼륨은 SACD 30n의 가변 출력(헤드폰 또는 가변 라인아웃) 설정에 따라 반영됩니다.

## 참고 자료
- HEOS CLI Protocol Specification (Denon/Marantz 공개 문서)
