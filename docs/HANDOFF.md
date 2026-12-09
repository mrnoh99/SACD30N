# SACD30N 프로젝트 인수인계 문서

작성일: 2026-12-09 · 대상: 이 프로젝트를 이어서 작업하는 다른 에이전트
이 저장소는 공개 저장소다. 비밀번호, 공유기 로그인 정보, MAC·일련번호, 공인 IP는 이 문서와 코드에 넣지 않는다.

---

## 1. 한 줄 요약

사용자(아이폰·아이패드)의 **Marantz SACD 30n 리모컨 앱**을 만들었고, 리모컨 코드는 Swift 패키지 **`SACD30nKit`** 으로 분리해
SACD30N 앱과 사용자의 다른 두 앱(FWPlayerRemote, PhoneToPad)에 같은 화면을 넣어 두었다. 네 저장소 모두 `main` 에서 CI 빌드가 성공하는 상태다.

사용자 목표: 무거운 HEOS 앱 대신 **실물 리모컨(RC002PMND)과 같은 배치의 가벼운 iOS 리모컨**을 쓰고,
나중에는 앰프(MODEL 30), 세컨드 SACD(SA-15S1), WiiM Mini, 음악 서버(NUC)까지 한 앱에서 다루는 것.

---

## 2. 사용자 환경

### 장비와 배선 (사용자 설명 기준)
| 구분 | 장비 | 연결 |
|---|---|---|
| 앰프 | Marantz MODEL 30 (인티앰프, 네트워크 기능 없음) | 입력: PHONO←Denon DP-37F, CD←SACD 30n(고정 출력), LINE 1←SA-15S1, TUNER←Inkel TD-2010 |
| 메인 소스 | Marantz SACD 30n (SACD/CD, USB-DAC, HEOS) | 유선 LAN, USB-B←iPad(자작 플레이어), OPTICAL 1←Xbox/TV, OPTICAL 2←WiiM Mini |
| 세컨드 SACD | Marantz SA-15S1 | 아날로그로 MODEL 30 LINE 1. 리모컨 버스 연결은 **아직 미확인** |
| 서버 | Intel NUC(Windows) + 외장하드 | 공유기에 유선. DLNA 서버(Jellyfin) 설치 **예정** |
| 기타 | iPad Pro 10.5, WiiM Mini, Denon DP-37F, Inkel TD-2010, KEF Q550, REL Tzero MKIII×2, LG 32LB5650, Xbox One X, PowerTek AVR 3500 | |

### 리모컨 신호가 앰프에 가는 길 (중요)
```
앱 ──Wi-Fi──▶ SACD 30n (IP 제어 TCP 23) ──REMOTE OUT 단자 유선──▶ MODEL 30 REMOTE IN
```
- MODEL 30 은 네트워크 기능이 없다. **SACD 30n 이 `IRTX…` 명령으로 리모컨 코드를 밖으로 내보내고**, 리모컨 버스로 연결된 MODEL 30 이 받는다.
- 앰프는 상태를 돌려주지 않는다 → 현재 볼륨·입력·음소거를 앱이 알 수 없다. 입력 표시는 앱이 마지막으로 보낸 값을 기억한 것이다.
- SACD 30n → MODEL 30 구간은 사용자가 이미 연결해 쓰는 중이다. SA-15S1 까지 이으려면 MODEL 30 OUT → SA-15S1 IN 케이블을 하나 더 잇고 SA-15S1 뒷면 스위치를 EXT 로 둬야 한다.

### 네트워크 (2026-12-09 정리 완료)
- KT GiGA WiFi home 홈허브(`172.30.1.0/24`, DHCP 범위는 코넷 `.1~.100`, 프리미엄 `.128~.148`) 아래에 **NETGEAR Nighthawk R7000** 이 중간 연결자로 있다.
  R7000 은 공유기 모드라서 SACD 30n 이 다른 서브넷에 놓여 있었으나, **R7000 의 AP 모드(Advanced → Advanced Setup → Wireless AP)를 켜서** KT 허브와 같은 서브넷이 되었다.
  (펌웨어 V1.0.2.194 에는 수동 LAN 주소 변경이 WAN 대역 충돌로 막혔고, 이 AP 모드 화면이 있었다. 이 펌웨어의 AP 모드는 KT 허브 선을 **Internet 포트**에 꽂고 다른 기기는 LAN 포트에 꽂는다.)
- **SACD 30n 은 HEOS 앱(고급 → Network Settings)에서 고정 IP(Manual/Static)로 설정**했다. 주소는 KT DHCP 범위 밖이고, 게이트웨이는 KT 허브, DNS 는 KT DNS.
  **Enable CLI Port 는 On 으로 유지해야 한다** (리모컨의 HEOS 연결 1255번 포트).
  KT 허브(`LAN 연결 설정`)에는 MAC별 IP 예약 칸이 없어서 기기 쪽 고정을 택했다.
- 앱 설정(SACD30N, FWPlayerRemote, PhoneToPad 각각)에 SACD 30n IP 를 한 번씩 입력해야 한다. **연결 확인됨 (사용자 보고).**
- IPTV 는 해지했고 KT 분배기(전원 있는 스위치 허브)는 더 이상 필요 없다.
- 같은 서브넷이 아니면 HEOS·DLNA 검색이 안 된다. 리모컨 앱의 "네트워크에서 찾기"(서브넷 스캔, TCP 1255)를 진단에 쓸 수 있다.
---

## 3. 저장소와 배포 구조

| 저장소 | 역할 | 최신 빌드 | `main` 의 SACD30nKit 사용 |
|---|---|---|---|
| [mrnoh99/SACD30N](https://github.com/mrnoh99/SACD30N) | SACD30nKit 패키지 + SACDRemote 앱 | 24 | (자기 자신) |
| [mrnoh99/FWPlayerRemote](https://github.com/mrnoh99/FWPlayerRemote) | FWPlayer(자작 플레이어)의 리모컨. **Remote 탭** 추가됨 | 24 | 리비전 고정 |
| [mrnoh99/PhoneToPad](https://github.com/mrnoh99/PhoneToPad) | 아이폰으로 아이패드 Apple Music 조종. **리모컨 탭** 추가됨 | 20 | 리비전 고정 |
| [mrnoh99/FWPlayer](https://github.com/mrnoh99/FWPlayer) | 무손실 플레이어 본체. 리모컨 PIN 고정(코드의 `RemoteControlServer.fixedPIN`) | 72 | 사용 안 함 |

- 모두 iOS 17+, Swift 5.9, SwiftUI. 외부 의존성 없음. PhoneToPad 는 Mac Catalyst 도 빌드한다.
- 두 앱은 SACD30nKit 을 **`https://github.com/mrnoh99/SACD30N` 의 특정 리비전**으로 고정해 쓴다
  (`project.pbxproj` 의 `XCRemoteSwiftPackageReference` `kind = revision`, 그리고 `project.yml` 의 `revision:`).
  이유: Xcode 는 `branch = main` 으로 지정해도 처음 받은 버전에 머물러서, 사용자가 `git pull` 만 해서는 새 리모컨을 못 받았다.
- 현재 두 앱이 고정한 리비전: `e74beb07307ce289f85b3f5e9222082956a6a604` (SACD30N 빌드 24, 마지막 코드 변경).
- SACD30N 의 개발 브랜치는 `claude/nifty-goodall-8wanka` 이고 `main` 에도 같은 커밋을 올린다. 사용자는 항상 `main` 을 쓴다.

---

## 4. SACD30nKit 설계

### 파일
```
Package.swift                           SACD30nKit (iOS 17, Mac Catalyst 17)
SACDRemote/                             앱(진입점 SACDRemoteApp.swift, 아이콘)
Sources/SACD30nKit/
├── SACD30nRemote.swift                 공개 API: SACD30nRemoteView(controller:, wideInsets:), SACD30nController
├── Control/
│   ├── MarantzControl.swift            IP 제어(TCP 23) 클라이언트. 전원·입력·볼륨·음소거·슬립 이벤트 파싱,
│   │                                   MODEL 30 입력 목록(ampInputs), SA-15S1 상태 기억
│   ├── RemoteKey.swift                 RemoteKey(키 enum), VolumeTarget, PlaybackTarget, RemoteDispatcher(키→명령)
│   └── WiiMClient.swift                WiiM Mini HTTP API (자체 서명 https 허용, http 폴백)
├── HEOS/                               HEOS CLI(TCP 1255) 연결·모델·응답 파서·서브넷 스캐너
└── Views/
    ├── RemoteView.swift                실물 리모컨 배치의 메인 화면, iPad 2열 + 화면 맞춤
    └── SettingsView.swift              기기 IP, 자동 검색, 볼륨 대상, WiiM IP, 연결 상태
```

### 연결 3종
| 연결 | 포트 | 용도 |
|---|---|---|
| Marantz IP 제어 | TCP 23, 명령 끝 `\r`, 명령 간 80ms 간격 | 리모컨 키 전부 (`MarantzControl`) |
| HEOS CLI | TCP 1255, `heos://group/command?k=v\r\n`, JSON 응답, heart_beat 30초 | 기기 정보·재생 상태, 23번 연결이 끊겼을 때 일부 키 대체 (`HEOSClient`) |
| WiiM HTTP API | `https://IP/httpapi.asp?command=` | WiiM Mini 재생 키 |

- 앱이 활성화되면 연결하고 백그라운드로 가면 끊는다 (`scenePhase`). 끊기면 자동 재연결.
- 23번 포트는 한 번에 한 제어기만 받을 수 있다. 세 앱을 동시에 켜면 서로 연결을 빼앗을 수 있다.

### 키 처리 (`RemoteDispatcher`)
- **재생 대상 메뉴**(화면 맨 위): SACD 30n / SA-15S1 / WiiM Mini. 대상이 바꾸는 키는 ⏮ ⏯ ⏭ ⏹ ⏏, CD 전원, RANDOM, REPEAT (`PlaybackTarget.routes`).
- **볼륨 대상**(설정): AMP(MODEL 30, IRTX) 또는 SACD 30n 가변 출력(`MVUP` 등).
- SA-15S1 은 상태를 알려 주지 않아서 `ip.sa15Power`, `ip.sa15Playing` 을 앱이 눌린 횟수로 추정해 전원·재생/일시정지를 번갈아 보낸다.
- INPUT ∧∨ 는 `MarantzControl.ampInputs` 순서로 돌고(`ampInputIndex` 를 UserDefaults 에 저장), 순서는 **CD → TUNER → LINE 1 → PHONO**.

### 화면
- 맨 위 줄: 연결 상태 점·글자, **재생 대상 메뉴**, 설정(⚙). 별(☆)·대기열(≡) 아이콘은 사용자 요청으로 삭제했다.
- 원형 커서 휠 + ENTER 는 삭제했다가 사용자 요청으로 복원했다. TONE/BALANCE 는 작동한다.
- 맨 아래: `marantz` 글자, 리모컨 모델명 `RC002PMND`, `Developed by JaiSung NOH MD., 2026  ver.x  build y`
  (버전·빌드는 `Bundle.main` 에서 읽음). **`marantz` 글자는 상표라 App Store 배포 시 바꿔야 한다** (개인용으로만 사용).
- **iPad(regular width)**: 좌우 2열로 펼치고, 원래 크기(폭 880pt)로 그린 뒤 `onGeometryChange` 로 크기를 재서 사용 가능한 공간에 맞춰 통째로 줄인다.
  `wideInsets`(위·아래 여백)는 호스트 앱이 자기 제목 줄·탭 줄 몫으로 비워 달라고 지정한다 (두 앱: 위 56, 아래 64 — **눈대중 값**).
  iPhone 은 한 열 스크롤.
- 다크 테마 고정은 리모컨 화면에만 적용 (`.environment(\.colorScheme, .dark)`).
- 앱 아이콘: 글자만 있는 "SACD 30n" (원본 `design/AppIcon.svg`, `Inter Display` 글꼴을 Chromium 으로 렌더링).

---

## 5. 명령 표와 검증 상태

출처: Marantz **ND8006 IP 제어 프로토콜 v1.1.0** (SACD 30n 과 같은 세대 네트워크 플레이어, 공개 문서).
SACD 30n 전용 문서는 찾지 못했다. 전체 키 표는 `README.md` 에 있다.

### 사용자가 실제로 확인한 것
| 항목 | 명령 | 결과 |
|---|---|---|
| 음소거(AMP) | `IRTX1613` | 동작 |
| INPUT ∧∨ (AMP) | `IRTX…` 입력 코드 | 동작 (사용자 보고) |
| TONE/BALANCE | `IRTX1634` (Source Direct 토글) | 동작 |
| HEOS/IP 연결 | — | 연결됨 |

### 확인 안 됨 / 의심
| 항목 | 메모 |
|---|---|
| 볼륨 ± (AMP) | `IRTX1616` / `IRTX1617`. 처음 쓴 `RCRC516016/17` 은 동작하지 않아 IRTX 로 바꿨다. 사용자 확인 필요 |
| AMP 전원 키 | `RCRC516012`. 같은 `RCRC5` 계열이라 **안 될 가능성이 높다**. 안 되면 `IRTX1601201/1601202` 시도 또는 삭제 |
| TUNER / LINE 1 코드 | 문서 표기가 반대였다. 현재 TUNER=`IRTX17063`, LINE 1=`IRTX1706310` (RC-5 시스템 17 = TUNER 라는 근거). **수정 후 사용자 확인 대기** |
| SA-15S1 | `IRTX2001201`(전원 켜기) `IRTX2001202`(끄기) `IRTX20053`(재생) `IRTX20048`(일시정지) `IRTX20054`(정지) `IRTX20033/32`(이전/다음) `IRTX20045`(트레이) `IRTX20029`(반복) `IRTX20028`(셔플). 케이블·EXT 스위치 미연결로 **미검증** |
| WiiM Mini | `setPlayerCmd:onepause` `prev` `next` `stop`. IP 입력·테스트 **미검증**. 곡 정보 API 는 Mini 에서 잘 안 나온다는 사용자 보고가 있음 |
| `RCRC5…` 일반 키 | 커서·숫자·QUEUE·OPTION 등 SACD 30n 자체 키. 일부만 사용자 확인 |

### 해석상 주의
- `RCRC5xxxxxxx` 는 "SACD 30n 이 이 리모컨 키를 **자기가 받은 것처럼** 처리"하라는 명령이고, `IRTXxxxx` 는 "이 코드를 **밖으로 내보내라**"는 명령이다. 앰프 쪽 키는 `IRTX`.

---

## 6. 호스트 앱 연동 상세

### FWPlayerRemote
- `Sources/Views/FloatingRemotePanel.swift` 의 아래 떠 있는 버튼 줄에 **Remote 탭(tag 2)** 추가.
- `RemoteControlView.swift` 의 `remoteMainContent` ZStack 에서 `SACD30nRemoteView(wideInsets: …)` 를 opacity 로 전환(다른 탭과 같은 방식).
- FWPlayer 에 연결된 뒤 나오는 화면 안에 있으므로, FWPlayer 에 연결하지 않으면 리모컨 탭이 보이지 않는다.
- 한국어 문자열 "Remote → 리모컨" 은 `Localizable.xcstrings` 에 추가.
- FWPlayer 연결 PIN 은 **고정**이다 (FWPlayer `RemoteControlServer.fixedPIN`). 사용자가 리모컨에서 직접 입력하는 방식을 원해서 자동 입력은 되돌렸다.
  이전에 저장된 무작위 PIN 은 거부되므로 사용자가 처음 한 번 새 PIN 을 입력해야 한다.

### PhoneToPad
- `AppleMusicRemote/AppModel.swift` 의 `RemoteTab` 에 `.sacd` 추가, `MusicLibraryView.swift` 의 `RemoteRootView` TabView 에 세 번째 탭(리모컨).
- **크래시 수정**: Multipeer `MCNearbyServiceBrowser` 를 stop 직후 다시 start 하거나 정리 전에 해제하면
  `_CFAssertMismatchedTypeID`(`_BrowserCancel` → `CFRunLoopSourceInvalidate`)로 EXC_BREAKPOINT 가 났다.
  `MultipeerService` 에서 멈춘 객체를 5초 붙잡아 두고 0.5초 뒤 새 객체로 재시작하도록 고쳤다. **실기기 재확인은 못 했다.**
- GitHub Actions 빌드(iOS 시뮬레이터 + Mac Catalyst)를 이 작업에서 새로 추가했다.

---

## 7. 작업 규칙 (CLAUDE.md 와 동일, 에이전트는 반드시 지킬 것)

1. **빌드 번호**: 앱에 영향을 주는 변경을 커밋할 때마다 `scripts/bump-build.sh` 로 `CURRENT_PROJECT_VERSION` 을 1 올려 같은 커밋에 넣는다 (문서만 바꾸면 제외).
   - SACD30N, FWPlayerRemote, FWPlayer 는 각자 `scripts/bump-build.sh` 가 있다. **PhoneToPad 는 스크립트가 없다** → `project.yml` 과 `project.pbxproj` 의 `CURRENT_PROJECT_VERSION`(2곳)을 직접 올린다.
2. **`main` 에 바로 빌드되는 상태로** 올린다. 푸시 후 GitHub Actions 가 성공하는지 **반드시 확인**한다.
3. **SACD30nKit 을 바꿨다면** SACD30N 의 CI 가 통과한 뒤, FWPlayerRemote·PhoneToPad 의 고정 리비전(`project.pbxproj`, `project.yml`)을 새 커밋으로 바꾸고 빌드 번호를 올려 각 저장소 `main` 에 올리고 CI 를 확인한다.
   (고정 리비전은 40자 커밋 해시. 정규식으로 `revision = [0-9a-f]{40};` 와 `revision: [0-9a-f]{40}` 을 치환하면 된다.)
4. 사용자에게 보내는 안내와 문서는 **한국어**. 커밋 메시지는 영어/한국어 모두 사용했고, 세션이 지정한 `Co-Authored-By` 와 `Claude-Session` 줄을 끝에 붙인다.
5. 사용자가 요청하지 않은 PR 은 만들지 않는다. 사용자가 "main 에 통합" 이라고 하면 `main` 에 직접 푸시한다.

---

## 8. 에이전트 환경 메모

- 이 세션 환경에는 **Swift 컴파일러가 없다**. 컴파일 검증은 GitHub Actions(`macos-15`, Xcode 16.4)로만 한다.
  편집한 뒤 푸시하고 CI 결과를 확인하는 순서가 기본이다.
- 화면 확인이 필요하면 `.github/workflows/screenshots.yml` 이 iPhone·iPad 시뮬레이터 스크린샷을 아티팩트로 올린다.
  앱 실행 인자 `-fitTestHeight 640` 이면 높이가 제한된 호스트 화면처럼 보여 준다 (SACDRemoteApp.swift).
- 저장소 접근: SACD30N 은 세션에 붙어 있다. 다른 세 저장소는 `add_repo`(`access: push`)로 붙인 뒤 `/home/user/<이름소문자>` 에 `git clone --depth 1` 한다.
  푸시는 `git -c push.negotiate=true push origin HEAD:main`.
- GitHub MCP 도구는 없다. CI 상태는 공개 REST API(`https://api.github.com/repos/mrnoh99/<repo>/actions/runs?branch=main`)를 curl 로 조회하거나 `gh api` 를 쓴다.
  아티팩트(스크린샷) 다운로드는 `actions/artifacts/<id>/zip` 링크가 필요하다.
- 큰 파이썬 치환 스크립트를 heredoc 으로 돌릴 때, 중간에서 `assert` 가 실패하면 **아무것도 쓰이지 않은 채 끝난다.** 실패하면 파일 상태를 확인하고 다시 돌린다.
- 로컬 개발자(사용자)는 Mac 에서 `git pull` → Xcode Run 만 한다. 패키지 업데이트를 따로 시키지 않도록 리비전 고정을 유지한다.

---

## 9. 해결한 문제와 교훈

| 문제 | 원인 | 해결 |
|---|---|---|
| 앰프 볼륨·입력이 안 됨 | `RCRC5…` 는 SACD 30n 자신의 키로 처리됨 | 앰프용은 `IRTX…`(코드 내보내기)로 변경 |
| TUNER ↔ LINE 1 이 서로 바뀜 | ND8006 문서 표기와 MODEL 30 이 반대 | 두 코드를 맞바꿈 (확인 대기) |
| iPad 에서 리모컨이 안 줄어듦 | `PreferenceKey` 로 크기를 재는 값이 호스트 화면 안에서 전달되지 않아 배율이 1 | `onGeometryChange` 로 교체, 측정 전엔 숨김 |
| 70% 비율이 너무 작게 나옴 | 호스트가 비운 위아래 공간에 또 70% 를 곱함 | 비율 제거, 남은 공간에 꽉 맞춤 (사용자 의도는 "화면 높이의 약 70%") |
| 호스트 앱에서 새 리모컨이 안 나옴 | Xcode 가 branch 고정 패키지를 갱신하지 않음 | 리비전 고정 + 갱신 규칙 |
| PhoneToPad 크래시 | Bonjour 브라우저 재시작 경쟁 | 6장 참고 |
| `State(initialValue:)` 로 컨트롤러 생성 | 부모가 다시 그려질 때마다 객체가 생성·폐기 | `owned` 를 `onAppear` 에서 한 번만 생성 |

---

## 10. 미해결·확인 필요

1. 볼륨 ± 가 되는지, AMP 전원 키가 되는지, TUNER/LINE 1 이 맞는지 — **사용자 확인**.
2. ~~네트워크 정리~~ 완료 (R7000 AP 모드, SACD 30n 고정 IP, 앱 연결 확인). 남은 일: NUC(Windows)에 Jellyfin + DLNA 플러그인 설치 후 HEOS Music Servers 에 보이는지 확인.
3. SA-15S1: 리모컨 버스 케이블 연결, EXT 스위치, 동작 검증.
4. WiiM Mini: IP 입력과 연결 확인 (`getStatusEx`), 재생 키 검증.
5. iPad 에서 호스트 앱 안의 리모컨 높이 — `wideInsets`(56/64)가 맞는지 사용자 피드백 필요.
6. PhoneToPad 크래시 수정이 실기기에서 해결됐는지.
7. `marantz` 글자와 모델명 표기는 개인용 한정. 배포하려면 교체.
8. TV(LG 32LB5650)·Xbox One X 조종은 **아무것도 만들지 않았다**. TV 는 네트워크 제어가 안 될 가능성이 있고(적외선 허브 필요), Xbox 는 HDMI-CEC 또는 적외선 허브가 현실적이다.

---

## 11. 다음 작업 후보 (우선순위 순)

### A. "음악 서버" 탭 (HEOS CLI 방식, 제안만 한 상태)
- 목표: Jellyfin(DLNA) 서버를 **HEOS 앱 없이** 리모컨에서 탐색하고 SACD 30n 에서 바로 재생.
- 방식: 이미 쓰는 HEOS CLI(1255)로 `browse/get_music_sources` → 서버 선택 → `browse/browse` 로 폴더·앨범·곡 탐색 → `browse/add_to_queue` 등으로 재생.
  앨범아트와 곡 정보는 응답에 포함된다. 멀티캐스트 권한이 필요 없다.
- **선행 조건**: NUC 에 Jellyfin 을 설치하고 **DLNA 플러그인**(10.9 이후는 별도 플러그인)을 켠다. 같은 서브넷, Windows 방화벽(UDP 1900), 트랜스코딩 끄기.
  HEOS 앱의 Music Servers 에 NUC 가 보여야 한다. 보이면 시작하고, 안 보이면 네트워크부터 정리.
- 사전 확인용 명령(Mac 터미널): `nc <SACD30n-IP> 1255` 접속 후 `heos://browse/get_music_sources` 입력.
- 구현 위치: `Sources/SACD30nKit/HEOS/HEOSClient.swift` 에 browse 계열, `Views/` 에 새 화면, 리모컨 메뉴에서 시트로 연다.
  **이전에 즐겨찾기·대기열 화면을 만들었다가 삭제했다** (커밋 `e6e34ad` 의 부모에서 구조 참고 가능: `Views/FavoritesView.swift`, `Views/QueueView.swift`, `HEOSClient` 의 browse/queue 코드). 사용자가 원할 때만 넣는다.
- 대안: UPnP 직접 제어(멀티캐스트 권한 필요), Jellyfin REST API + UPnP 재생.

### B. 장비 확장
- SA-15S1 키 검증 → 다듬기, WiiM Mini 검증, 필요하면 WiiM 현재 곡 정보.
- TV/Xbox: 적외선 허브(투야 등)를 산다면 Smart Life 장면 → iPhone 단축어 → 앱 버튼 방식. 지금 구매는 안 했다.

### C. 품질
- iPad 가로/세로, Split View 에서 `wideInsets` 조정.
- 연결이 끊긴 상태의 안내 문구, 23번 포트를 다른 제어기가 점유했을 때의 메시지.
- 단위 테스트 없음 (Swift 환경이 없어서 CI 만 사용). 프로토콜 파서(`HEOSResponse`, `MarantzControl.parse`)는 테스트 대상으로 좋다.

---

## 12. 변경 이력 요약 (시간순)

1. HEOS CLI 기반 SwiftUI 리모컨 최초 작성, Xcode 프로젝트와 CI 추가.
2. 실물 리모컨 사진을 보고 화면을 같은 배치로 재작성. Marantz 23번 포트(IP 제어) 클라이언트 추가, 키별 명령 매핑.
3. 앰프 키를 `IRTX` 로 변경, TONE/BALANCE·INPUT 동작. 표시창·즐겨찾기·대기열 삭제, 휠 삭제 후 복원.
4. 앱 아이콘(그림 → 글자만). 빌드 번호 자동 증가 규칙 추가.
5. 리모컨을 `SACD30nKit` 패키지로 분리, FWPlayerRemote·PhoneToPad 에 탭 추가.
6. PhoneToPad 크래시 수정, 컨트롤러 생성 수정.
7. iPad 2열 레이아웃과 화면 맞춤, 호스트 위아래 여백(`wideInsets`), 크레딧 문구.
8. FWPlayer PIN 고정, FWPlayerRemote 수동 입력 유지.
9. MODEL 30 입력을 배선에 맞춤, SA-15S1·WiiM Mini 조종과 재생 대상 메뉴 추가, TUNER/LINE 1 코드 교정.
10. 네트워크 점검(KT 허브 + 중간 공유기, 유선/무선, DLNA/Jellyfin, 음악 서버 탭 제안).
