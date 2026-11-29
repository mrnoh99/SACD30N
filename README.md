# SACD 리모컨 (Marantz SACD 30n용 iPhone 앱)

무거운 HEOS 앱 대신 쓰는 **가벼운 리모컨 앱**입니다.
SACD 30n에 내장된 **HEOS CLI**(TCP 1255번 포트)로 같은 Wi-Fi 네트워크에서 직접 제어합니다.

## 기능
- 재생 / 일시정지 / 정지 / 이전 / 다음
- 볼륨 슬라이더, ±2 단계 버튼, 음소거
- 현재 재생 정보(곡명·아티스트·앨범·앨범아트·진행 시간), 실시간 이벤트 반영
- 입력 전환(동축·광·USB-DAC 등. 기기에서 입력 목록을 자동으로 읽어 옴)
- HEOS 즐겨찾기 재생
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

## 구조
```
SACDRemote/
├── SACDRemoteApp.swift        앱 진입점 (활성화 시 연결, 백그라운드 시 해제)
├── HEOS/
│   ├── HEOSProtocol.swift     명령 문자열 생성 / 응답 JSON 파싱
│   ├── HEOSConnection.swift   NWConnection TCP 1255, 요청-응답 매칭, 이벤트 분리
│   ├── HEOSClient.swift       리모컨 상태와 동작 (@Observable)
│   ├── HEOSModels.swift       플레이어, 재생 정보, 입력, 즐겨찾기 모델
│   └── NetworkScanner.swift   서브넷 검색 (SSDP 대신 TCP 1255 탐색)
└── Views/
    ├── RemoteView.swift       메인 리모컨 화면
    ├── SettingsView.swift     IP 설정, 검색, 기기 선택
    └── FavoritesView.swift    HEOS 즐겨찾기
```

## 알려진 제한
- **전원 끄기, 디스크 꺼내기, SACD/CD 레이어 전환** 명령은 HEOS CLI에 없습니다.
- CD 디스크를 재생할 때 재생/다음 곡 버튼이 동작하는지는 펌웨어에 따라 다를 수 있습니다. 실기기에서 확인이 필요합니다.
- 볼륨은 SACD 30n의 가변 출력(헤드폰 또는 가변 라인아웃) 설정에 따라 반영됩니다.
- 즐겨찾기는 기기에 HEOS 계정이 로그인되어 있어야 보입니다.

## 참고 자료
- HEOS CLI Protocol Specification (Denon/Marantz 공개 문서)
