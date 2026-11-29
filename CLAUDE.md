# SACD30N 작업 규칙

- **빌드 번호 자동 증가**: 앱에 영향을 주는 변경을 커밋할 때마다 커밋 전에 `scripts/bump-build.sh`를 실행해
  빌드 번호(`CURRENT_PROJECT_VERSION`)를 1 올리고, 그 변경을 같은 커밋에 포함한다.
  (README 등 문서만 바꾸는 커밋은 제외)
- 작업은 `main`에 바로 빌드할 수 있는 상태로 올린다. 푸시 후 GitHub Actions `iOS Build`가 성공하는지 확인한다.
- 사용자 안내와 커밋 외 문서는 한국어로 쓴다.
