# dearby-ios

Dearby iOS 앱입니다. SwiftUI로 만들고 Swift 6 언어 모드(엄격한 동시성 검사)로 컴파일합니다. 지금은 앱 뼈대(탭 네 개의 빈 자리, 색 역할, 글자 계층, API 클라이언트, 딥 링크 받는 자리)만 있고 탭 안의 화면은 아직 없습니다.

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

빌드 설정은 `Dearby.xcodeproj`에 있습니다. Info.plist는 빌드 설정으로 만들고(`GENERATE_INFOPLIST_FILE`) 배열이라 빌드 설정으로 못 적는 항목(URL 스킴 · 글꼴 · 서버 주소 치환 · 로컬 네트워크)만 `Config/Info.plist`를 합칩니다(`INFOPLIST_FILE`).

| 항목 | 값 | 이유 |
| --- | --- | --- |
| 번들 id | `io.wid.dearby` | App Store에 올라간 앱을 이어서 올린다 |
| 버전 | 0.2.0 (2) | 스토어의 옛 앱 0.1.0 (1)보다 높아야 올라간다 |
| 최소 iOS | 26.0 | 최신(27)과 한 단계 전 메이저까지 받는다. 아직 27로 올리지 않은 기기를 받으면서 26의 SwiftUI API를 분기 없이 쓰려고 |
| Swift | 6 언어 모드, 기본 격리 MainActor | Xcode 27.2 새 앱 템플릿 값(MainActor 기본 격리, Approachable Concurrency)에 언어 모드만 6으로 올렸다 |
| 기기 | iPhone · iPad | Xcode 템플릿 기본값 |
| 개발 언어 | 한국어(`ko`) | 한국어 앱이라 원본 언어를 한국어로 둔다 |
| 서버 주소 | Debug는 로컬, Release는 운영 | [서버 주소](#서버-주소) |
| URL 스킴 | `dearby` | [딥 링크](#딥-링크) |

## 서버 주소

앱이 부르는 주소는 빌드 설정 `DEARBY_API_ORIGIN`(API 서버)과 `DEARBY_WEB_ORIGIN`(웹. 공유·교환 링크를 만들 때)입니다. 값은 `Config/*.xcconfig`에 있고, 빌드할 때 Info.plist(`DearbyAPIOrigin`·`DearbyWebOrigin`)로 들어가 `AppConfig`가 읽습니다. 값에 `//`를 쓰면 xcconfig에서 주석이 되어 `http:/$()/호스트`처럼 적습니다.

| 빌드 | `DEARBY_API_ORIGIN` | `DEARBY_WEB_ORIGIN` | 정하는 곳 |
| --- | --- | --- | --- |
| Debug | `http://localhost:8080` | `http://localhost:3000` | `Config/Debug.xcconfig` |
| Release | `https://api.dearby.wid.io.kr` | `https://dearby.wid.io.kr` | `Config/Release.xcconfig` |

* **Debug 기본값은 로컬이라 운영 서버로 실수로 나가지 않습니다.** 반대로 **실기기에 Debug를 설치할 때는 값을 꼭 넘겨야 합니다**: 기본값 `localhost`는 기기 자신이라 API에 닿지 않습니다(2026-10-25에 값 없이 설치해 "API가 동작하지 않는다"고 겪은 일이 있습니다). 운영 서버를 쓰는 기기 설치는 `xcodebuild … DEARBY_API_ORIGIN=https://api.dearby.wid.io.kr DEARBY_WEB_ORIGIN=https://dearby.wid.io.kr`처럼 일부러 넣거나 아래 `Local.xcconfig`에 적습니다. 설치 일을 맡기는 에이전트 지시문에도 이 줄을 넣습니다.
* `localhost`는 기기 자신이라 실기기에서는 닿지 않습니다. 실기기에서 이 Mac의 서버를 쓰려면 `Config/Local.xcconfig`(Git 제외)를 만들어 Mac의 LAN 주소를 적습니다. Debug.xcconfig가 이 파일을 있을 때만 읽습니다.

  ```
  DEARBY_API_ORIGIN = http:/$()/192.168.0.5:8080
  DEARBY_WEB_ORIGIN = http:/$()/192.168.0.5:3000
  ```

  운영 서버를 쓰는 기기라면 같은 파일에 `https:/$()/api.dearby.wid.io.kr`·`https:/$()/dearby.wid.io.kr`을 적습니다. 처음 연결할 때 iOS가 "로컬 네트워크" 권한을 물으면 허용합니다. 서버가 `127.0.0.1`에만 열려 있으면 LAN에서 닿지 않으니 `0.0.0.0`으로 엽니다.
* 한 번만 바꿀 때는 명령줄 인자로 줍니다: `xcodebuild … DEARBY_API_ORIGIN=http://192.168.0.5:8080 build`(앞에 `VAR=값`으로 붙이는 환경 변수는 먹히지 않습니다). Xcode의 Build Settings에서 고치면 프로젝트 파일에 남아 커밋될 수 있으니 쓰지 않습니다.
* 값이 없거나 주소 모양이 아니면 앱이 시작하자마자 멈추고, Release는 `https`가 아니면 멈춥니다(`shared/api/AppConfig.swift`). 값은 스킴과 호스트(와 포트)까지만 적고, 요청 경로는 코드에서 서버 문서대로 `/v1/...`을 적습니다.
* 확인: `xcodebuild -project Dearby.xcodeproj -scheme Dearby -configuration Debug -showBuildSettings | grep DEARBY_`
* Info.plist의 `NSAllowsLocalNetworking`은 로컬 개발 서버(`http`)를 위한 것이고 그 밖의 `http` 통신은 여전히 막힙니다. 이 키가 LAN IP의 `http`를 실제로 열어 주는지는 실기기에서 확인 전입니다. 이 키와 `Config/Info.plist`는 Release에도 들어갑니다(Debug만 따로 두려면 plist를 둘로 나눠야 해서 하나로 둡니다).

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
Config/             서버 주소(Debug·Release xcconfig)와 부분 Info.plist(URL 스킴·글꼴·로컬 네트워크). 앱 리소스가 아니다
Dearby.xcodeproj/   프로젝트. Dearby 폴더를 통째로 앱 타깃에 연결한다(폴더 동기화)
Dearby/
  app/              진입점(DearbyApp), 루트 탭(RootView·AppTab), 이동 상태(AppRouter), 딥 링크(DeepLink)
  views/            탭 루트 화면 네 개(home·discover·cards·profile). 지금은 빈 자리
  shared/
    api/            서버 주소(AppConfig)·API 클라이언트(APIClient)·오류(APIError, ProblemDetail)
    ui/             글자 계층(DearbyFont)·여백과 모서리(DearbyMetrics)·카드 면(DearbySurface)
    assets/fonts/   Pretendard 글꼴과 라이선스
  Assets.xcassets   색 역할(Any·Dark)·강조 색·앱 아이콘
```

* `Dearby/` 아래에 넣은 파일은 종류에 따라 바로 타깃에 들어갑니다(Swift는 컴파일, 나머지는 앱 리소스). 파일을 더해도 프로젝트 파일은 바뀌지 않고, 앱에 넣지 않을 문서·설정은 `Dearby/` 밖에 둡니다. 리소스는 폴더 구조와 상관없이 앱 번들 맨 위에 평평하게 복사되므로(`UIAppFonts`의 파일 이름이 그대로 맞습니다) 리소스 파일 이름도 겹치지 않게 합니다.
* 폴더는 웹과 같은 FSD 계층 이름으로 나눕니다. 계층 규칙은 [AGENTS.md](AGENTS.md)에 있습니다.

## 탭과 내비게이션

* 루트는 `TabView`(홈 · 발견 · 명함 · 내 프로필)이고 `tabBarMinimizeBehavior(.onScrollDown)`로 루트에서 아래로 스크롤하면 탭 막대가 줄어듭니다(시안 ①-s). 탭마다 자기 `NavigationStack`을 가집니다.
* 탭 막대는 탭 루트에서만 보입니다. 상세·안쪽 화면은 그 화면에서 `.toolbarVisibility(.hidden, for: .tabBar)`로 숨기고, 맞춤 대기열처럼 전체 화면 모달은 `fullScreenCover`로 띄웁니다.
* 전환 애니메이션은 모두 0.3초 안으로 합니다(사용자 지시 2026-11-10. 시스템 기본 전환은 그대로 둡니다).
* 탭 막대 라벨과 상태 표시줄은 시안대로 시스템 글꼴입니다. 내비게이션 제목도 지금은 시스템 글꼴로 두었습니다(시안이 따로 정하지 않았고 네이티브 쪽을 따른 선택).

## 색 역할

`Assets.xcassets`의 색 asset이 라이트(Any)와 다크(Dark)를 함께 가집니다. 다크는 시스템 설정을 따르고 앱 안 설정은 없습니다. 값은 시안 `main`의 "다크 모드" 설명(역할 표)에서 읽었습니다. 코드에서는 `Color(.screenBackground)`처럼 asset 이름으로 씁니다.

| asset | 라이트 | 다크 | 시안 역할 이름·쓰임 |
| --- | --- | --- | --- |
| `ScreenBackground` | `#FFFFFF` | `#0F1112` | Background, 화면 바탕 |
| `Surface` | `#F1F1F4` | `#1A1D1F` | Surface, 시트·입력·검색 면 |
| `Card` | `#FFFFFF` | `#202427` | Card, 카드 면(바탕보다 한 단계 밝게) |
| `TextPrimary` | `#111113` | `#F2F4F5` | Label, 글자 |
| `TextSecondary` | `#86868B` | `#9AA3A8` | SecondaryLabel, 보조 글자 |
| `Divider` | `#D8D8DC` | 흰색 8% | Separator, 구분선 |
| `AccentColor` | `#007F80` | `#2FB3B4` | 청록(글자·아이콘·테두리). 앱 tint |
| `TealFill` | `#007F80` | `#007F80` | 청록 채움 면(CTA·D-day 배지·선택 칩). 두 모드 같고 흰 글자 |
| `TealSoft` | `#E2F1F0` | 청록 16% | 민트 바탕(시간표 버튼·태그 칩) |
| `Amber` | `#9A5B00` | `#F0B44C` | 호박(선발 중 같은 상태) |
| `Danger` | `#D93025` | `#FF6B5F` | Red, 탈락·오류 |
| `LogoTile` | `#FFFFFF` | `#2A2E31` | 로고의 흰 상자(흰 배경 로고가 다크에서 떠 보이지 않게) |
| `CardShadow` | 검정 계열 8% | 투명 | 카드·컨트롤 그림자 |
| `CardBorder` | 검정 3% | 흰색 6% | 카드·컨트롤 0.5pt 테두리 |

* asset 이름을 시안 이름(`Background`·`Label`·`SecondaryLabel`·`Separator`·`Red`)과 다르게 한 까닭: Xcode가 만드는 `Color(.label)` 같은 심볼이 `UIColor.label`·`UIColor.red`와 겹쳐 컴파일러가 고르지 못하고, `background`는 SwiftUI의 `ShapeStyle.background`와 겹쳐 `.fill(.background)` 같은 곳에서 엉뚱하게 풀립니다. Android·웹과 대응할 때는 위 표의 시안 역할 이름 열을 기준으로 합니다.
* 그림자 대신 테두리: `dearbyCardSurface()`(`shared/ui/DearbySurface.swift`)가 `CardShadow`와 `CardBorder`를 함께 쓰고, 다크에서는 그림자 색이 투명이라 0.5pt 테두리만 남습니다. 모드를 코드에서 나누지 않습니다.
* 시안이 정하지 않은 값(토스트, 꺼진 스위치 같은 것)은 필요한 화면에서 시안 기준으로 더합니다.

## 글자 계층

`Font.dearby(_:)`로 시안의 열 가지 계층을 씁니다(`Text("활동명").font(.dearby(.headline))`). 새 크기를 만들지 않습니다. `relativeTo`로 Dynamic Type을 따라 커집니다.

| 스타일 | 크기/굵기 | 쓰임 |
| --- | --- | --- |
| `title` | 26/700 | 화면 제목 |
| `section` | 22/700 | 섹션 제목 |
| `headline` | 17/600 | 소제목·행 제목·고정 CTA |
| `innerTitle` | 15/600 | 행 안 제목 |
| `body` | 15/400 | 본문 |
| `caption` | 13/400 | 보조(메타 줄·날짜·안내) |
| `controlLabel` | 13/600 | 컨트롤 라벨(버튼·칩·링크) |
| `badge` | 12/700 | 배지 |
| `micro` | 11/400 | 마이크로(트랙 이름) |
| `microBold` | 11/700 | 마이크로(현재 단계·진행 일수·알림 수) |

* 글꼴은 [Pretendard](https://github.com/orioncactus/pretendard) 1.3.9 정적 세 굵기(Regular 400·SemiBold 600·Bold 700)입니다. 가변 글꼴 대신 정적 파일을 쓴 까닭은 SwiftUI `Font.custom`에서 굵기를 고르기 쉽고 설치 크기가 작기 때문입니다(옛 모노레포가 같은 파일로 측정: 정적 3굵기 설치 +4.7MB, 가변 +6.7MB).
* 출처: 옛 모노레포 `shared/assets/fonts/pretendard`의 복사본(npm `pretendard` 1.3.9에서 온 것, SHA-256은 그 폴더 README의 값과 같음). 라이선스 전문은 디자인 시스템 저장소 `static/fonts/pretendard/LICENSE.txt`(SIL OFL 1.1, 예약 글꼴 이름과 Adobe·Inter·M+ 저작권 줄 포함)를 `Dearby/shared/assets/fonts/pretendard/Pretendard-LICENSE.txt`로 그대로 복사했고 앱에도 함께 들어갑니다. 글꼴 파일은 바꾸지 않습니다(OFL은 예약 글꼴 이름 `Pretendard`를 바꾼 파일에 쓰지 못하게 합니다).
* 한국어 줄바꿈(시안은 iOS `hangulWordPriority`로 어절 단위): SwiftUI `Text`에는 `lineBreakStrategy` API가 없어 뼈대에는 아무것도 넣지 않았습니다. macOS SwiftUI에서는 기본으로 어절 단위로 끊기는 것을 확인했지만 iOS는 확인 전입니다. 긴 글이 많은 첫 화면(홈 · 활동 상세)을 실기기로 볼 때 음절 단위로 끊기면 그 문단만 UIKit 래퍼 등으로 해결합니다.

## 딥 링크

`dearby` URL 스킴을 Info.plist에 등록하고, `DearbyApp`의 `onOpenURL`이 `AppRouter.open(_:)`으로 넘깁니다.

| 주소 | 동작 |
| --- | --- |
| `dearby://home` · `discover` · `cards` · `profile` | 그 탭으로 이동 |
| 그 밖의 `dearby://…`(`cards/{id}`, `activities/{id}/timetable?tab=mine`, 서버가 로그인·소셜 링크 콜백으로 쓰는 `auth/apple`·`social-links/github` 등) | `AppRouter.pendingLink`에 `.unrecognized(url)`로 보관. 그 경로를 처리하는 화면이 읽고 `nil`로 비운다 |

* 새 경로를 받을 때는 `DeepLink`에 case를 더하고 `init?(url:)`이 나눕니다. 유니버설 링크(`https://` 웹 주소로 앱 열기)는 공유 링크 형식이 정해지면 따로 합니다.

## API 클라이언트

`shared/api`의 `APIClient`가 `URLSession`으로 JSON(camelCase)을 주고받습니다. 경로는 서버 문서와 같게 `/v1/...`을 그대로 적습니다.

```swift
let client = APIClient()
let me: MeResponse = try await client.send(APIRequest(method: .get, path: "/v1/users/me", accessToken: token))
```

* 오류는 `APIError`입니다. `http(status:problem:)`은 서버 ProblemDetail(`status`·`detail`·`code`)을 담고, 앱은 상태 코드와 `code`로 나눕니다. 네트워크 오류는 `transport`, 본문이 기대와 다르면 `decoding`입니다. 작업이 취소되면 `CancellationError`입니다.
* 시각은 ISO 8601로 읽고 보냅니다. `2026-11-10T09:07:24.584065+09:00` · `…25.1033+09:00` · `…28Z`(서버 문서 예시의 세 모양)가 모두 읽히는 것을 확인했습니다. 연 · 월(`2025-03`)이나 날짜만(`yyyy-MM-dd`) 있는 칸은 `Date`로 받을 수 없으니 그 모델은 `String`이나 별도 타입으로 둡니다.
* 토큰 보관, 401일 때 refresh 한 번, 동시 요청의 refresh 합치기는 로그인(#10)이 이 위에 얹습니다([서버 auth.md](https://github.com/fixabley/dearby-server/blob/main/docs/api/auth.md) "앱 동작"). 로그인·refresh·nonce 요청에는 `accessToken`을 주지 않습니다.
* 로그인이 필요한 호출은 #10이 만드는 세션 객체를 거치게 하고, 화면(뷰)에서 `APIClient`를 직접 부르지 않습니다(401 refresh를 한 곳에서 하려고).
* `shared/api`의 모델과 클라이언트는 모두 `nonisolated`입니다(중첩 타입도). 이 프로젝트는 기본 격리가 MainActor라 서버 모델이 MainActor에 묶이지 않게 `nonisolated struct … Sendable`로 적습니다.
