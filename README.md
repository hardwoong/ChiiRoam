# ChiiRoam · 작은 숲 일지

새싹이와 친구들이 바탕화면 아래쪽을 산책하고, 밥을 먹고, 낮잠을 잡니다. **AI 도구 없이도 바로 키울 수 있어요.** 코딩 도구를 연동하면 사용한 토큰이 주먹밥으로 바뀝니다.

[![macOS DMG 다운로드](https://img.shields.io/badge/macOS%2014%2B-DMG%20다운로드-245749?style=for-the-badge&logo=apple&logoColor=white)](https://github.com/hardwoong/ChiiRoam/releases/latest/download/ChiiRoam.dmg)
[![Windows EXE 다운로드](https://img.shields.io/badge/Windows%2010%2F11-EXE%20다운로드-215CA6?style=for-the-badge)](https://github.com/hardwoong/ChiiRoam/releases/latest/download/ChiiRoam.exe)

**다운로드 전에** 이 비공개 저장소에 접근할 수 있는 GitHub 계정으로 로그인하세요. 버튼은 [발행된 최신 정식 버전](https://github.com/hardwoong/ChiiRoam/releases)으로 연결됩니다. 첫 릴리스가 초안 상태라면 아래 대체 방법을 이용하세요.

| 내 컴퓨터 | 설치 안내 | 다운로드가 안 될 때 |
| --- | --- | --- |
| macOS 14 이상 · Apple Silicon 및 Intel | [DMG 설치](#mac) | [Mac에서 직접 빌드](#mac-build) |
| Windows 10·11 x64 | [EXE 실행](#windows) | [Actions에서 받기](#windows-artifact) 또는 [직접 빌드](#windows-build) |

[첫 간식 주기](#first-meal) · [업데이트 확인](#updates) · [저장 데이터 옮기기](#데이터와-그림)

<a name="mac"></a>

## Mac에서 시작하기

**이미 `ChiiRoam.app`이 있다면** Finder에서 앱을 두 번 클릭하고 화면 오른쪽 위 메뉴 막대의 잎사귀를 찾으세요. Dock에 아이콘이나 큰 창이 뜨지 않아도 정상입니다.

1. [ChiiRoam.dmg](https://github.com/hardwoong/ChiiRoam/releases/latest/download/ChiiRoam.dmg)를 받은 뒤 두 번 클릭합니다.
2. 열린 창에서 **ChiiRoam.app**을 **Applications(응용 프로그램)** 폴더로 끌어 놓습니다.
3. Finder에서 ChiiRoam 디스크를 추출하고 **응용 프로그램**에서 **ChiiRoam**을 엽니다.

현재 Mac 앱은 로컬 서명만 적용되어 Apple 공증을 받지 않았습니다. macOS에서 실행이 차단되면 아래 방법으로 직접 빌드할 수 있습니다.

<a name="mac-build"></a>

### Mac에서 직접 빌드하기

아래 명령은 기본 다운로드 폴더를 기준으로 합니다.

1. **개발 도구 설치** · ⌘ + 스페이스를 누르고 `터미널`을 검색해 엽니다. 아래 명령을 붙여 넣고 Return을 누르세요.

   ```bash
   xcode-select --install
   ```

   설치 창이 뜨면 설치가 끝날 때까지 기다리세요. 이미 설치됐다는 메시지가 나오면 다음 단계로 넘어갑니다.

2. **소스 받기** · [ChiiRoam 소스 ZIP 다운로드](https://github.com/hardwoong/ChiiRoam/archive/refs/heads/main.zip)를 누릅니다. Finder의 **다운로드**에 `ChiiRoam-main` 폴더가 보이는지 확인하세요. ZIP 파일만 있다면 두 번 클릭해 압축을 풉니다.

3. **앱 만들고 열기** · 터미널에 아래 한 줄을 붙여 넣고 Return을 누르세요. 앱이 만들어지면 자동으로 열립니다.

   ```bash
   cd "$HOME/Downloads/ChiiRoam-main" && bash build.sh && open ChiiRoam.app
   ```

   다른 폴더에 풀었다면 터미널에 `cd`와 공백 한 칸을 입력한 뒤, **build.sh가 들어 있는 폴더**를 터미널로 끌어 놓고 Return을 누르세요. 이어서 `bash build.sh && open ChiiRoam.app`을 실행합니다.

4. **다음 실행 준비** · Finder에서 방금 만든 `ChiiRoam.app`을 **응용 프로그램** 폴더로 옮겨 두세요. 다음부터는 Spotlight에서 `ChiiRoam`을 검색해 열 수 있습니다.

<a name="windows"></a>

## Windows에서 시작하기

1. [ChiiRoam.exe](https://github.com/hardwoong/ChiiRoam/releases/latest/download/ChiiRoam.exe)를 받아 계속 사용할 폴더에 둡니다. Python은 필요하지 않습니다.
2. 파일을 두 번 클릭합니다. 작업 표시줄 시계 옆 **새싹이 아이콘**을 클릭하세요. 보이지 않으면 **∧** 안에서 찾을 수 있습니다.

Windows 앱에는 배포용 코드 서명이 없습니다. 보안 경고가 표시되면 출처를 확인하세요.

<a name="windows-artifact"></a>

### Windows에서 GitHub Actions 빌드 받기

1. [Windows 빌드 목록](https://github.com/hardwoong/ChiiRoam/actions/workflows/windows.yml)을 엽니다.
2. 초록색 체크 표시가 있는 가장 최근의 **main** 실행 기록을 클릭합니다.
3. **Summary** 아래쪽 **Artifacts**에서 **ChiiRoam-Windows-x64**를 눌러 ZIP을 받습니다. 항목이 없거나 만료됐다면 [직접 만들기](#windows-build)로 이동하세요.
4. ZIP을 마우스 오른쪽 버튼으로 누르고 **모두 추출**을 선택합니다. 압축을 푼 폴더 안의 `ChiiRoam.exe`를 두 번 클릭합니다.
5. 작업 표시줄 오른쪽 시계 옆에서 **새싹이 아이콘**을 클릭합니다. 보이지 않으면 **∧**를 눌러 숨겨진 아이콘을 확인하세요.

<a name="windows-build"></a>

### Windows에서 직접 실행 파일 만들기

1. [Python 3.12 공식 설치 페이지](https://www.python.org/downloads/release/python-31210/#files)에서 **Windows installer (64-bit)**를 선택해 설치합니다. 설치 옵션에 **Python Launcher** 또는 **py launcher**가 있으면 포함하세요.
2. [소스 ZIP](https://github.com/hardwoong/ChiiRoam/archive/refs/heads/main.zip)을 받아 **모두 추출**을 선택합니다. 소스 ZIP에는 완성된 EXE가 들어 있지 않습니다.
3. 압축을 푼 폴더에서 `windows` 폴더를 엽니다. `build.bat`이 보이면 탐색기 주소 표시줄에 `cmd`를 입력하고 Enter를 누르세요.
4. 열린 명령 프롬프트에서 아래 명령을 한 줄씩 실행합니다. 첫 줄에 `Python 3.12.x`가 표시되어야 합니다.

   ```bat
   py -3.12 --version
   build.bat
   ```

5. 처음에는 인터넷으로 필요한 패키지를 받고 테스트를 실행합니다. **`Ready: dist\ChiiRoam.exe`**가 나오면 `dist` 폴더를 열고 `ChiiRoam.exe`를 두 번 클릭하세요. 다음부터는 이 파일만 실행하면 됩니다.

<a name="first-meal"></a>

## 첫 간식 주기

1. 열려 있는 창을 잠시 최소화하세요. 바탕화면 아래쪽에 새싹이가 걸어 다닙니다. 캐릭터 위를 클릭해도 바탕화면으로 클릭이 전달됩니다.
2. Mac은 **메뉴 막대의 잎사귀**, Windows는 **시계 옆 새싹이**를 클릭해 **작은 숲 일지**를 엽니다.
3. 새 게임이라면 **간식 주기**를 눌러 보세요. 포만감이 약 20%p 오르고 **산책 기록**에 식사가 남습니다. **쓰다듬기**를 누르면 하트도 볼 수 있어요.
4. 자동 급식을 원하면 **AI 토큰으로 자동 밥 주기**를 켜세요. 처음 읽은 사용량은 기준값입니다. 그 뒤에 새로 쓴 토큰부터 **다음 한 끼**에 반영됩니다.

**숨기기**는 친구들을 화면에서만 감춥니다. 다시 보려면 **보이기**를, 진행을 멈추고 앱을 닫으려면 **종료**를 누르세요.

<a name="updates"></a>

## 업데이트 확인하기

작은 숲 일지 아래쪽에서 현재 버전과 **업데이트 확인**을 찾을 수 있습니다.

- 이 저장소에 접근 가능한 계정으로 GitHub CLI(`gh`)에 로그인한 경우 **업데이트 확인**을 누르면 최신 정식 릴리스와 설치 버전을 비교합니다. 버튼을 누를 때만 GitHub에 요청하며 플레이 기록이나 AI 사용량은 전송하지 않습니다.
- CLI가 없거나 앱에서 찾지 못하면 **릴리스 목록**을 눌러 로그인한 브라우저에서 확인하세요. 아직 발행된 릴리스가 없는 경우에도 목록을 확인하세요.
- 새 버전을 받으면 기존 앱에서 **종료**를 누르고 같은 위치의 앱이나 EXE를 교체한 뒤 다시 여세요. 진행 기록은 별도 폴더에 저장됩니다. 업데이트를 자동으로 설치하지 않습니다.

## 실행이 잘 안 될 때

| 증상 | 확인할 곳 |
| --- | --- |
| GitHub 링크에서 404가 떠요 | 로그인한 계정으로 [저장소 첫 화면](https://github.com/hardwoong/ChiiRoam)을 볼 수 있는지 확인하세요. |
| Mac에서 `No such file or directory`가 떠요 | 다운로드 폴더 이름에 숫자가 붙었을 수 있습니다. 위 Mac 3단계의 폴더 끌어 놓기 방법을 사용하세요. |
| Windows에서 `py`를 찾을 수 없어요 | Python 3.12 설치 옵션에서 Launcher를 확인하고 명령 프롬프트를 새로 여세요. |
| 아이콘은 있는데 친구가 안 보여요 | 일지에 **보이기**가 있으면 누르세요. 주 모니터에서 다른 창을 최소화하고 바탕화면 아래쪽을 확인하세요. |
| 자동 급식이 바로 시작되지 않아요 | 약 25초마다 집계합니다. 새로 쓴 토큰이 100만 개 이상이고 포만감이 80% 이하일 때 먹습니다. 모두 낮잠 중이면 일어날 때까지 기다립니다. |

## 친구 돌보기

상단에서 초대한 친구의 얼굴을 선택하세요. 포만감과 주먹밥은 함께 쓰고, 청결과 기운, 애정은 친구마다 따로 기록합니다. 기분 표시를 보면 배가 고픈지, 졸린지, 목욕이 필요한지 알 수 있습니다.

- **씻기기**를 누르면 비눗방울이 올라오고 청결이 100%로 회복됩니다. 애정이 2 오릅니다. 청결은 깨어 있는 동안 4분마다 1%p 줄어듭니다.
- **쓰다듬기**를 누르면 하트가 나타납니다. 애정은 친구마다 1분에 한 번씩 1 오르고 최대 100입니다. 애정이 30 이상이고 필요한 게 없으면 행복한 기분이 됩니다.
- **재우기**를 누르면 제자리에서 10분간 낮잠을 자며 기운을 최대 60%p 회복합니다. **깨우기**로 일찍 일어날 수도 있습니다. 모두 잠든 동안에는 주먹밥을 저장해 둡니다. 낮잠 시간은 앱 종료 중에는 흐르지 않습니다.

## 밥 주기

- 처음 포만감은 60%입니다. 실행 중 3분마다 1%씩 줄어듭니다. 앱을 끈 시간은 차감하지 않습니다. 배고파도 친구나 아이템을 잃지 않습니다.
- **AI 토큰으로 자동 밥 주기**를 켜면 첫 집계 이후 늘어난 토큰 100만 개마다 주먹밥 1개가 생깁니다. 포만감이 80% 이하면 한 끼를 함께 먹고 20%p를 회복합니다. 남은 밥은 최대 5개까지 저장합니다.
- **밥 주기**를 누르면 저장한 밥을 하나 씁니다. 밥이 없으면 **간식 주기**로 무료로 먹일 수 있습니다. 밥을 먹으면 잠시 멈춰 주먹밥과 하트가 나타나고 일기에 기록됩니다.
- AI 연동은 기본으로 꺼져 있습니다. 켜면 Claude Code, Codex, Antigravity, Gemini CLI, OpenCode, Cursor의 당일 사용량을 약 25초마다 로컬에서 읽습니다. 날짜가 바뀌거나 기능을 다시 켜면 첫 집계로 기준을 잡습니다. 앱이 사용 기록을 서버로 보내지 않습니다.

## 친구와 생활

10분마다 풀 뽑기로 5잎을 얻습니다. 네 번째 일마다 숲 토벌로 12잎을 얻습니다. 밤톨이와 꽃송이는 각각 5잎과 10잎에 초대합니다. 일을 3회씩 마칠 때마다 10잎으로 자격시험에 응시하면 합격합니다. 등급마다 일 보상이 1잎 늘어납니다. 25잎으로 오두막도 지을 수 있습니다. 최근 일기는 40개까지 남습니다.

## 데이터와 그림

macOS는 `~/Library/Application Support/ChiiRoam`, Windows는 `%LOCALAPPDATA%\ChiiRoam`에 저장합니다. 자동 동기화는 없습니다. 기기를 옮길 때는 AI 연동을 끄고 양쪽 앱을 종료한 다음 기존 파일을 백업하고 `state.json`과 `Sprites`를 복사하세요. 0.1 및 0.2 저장 파일은 기존 진행도를 유지하며 새 돌봄 항목이 추가됩니다.

### 개인 스프라이트 시트 사용

**그림 폴더**를 열고 보유한 v2 시트 폴더를 다음 구조로 복사한 뒤 앱 메뉴에서 **종료**하고 다시 실행하세요. ZIP을 풀었을 때 나오는 상위 폴더 안에서 원하는 캐릭터 폴더를 선택하세요. 예시는 다음과 같습니다.

```text
Sprites/
  chiikawa/spritesheet.png
  hachiware/spritesheet.png
  usagi/spritesheet.png
  rakko/spritesheet.png
```

일지에서 **현재 친구 얼굴 → 캐릭터 변경 → 랏코**처럼 골라 주세요. 변경은 무료이고 잎과 애정도는 그대로 유지됩니다. 다른 자리에 있는 캐릭터를 고르면 두 자리의 모습이 바뀝니다. 친구 초대는 동시에 표시되는 자리 수를 최대 3개까지 늘립니다.

지원 폴더는 `chiikawa`, `hachiware`, `usagi`, `rakko`, `momonga`, `shisa`, `kurimanju`, `furuhonya`, `anoko`, `dekatsuyo`, `siren`입니다. 기기 간에는 그림 폴더도 별도로 복사해 주세요. 원본 ZIP과 PNG는 Git이나 릴리스에 추가하지 마세요.

각 시트는 1536×2288 투명 PNG로 한 칸이 192×208인 8열 11행 형식입니다. 해당 슬롯의 그림과 표시 이름만 바뀌고 기존 초대 상태와 돌봄 기록은 유지됩니다. 전용 수면 동작이 없어 대기 중 눈을 감은 프레임을 사용합니다. 그림은 개인 기기에서만 불러오며 앱 설치 파일에 포함되지 않습니다.

### 동작별 그림 사용

그림 폴더에 사용 권한이 있는 투명 정사각 PNG를 추가하고 다시 시작하면 각 동작을 교체할 수 있습니다. 파일명은 `캐릭터번호-동작번호.png`입니다. 캐릭터는 새싹이 0, 밤톨이 1, 꽃송이 2 순서입니다. 동작은 대기 0, 걷기 1과 2, 수면 3입니다. 없는 그림은 기본 도트를 사용합니다. 공식 캐릭터 이미지는 포함하지 않습니다.

## 릴리스 초안 만들기

저장소 관리자는 Mac에서 다음 순서로 배포를 준비합니다.

1. `VERSION`에 새 버전을 `0.4.0`처럼 점으로 구분한 세 숫자로 적고 변경 사항을 main에 커밋합니다. 첫 설정 때 GitHub CLI에서 저장소 및 워크플로 수정 권한을 확인하세요.
2. 저장소 루트에서 `./release.command`를 실행합니다. main과 같은 커밋의 버전 태그를 함께 푸시하고 [Release draft 실행](https://github.com/hardwoong/ChiiRoam/actions/workflows/release.yml)을 기다립니다. 이미 사용한 버전 태그를 다른 커밋으로 옮기지 않습니다.
3. 두 플랫폼의 검사를 통과하면 GitHub Actions가 변경 내역과 `ChiiRoam.dmg`, `ChiiRoam.exe`를 [Releases](https://github.com/hardwoong/ChiiRoam/releases)에 **초안**으로 저장합니다. 발행 전에 두 파일의 설치와 버전을 확인하고 변경 내역을 검토하세요. 정식 최신 버전으로 직접 발행한 뒤 다운로드 버튼이 갱신됩니다.

Mac 설치 파일만 필요하면 `bash scripts/dmg.sh`로 `dist/ChiiRoam.dmg`를 만들 수 있습니다.

## 개발자용 검사

Mac에서 소스 폴더를 열고 Swift와 Python 3.9 이상이 준비된 상태에서 `bash check.sh`를 실행하세요. 양쪽 육성 규칙과 도트 데이터, 저장 파일 왕복 호환을 검사합니다. Windows 화면 검사는 `windows\build.bat`에 포함돼 있습니다.

원본 도트를 바꿀 때는 Spirit.swift 수정 후 `swiftc Sources/ChiiRoam/Spirit.swift Tests/ExportFrames.swift -o /tmp/ChiiRoam-export && /tmp/ChiiRoam-export > windows/frames.json`으로 양쪽 그림을 맞춥니다.

## 출처

TokenTracker.swift와 windows/token_tracker.py는 hardwoong/PokeRoam의 MIT 코드 기반입니다. LICENSE를 참조하세요.
