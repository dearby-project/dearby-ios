# dearby-ios

Dearby iOS 앱입니다. SwiftUI로 만들고 Swift 6 언어 모드(엄격한 동시성 검사)로 컴파일합니다. 지금은 앱 뼈대만 있고 화면은 아직 없습니다.

## 실행

Xcode 27.2(iOS SDK 27.2, Swift 6.4)가 필요합니다. 그 밖의 도구는 설치하지 않습니다.

```sh
open Dearby.xcodeproj
```

* Xcode에서 연결한 iPhone을 골라 실행합니다. 화면 확인은 실기기 원격 디버깅으로만 하고 시뮬레이터는 띄우지 않습니다.
* 자동 서명(팀 `4V9FVN3VQF`)입니다. 기기에 설치하려면 Xcode 설정 › Accounts에 그 팀 계정이 로그인되어 있어야 합니다. 인증서·프로비저닝 프로필은 레포에 두지 않습니다.

## 확인 명령

| 명령 | 하는 일 |
| --- | --- |
| `xcrun swift-format lint --strict --recursive --parallel Dearby` | 줄 맞춤·린트 검사. 하나라도 걸리면 실패 |
| `xcrun swift-format format --in-place --recursive --parallel Dearby` | 고칠 수 있는 것을 고친다 |
| `xcodebuild -project Dearby.xcodeproj -scheme Dearby -destination 'generic/platform=iOS Simulator' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build` | 기기·서명 없이 컴파일만 확인 |
| `xcodebuild -list -project Dearby.xcodeproj` | 타깃·스킴 목록 |

* swift-format은 Xcode에 든 것(6.4.x)을 씁니다. 규칙은 기본값이고 `.swift-format`에는 줄 길이(100)만 적었습니다. 줄 길이를 바꿀 때는 이 파일 한 곳만 고칩니다.
* 들여쓰기는 swift-format 기본값인 2칸이고, Xcode도 `.editorconfig`를 읽어 같게 맞춥니다(Xcode 자체 기본값은 4칸).
* 커밋할 때 `.githooks/pre-commit`이 위의 린트를 돌리고, 걸리면 커밋을 막습니다. 클론한 뒤 처음 한 번 `git config core.hooksPath .githooks`로 켭니다(모든 worktree에 함께 적용). Xcode 빌드 스크립트는 샌드박스라 git 설정을 바꾸지 못해 손으로 켭니다.
* CI(`.github/workflows/ci.yml`)는 PR과 main 푸시에서 이 레포 전용 자체 호스트 러너로 위의 린트와 빌드를 돌립니다.
* 테스트 타깃은 없습니다. 자동 테스트는 사용자와 합의한 뒤에 만듭니다.

## 설정 값

빌드 설정은 `Dearby.xcodeproj`에 있고, Info.plist는 따로 두지 않고 빌드 설정으로 만듭니다(`GENERATE_INFOPLIST_FILE`).

| 항목 | 값 | 이유 |
| --- | --- | --- |
| 번들 id | `io.wid.dearby` | App Store에 올라간 앱을 이어서 올린다 |
| 버전 | 0.2.0 (2) | 스토어의 옛 앱 0.1.0 (1)보다 높아야 올라간다 |
| 최소 iOS | 26.0 | 최신(27)과 한 단계 전 메이저까지 받는다. 아직 27로 올리지 않은 기기를 받으면서 26의 SwiftUI API를 분기 없이 쓰려고 |
| Swift | 6 언어 모드, 기본 격리 MainActor | Xcode 27.2 새 앱 템플릿 값(MainActor 기본 격리, Approachable Concurrency)에 언어 모드만 6으로 올렸다 |
| 기기 | iPhone · iPad | Xcode 템플릿 기본값 |
| 개발 언어 | 한국어(`ko`) | 한국어 앱이라 원본 언어를 한국어로 둔다 |

## 비밀 파일

SDK·서명에 쓰는 파일은 `secrets/`(커밋하지 않음)에 둡니다. 옛 배포 폴더에서 옮겨 왔고 아직 앱이 쓰지 않습니다. SDK를 붙일 때 아래 자리로 옮기거나 설정에 넣습니다. 값은 README·커밋에 적지 않습니다.

| 파일 | 쓰는 곳 | 붙일 때 |
| --- | --- | --- |
| `GoogleService-Info.plist` | Firebase(푸시 등) | `Dearby/`로 옮기면 앱 리소스로 들어갑니다. CI 빌드에 필요해지면 그때 넣는 방법을 정합니다 |
| `google-signin.plist` | Google 로그인 SDK의 iOS 클라이언트(`CLIENT_ID` · `REVERSED_CLIENT_ID`) | Info.plist의 `GIDClientID`와 URL 스킴 |
| `mobile.env` | `GOOGLE_IOS_CLIENT_ID` · `GOOGLE_IOS_URL_SCHEME` · `GOOGLE_SERVER_CLIENT_ID`(서버가 검증하는 웹 클라이언트) | `GIDServerClientID` |

* Apple 로그인 키와 APNs 키(`.p8`)는 서버가 씁니다. 자동 서명이라 프로비저닝 프로필은 두지 않습니다.

## 구조

```
Dearby.xcodeproj/   프로젝트. Dearby 폴더를 통째로 앱 타깃에 연결한다(폴더 동기화)
Dearby/
  app/              진입점(DearbyApp)과 루트 뷰
  Assets.xcassets   앱 아이콘·강조 색(아직 빈 자리)
```

* `Dearby/` 아래에 넣은 파일은 종류에 따라 바로 타깃에 들어갑니다(Swift는 컴파일, 나머지는 앱 리소스). 파일을 더해도 프로젝트 파일은 바뀌지 않고, 앱에 넣지 않을 문서·설정은 `Dearby/` 밖에 둡니다.
* 폴더는 웹과 같은 FSD 계층 이름으로 나눕니다. 계층 규칙은 [AGENTS.md](AGENTS.md)에 있습니다.
