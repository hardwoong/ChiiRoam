# ChiiRoam · 작은 숲 일지

컴퓨터를 쓰는 동안 새싹이와 친구들이 바탕화면 아래쪽을 산책하고, 밥을 먹고, 낮잠을 잡니다. macOS 메뉴 막대나 Windows 알림 영역의 아이콘을 누르면 작은 숲 일지가 열립니다. 바탕화면의 캐릭터는 마우스 클릭을 가로채지 않습니다.

## 밥 주기

- 처음 포만감은 60%입니다. 실행 중 3분마다 1%씩 줄어듭니다. 앱을 끈 시간은 차감하지 않습니다. 배고파도 친구나 아이템을 잃지 않습니다.
- **AI 토큰으로 자동 밥 주기**를 켜면 첫 집계 이후 늘어난 토큰 100만 개마다 주먹밥 1개가 생깁니다. 포만감이 80% 이하면 한 끼를 함께 먹고 20%p를 회복합니다. 남은 밥은 최대 5개까지 저장합니다.
- **밥 주기**를 누르면 저장한 밥을 하나 씁니다. 밥이 없으면 **간식 주기**로 무료로 먹일 수 있습니다. 밥을 먹으면 잠시 멈춰 주먹밥과 하트가 나타나고 일기에 기록됩니다.
- AI 연동은 기본으로 꺼져 있습니다. 켜면 Claude Code, Codex, Antigravity, Gemini CLI, OpenCode, Cursor의 당일 사용량을 약 25초마다 로컬에서 읽습니다. 날짜가 바뀌거나 기능을 다시 켜면 첫 집계로 기준을 잡습니다. 앱이 사용 기록을 서버로 보내지 않습니다.

## 친구와 생활

10분마다 풀 뽑기로 5잎을 얻습니다. 네 번째 일마다 숲 토벌로 12잎을 얻습니다. 밤톨이와 꽃송이는 각각 5잎과 10잎에 초대합니다. 일을 3회씩 마칠 때마다 10잎으로 자격시험에 응시하면 합격합니다. 등급마다 일 보상이 1잎 늘어납니다. 25잎으로 오두막도 지을 수 있습니다. 최근 일기는 40개까지 남습니다.

## 실행 및 빌드

- **macOS 14 이상**에서 Xcode Command Line Tools를 설치한 뒤 `./build.sh`로 빌드하고 Finder에서 ChiiRoam.app을 엽니다. Swift와 Python 3.9 이상이 있으면 `./check.sh`로 양쪽 규칙, 도트 데이터, 저장 파일 왕복 호환을 검사합니다.
- **Windows 10/11 x64**에서는 GitHub Actions의 Windows desktop 빌드가 성공하면 ChiiRoam-Windows-x64 아티팩트를 받아 압축을 풀고 ChiiRoam.exe를 실행합니다. 자체 빌드는 Python 3.12와 Python Launcher 설치 후 `windows\build.bat`을 실행합니다. 가상환경 구성, 의존성 설치, 규칙과 UI 검사 후 `windows\dist\ChiiRoam.exe`가 생성됩니다. Windows 앱에는 배포용 코드 서명이 없습니다.
- 원본 도트를 바꿀 때는 Spirit.swift 수정 후 `swiftc Sources/ChiiRoam/Spirit.swift Tests/ExportFrames.swift -o /tmp/ChiiRoam-export && /tmp/ChiiRoam-export > windows/frames.json`으로 양쪽 그림을 맞춥니다.

## 데이터와 그림

macOS는 `~/Library/Application Support/ChiiRoam`, Windows는 `%LOCALAPPDATA%\ChiiRoam`에 저장합니다. 자동 동기화는 없습니다. 기기를 옮길 때는 AI 연동을 끄고 양쪽 앱을 종료한 다음 기존 파일을 백업하고 `state.json`과 `Sprites`를 복사하세요. 0.1 저장 파일은 기존 진행도를 유지하며 새 돌봄 항목이 추가됩니다.

그림 폴더에 사용 권한이 있는 투명 정사각 PNG를 추가하고 다시 시작하면 각 동작을 교체할 수 있습니다. 파일명은 `캐릭터번호-동작번호.png`입니다. 캐릭터는 새싹이 0, 밤톨이 1, 꽃송이 2 순서입니다. 동작은 대기 0, 걷기 1과 2, 수면 3입니다. 없는 그림은 기본 도트를 사용합니다. 공식 캐릭터 이미지는 포함하지 않습니다.

## 출처

TokenTracker.swift와 windows/token_tracker.py는 hardwoong/PokeRoam의 MIT 코드 기반입니다. LICENSE를 참조하세요.
