# SACD30N 작업 규칙

- **빌드 번호 자동 증가**: 앱에 영향을 주는 변경을 커밋할 때마다 커밋 전에 `scripts/bump-build.sh`를 실행해
  빌드 번호(`CURRENT_PROJECT_VERSION`)를 1 올리고, 그 변경을 같은 커밋에 포함한다.
  (README 등 문서만 바꾸는 커밋은 제외)
- 작업은 `main`에 바로 빌드할 수 있는 상태로 올린다. 푸시 후 GitHub Actions `iOS Build`가 성공하는지 확인한다.
- 사용자 안내와 커밋 외 문서는 한국어로 쓴다.
- **두 앱의 패키지 고정 갱신**: `Sources/SACD30nKit` 을 바꿔 `main` 에 올린 뒤에는 FWPlayerRemote 와 PhoneToPad 의
  `SACD30nKit` 고정 리비전(`project.pbxproj` 의 `revision`, `project.yml` 의 `revision`)을 새 커밋으로 바꾸고
  빌드 번호를 올려 각 저장소 `main` 에 올린다. (사용자가 `git pull` 만으로 새 리모컨을 받도록)
- **인수인계 문서**: 프로젝트 전체 현황, 장비·네트워크, 명령 검증 상태, 미해결 항목, 다음 작업은 `docs/HANDOFF.md` 에 있다.
  작업을 시작하기 전에 읽고, 큰 변경을 한 뒤에는 이 문서의 해당 부분(저장소 빌드 번호, 검증 상태, 미해결 항목)을 갱신한다.
