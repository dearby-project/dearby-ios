# dearby-ios

Dearby iOS 앱입니다. SwiftUI로 만들고 Swift 6 언어 모드(엄격한 동시성 검사)로 컴파일합니다. 지금은 앱 뼈대(탭 다섯 개의 빈 자리, 색 역할, 글자 계층, API 클라이언트, 딥 링크 받는 자리)와 로그인 · 처음 프로필 만들기 · 내 프로필 탭 · 프로필 수정 · 프로젝트 · 설정 · 다른 사람 프로필(교환 전) · 홈 탭(모집 목록)과 활동 상세 · 프로그램 화면 · 조직 화면 · QR 탭(내 QR · 찍기 · 내 명함 관리) · 연락처 탭(받은 명함)· 발견 탭(검색 · 분야로 찾기 · 곧 모집해요 · 조직)이 있습니다.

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
| `xcrun swift-format lint --strict --recursive --parallel Dearby DearbyWidgets` | 줄 맞춤·린트 검사. 하나라도 걸리면 실패 |
| `xcrun swift-format format --in-place --recursive --parallel Dearby DearbyWidgets` | 고칠 수 있는 것을 고친다 |
| `xcodebuild -project Dearby.xcodeproj -scheme Dearby -destination 'generic/platform=iOS Simulator' -derivedDataPath build CODE_SIGNING_ALLOWED=NO build` | 기기·서명 없이 컴파일만 확인(위젯 확장도 함께 빌드된다) |
| `xcodebuild -list -project Dearby.xcodeproj` | 타깃·스킴 목록 |

* swift-format은 Xcode에 든 것(6.4.x)을 씁니다. 규칙은 기본값이고 `.swift-format`에는 줄 길이(100)만 적었습니다. 줄 길이를 바꿀 때는 이 파일 한 곳만 고칩니다.
* 들여쓰기는 swift-format 기본값인 2칸이고, Xcode도 `.editorconfig`를 읽어 같게 맞춥니다(Xcode 자체 기본값은 4칸).
* 커밋할 때 `.githooks/pre-commit`이 위의 린트를 돌리고, 걸리면 커밋을 막습니다. 클론한 뒤 처음 한 번 `git config core.hooksPath .githooks`로 켭니다(모든 worktree에 함께 적용). Xcode 빌드 스크립트는 샌드박스라 git 설정을 바꾸지 못해 손으로 켭니다.
* CI(`.github/workflows/ci.yml`)는 PR과 main 푸시에서 이 레포 전용 자체 호스트 러너로 위의 린트와 빌드를 돌립니다.
* 테스트 타깃은 없습니다. 자동 테스트는 사용자와 합의한 뒤에 만듭니다.

## 설정 값

빌드 설정은 `Dearby.xcodeproj`에 있습니다. Info.plist는 빌드 설정으로 만들고(`GENERATE_INFOPLIST_FILE`) 배열이라 빌드 설정으로 못 적는 항목(URL 스킴 · 글꼴 · 서버 주소 치환 · 로컬 네트워크 · 앱 아이콘 바로가기 · 지도 앱 스킴 조회)과 카메라 권한 문구만 `Config/Info.plist`를 합칩니다(`INFOPLIST_FILE`).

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
| 유니버설 링크 | `Config/Dearby.entitlements`의 `applinks:dearby.wid.io.kr` | [딥 링크](#딥-링크) |
| 카메라 권한 문구 | `NSCameraUsageDescription`(`Config/Info.plist`): `상대의 QR을 찍어 명함을 교환할 때 카메라를 써요.` | [QR 탭](#qr-탭과-연락처-탭)의 찍기 |
| 앱 아이콘 바로가기 | `UIApplicationShortcutItems`(`Config/Info.plist`): `QR 교환` | [QR 탭](#qr-탭과-연락처-탭) |
| 지도 앱 스킴 조회 | `LSApplicationQueriesSchemes`(`Config/Info.plist`): `kakaomap` · `nmap` · `comgooglemaps`(깔린 지도 앱만 `지도 앱에서 열기`에 올리려고 `canOpenURL`로 묻는다) | 활동 상세 장소 · 시간표 항목 상세의 지도 |
| Sign in with Apple | `Config/Dearby.entitlements`(`CODE_SIGN_ENTITLEMENTS`) | [로그인](#로그인) |
| 푸시 | `Config/Dearby.entitlements`의 `aps-environment`, `FirebaseAppDelegateProxyEnabled` NO(`Config/Info.plist`) | [알림과 푸시](#알림과-푸시) |
| 로그인 client id | `DEARBY_GOOGLE_CLIENT_PREFIX` · `DEARBY_DISCORD_CLIENT_ID`(xcconfig) | [로그인](#로그인) |
| App Store 앱 id | `DEARBY_APP_STORE_ID`(xcconfig, 지금 비어 있음) | [설정 화면](#설정-화면) |
| 라이브 액티비티 | `INFOPLIST_KEY_NSSupportsLiveActivities` = YES(빌드 설정) | [라이브 액티비티](#라이브-액티비티) |
| 위젯 확장 | 타깃 `DearbyWidgets`, 번들 id `io.wid.dearby.widgets`, Info.plist `Config/DearbyWidgets-Info.plist`(확장 지점 · 글꼴), 앱에 넣어 배포(Embed Foundation Extensions) | [라이브 액티비티](#라이브-액티비티) |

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

SDK·서명에 쓰는 파일은 `secrets/`(커밋하지 않음)에 둡니다. 옛 배포 폴더에서 옮겨 왔고 앱이 파일을 직접 읽지 않습니다. 필요한 값만 아래 자리로 옮깁니다. 값은 README·커밋에 적지 않습니다.

| 파일 | 쓰는 곳 | 붙일 때 |
| --- | --- | --- |
| `GoogleService-Info.plist` | Firebase(푸시) | `Dearby/GoogleService-Info.plist`로 복사하면 앱 리소스로 들어갑니다(그 자리는 `.gitignore`에 있음). 없으면 푸시를 쓰지 않고 앱은 그대로 돕니다(CI 빌드). [알림과 푸시](#알림과-푸시) |
| `google-signin.plist` | Google OAuth iOS 클라이언트(`CLIENT_ID` · `REVERSED_CLIENT_ID`) | `CLIENT_ID`에서 `.apps.googleusercontent.com`을 뗀 앞부분(`<번호>-<값>`)을 `DEARBY_GOOGLE_CLIENT_PREFIX`에 넣는다(`REVERSED_CLIENT_ID`는 `com.googleusercontent.apps.` 뒤에 같은 값이라 따로 넣지 않는다). `GIDClientID` 키는 쓰지 않고 코드가 `GIDConfiguration(clientID:)`로 넣는다([로그인](#로그인)) |
| `mobile.env` | `GOOGLE_IOS_CLIENT_ID` · `GOOGLE_IOS_URL_SCHEME` · `GOOGLE_SERVER_CLIENT_ID`(서버가 검증하는 웹 클라이언트) | 앞의 둘은 위 `CLIENT_ID` · `REVERSED_CLIENT_ID`와 같은 값(앞부분만 쓴다). `GOOGLE_SERVER_CLIENT_ID`는 앱이 쓰지 않는다 |

* Apple 로그인 키와 APNs 키(`.p8`)는 서버가 씁니다. 자동 서명이라 프로비저닝 프로필은 두지 않습니다.

## 구조

```
Config/             서버 주소 · 로그인 · GitHub client id(Debug·Release xcconfig), 부분 Info.plist(URL 스킴·글꼴·설정 값 치환·로컬 네트워크), entitlements(Sign in with Apple). 앱 리소스가 아니다
Vendor/DearbyCore/  공용 코어(dearby-core)의 SwiftPM 꾸러미: xcframework와 생성된 Swift. 손으로 고치지 않는다([공용 코어](#공용-코어))
Dearby.xcodeproj/   프로젝트. Dearby 폴더를 통째로 앱 타깃에, DearbyWidgets 폴더를 위젯 확장 타깃에 연결한다(폴더 동기화)
DearbyWidgets/      위젯 확장(io.wid.dearby.widgets): 라이브 액티비티의 잠금 화면 · 다이나믹 아일랜드(TodayLiveActivityWidget), 글자 계층 · 첫 글자 원 · 시점 배지(WidgetStyle), 쓰는 색 asset의 복사본
Dearby/
  app/              진입점(DearbyApp), 루트 탭(RootView·AppTab), 이동 상태(AppRouter), 딥 링크(DeepLink), 앱 아이콘 바로가기(QuickAction: 장면 대리자와 눌린 바로가기를 맡아 두는 곳)
  views/            탭 루트 화면 다섯 개(home·discover·qr·contacts·profile). discover에 발견 탭(DiscoverView · 이름 검색 DiscoverSearchModel), home에 지원할 수 있는 활동의 전체 목록(OpenActivitiesView), qr에 QR 탭(QRView: 내 QR · 찍기), contacts에 연락처 탭(ContactsView: 받은 명함 목록), cards에 명함 화면으로 가는 길(CardsRoute · `dearbyCardDestinations`, QR · 연락처 · 내 프로필 탭이 함께 쓴다)·받은 명함 상세(ReceivedCardDetailView)·내 명함 관리(MyCardsView), home에 홈(HomeView), activity에 활동 상세(ActivityDetailView · 머리 ActivityHeadView · 묶음 ActivityDetailSections), program에 프로그램 화면(ProgramDetailView · 머리 ProgramHeadView)과 상세 도착지 셋을 한 번에 다는 `dearbyDetailDestinations`(DetailDestinations), organization에 조직 화면(OrganizationDetailView · 머리 OrganizationHeadView · 프로그램 행과 하위 조직 행 OrganizationRows), profile에 내 프로필(MyProfileView)과 다른 사람 프로필(PublicProfileView·PublicProfileSheet)이 있다. profile-edit에 프로필 수정(ProfileEditView · 항목 묶음 ProfileEntrySections), profile-job에 직업 화면(ProfileJobView), settings에 설정 화면들(알림 설정 NotificationSettingsView 포함), notifications에 알림 목록(NotificationsView)
  widgets/
    activity-list/  활동 목록 행(ActivityRow, 모집 줄을 쓰는 모양과 지난 활동 모양)과 불러오는 중 자리 표시 행(ActivityRowPlaceholder). 홈 · 프로그램 화면이 행을, 조직 화면이 자리 표시 행을 쓴다
    profile-header/ 프로필 머리(ProfileHeaderSection: 이름 · 소개 · 로고 줄)와 이메일 · 전화 묶음(ProfileContactSection). 내 프로필과 다른 사람 프로필이 함께 쓴다
    schedule-change/ 바뀐 일정 · 취소된 회차 · 쉬는 날 한 줄(ScheduleChangeLine). 일정 카드 · 활동 시간표 · 내 시간표 · 홈의 오늘이 함께 쓴다
    projects/       프로젝트 묶음(ProjectListSection · 줄 ProjectRow)과 읽기 전용 상세(ProjectDetailView)
  features/
    recruitment-alert/ "열리면 알림" 걸기 · 풀기와 단추(RecruitmentAlertButton)
    push/           푸시 권한 · FCM 토큰 등록과 지우기 · 눌린 시스템 알림(PushCenter)
    card-exchange/  내 QR의 코드 흐름(MyQRModel)과 패널(MyQRPanel)·찍기(ScanPanel · ScanModel)·카메라(QRCamera: 세션 하나와 직렬 큐, 미리보기 QRScannerView)·건넬 명함 고르기(CardPickerSheet · 줄 CardSummaryRow)·만난 곳 고르기(MetActivityPickerSheet)·QR 교환을 여는 환경 값(QRExchangeAction)
    edit-card/      명함 만들기 · 고치기 · 지우기(CardEditView · CardEditModel)
    received-card/  받은 명함 하나의 상태와 메모 · 만난 활동 고치기 · 빼기(ReceivedCardDetailModel)·메모 시트(ReceivedCardMemoSheet)
    auth/           로그인 시트(LoginSheet)·제공자 버튼·Google(SDK) · 디스코드(WebSignIn) 흐름·client id(SignInProviderConfig)
    create-profile/ 처음 프로필 만들기 시트(CreateProfileSheet)
    change-handle/  핸들 바꾸기 시트(ChangeHandleSheet)
    edit-job/       직업 화면의 저장 모델(ProfileJobModel)·현직업 시트(CurrentJobSheet)·조직 고르기(OrganizationPickerView)·직무 · 희망 직무 고르기(ClassificationPickerView)·직급 고르기(RankPickerView)·희망 직무 시트(DesiredJobsSheet)
    edit-profile/   프로필 수정의 항목 시트: 연락처 · SNS(ProfileEntrySheet) · 링크(ProfileLinkSheet) · 연결된 GitHub · 디스코드(ConnectedEntrySheet)
    edit-project/   프로젝트 시트(ProjectSheet)·링크로 앱 추가(AppAddSheet)·GitHub 저장소 추가(RepositoryAddSheet)·GitHub 인가 요청(GitHubAuthorization)
    inquiry/        지원팀 문의 시트(InquirySheet)
    affiliation/    소속 추가 단계(AffiliationAddModel)·Firebase 이메일 링크 REST(EmailLink)
    calendar-file/  활동의 일정을 캘린더 파일(ics)로 받아 임시 파일로 두기(CalendarFile)
    calendar-overlap/ 기기 캘린더 읽기 권한을 묻고 활동 일정과 비교하기(CalendarOverlapChecker)
    live-activity/  오늘 카드로 라이브 액티비티를 띄우기 · 고치기 · 끝내기(TodayLiveActivityController)
    theme-mode/     화면 모드 값(ThemeMode)
  entities/
    notification/   알림 모델 · 누르면 열 곳(NotificationModels)·안 읽은 수와 목록(NotificationsStore, 앱에 하나)
    discover/       발견 목록의 줄 · 분야 · 조직 모델(DiscoverModels)·발견 목록 상태와 분야 · 조직 묶음(DiscoverFeedStore · DiscoverBrowseStore)
    card/           내 명함 목록 상태(CardsStore)·명함 모델과 요청 본문(CardModels)·명함에 담을 수 있는 항목 만들기(CardItemCatalog)·받은 명함 모델(ReceivedCardModels)과 목록 상태(ReceivedCardsStore, 앱에 하나)·미리보기용 가짜 데이터(ReceivedCardSamples)·QR 교환 모델 · QR 주소 · 실패 문구(CardExchangeModels)
    classification/ 직무 · 직급 분류 나무 모델(ClassificationModels)·나무 불러오기(ClassificationTreeStore)·이름 · 별칭 검색(ClassificationSearch)·조직에서 쓸 직급(OrganizationRankStore)
    activity/       공개 활동 목록 상태(ActivityFeedStore: 홈은 모집 상태별, 프로그램 화면은 `programId`로 100개씩)·상세 상태(ActivityDetailStore)·응답 모델(ActivityModels)·행 · 머리 글과 날짜 묶기 · 남은 시간(ActivityLabels)·상세로 가는 값(ActivityDestination)·머리 값(ActivityHead)
    organization/   조직 응답 모델(OrganizationModels: 조직 · 요약 · 쪽)·조직 이름 검색(OrganizationSearch)·조직 화면으로 가는 값(OrganizationDestination)·하위 조직 상태(OrganizationChildrenStore)·썸네일(OrganizationThumbnail). 프로그램이 조직을 참조하고 조직은 프로그램을 모른다
    program/        프로그램 응답 모델(ProgramModels)·종류 글과 아이콘(ProgramKind · 라벨 ProgramKindLabel)·썸네일(ProgramThumbnail)·커버(ProgramCover)·화면으로 가는 값(ProgramDestination)·개수 줄 · 최근 활동(ProgramLabels)·조직의 프로그램 목록 상태(OrganizationProgramsStore)
    session/        세션(SessionStore)·토큰 없이 한 건 읽기(PublicDetailStore: 프로그램 · 조직 조회)·토큰(SessionTokens)·키체인(SessionKeychain)·제공자 증표(SignInCredential)
    profile/        내 프로필 상태(MyProfileStore)·다른 사람 프로필(PublicProfileStore)·모델(ProfileModels)·아이콘 줄과 주소 만들기(ProfileLinks)·핸들 규칙(HandleRule)·수정 본문과 입력 정리(ProfileEdit)·직업 모델(ProfileJobs)과 표시 글(ProfileJobText)·현직업 저장 본문(ProfileJobEditing)·수정 종류(ProfileEntryKind)·서비스 로고(ProfileServiceLogo)
    project/        내 프로젝트 목록 상태(ProjectsStore)·모델(ProjectModels)·폼 값과 요청 본문(ProjectEdit)·조회(ProjectLookups)·GitHub 저장소 목록(GitHubRepositoryCatalog)·기여 수 세기(ContributionCounter)·실패 문구(ProjectFailure)·글(ProjectLabels)·줄 내용(ProjectRowLabels)·관련 앱 아이콘(RelatedAppIcon)
  shared/
    api/            서버 주소(AppConfig)·API 클라이언트(APIClient)·오류(APIError, ProblemDetail)·불러오기 실패 문구(LoadFailure)
    live-activity/  앱과 위젯 확장이 함께 컴파일하는 라이브 액티비티 값과 시점 계산(TodayActivityAttributes)
    lib/            바깥으로 여는 웹 주소 검사(WebURL, 링크 줄의 호스트 `displayHost` 포함)·유니코드 문자 수로 자르기(StringClamp)·OAuth 인가 요청(OAuthAuthorization)과 인증 브라우저로 코드 받기(WebAuthorize)·상세의 공유 웹 주소와 문구(DetailShareTarget)·연 · 월(YearMonth)·서울 달력의 날짜와 시각(CalendarDay · ClockTime)·화면 밝기 올렸다 되돌리기(ScreenBrightness)
    ui/             목록 묶음(DearbyGroup: 선 묶음 · 줄 · 라디오 DearbyRadio)·글자 계층과 줄 간격(DearbyFont)·여백과 모서리(DearbyMetrics)·카드 면(DearbySurface)·채움 버튼 모양(DearbyButton)·배지(DearbyBadge)·목록 틀과 고정 CTA(DearbyList)·루트 시트 여는 환경 값(PresentAction)·줄바꿈하는 가로 배치(WrappingHStack)·토스트(DearbyToast)·이름 첫 글자 원(DearbyAvatar)·입력 시트 틀(EntrySheetFrame)·연 · 월 휠(YearMonthWheel)·`#RRGGBB` 색(HexColor)·메타 줄(DearbyMetaLine)·로고 또는 첫 글자 썸네일(DearbyLogoTile)·개수 줄(DearbyCountLine)·태그 칩(DearbyTagChips)·바깥 링크 줄(DearbyLinkRow)·목록 큰 제목 · 날짜 소제목 · 실패 줄 · 이어 받기 줄(DearbyListRows)·QR 그림(DearbyQRCode)·상세 툴바의 공유하기(DetailShareLink)
    assets/fonts/   Pretendard 글꼴과 라이선스
  Assets.xcassets   색 역할(Any·Dark)·강조 색·앱 아이콘·로그인 버튼 로고(GoogleG·DiscordSymbol)·서비스 로고(Logo…)
```

* `Dearby/` 아래에 넣은 파일은 종류에 따라 바로 타깃에 들어갑니다(Swift는 컴파일, 나머지는 앱 리소스). 파일을 더해도 프로젝트 파일은 바뀌지 않고, 앱에 넣지 않을 문서·설정은 `Dearby/` 밖에 둡니다. 리소스는 폴더 구조와 상관없이 앱 번들 맨 위에 평평하게 복사되므로(`UIAppFonts`의 파일 이름이 그대로 맞습니다) 리소스 파일 이름도 겹치지 않게 합니다.
* 폴더는 웹과 같은 FSD 계층 이름으로 나눕니다. 계층 규칙은 [AGENTS.md](AGENTS.md)에 있습니다.

## 공용 코어

웹 · iOS · Android가 같은 글자와 규칙을 쓰도록 Rust로 쓴 공용 코어([dearby-core](https://github.com/fixabley/dearby-core), 쓰는 법은 그 저장소 `docs/clients.md`)를 붙였습니다. 묶음은 `Vendor/DearbyCore/`(로컬 SwiftPM 꾸러미: `DearbyCoreFFI.xcframework` + 생성된 Swift)에 커밋해 두고 프로젝트가 로컬 꾸러미로 연결합니다. 이 저장소에는 Rust가 필요 없습니다.

* 올릴 때: 코어 저장소(main)에서 `scripts/vendor.sh ios ../dearby-ios`를 돌리고 `Vendor/DearbyCore`의 변경을 커밋합니다. 어느 코어 커밋인지는 `Vendor/DearbyCore/CORE_VERSION`에 있습니다. 그 폴더의 파일은 손으로 고치지 않습니다.
* 생성된 코드는 `Dearby/`에 넣지 않습니다(앱 타깃의 기본 격리가 MainActor라 통째로 MainActor에 묶인다). `Vendor/`는 `Dearby/` 밖이라 swift-format 린트가 보지 않습니다.
* 코어를 쓰는 파일마다 `import DearbyCore`가 필요합니다(`MemberImportVisibility`). 앱에 같은 이름의 타입(`ClockTime` · `RecruitmentStatus`)이 있어 코어 것은 `DearbyCore.ClockTime`처럼 씁니다. 바꾸는 다리는 `entities/activity/ActivityCore.swift`와 `CalendarDay.core`입니다.
* 시뮬레이터용 라이브러리는 arm64뿐이라 `Config/*.xcconfig`가 시뮬레이터 빌드에서 x86_64를 뺍니다(`EXCLUDED_ARCHS[sdk=iphonesimulator*]`). 빼지 않으면 CI의 `generic/platform=iOS Simulator` 빌드가 링크에서 실패합니다. Intel Mac의 시뮬레이터로는 빌드할 수 없습니다.
* 크기: Release 시뮬레이터 빌드 기준 앱 묶음 21.6MB → 22.2MB(+0.64MB), 저장소에는 `Vendor/DearbyCore` 5.2MB가 더해졌습니다.

| 코어가 정하는 것 | 코어 함수 | 쓰는 곳 |
| --- | --- | --- |
| 발견 · 검색 결과의 일정 줄(`모집 마감` · `D-8`, `모집 시작` · `12월 1일 (화)` · `D-15`) | `discoverLine` | `ActivityLabels.rowDiscoverLine` → `ActivityRow`의 `.countdown` |
| 홈 · 전체 목록 · 프로그램 화면의 일정 줄(`모집` · `17:00 마감`), 지난 활동 줄(`활동 종료` · `모집 마감`) | `feedLine` | `ActivityLabels.rowFeedLine` → `ActivityRow`의 `.recruiting` |
| 날짜 소제목(`11월 19일 목요일`) · 날짜 글자(`12월 1일 (화)`) | `dayHeading` · `dateText` | `CalendarDay.text(_:today:)` |
| 남은 시간 글자(`D-6` · `4시간 19분 후` · `0분 후`) | `discoverLine`의 `remaining` · `countdownText` | 활동 상세 머리 캡슐(`ActivityLabels.headCountdown`), 내 활동 행의 다음 일정(`MyActivityLabels.nextLine`) |
| QR 주소 만들기 · 읽기 | `exchangeUrl` · `exchangeCodeFromUrl` | `CardExchangeLink` |
| 핸들 형식 검사와 안내 | `isHandleFormat` · `handleHint` | `HandleRule` |

화면은 코어가 준 `label` · `value` · `remaining` · `spoken`(VoiceOver)을 받은 그대로 놓고 글자를 다시 만들지 않습니다. 남은 시간은 `ActivityRow`가 1분마다 다시 계산합니다. 맞춤 대기열 카드의 `마감 D-12`도 활동 머리 캡슐과 같은 `headCountdown`(코어 `discoverLine`)이 정합니다.

## 탭과 내비게이션

* 루트는 `TabView`(홈 · 발견 · QR · 연락처 · 내 프로필, 계약 02 "QR 교환" 2026-11-17)이고 `tabBarMinimizeBehavior(.onScrollDown)`로 루트에서 아래로 스크롤하면 탭 막대가 줄어듭니다(시안 ①-s). 탭마다 자기 `NavigationStack`을 가집니다.
* 탭 막대는 시스템 것(Liquid Glass)이고 탭 루트에서만 보입니다. 상세·안쪽 화면은 그 화면에서 `.toolbarVisibility(.hidden, for: .tabBar)`로 숨기고, 맞춤 대기열처럼 전체 화면 모달은 `fullScreenCover`로 띄웁니다.
* 전환 애니메이션은 모두 0.3초 안으로 합니다(사용자 지시 2026-11-10. 시스템 기본 전환은 그대로 둡니다).
* 글꼴은 Pretendard입니다(사용자 지시 2026-11-16). 루트(`RootView`)에 기본 글꼴 `bodyLarge`를 걸어 글꼴을 따로 주지 않은 글(툴바 버튼, 목록 줄, 시트 안)도 Pretendard로 그리고, SwiftUI 글꼴이 닿지 않는 분할 전환과 탭 막대 라벨은 `DearbySystemFonts`가 UIKit appearance로 바꿉니다(크기는 시스템 값 그대로). `List`의 `Section("제목")`은 시스템 글꼴이라 새 화면은 `DearbyListCaption`을 머리글로 씁니다. 시스템 알림창 · 확인 대화상자 · 길게 눌러 나오는 메뉴 · 상태 표시줄 · 앱 아이콘 배지 · Apple 로그인 버튼은 시스템이 그려 바꿀 수 없습니다.
  * 글꼴 점검(2026-11-17, 글꼴을 눈에 띄는 다른 글꼴로 바꿔 모든 화면을 캡처하고 안 바뀐 글자를 찾음): 툴바의 글자 버튼(`취소` · `완료` · `나중에` · `내 명함`)은 `.font`를 받지 않고 시스템 글꼴로 그려져 `DearbyToolbarLabel`(글자 둘레에 여백이 있는 뷰)로 그립니다. `ContentUnavailableView`(비었을 때 · 실패 안내)는 환경 글꼴을 받지 않아 앱 모듈 안의 같은 이름 · 같은 사용법의 `shared/ui/DearbyContentUnavailable.swift`가 대신합니다(모듈 안의 타입이 SwiftUI의 것보다 먼저 잡힘). 가운데 제목(`navigationTitle`)과 검색 막대는 `DearbySystemFonts`가 UIKit 모양(`UINavigationBar` · `UISearchTextField`)으로 바꿉니다. 분할 전환(`Picker(.segmented)`)과 탭 막대 라벨은 이미 바뀌어 있었습니다. 위젯 · 라이브 액티비티는 `WidgetStyle`이 Pretendard로 그립니다. 글꼴 파일은 400 · 600 · 700 세 굵기만 넣었습니다(500 없음).

## 홈

> 2026-11-16: `지원할 수 있는 활동`은 발견 목록(`GET /v1/discover/activities?recruitmentStatus=OPEN&size=5`)의 다섯 줄과 `모두 보기`로 바뀌었고 `모집 예정인 활동` 묶음은 발견 탭으로 옮겼습니다([발견 탭](#발견-탭)). 아래 설명 가운데 두 공개 목록을 `GET /v1/activities`로 받아 쪽을 이어 받는다는 부분은 프로그램 화면에만 남아 있습니다.

시안 ① ② ①-s ①-K. 서버 [활동 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/activity.md)의 공개 목록(`GET /v1/activities`)과 한 건 조회를 로그인 없이(`sendPublic`) 씁니다.

| 묶음 | 요청 | 날짜 소제목 |
| --- | --- | --- |
| 지원할 수 있는 활동 | `recruitmentStatus=OPEN&page=&size=20`(서버가 마감순) | 마감 날짜 |
| 모집 예정인 활동 | `recruitmentStatus=UPCOMING`(서버가 시작순) | 시작 날짜 |

* 큰 제목 아래 섹션 제목에는 시안대로 `마감이 가까운 순` · `시작이 가까운 순` 보조 줄이 붙습니다.
* 두 요청은 병렬이고(`ActivityFeedStore` 둘을 `HomeView`가 들고 조합) 날짜 소제목은 서울 날짜입니다(`CalendarDay`: 기기 시간대와 상관없음). 서버 순서를 지키며 같은 날짜를 한 묶음으로 모읍니다(쪽 사이에서 활동이 옮겨 같은 날짜가 떨어져 와도 한 묶음). 연도는 올해가 아닐 때만 붙입니다.
* 쪽 이어 받기: 목록의 마지막 행이 나타나면 다음 쪽을 받습니다. 끝은 `totalCount`가 아니라 받은 쪽이 20개 미만인지로 정합니다(id로 중복을 거르면 개수가 어긋나서). 받은 쪽이 전부 이미 있는 활동이면 새 행이 없어 끝 행이 다시 나타나지 않으니 바로 다음 쪽(한 번에 최대 3쪽)을 이어 받습니다. 이어 받기가 실패하면 자동으로 다시 하지 않고 줄의 `다시 시도`를 누르면 합니다. 새로 고침이 시작되면 세대 번호를 올려 늦게 온 이어 받기 답을 버리고, 새로 고침 중에는 이어 받기를 시작하지 않습니다. 요청은 기다리는 화면과 따로 띄운 `Task`라서 탭을 옮기거나 당기던 손을 놓아도 끝까지 가며, 화면이 다시 나타나도 5분이 안 됐으면 다시 받지 않습니다(상세에서 돌아올 때 순서가 바뀌지 않게).
* 두 목록에 같은 활동이 있으면(시작 분이 지나는 사이) 모집 예정에서 뺍니다(줌 전환 원본 id가 겹치지 않게).
* 상태: 불러오는 중은 민트 막대 자리 표시 행(`ActivityRowPlaceholder`), 한쪽이 비면 그 묶음을 그리지 않고(안내할 동작이 없다), 둘 다 비면 `지금 모집하는 활동이 없어요` 하나, 한쪽만 실패하면 그 묶음 자리에 `다시 시도`, 둘 다 실패하면 전체 오류. 보이는 목록이 있는데 새로 고침이 실패하면 토스트로 알립니다.
* 행(`ActivityRow`): 왼쪽 열은 종류 라벨 → 64 썸네일이고 **썸네일의 세로 가운데를 글 열의 세로 가운데에 맞춥니다**(사용자 지시 2026-11-17. 정렬 기준 `VerticalAlignment.dearbyRowThumbnail`, 종류 라벨은 썸네일 위에 붙어 갑니다. 자리 표시 행 · 조직 화면의 프로그램 행도 같습니다). 글 열은 `조직 · 프로그램` → 활동 이름 → 모집 줄 → 장소 줄 → 구분 줄. 모집 줄은 날짜가 소제목에 있어 시각만 씁니다: `모집 17:00 마감`, 모집 예정은 `모집 10:00 시작`. 서버는 모르는 시각을 채우지 않지만 화면은 시각 없는 마감을 23:59로, 시각 없는 시작을 00:00으로 채워 보입니다(시안 ③ 표시 규칙, 웹과 같음). 장소 줄은 `place.short`(없으면 이름, 주소)이고, 장소를 덮어쓰는 구분 항목이 있으면 `캠퍼스별로 달라요`(묶음이 여럿이면 `캠퍼스·트랙별로 달라요`)입니다. 구분 줄은 묶음마다 하나(`이름 서울 · 광주`)입니다. 썸네일은 프로그램 로고 → 조직의 보여 줄 로고 → 브랜드 색(프로그램 → 조직 → 청록) 바탕에 조직 첫 글자 순입니다.
* 내 활동 행(`MyActivityRow`, 시안 ①): 서버 `GET /v1/my-activities`의 응답 하나(`MyActivity`)로 그립니다. 왼쪽 열 끝에 상태 글리프 줄(원 글리프 + 이름: 찜 빈 원 회색 · 선발 중 반 찬 원 호박색 · 대기 중 고리와 점 청록 · 참여 중 꽉 찬 원 청록 · 끝남 꽉 찬 원 회색)을 둡니다. 선발 중의 이름은 앞서 승인 대기(앱 참여 신청이 `PENDING`), 모집 마감 전이면 `지원`, 아니면 `currentStageId` 일정의 제목, 없으면 `선발 중`입니다. 글 열은 다음 일정 줄(`next`: 굵은 라벨 `모집 시작` · `마감` · 일정 제목 · `활동 시작` · `종료` + 청록 값)과 장소 줄입니다. 값은 24시간이 넘게 남으면 서울 달력의 일수 차 `D-5`, 이하면 `4시간 19분 후`(1시간 미만 `35분 후`), 이미 시작한 일정은 `진행 중`입니다. 시각이 없는 마감 · 끝은 23:59, 시작 · 일정은 00:00으로 봅니다. 장소 줄은 서버 "표시 규칙"의 남은 묶음(장소를 덮어쓰는 묶음 가운데 아직 고르지 않았고 뒤 묶음에서 이미 덮어쓰지 않은 것)이 있으면 `캠퍼스별로 달라요`, 없으면 고른 구분으로 해석한 `resolved.place`입니다. 구분 줄은 아직 고르지 않은 묶음만 남깁니다. 맨 아래에 진행 트랙(`MyActivityTrack`, 시안 `trk`)이 있습니다: 칸 = 첫 칸(`지원`, 이벤트 프로그램은 `등록`) + 해석된 일정의 선발 일정 + 활동 일정(서버 순서)이고, 지난 칸은 청록 채움, 지금 칸은 청록 테두리, 남은 칸은 민트입니다. 선발 중은 모집 마감 전이면 첫 칸이 지금, 아니면 `currentStageId` 칸이 지금이고, 대기 중은 선발 칸까지 지났으며, 참여 중은 시작한 마지막 활동 칸이 지금입니다. 4칸까지 보이고(지금 칸을 끝으로 하는 창) 뒤에 남은 칸 수를 `+N`으로 씁니다. 찜 · 끝남 · 앱 참여 신청에는 없습니다. 모르는 열거 값은 `unknown`으로 받아 목록이 깨지지 않고, 모르는 `status`는 글리프 줄을 그리지 않습니다.
* 행을 누르면 `NavigationLink(value: ActivityDestination(…, zooms: true))`로 상세에 가고 `matchedTransitionSource` + `.navigationTransition(.zoom)`(배포 대상 iOS 26)을 씁니다. 동작 줄이기는 시스템이 처리합니다. 줌 출발점이 있는 홈 행만 `zooms`를 켜고, 프로그램 · 조직 화면에서 여는 활동은 기본 push입니다.
* 아직 없는 것: 내 활동 행의 시간표 버튼 · LIVE · 넓은 화면 두 칸(#41) · `발견에서 모두 보기`(발견 탭이 아직 비어 있어서). 자리는 `List` 앞쪽 `Section`과 `ActivityRow`의 왼쪽 열입니다.

## 발견 탭

계약 `dearby-contracts/product/02-states-policies.md` "발견", 서버 [발견 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/discover.md), 웹 `docs/flows/discover.md`. 모양은 홈의 활동 행 · 묶음 제목 · 날짜 소제목, 조직 화면의 조직 행, 민트 작은 버튼을 그대로 씁니다. 로그인하지 않아도 열립니다.

| 순서 | 묶음 | 요청 |
| --- | --- | --- |
| 맨 위 | 검색(`.searchable`, "활동, 조직 검색") | 활동 `GET /v1/activities?q=` · 시리즈 `GET /v1/programs?q=` · 조직 `GET /v1/organizations?q=`(입력이 0.3초 멈춘 뒤, 묶음마다 20개) |
| 1 | 맞춤 대기열 카드(로그인한 회원만, 비로그인은 카드 없음) | 홈과 같은 카드와 같은 서버 대기열([맞춤 대기열](#맞춤-대기열)) |
| 2 | 분야로 찾기(칩) | `GET /v1/fields?recruiting=true`. 고르면 아래 두 묶음이 `fieldId`로 바뀌고 다시 누르면 푼다 |
| 3 | 곧 모집해요(시작이 가까운 순). 분야를 고른 동안은 `{분야} 활동`(모집 중, 모집 예정 순) | `GET /v1/discover/activities?recruitmentStatus=UPCOMING`(분야: `?fieldId=`) |
| 4 | 조직(`활동 n개`) | `GET /v1/discover/organizations?fieldId=` |

* 한 줄은 프로그램(계약의 시리즈) 하나의 대표 회차이고 홈의 활동 행 그대로입니다(조직 · 시리즈 이름 줄 → 회차 이름 → 일정 줄 → 장소). 줄을 누르면 대표 회차의 활동 상세로 갑니다.
* 일정 줄은 남은 날을 씁니다(`ActivityRow`의 `.countdown`, 웹 `discoverRow`와 같은 규칙. 발견의 줄과 검색 결과가 쓰고 날짜 소제목은 두지 않습니다): 모집 중은 `D-8 · 모집 마감`(마감을 모르면 `모집 중`), 모집 예정은 `D-2 · 모집 시작 11월 20일 (금)`, 14일을 넘으면 `12월 1일 (화) · 모집 시작`(`DayCount`, 2026-11-18 점검으로 `D-n · 무엇` 순서로 통일. 시작을 모르면 `모집 예정`, 올해가 아니면 `2027년 1월 5일 (화)`). 남은 날은 서울 달력의 일수 차이고 24시간 이하면 `4시간 19분 후`, 1시간 미만이면 `35분 후`, 마감 분이 됐으면 `0분 후`, 그 분이 지났으면 남은 시간이 없습니다. 시각을 모르는 마감은 23:59, 시작은 00:00으로 봅니다. 모집이 끝난 활동(검색 결과)은 지난 활동 줄(`활동 종료` · `모집 마감`)입니다. 이 글자는 모두 [공용 코어](#공용-코어)가 만듭니다. 홈의 `지원할 수 있는 활동`과 그 전체 목록, 프로그램 화면의 활동 목록은 웹 홈처럼 날짜 소제목 + `모집 17:00 마감`(시각을 모르면 `모집 23:59 마감`)입니다.
* 모집 예정인 줄에는 `열리면 알림` 단추가 붙습니다(걸면 `알림 받는 중`, 다시 누르면 취소). 걸기 `PUT /v1/recruitment-alerts/{id}`, 풀기 `DELETE`. 로그아웃 상태면 로그인 시트를 거쳐 이어서 겁니다. 활동 상세는 모집 예정이면 행동 줄에서 담기 칸 뒤에 `열리면 알림` 칸을 나란히 둡니다(같은 부품 `DearbyActionTile`, 모서리 16, 폭을 똑같이 나눈다. 걸면 담긴 칸과 같은 민트 면에 채운 종과 `알림 받는 중`. 상태는 `GET /v1/recruitment-alerts/{id}`로 읽는다). 가짜 상태에서는 `DEARBY_FIXTURE_SCREEN=activityUpcoming`(+ `DEARBY_FIXTURE_ALERT=on`) · `activityOpen`으로 상세를 띄웁니다.
* 묶음마다 처음 다섯 줄만 보이고 `모두 보기`로 그 자리에서 폅니다(웹과 같다). 편 뒤에는 목록 끝에서 `cursor`로 이어 받고 겹친 줄은 id로 거릅니다.
* 보여 줄 것이 없는 묶음은 그리지 않습니다. 분야 · 줄 · 조직이 모두 없으면 `아직 모집 중이거나 모집 예정인 활동이 없어요` 한 줄, 줄을 받지 못하면 `활동을 불러오지 못했어요`와 다시 시도, 검색 결과가 없으면 `‘검색어’에 맞는 활동이나 조직이 없어요`입니다.
* 지금 모집 중인 활동의 목록은 홈에만 있습니다: 홈의 `지원할 수 있는 활동`은 `GET /v1/discover/activities?recruitmentStatus=OPEN&size=5`의 다섯 줄이고 더 있으면 `모두 보기`가 전체 목록(`OpenActivitiesView`)을 엽니다. 홈의 `모집 예정인 활동` 묶음은 발견의 `곧 모집해요`와 겹쳐 뺐습니다. 맞춤 대기열 카드는 홈에서는 로그아웃 상태(로그인 안내)이거나 오늘 · 지원 중 · 참가 중이 모두 비었을 때만 보입니다.
* 가짜 상태(`DEARBY_FIXTURES=1`)에서 `DEARBY_FIXTURE_TAB=discover`, `DEARBY_FIXTURE_FIELD=1`(분야 하나를 고름), `DEARBY_FIXTURE_SEARCH=<검색어>`, `DEARBY_FIXTURE_EXPAND=1`, `DEARBY_FIXTURE_DISCOVER=empty`, `DEARBY_FIXTURE_SCREEN=openActivities`를 줄 수 있습니다.
* 운영 서버의 실제 응답(발견 목록 OPEN · UPCOMING, 분야, 조직)을 Release 빌드가 그대로 읽어 그리는 것을 시뮬레이터에서 비로그인으로 확인했습니다(2026-11-16). 검색 세 주소는 응답의 칸을 모델과 견줘 보았고 화면으로는 가짜 데이터로만 확인했습니다.

## QR 탭과 연락처 탭

> 2026-11-17 탭 나누기(계약 02 "QR 교환"): 옛 명함 탭을 **QR 탭**(가운데, 아이콘 `qrcode`: `내 QR | 찍기`, 오른쪽 위 `내 명함`)과 **연락처 탭**(아이콘 `person.2`: 받은 명함 목록)으로 나눴습니다. 아래 설명의 "명함 탭"은 QR 쪽이면 QR 탭, 받은 명함 쪽이면 연락처 탭입니다.
>
> * 찍어서 받거나(카메라 · `/x` 링크) 내 QR의 `받은 명함 보기`를 누르면 연락처 탭으로 옮겨 그 받은 명함 상세를 엽니다(`AppRouter.openReceived`). 받은 명함 목록(`ReceivedCardsStore`)은 앱에 하나라 두 탭이 함께 씁니다.
> * 홈의 `QR 교환` 단추는 뺐습니다(빠른 단추는 `오늘 시간표` 하나입니다). QR로 가는 길은 QR 탭과 앱 아이콘 바로가기입니다.
> * 내 프로필 탭의 연락처 묶음 아래에 `내 명함` 줄이 있습니다(QR 탭 오른쪽 위와 같은 화면).
> * 내 명함 화면 아래 `건넨 명함`(2026-11-17, `GivenCardsView`): `GET /v1/given-cards`의 상대마다 한 줄(게스트는 `가입하지 않은 사람`, 거둔 기록은 `거뒀어요`, 만난 곳 · 마지막으로 건넨 날). 오른쪽 `…` 메뉴에서 다른 명함으로 바꾸기(`PATCH /v1/given-cards/{id}`)와 거두기(`DELETE`, 확인). 바꾸거나 거둬도 상대에게 알리지 않는다는 안내를 둡니다. 가짜 상태 `DEARBY_FIXTURE_SCREEN=givenCards`.
> * `/claim#<코드>`로 옮긴 결과(토스트, 목록 새로 읽기)는 연락처 탭에서 보입니다. `dearby://cards` · `/cards`는 QR 탭, `/contacts`는 연락처 탭입니다.
> * 가짜 상태의 처음 탭은 `DEARBY_FIXTURE_TAB=qr`(옛 `cards`도 받음) · `contacts` · `profile`입니다.
>
> 찍기 카메라(2026-11-17): QR 탭은 `List`가 아니라 스크롤 화면이라 카메라 미리보기가 목록 행에 들어가지 않습니다. 캡처 세션은 `ScanModel`이 든 `QRCamera` 하나이고, 꾸리기 · 켜기 · 끄기를 한 직렬 큐에서만 합니다. 미리보기 뷰(`QRScannerView`)는 세션을 미리보기 층에 붙이기만 하고, 붙어 있는 뷰의 수와 화면 상태(보임 · 받는 중 아님 · 앱이 앞)로 켜고 끕니다(`List` 행이 다시 만들어지며 새 뷰가 먼저 붙고 옛 뷰가 나중에 떨어져도 꺼지지 않게). 세션의 런타임 오류와 끊김을 듣고, 끊김이 풀리거나 미디어 서비스가 다시 시작되면 다시 켭니다. 켜지 못하면 검은 면 위에 `카메라를 켜지 못했어요`와 `다시 시도`, 끊긴 동안에는 `카메라가 잠시 멈췄어요`를 보입니다. Debug 빌드는 `[scan]`으로 시작하는 진단 줄을 표준 오류에 찍습니다(Release에는 없음): 켜고 끄기, 세션 오류 · 끊김, 미리보기 크기, 2초마다 받은 프레임 수 · 가운데 밝기 · 감도와 노출 차이. `xcrun devicectl device process launch --console --terminate-existing --device <기기> io.wid.dearby`로 봅니다. 밝기가 0인데 감도가 끝까지 오르고 노출 차이가 크게 음수면 렌즈 앞이 정말 어두운 것이고, 프레임 수가 늘지 않으면 세션이 멈춘 것입니다. 밝은 곳에서 감도가 정상(ISO 수십~수백)으로 내려가는데도 밝기가 0(또는 비디오 범위의 16)에 머물면 시스템이 이 앱에 빈 화면을 넘기는 것입니다. 2026-11-17 iPhone 14 Pro Max(iOS 27.2.1)에서 Dearby · 다른 앱 ID의 아주 작은 시험 앱 · TestFlight 빌드가 모두 이랬고(App Store 앱과 기본 카메라는 정상, 권한 다시 주기 · 재설치 · 개발자 모드 끄기와 재시동으로는 그대로), 설정 › 일반 › 전송 또는 iPhone 재설정 › 재설정 › 모든 설정 재설정으로 풀렸습니다. 앱 코드의 문제가 아니므로 같은 증상이면 기기 설정부터 의심합니다. 가짜 상태(`DEARBY_FIXTURES=1 DEARBY_FIXTURE_TAB=qr DEARBY_FIXTURE_MODE=scan`)로 띄우면 누르지 않고 찍기 화면이 열립니다(카메라 권한이 이미 있어야 함).


> 2026-11-16 바뀐 흐름(계약 02 "QR 교환", 서버 card-exchange.md): **QR을 찍으면 띄운 사람의 명함만 받습니다.** 찍은 사람의 명함은 저절로 나가지 않고, 받은 명함의 페이지에서 `나도 명함 주기`로 건넵니다. 아래 설명 가운데 "찍으면 확인 시트에서 `교환`" · "건넬 명함 칩(찍기)" · "`○○님과 명함을 교환했어요`"는 다음으로 바뀌었습니다.
>
> * 찍기(카메라 · 유니버설 링크 · `dearby://x`): 코드를 읽으면 고르거나 확인하는 단계 없이 바로 `POST /v1/card-exchanges` `{code}`를 보내고 받은 명함 상세로 갑니다. 실패는 토스트와 카메라 아래 글로 알리고, 실패한 코드는 다시 보내지 않습니다(틀린 코드를 10번 넣으면 서버가 10분 막는다). 429면 1분 동안 읽지 않습니다.
> * 받은 명함 상세: 머리 바로 아래에 `나도 명함 주기`(채움 버튼)와 나갈 명함의 이름(`기본 명함을 줘요`, `GET /v1/cards/suggested`) · `바꾸기`가 있고, 누르면 `PUT /v1/received-cards/{id}/given-card`(직접 고르지 않았으면 본문 없이)를 보냅니다. 건넨 뒤(`givenCard`가 있으면)에는 `업무용 명함을 줬어요`와 `바꾸기`(같은 PUT에 `cardId`) · `거두기`(`DELETE /v1/given-cards/{id}`, 확인 뒤)가 그 자리에 옵니다. 내 명함이 한 장도 없으면 `명함 만들기`로 안내합니다.
> * 내 QR: 찍히면 `○○님이 내 명함을 받았어요`와 `거두기`, 그 사람이 명함을 주면 `○○님이 명함을 줬어요`와 `받은 명함 보기`가 됩니다. 새 코드로 바뀐 뒤에는 코드 상태로 알 수 없어 5초쯤마다 받은 명함 목록을 다시 읽어 그 사람(핸들)이 생겼는지 봅니다. 전에 명함을 받은 적이 있는 사람이 찍으면 `받았어요`인 채로 `받은 명함 보기`가 함께 나옵니다.
> * 받은 명함 목록의 줄: 내가 명함을 준 사람에는 `명함 줌` 배지가 붙습니다.
> * 문구는 웹(dearby-web #228)과 같은 글자다: 받는 동안 `명함을 받고 있어요`, 받은 뒤 `○○님의 명함을 받았어요`, 묶음 제목 `줄 명함`, 토스트 `○○님에게 명함을 줬어요` · `건넨 명함을 바꿨어요` · `건넨 명함을 거뒀어요`. `바꾸기`는 내 명함이 여러 장일 때만 보인다. 고르기 시트는 iOS 관례대로 줄을 누르면 바로 골라지고 닫힌다(웹의 `고르기` 단추가 없다).
> * 가입하지 않은 사람(게스트)이 웹에서 받으면 코드 상태의 `redeemedByGuest`가 true라 내 QR에 `가입하지 않은 사람이 내 명함을 받았어요`와 `거두기`만 보인다(명함을 줄 수도, 프로필로 갈 수도 없어 받은 명함 목록을 다시 읽지 않는다). `DEARBY_FIXTURE_QR=guest`.
> * 가짜 상태: `DEARBY_FIXTURE_QR=redeemed`(받았어요) · `gave`(줬어요), `DEARBY_FIXTURE_SCREEN=received`(준 뒤) · `receivedBare`(주기 전).

계약 `dearby-contracts/product/05-profile.md`(명함)와 `02-states-policies.md` "QR 교환", 서버 [명함 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/card.md) · [명함 건네기 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/card-exchange.md). 화면 시안은 QR 화면(`Qr.dc.html`)뿐이고 구성 요소와 문구만 가져왔습니다. 모양은 이 앱의 기존 부품(분할 전환, `DearbyGroup`, `.dearby(…)` 버튼, `DearbyBadge`, 목록 줄, `ProfileHeaderSection`)을 다시 씁니다.

| 화면 | 내용 |
| --- | --- |
| QR 탭(`QRView`) | 분할 전환 `내 QR \| 찍기` → 내 QR(또는 카메라). 우상단 `내 명함`은 명함 관리 |
| 연락처 탭(`ContactsView`) | `받은 명함`(최근에 만난 순) |
| 내 QR(`MyQRPanel`) | 건넬 명함 칩(누르면 고르기 시트) → QR(누르면 화면 가득) → `닉네임 · @핸들` → `53초 뒤 새 코드로 바뀌어요` → 만난 곳 줄(`바꾸기`) |
| 찍기(`ScanPanel`) | 건넬 명함 칩 → 카메라. QR을 읽으면 확인 시트가 뜨고 `교환` 한 번으로 끝난다 |
| 받은 명함 상세(`ReceivedCardDetailView`) | 프로필 머리(메신저 · SNS · 링크 로고는 한 번 눌러 연다) → 만난 곳 → 메모(300자, 본인만) → 이름과 소속 → 이메일 · 전화 → 활동 기록(본인 기록이면 `본인이 기록함`, 수료면 `수료 11월 17일 (화)`에 본인 기록이면 ` · 본인이 기록함`, 서버 #266) → 프로젝트 → 빼기 |
| 내 명함(`MyCardsView` · `CardEditView`) | 5장까지, 기본 명함, 명함마다 담을 프로필 항목 고르기, 지우기 |

* **코드는 QR이 보이는 동안에만 만듭니다**(`QRView.isQRVisible`): QR 탭이 골라져 있고, 탭의 첫 화면이고, `내 QR`이고, 앱이 앞에 있을 때. 그 밖에는 `DELETE /v1/card-exchange-codes/current`로 안 쓴 코드를 끄고 화면 밝기를 되돌립니다. 보이는 동안에는 밝기를 끝까지 올립니다(`ScreenBrightness`).
* 코드 흐름(`MyQRModel`): 먼저 골라 둘 명함(`GET /v1/cards/suggested`)을 받고 `POST /v1/card-exchange-codes`로 코드를 받아 `https://<웹 주소>/x#<code>`를 QR로 그립니다. 끝나기 3초 전에 새 코드를 받고, 그사이 2.5초마다 `GET …/current`를 물어 `USED`면 찍은 사람을 보이고(`○○님과 명함을 교환했어요` · `받은 명함 보기` · `거두기`) 바로 새 코드를 받습니다. 새 코드를 받지 못하면 `새로 고침`을 보입니다. 명함이나 만난 곳을 바꾸면 새 코드를 받습니다.
* QR은 화면 모드와 상관없이 흰 바탕에 검은 점입니다(다크에서 뒤집으면 못 읽는 카메라가 있습니다).
* 찍기: 카메라 권한은 `찍기`에 처음 들어올 때 묻습니다. 거부했으면 `설정 열기`를, 카메라가 없으면 안내만 보입니다. 이 앱의 웹 주소(`DEARBY_WEB_ORIGIN`)의 `/x#코드`가 아닌 QR은 `Dearby의 명함 QR이 아니에요` 토스트로 넘깁니다. 못 쓰는 코드(400 `CARD_EXCHANGE_CODE_INVALID`)와 내 코드(`CARD_EXCHANGE_SELF`)는 확인 시트의 버튼이 `다시 찍기`로 바뀝니다.
* 받은 명함의 이메일 · 전화 줄은 누르면 메일 쓰기 · 전화 걸기, 길게 누르면 `복사`입니다(계약 05 "받은 항목은 누르면 바로 이어집니다"). 내 프로필의 같은 줄(누르면 복사, ↗가 열기)과 동작이 다릅니다.
* 만난 곳은 내가 참가한 활동(`GET /v1/profiles/me/activities`의 참여 중 · 지난 활동)에서 고릅니다. 받은 명함에는 참가한 활동만 붙일 수 있고(서버 규칙), 내 QR의 만난 곳도 같은 목록을 씁니다.
* 명함 지우기: 건넨 기록이 있으면 서버가 409 `CARD_IN_USE`를 주고, 그때 받은 사람들에게 무엇을 보일지(내 다른 명함으로 바꾸기 · 거두기)를 고르는 대화상자를 띄웁니다.
* QR로 들어가는 길: QR 탭, 앱 아이콘 길게 누르기의 `QR 교환`. 바로가기는 따로 화면을 띄우지 않고 QR 탭의 첫 화면 · `내 QR`로 보냅니다(`openQRExchange`): 한 사람의 살아 있는 코드는 하나라서 QR 화면을 두 곳에 두지 않았습니다.
* 프로필 수정의 `기본` 묶음에 실명 칸(`realName`, 본인만 보는 선택 칸)이 있고 `이름`은 `닉네임`으로 적습니다.
* 아직 없는 것: 받은 명함 찾기(이름 · 소속 · 활동 이름)와 활동별 묶어 보기, 건넨 명함 목록(상대마다 바꾸기 · 거두기. QR이 찍힌 직후의 거두기만 있음), 오늘 진행 중인 활동을 만난 곳으로 먼저 골라 두기, 받은 명함의 활동 기록 줄에서 활동 상세로 가기, 교환 알림(`CARD_EXCHANGED`) 받기, 연락처 앱으로 내보내기(출시 뒤), 홈 빠른 단추의 `오늘 시간표`.
* QR 면과 만난 곳 줄은 선 묶음이 아니라 카드 면입니다(흰 면 + 옅은 그림자 + 0.5pt 선, 웹 `shadow-control`). 명함 목록 · 고르기 시트는 설정 화면과 같은 `DearbyGroup`(1pt 옅은 선)을 그대로 씁니다.
* 시안의 문구 끝 마침표(`…교환돼요.`)는 뗐습니다(이 앱의 다른 안내 글에 마침표가 없습니다).
* **가짜 상태로 화면 보기(Debug 전용)**: 실행할 때 환경 변수 `DEARBY_FIXTURES=1`을 주면 세션이 토큰 없는 가짜 사용자가 되고(로그인한 사용자용 요청이 서버로 나가지 않습니다) 프로필 · 명함 · 받은 명함 저장소가 `shared/api/DebugFixtures.swift`의 JSON을 서버 응답과 같은 해석기로 읽어 씁니다. `DEARBY_FIXTURE_TAB=cards`(처음 탭), `DEARBY_FIXTURE_TEXT=large`(기기 설정을 바꾸지 않고 접근성 아주 큰 글씨로 그림), `DEARBY_FIXTURE_MODE=scan`(찍기), `DEARBY_FIXTURE_QR=redeemed|failed|preparing`(내 QR 상태), `DEARBY_FIXTURE_RECEIVED=empty`, `DEARBY_FIXTURE_SCREEN=received|receivedBare|receivedLong|myCards|editCard|newCard|profileEdit|cardPicker|activityPicker|memo|confirm|confirmFailed`(안쪽 화면 하나를 바로 띄움, `app/DebugScreens.swift`)을 함께 줄 수 있습니다. 시뮬레이터에서는 `SIMCTL_CHILD_DEARBY_FIXTURES=1 xcrun simctl launch <기기> io.wid.dearby`처럼 줍니다. 이 코드는 모두 `#if DEBUG` 안이라 Release에는 들어가지 않습니다.
* 화면은 시뮬레이터(iPhone 17)에서 위 가짜 상태로 라이트 · 다크 · 큰 글씨(접근성 아주 크게)를 캡처해 확인했습니다(사용자가 이 작업에 한해 시뮬레이터 확인을 허용). 실제 서버 응답, 코드 발급과 갱신, 카메라 읽기 · 밝기 · 앱 아이콘 바로가기는 확인하지 못했고 실기기에서 확인해야 합니다.

## 내 활동 참여 이력

시안 ⑧-0 ⑧-0b. 홈의 `내 활동 ›`(로그인했을 때만 누르는 제목 줄)로 들어갑니다. `GET /v1/my-activities?sort=DATE&size=100`을 끝까지 받아(최대 10쪽, id로 중복 제거) 줄마다의 다음 날짜(줄 오른쪽 `D-n · 무엇`과 같은 날)로 묶습니다(계약 02 "내 활동 줄의 날짜 묶음", 2026-11-23): `MyActivityLabels.groupByNextDay` · `nextDay`. 가까운 날짜부터 쌓고 다음 날짜가 없는 줄(끝난 활동 · 찜 · 개인 기록)은 맨 아래 `날짜 없음`입니다. 이 결정으로 날짜 순서가 서버 `date`(과거가 위) 기준이던 것, 오늘로 스크롤, 고정 헤더 날짜와 날짜 피커(`MyActivityHistoryModel`)는 없앴습니다.

* 날짜 소제목은 `오늘` · `내일` · `11월 25일 (수)`(올해가 아니면 `2027년 1월 5일 (화)`)이고 `DearbyDayHeader`(홈의 `지원할 수 있는 활동`과 같은 소제목 모양)입니다. 이미 시작한 일정(`진행 중`)은 오늘로 봅니다. 행은 홈의 내 활동 행(`MyActivityRow`)이고, 끝난 활동은 회색 `활동 종료 2025년 8월 30일 (토)`, 탈락으로 남긴 활동은 탈락한 단계 제목 + `탈락`(시안 ㉖-d2) 줄입니다. 승인이 거절된 앱 참여 활동은 달력 줄 없이 글리프만 `거절됨`입니다.
* 불러오는 중은 자리 표시 행, 비면 `아직 담은 활동이 없어요` 한 줄, 실패하면 `다시 시도`. 아래로 당겨 다시 받고, 상세에서 돌아와도 다시 받습니다.
* 오른쪽 아래에 떠 있는 청록 알약 `캘린더 연동`(시안 `fab`)은 [캘린더 구독](#캘린더-구독)입니다. 시안의 `내 활동 | 팔로우` 전환(팔로우한 곳의 활동을 날짜별로 모음)은 서버에 그런 목록 API가 없고(`GET /v1/follows/me`는 팔로우한 조직 · 시리즈만 주고 계약상 그 목록은 내 프로필 설정에 있음), 오른쪽 위 지도 버튼(여러 활동의 장소를 한 지도에)은 계약 02 "장소"가 두지 않는다고 해서 그리지 않았습니다.
* 아직 없는 것: 행 밀기로 캘린더에 추가(후속 이슈) · `내 활동 | 팔로우` 전환(#23, 서버 #107) · 지도 버튼(#22). 지도 버튼 자리는 화면 우상단 툴바입니다.

## 지난 활동 추가

계약 05 "지난 활동 추가"(DECISIONS 2026-11-17), 서버 [참가 기록 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/participation.md) "지난 활동 추가". Dearby를 쓰기 전에 참여한 활동을 활동 기록에 넣습니다.

* **들어가는 곳**: 참여 이력 오른쪽 위 `+`(활동이 없을 때는 빈 표시 아래 `지난 활동 추가` 줄), 내 프로필 활동 탭 맨 아래 `지난 활동 추가` 줄, 지난 활동 등록 요청이 반려됐다는 알림. 화면은 `views/past-activity/PastActivityAddView`(push, 알림은 시트)입니다.
* **1단계 찾기**: 시스템 검색창(`searchable`)에 검색어가 0.3초 멈추면 `GET /v1/activities?q=&includeEnded=true&recruitmentStatus=CLOSED`(토큰 없이, 20개씩 이어 받기)로 끝난 활동 · 지난 기수까지 찾습니다. 결과는 활동 행(`ActivityRowFrame`) 아래에 상태 줄을 붙인 `PastActivityResultRow`입니다. `참여했어요`를 누르면 수료 여부를 묻고(`수료했어요` · `수료는 못 했어요`, 이벤트는 수료가 없어 묻지 않음) `PUT /v1/my-activities/{id}/attendance {completed}`를 보내고, 서버가 돌려준 내 활동으로 줄 상태가 바뀝니다: 수집한 활동은 `참여했어요`(+`수료`) 칩 · `본인이 기록함` · `취소`(`DELETE …/attendance`), 호스트가 연 활동은 `확인 기다리는 중` · `요청 취소`(`DELETE /v1/my-activities/{id}`), 확인되면 `확인됐어요`, 거절되면 `거절됨`. 앱 안 신청이 따로 있으면 `신청한 활동`만 보입니다. 줄 상태는 내 활동 목록(`MyActivitiesStore(.history)`)과 맞춰 정합니다. 409는 서버 `code`로 문구를 가릅니다(`USE_APPLICATION` 모집 중, `APPLICATION_EXISTS`, `APPLICATION_REJECTED`).
* **2단계 목록에 없는 활동 추가**(`PastActivityFormSheet`): 이름 · 조직(검색해 고르기 `OrganizationPickerView` 또는 검색어를 이름으로 넣기) · 종류 · 기간(시작 · 끝 달, `YearMonthWheel`, `아직 하는 중`이면 끝 없음) · 링크(선택, https) · 수료 여부(이벤트 종류는 숨김)를 적어 `POST /v1/past-activity-requests`. 서버 규칙(시작은 이번 달까지, 끝은 시작 뒤 2년 안, 이름 100자)을 입력에서 먼저 막습니다. 개인 기록을 누르면 같은 시트가 고치기(`PUT`)가 되고 맨 아래 `기록 지우기`(`DELETE`)가 있습니다. 반려된 기록은 사유가 맨 위에 보입니다.
* **내가 요청한 활동**: 화면 아래 `GET /v1/past-activity-requests/me`(대기 `확인 중` · 이어짐 `이어졌어요` + 이은 활동 · 반려 `반려됨` + 사유). 이어진 요청은 개인 기록이 아니라 활동의 참가 기록이 대신하므로 누를 수 없고 나머지는 누르면 고칩니다.
* **개인 기록 행**(깨는 변경 대응): 내 활동 · 프로필 활동 기록 · 명함 활동 기록에서 개인 기록은 `activityId` · `activity`가 null이고 `kind: PERSONAL` + `personal`이 옵니다. `MyActivityEntry`(활동 줄 · 개인 기록)가 줄마다 먼저 갈라 읽어 디코딩이 null에서 깨지지 않습니다. `MyActivitiesStore.entries`가 서버 순서를 그대로 들고 있고 홈 묶음 · 시간표 · 활동 고르기가 쓰는 `items`는 활동 줄만입니다(홈 묶음에서 개인 기록이 빠지는 자리). 호스트의 확인을 기다리는 요청은 서버가 `status: AWAITING_CONFIRMATION`(`MyActivityStatus.awaitingConfirmation`, 서버 #296)으로 갈라 줘서 홈 `지원 중`(`SELECTING`만)에 들지 않고 홈 요청에도 빠집니다(지원이 아니라 활동 기록). 선발 단계가 없어 선발 막대도 없습니다. 개인 기록 행(`PersonalRecordRow`)은 활동 행과 같은 뼈대(`ActivityRowShell`)에 조직 첫 글자 썸네일 · 기간 · `참여`(수료면 `수료`) `본인이 기록함` · 요청 상태 줄이고 누르면 고치기 시트입니다. 받은 명함의 활동 기록은 이름 → 조직 · 종류 · 기간 + `본인이 기록함` 배지입니다. 수집한 활동의 "참여했어요" 행에는 `참여 본인이 기록함` 줄이, 확인 대기 행(`AWAITING_CONFIRMATION`)에는 호박색 반 찬 원 글리프 `확인 대기`(글리프 줄이 좁아 줄임말, 줄 설명은 `확인 기다리는 중`)와 `참여 확인 확인 기다리는 중` 줄이 붙습니다.
* **알림**(서버 notification.md): `CONFIRMATION_RESULT`(확인 · 거절)는 활동 상세, `CONFIRMATION_REQUESTED`(호스트용, 앱에 호스트 화면이 없음)도 `activityId`의 활동 상세, `PAST_ACTIVITY_REQUEST_RESULT`는 이어졌으면(`result` `LINKED`) 활동 상세 · 반려면 지난 활동 추가 화면(`NotificationTarget.pastActivityRequests`)입니다.
* 가짜 상태: `DEARBY_FIXTURES=1 DEARBY_FIXTURE_PAST=records`면 내 활동 · 프로필 활동에 개인 기록 · 본인이 기록한 참여 · 확인 대기 요청이 섞여 나옵니다(`shared/api/DebugPastActivityFixtures.swift`). `DEARBY_FIXTURE_SCREEN=pastActivityAdd`(+`DEARBY_FIXTURE_PASTQUERY=SSAFY`) · `pastActivityForm`(+`DEARBY_FIXTURE_PASTFORM=edit`) · `profileActivities` · `myActivityHistory`.

## 시간표

서버 [시간표 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/timetable.md), 계약 02 "활동의 시간표" · "내 시간표" · "홈의 오늘과 내 활동", 시안 Grid · Mine · MyApps(구성만). `entities/timetable`(모델 · `ActivityTimetableStore` · `TodayTimetableStore` · `MyWeekTimetableStore` · 글), `views/timetable`(화면), 홈의 `TodayLiveCardsSection`(맨 위 Live 카드).

* 활동 시간표(`ActivityTimetableView`): 활동 상세의 `시간표` 묶음(`시간표 보기`, 항목 수 · 담은 수)에서 들어갑니다. 확정된 참가자(`participant`)면 `내 일정 | 전체` 분할이 있고 처음 보기는 담은 항목이 있으면 내 일정, 아니면 전체입니다. 여러 날 · 여러 일정이면 날짜 칩.
  * 전체: 호스트의 기본 보기(`view`)로 격자 또는 목록, 제목 줄 오른쪽의 아이콘 단추 둘(`격자로 보기` · `목록으로 보기`, `DearbyViewModeToolbar`: 누르는 자리 44pt, 고른 것은 청록 + 굵은 아이콘, `isSelected`)로 바꿉니다. 내용은 같고 모양만 바뀌는 전환은 이 단추이고 내용이 바뀌는 전환(`내 일정 | 전체`)은 분할 전환입니다(2026-11-18 결정. 앱 안에서 모양만 바꾸는 전환은 이 시간표 격자 · 목록뿐이라 다른 화면에서 바꿀 곳은 없었습니다). 격자는 일간 타임라인(`TimetableGridView`): 왼쪽 시간 열과 위 트랙 머리는 고정, 가운데를 가로 · 세로로 밀고 머리는 본문의 가로 위치를 따라갑니다(`onScrollGeometryChange` → `ScrollPosition`). 열은 활동 `trackGroups` 가운데 항목 대상에 가장 많이 쓰인 묶음, 칸은 항목의 `trackIds`로 놓고 공통 항목은 모든 열에 걸치며 쉬는 시간은 열마다 둡니다. 높이는 분에 비례하고 큰 글씨에서 함께 늘어납니다. 트랙이 없으면 목록만입니다.
  * 칸이나 줄을 누르면 항목 시트(시각 · 대상 · 장소 · 접속 링크 · 소개 · 발표자 · 원문 보기)에서 `내 일정에 담기` · `빼기`(`PUT · DELETE /v1/timetable-picks/{itemId}`). 같은 시간대에서는 하나만 담습니다(라디오 단추처럼, 2026-11-23): 이미 담은 골라 담기 항목과 시간이 (일부라도) 겹치면 서버가 그 항목을 대신 빼고(`replacedItemIds`, 없으면 빈 배열) 화면도 끄며, 항목 시트를 닫고 `○○ 대신 담았어요`(여럿이면 `○○ 외 n개 대신 담았어요`, 제목은 20자까지) + `되돌리기` 토스트를 5초 보입니다(`ToastMessage.action`). `되돌리기`는 `DELETE /v1/timetable-picks/{새 항목}?restore={id},{id}` 한 번이고 끝나면 `되돌렸어요`, 실패하면 `되돌리지 못했어요. 다시 시도해 주세요` 토스트 뒤 다시 받습니다. 공통 · 내 트랙 항목과만 겹치면(`overlapItemIds`, 빼지 않음) `담았어요. 내 다른 일정과 시간이 겹쳐요`이고 둘 다면 `○○ 대신 담았어요. 내 다른 일정과도 시간이 겹쳐요`. 목록 모양은 줄 오른쪽 `담기` · `담음`.
  * 내 일정(`…/timetable/mine`, `TimetableMineList`, 시안 NT7 ⑫ + 디자인 보드 11): 전체 시간마다 위에서 아래로 시간순 타임라인입니다. 왼쪽 시간 열(시작 굵게 · 끝 보조색, 폭 56)과 오른쪽 카드, 행 사이 0.5pt 선. 담은 세션 · 내 트랙 세션은 흰 카드(트랙 칩 `DearbyBadge(.mint)` · 분야 태그 · 제목 · 발표자 · 소속 · 장소, 담은 것은 오른쪽 위 체크)이고 누르면 항목 시트, 공통 항목(대상 트랙 없음)은 청록 채움 띠(제목 + `KEYNOTE` 같은 표시 이름 · 장소), 쉬는 시간은 흰 띠(누를 수 없음), 고를 것이 남은 시간대는 점선 칸 `아직 고르지 않았어요` + `고를 항목 n개`(제목 없이, 계약) + `고르기 ›`이고 누르면 전체의 그 시간으로 갑니다. 아래 고정 단추 `남은 시간대 고르기`는 아직 지나지 않은 첫 고를 자리로 가고 고를 것이 없으면 없습니다. 담은 항목끼리 겹치면 한 행에 쌓고 위에 `같은 시간대에 세션이 겹쳐요`(빨강 아이콘 + 옅은 빨강 면, 글자는 기본색: 빨강 글자는 대비가 4.5:1에 못 미침). 줄 사이가 5분 넘게 비면 얇은 간격 행(`10분`, 앱이 서버의 시각으로 계산). 오늘이고 지금이 행 안이면 그 행에 민트 띠(`TealSoft`) + 시간 열 `진행 중`(글리프 + 12/700 `MintForeground`)이고 처음 열 때 그 행으로 스크롤하며 1분마다 갱신합니다(`TimelineView`). 아주 큰 글씨(접근성 크기)에서는 시간을 카드 위 한 줄로 쌓습니다. 화면 읽기는 카드마다 `진행 중, 10:50부터 11:30까지, 트랙 B, 제목, 발표자 · 소속 · 장소, 담음`을 한 번에 읽습니다. 시안과 다르게 둔 곳: 트랙 칩이 트랙마다 다른 색이 아니라 한 색(서버에 트랙 색이 없음), 시안의 하트 대신 체크(찜은 북마크 · 담기는 체크 결정), 시안의 `이동 › 다음 장소` 줄은 없음(다음 칸이 고르기면 제목을 보일 수 없고 장소는 서버 값이 항목에만 있음), `진행 중` 글자는 시안 그대로이고 빨간 지금 선은 쓰지 않습니다(시안 결정).
* 홈의 오늘(`GET /v1/timetables/me/today`의 `cards`가 있을 때만): 맨 위에 빠른 단추 `오늘 시간표`(진행 중이면 막대 셋, 가로를 채움)와 `오늘` 구역 소제목 + 날짜, 오늘 카드 둘까지. 카드 모양은 [홈의 내 활동](#홈의-내-활동시안-23)입니다.
* 내 시간표(`MyTimetableView`, `GET /v1/timetables/me?from=&to=` 월~일): 주 이동, 요일 줄(칸이 있는 날에 점), 고른 날의 칸(겹치면 `겹쳐요`)과 내 일정 줄. 누르면 그 활동의 시간표.
* 가짜 상태: `DEARBY_FIXTURE_SCREEN=timetable`(내 일정. `DEARBY_FIXTURE_NOW=2026-11-19T11:00`이면 "지금"이 그 시각 · 컨퍼런스는 담은 세션 셋(13:50은 둘이 겹침) · 공통 키노트 · 점심 · 휴식 · 고를 시간대 둘) · `timetableAll`(+ `DEARBY_FIXTURE_LAYOUT=list`, 격자를 민 모습 `DEARBY_FIXTURE_GRIDX=220`) · `myTimetable`, 홈은 오늘 카드가 기본이고 `DEARBY_FIXTURE_TODAY=none`이면 없습니다.
* 아직 없는 것: 태그 걸러 보기, 여러 날을 잇는 주간 격자(내 시간표는 날마다 목록), 반복 일정의 회차별 날짜(첫 회차 기준).
* 바뀐 일정 · 취소 · 보강 · 쉬는 날(계약 02 "반복 일정" · "쉬는 날과 보강", 서버 activity.md "쉬는 날과 회차 예외", 2026-11-17): 일정 응답의 `exceptions`(회차 예외) · `makeup`(보강)과 `GET /v1/activities/{id}/holidays`(쉬는 날, 토큰 없이)로 그립니다. 글은 `ScheduleChangeLabels`, 줄은 `ScheduleChangeLine`(`바뀐 일정` 민트 배지, 취소는 `취소됨` 선 배지와 줄 긋기, `쉬는 날` 선 배지)입니다.
  * 일정 카드: 반복 일정 줄 아래에 앞으로의 회차 예외(`11월 18일 (수) 정규 수업` + 바꾼 시각 · 장소, 취소면 원래 시각에 줄 긋기, 넷까지 보이고 `바뀐 일정 n개가 더 있어요`), 보강 일정은 이름 옆 `보강`, 수료 뒤에 앞으로의 쉬는 날(`12월 24일 (목) ~ 12월 25일 (금) · 크리스마스 연휴`).
  * 내 시간표 · 홈의 오늘(서버 timetable.md "회차 예외", #267): 칸에 실려 오는 `changed` · `cancelled` · `makeup` · `holiday`로 그립니다(바꾼 제목 · 시각 · 장소도 칸에 들어 있다, `TimetableBlockBadges`). 내 시간표는 취소된 회차도 칸으로 와서 `취소됨` 배지와 줄 긋기, 쉬는 날과 겹친 칸(반복이 아닌 일정)은 `쉬는 날이지만 그대로 열려요 · 이름`. 쉬는 날에는 반복 회차의 칸이 없어서 그날의 `쉬는 날` 줄만은 `ScheduleChangesStore`가 그 주의 칸이 있는 활동과 참여 중 · 대기 중인 내 활동(`GET /v1/profiles/me/activities`)의 쉬는 날(`GET /v1/activities/{id}/holidays`)을 받아 그립니다. 오늘 카드에는 취소된 회차가 오지 않습니다(서버 기본값). 활동 시간표의 시트는 그 활동의 타임라인을 받습니다.
  * 활동 시간표: 앞으로의 회차 예외나 쉬는 날이 있으면 위에 `바뀐 일정 · 쉬는 날 보기` 줄, 누르면 일정마다 묶은 목록 시트(시간표는 묶음에 한 번 적어 회차마다 같으므로).
  * 알림 `OCCURRENCE_CANCELLED` · `OCCURRENCE_SKIPPED`는 `activityId`의 활동 상세를 엽니다(기본 규칙, 일정 카드에 위 표시가 있다).
  * 가짜 상태: 개발 부트캠프의 정규 수업은 11월 18일이 바뀌고 11월 20일과 오늘이 취소, 11월 19일 · 12월 24~25일이 쉬는 날, 11월 21일에 보강(`shared/api/DebugScheduleChangeFixtures.swift`, 내 시간표의 칸은 `DebugTimetableFixtures.swift`). `DEARBY_FIXTURE_SCREEN=activityTimeline`(+ `DEARBY_FIXTURE_TIMELINE=confirmed`) · `myTimetable`(+ `DEARBY_FIXTURE_DAY=2026-11-20`) · `timetableChanges`(+ `DEARBY_FIXTURE_CHANGES=open`) · `notifications`, 홈.
  * 넣지 않은 것: 활동 시간표 `내 일정`의 칸 배지(`makeup` · `holiday`는 오지만 일정마다 한 칸이라 회차 예외는 내 시간표로 본다), 활동 상세의 옛 일정 묶음(타임라인이 없는 서버)의 표시.

## 라이브 액티비티

계약 02 "잠금 화면의 진행 중 표시"(2026-11-17). 홈의 오늘 카드와 같은 데이터(`GET /v1/timetables/me/today`, 칸의 `changed` · `cancelled` · `makeup` · `holiday` 포함)로 오늘 대상 활동 하나를 잠금 화면과 다이나믹 아일랜드에 띄웁니다.

* 구조: 값과 시점 계산은 `shared/live-activity/TodayActivityAttributes.swift` 하나이고 앱과 위젯 확장이 함께 컴파일합니다(프로젝트의 동기화 폴더 예외 `membershipExceptions`, Pretendard 글꼴 세 파일도 같은 방법으로 확장에 들어갑니다). 확장은 앱 모듈을 쓰지 못해 이 파일은 앱의 다른 타입을 쓰지 않습니다. 색은 확장의 `Assets.xcassets`에 앱의 색 asset을 복사해 두었으니 값을 바꿀 때 두 곳을 함께 고칩니다.
* `TodayActivityAttributes`: 활동 id · 이름(바뀌지 않음). `ContentState`: 오늘의 항목 목록(제목 · 시작 · 끝 · 장소 · 온라인 여부, 고를 것이 남은 시간대는 제목 없이 개수, 쉬는 시간)과 "끝났어요". 항목을 상태에 둔 것은 담기 · 시간표 바뀜으로 항목이 바뀌어도 끝내지 않고 고치려고입니다. 시간표가 없는 칸은 전체 시간과 장소가 한 항목입니다.
* 시점(시작 전 · 진행 중 · 끝남)은 위젯이 그릴 때의 시각과 항목 시각으로 스스로 정합니다(`ContentState.snapshot(at:)`). 남은 시간은 `Text(timerInterval:)`이라 다시 그리지 않아도 흐르고, 앱이 넣는 `staleDate`(지금 항목의 끝 · 다음 시작 가운데 이른 것)가 지나면 시스템이 다시 그려 지금 · 다음이 바뀝니다. `staleDate`는 한 번뿐이라 앱이 오래 열리지 않으면 그다음 시점부터는 남은 시간이 0에서 멈춘 채 다음에 앱이 열릴 때까지 기다립니다(원격 갱신이 없어서).
* 잠금 화면(시안 ㉕-a · ㉕-b, 2026-11-17 NT7 기준으로 다시 그림): 어두운 면(`#161A24`)에 흰 글자. 진행 중이면 `LIVE`(초록 점) · 오른쪽 `n분 남음`(지금 항목 끝까지) → 지금 항목 제목 17/700 → 활동 이름 → 다음 항목과 `→ 시작 시각 · 장소` → 지금 항목의 진행 막대(청록). 항목 사이 빈 시간이면 이동 모드: `LIVE` · `n분 후 시작`(청록), 걷는 사람 아이콘 + `○○(으)로 이동`(청록 17/700) → 다음 항목 → 활동 이름 → 빈 시간이 얼마나 지났는지 막대. 시작 전은 `시작 전` · `n분 후 시작` → 첫 항목 → 활동 이름 → `시작 시각 · 장소`, 끝나면 `오늘 일정이 모두 끝났어요`. 시안의 `안내 종료` 단추는 두지 않았습니다(계약 02: 끄는 곳은 iOS 시스템 설정, 앱 안 `그만 띄우기`). 다이나믹 아일랜드는 이전 그대로입니다.
* 다이나믹 아일랜드: 좁게는 활동 이름 첫 글자 원과 남은 시간, 가장 작게는 첫 글자 원, 넓게는 위 줄에 첫 글자 · 활동 이름(길면 카메라 아래로)과 시점 배지, 아래에 지금 · 다음을 한 줄씩과 남은 시간. 끝난 표시는 시스템이 잠금 화면에만 둡니다.
* 고를 것이 남은 시간대는 제목 대신 `고를 항목 n개`(계약). 시각은 서울 시각 24시간제입니다.
* 누르면 `dearby://activities/{id}/timetable` → 그 활동의 오늘 "내 일정"(루트 시트, [딥 링크](#딥-링크)).
* 앱(`TodayLiveActivityController`, `app/TodayLiveActivitySync.swift`): 앱 시작 · 계정 바뀜 · 포그라운드에 오늘을 다시 받고(`TodayTimetableStore`는 앱에 하나이고 홈과 함께 쓴다. 같은 사용자의 요청이 가고 있으면 합친다) 오늘 카드가 바뀔 때마다 맞춥니다. 오늘을 받기 전(요청 실패 · 계정 바뀌는 중)에는 떠 있는 표시를 건드리지 않습니다.
  * 대상: 지금 진행 중인 활동, 없으면 가장 먼저 시작하는 활동 하나. 같은 활동의 칸이 여럿이면 항목을 합칩니다.
  * 첫 일정 1시간 전부터 마지막 일정 끝까지 보입니다. 앱이 그보다 일찍 열리면 1시간 전에 뜨도록 예약합니다(`Activity.request(…start:)`, iOS 26. 예약한 시작은 시스템이 `1시간 뒤 시작해요 · 첫 항목` 알림과 함께 띄웁니다).
  * 앱이 떠 있는 동안에는 다음 시점마다 다시 맞춥니다. 마지막 일정이 끝난 것을 보면 "끝났어요"로 끝내고 마지막 끝에서 10분 뒤 사라지게 합니다(`dismissalPolicy: .after`). 대상이 바뀌거나 오늘 카드에서 빠지면(회차 취소 · 로그아웃) 바로 끝냅니다.
  * 끄는 곳은 시스템 설정(앱의 실시간 현황)입니다. 앱 안의 설정은 두지 않았습니다.
* 홈의 Live 카드와 `LIVE` 알약 토글(계약 02 "앱의 Live 카드", 2026-11-23 사용자 결정: 오늘 카드 목록을 없애고 켜진 Live만 카드로 올림): 기존 "오늘" 카드 목록(`TodayTimetableSection`)은 앱에서 없앴습니다(웹에는 남음). 오늘 일정이 있는 활동의 내 활동 줄(참가 중)에는 다음 일정 대신 `오늘` 시각 줄과 오늘 장소가 붙고 로고 아래 `LIVE` 알약(`shared/ui/DearbyLivePill(isOn:)`, `features/live-activity/TodayLiveToggle`)이 잠금 화면 띄우기 토글입니다(끝난 날은 `끝났어요` 배지만). 알약 자리(`ActivityRowShell.liveSlot`)를 링크 밖에서 얹어(`RowLiveSlotKey` + `todayLiveToggleOverlay`) 줄을 누르면 활동 상세, 알약은 따로 눌립니다. 알약 크기는 그대로(최소 56×28)이고 누르는 자리만 44pt 이상입니다. 모양은 둘뿐: 켜짐은 청록으로 채운 알약, 꺼짐은 같은 크기에 면 없이 선(`divider`) + `textSecondary`. 켜면 30분 전 규칙과 상관없이 그 활동의 라이브 액티비티를 바로 띄우고(`TodayLiveActivityController.pin`) 다시 누르면 끝냅니다(`unpin`). 그날(서울 날짜) 동안 `UserDefaults`에 기억하고, 시스템 설정에서 라이브 액티비티가 꺼져 있으면 꺼진 모양으로 두고 누르면 `설정 열기` 알림창이 뜹니다. 화면 읽기 이름은 `잠금 화면에 띄우기` · `그만 띄우기`(켜짐은 `isSelected`).
  * 지금 잠금 화면에 떠 있는 활동(`shownIDs`, 30분 전 규칙으로 저절로 뜬 것과 알약으로 띄운 것 모두)만 홈 맨 위에 카드로 올라갑니다(`views/home/TodayLiveCardsSection`). 카드는 잠금 화면의 라이브 액티비티 그 자체입니다: 위젯 확장의 `TodayLockScreenView`(시안 ㉕-a · ㉕-b, 어두운 면 · 흰 글자, 이동 모드 · 시작 전 포함)를 `shared/live-activity/TodayLockScreenView.swift`로 옮겨 앱과 위젯 확장이 함께 컴파일합니다(프로젝트의 동기화 폴더 예외). 모서리는 카드 토큰 중 큰 20(`DearbyRadius.card`)이고 라이트에서도 어두운 면입니다. 머리 줄의 `LIVE` 표시 자리에 켜진 알약 토글이 앉아 눌러 끕니다(위젯에서는 같은 자리가 점 + `LIVE` 글자). 카드를 누르면 그 활동의 오늘 "내 일정"입니다. 남은 시간 · 진행 막대는 `Text(timerInterval:)` · `ProgressView(timerInterval:)`이라 저절로 흐르고, 지금 · 다음이 바뀌는 시각(항목의 시작 · 끝)마다 `TimelineView(.explicit)`가 다시 그립니다. 라이브 액티비티가 끝나면(`sync`가 내림) `shownIDs`가 바뀌어 카드가 사라집니다.
  * 카드로 올라간 활동도 내 활동 줄에 그대로 남고 로고 아래 `LIVE` 알약도 그대로입니다(2026-11-23 사용자 결정). 카드 머리의 알약과 줄의 알약은 같은 `shownIDs`를 보므로 어느 쪽으로 꺼도 둘 다 꺼진 모양이 되고 카드만 사라집니다(기본 전환, 동작 줄이기면 바로). 켜진 것이 없으면 맨 위 자리는 비웁니다. 카드는 진행 중인 것, 곧 시작하는 것 순으로 개수 제한 없이 쌓고 `오늘 일정 더 보기`는 두지 않습니다. 빠른 단추 `오늘 시간표`는 카드 아래에 그대로 있습니다.
  * 가짜 상태: `DEARBY_FIXTURES=1 DEARBY_FIXTURE_LIVE=live DEARBY_FIXTURE_LIVECARD=1`이면 시뮬레이터에서도 라이브 액티비티가 뜬 것으로 쳐 Live 카드(자동 대상은 30분 전부터)와 알약 토글(눌러 켜고 끄기)을 봅니다. `LIVECARD` 없이 기본 오늘 카드면 알약은 꺼진 모양으로 줄에 있습니다. 실기기 · 시뮬레이터에서는 아직 보지 못했습니다(빌드만 확인).
* 하지 않은 것: 원격 푸시(APNs)로 시작 · 갱신하기(서버에 아직 없음). 그래서 앱이 오래 열리지 않는 동안의 시간표 변경 · 취소는 다음에 앱이 열릴 때 고쳐지고(계약과 같음), 예약하지 않은 날(앱을 열지 않은 날)에는 뜨지 않습니다. 시스템은 라이브 액티비티를 8시간 뒤 끝내고(잠금 화면에는 최대 4시간 더 남김) 하루가 그보다 길면 중간에 끝날 수 있습니다.
* **Debug 가짜 데이터로 띄우기**: `DEARBY_FIXTURES=1 DEARBY_FIXTURE_LIVE=<값>`으로 실행하면 지금 시각 기준의 오늘(키노트 40분 → 고를 항목 3개 → 점심 → 담은 세션)이 홈의 오늘 카드와 라이브 액티비티에 함께 들어갑니다(`shared/api/DebugLiveActivityFixtures.swift`).

  | 값 | 보이는 것 |
  | --- | --- |
  | `before` | 40분 뒤 시작: 시작 전(1시간 안이라 바로 뜬다) |
  | `scheduled` | 1시간 2분 뒤 시작: 2분 뒤로 시작을 예약한다 |
  | `live` | 20분 전 시작: 진행 중(지금 키노트, 다음 고를 항목 3개) |
  | `ended` | 2분 전에 끝남: 떠 있던 표시를 "끝났어요"로 끝낸다(먼저 `live`나 `before`로 띄운 뒤 실행) |

  시뮬레이터(iPhone 17 Pro 계열)에서: `SIMCTL_CHILD_DEARBY_FIXTURES=1 SIMCTL_CHILD_DEARBY_FIXTURE_LIVE=live xcrun simctl launch <기기> io.wid.dearby`. 앱이 앞에 있어야 띄울 수 있고 처음 한 번 잠금 화면에서 "실시간 현황 허용"을 묻습니다. 다른 앱을 앞으로 올리면 좁은 아일랜드, 아일랜드를 길게 누르면 넓은 아일랜드, 위 왼쪽에서 아래로 쓸면 잠금 화면 모양(알림 센터)이 보입니다. `xcrun simctl io <기기> screenshot --mask=black`이어야 아일랜드가 캡처에 들어갑니다. 상태를 바꿔 다시 띄울 때는 `xcrun simctl terminate`로 앱을 끈 뒤 다른 값으로 실행합니다(이미 떠 있는 앱은 `launch`가 환경 변수를 새로 받지 않습니다). 앱을 다시 설치하면 떠 있던 라이브 액티비티는 시스템이 지웁니다.
* 이번 개편의 잠금 화면 카드는 시뮬레이터에 Simulator 앱이 없어 시스템 잠금 화면 대신, 같은 뷰를 앱 안에 잠깐 옮겨 그려 진행 중 · 이동 모드를 캡처해 확인했습니다(시스템 잠금 화면의 실제 모양은 실기기에서 다시 봅니다).
* 시뮬레이터(iOS 27.2)에서 본 것(2026-11-17): 시작 전 · 진행 중 · 끝남의 잠금 화면, 좁은 · 넓은 아일랜드, 누르면 오늘 내 일정이 열리는 것. 잠금 화면 카드는 시스템 라이트 모드에서도 어두운 모양으로 그려졌습니다(시스템이 잠금 화면의 라이브 액티비티를 어둡게 그림). 실기기에서 라이트 잠금 화면을 다시 봅니다.

## 캘린더 구독

계약 02 "캘린더로 내보내기", 서버 [캘린더 내보내기 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/calendar-feed.md). 설정 › 환경설정 › `캘린더 구독`, 내 활동(참여 이력) 오른쪽 아래 `캘린더 연동` 알약, 활동 상세에서 선발 중인 지원자의 `합격하면 일정이 내 캘린더에 자동으로 들어가요` 줄이 같은 화면(`views/calendar-feed/CalendarSubscriptionView`)으로 갑니다.

* `GET /v1/calendar-feeds/me`(처음 부르면 서버가 만든다)의 `webcalUrl`을 `iPhone 캘린더에 구독`이 열어 시스템 구독 창을 띄우고, `주소 복사`는 `url`을 복사합니다(Google 캘린더 · Outlook의 "URL로 구독"). 앱이 기기 캘린더에 직접 쓰지 않습니다.
* `새 주소 만들기`는 `지금 주소는 바로 끊겨요. 캘린더 앱에 넣어 둔 주소를 새 주소로 바꿔 넣어야 해요.`를 묻고 `POST /v1/calendar-feeds/me`.
* 들어가는 것 안내(확정: 활동 일정, 선발 중: 지금 단계의 일정과 발표 예정일, 찜: 지원 마감일)와 가져가는 주기만큼 늦을 수 있다는 줄을 둡니다.
* 가짜 상태: `DEARBY_FIXTURE_SCREEN=calendarFeed`.
* 파일로 받기(계약 02 "캘린더로 내보내기"의 "파일로 받기", 서버 calendar-feed.md "파일로 받기", 2026-11-17): 활동 상세 일정 카드에서 구독 줄(`합격하면 일정이 내 캘린더에 자동으로 들어가요`) 바로 아래, 같은 계층의 `파일로 받기` 줄(`CalendarFileRow`). 누르면 `GET /v1/activities/{id}/calendar.ics`를 받아(로그인했으면 토큰을 붙여 확정된 참가자는 내 구분 · 바쁨 · 접속 링크, 아니면 토큰 없이 고른 트랙 `trackIds` · 한가함) 임시 폴더에 `활동 이름.ics`로 두고 시스템 미리 보기(`quickLookPreview`)로 엽니다. 미리 보기가 일정 목록과 캘린더에 추가를, 오른쪽 위 공유 단추가 공유 시트를 줍니다. `Accept`는 `text/calendar, application/problem+json, application/json`(실패는 문제 상세로 온다, `APIRequest.accept`).
  * 승인이 필요한 활동(`joinMode` `APPROVAL`)은 확정 전에는 줄이 꺼지고 `참가가 확정되면 받을 수 있어요`. 서버 409(`NOT_CONFIRMED`)도 같은 문장의 토스트, 404는 `받을 일정이 없어요`.
  * 일정 하나만 받기(`GET /v1/schedules/{id}/calendar.ics`)는 넣지 않았습니다(일정 줄에 행동을 두지 않는 지금 카드 모양을 지켰습니다).
  * 가짜 상태: `DEARBY_FIXTURE_SCREEN=activityTimeline`(+ `DEARBY_FIXTURE_TIMELINE=confirmed`, `DEARBY_FIXTURE_FILE=open`이면 받은 파일의 미리 보기를 바로 연다) · `calendarFile`(줄 두 모양만).
* 내 캘린더와 겹치는지 보기(계약 02 "내 캘린더와 겹치는지 보기", DECISIONS 2026-11-16 "겹침 확인" · "바쁨/한가함"): 활동 상세 일정 카드의 `파일로 받기` 아래와 활동 시간표 화면 위쪽 줄(`바뀐 일정 · 쉬는 날 보기` 아래)에 `내 캘린더와 겹치는지 보기`(`CalendarOverlapRow`). 지원하기 전에도 누를 수 있고 웹에는 없습니다. 비교는 기기 안에서만 하고 서버로 보내거나 저장하지 않으며, 겹쳐도 지원 · 담기를 막지 않고, 달력에 개인 일정을 항상 겹쳐 보이는 기능은 없습니다.
  * 권한: 누를 때만 `EKEventStore.requestFullAccessToEvents()`를 묻습니다(비교할 회차가 없으면 묻지 않음). `NSCalendarsFullAccessUsageDescription`(`Config/Info.plist`): `활동 일정과 내 캘린더 일정이 겹치는지 기기 안에서만 비교해요.` 거절 · 제한 · 추가만 허용이면 결과 시트가 설정에서 `전체 접근`을 켜는 방법과 `설정 열기`를 보입니다.
  * 규칙은 화면과 EventKit에서 떨어진 순수 함수 `entities/activity/CalendarOverlap`에 있고(Android도 같은 규칙), 주석이 기준입니다. 겹침은 반열린 구간 `[s1, e1)` · `[s2, e2)`가 `s1 < e2 && s2 < e1`일 때이고 끝과 시작이 같으면 겹치지 않습니다. 비교하는 회차는 일정 카드가 받은 타임라인(내 구분으로 해석: 공통 + 내 트랙의 활동 일정)에서 만들고, 프로그램은 아직 지나지 않은 회차(`end > now`), 이벤트는 전체 시간입니다(일정이 없으면 활동 기간). 반복은 서버 회차(92일) + 회차 예외 + 매일 · 매주 펼침(일정 달력과 같음)입니다. 기기 일정 중 종일 · 취소 · 내가 거절(attendee `isCurrentUser` + declined) · 한가함(availability free)과, ics가 넣은 URL(`/activities/{활동 id}`) · UID(`schedule-{일정 id}` · `activity-{id}` · `recruitment-end-{id}` · `assignment-due-{id}-…`@`dearby.wid.io.kr`)가 같은 활동을 가리키는 항목은 세지 않습니다(URL · 메모 · `calendarItemExternalIdentifier`로 확인).
  * 결과 시트(`CalendarOverlapSheet`): `일정 120개 중 3개가 겹쳐요`, 겹치는 날짜별 소제목 아래 겹친 회차(제목 · 시간)와 겹친 개인 일정(제목 · 시간). 없으면 `겹치는 일정이 없어요`. 갈리는 구분을 고르기 전이면 `트랙 고르기`로 안내합니다. 읽는 기간은 회차의 첫 시작부터 마지막 끝까지이고 EventKit 한 번 읽기 한도(4년)를 넘으면 앞의 4년만 봅니다. 가짜 상태는 만들지 않았습니다(시뮬레이터 확인 안 함).

## 활동 상세

시안 ③ ④. `GET /v1/activities/{id}` 응답에 있는 것만 그립니다: 머리(커버 · 종류 · `조직 · 프로그램` · 활동 이름 · 남은 시간 캡슐 · 모집 상태 배지 · 모집 · 활동 · 장소 줄) → 일정 → 자격 → 장소 → 주최 → 구분 → 참여비 · 혜택, 아래 고정 버튼.

* 목록에서 열면 이미 가진 요약(`ActivityDestination.summary`)으로 머리를 먼저 그리고 응답이 오면 나머지를 채웁니다. id만으로도 열 수 있습니다(`ActivityDestination(id:)`). 404와 400(id 모양이 틀림)은 `찾을 수 없는 활동이에요` 빈 상태입니다.
* 일정: 선발 과정(모집 기간 점 → `SELECTION` 일정)과 활동 일정(활동 기간 점 → 그 밖의 일정)을 서버 순서대로. 글자 날짜(`dateLabel`)가 있으면 날짜 자리에 그것을 씁니다. 모집 기간 점은 양쪽을 알면 `모집`, 마감만 알면 `모집 마감`, 시작만 알면 `모집 시작`입니다.
* 남은 시간 캡슐: 열린 활동은 마감 분(시각이 없으면 23:59), 모집 예정은 시작 분(없으면 00:00) 기준입니다. 24시간이 넘으면 서울 달력의 일수 차 `D-6`, 이하면 `4시간 19분 후`, 1시간 미만이면 `35분 후`, 서버처럼 마감 분을 포함해 같은 분이면 `곧 마감`, 모집 예정이 이미 시작했으면 `모집 시작`입니다. 30초마다 다시 그립니다. 모집이 끝났으면 캡슐도 배지도 없습니다. 화면 읽기는 `D-6` 대신 `마감까지 6일`입니다.
* 구분은 묶음 이름과 항목 이름을 나열만 하고 누를 수 없습니다(고르기 · 해석은 #19). 서버 "표시 규칙"대로 고르기 전에는 항목이 덮어쓰는 칸(장소 · 자격 · 참여비 · 혜택 · 활동 기간, 대신당하는 기본 일정)의 값을 나열하지 않고 `〈묶음 이름〉을 선택하면 볼 수 있어요`를 보입니다(`ActivityChoices`, 웹 `choices.ts`와 같은 판정 · 문구: 항목이 하나라도 덮어쓰는 묶음이 남은 묶음이고 둘이면 `캠퍼스·트랙`). 더하는 일정이 있으면 일정 카드 아래에 `…을 선택하면 더 볼 수 있는 일정이 있어요`(기본 일정이 없으면 `일정을 볼 수 있어요`)를 답니다. 덮어쓰기가 없는 칸은 기본값 그대로입니다. 목록 요약에는 항목의 활동 기간 덮어쓰기가 없어서 구분이 있는 활동은 상세가 오기 전 머리에서 활동 기간 줄을 그리지 않습니다. 응답에는 항목의 `overrides`(일정의 `replaces` 포함)까지 담아 둡니다.
* 고정 버튼: 모집 중이면 `신청하러 가기`(신청 링크, 없으면 공식 안내), 아니면 `공식 안내 보기`(활동의 공식 안내). 열 링크가 없으면 버튼이 없습니다. 주최 묶음의 `공식 안내 보기` 줄은 활동의 공식 안내, 없으면 프로그램의 공식 사이트입니다.
* 머리의 `조직 · 프로그램 ›` 줄과 주최 묶음의 프로그램 카드를 누르면 [프로그램 화면](#프로그램-화면)으로 갑니다(시안 ③ `a.host`, `a.hr`). 홈 행의 조직 줄은 시안에서 누르는 곳이 아니라 눌리지 않습니다(행 전체가 활동 상세 링크).
* 선발 과정 · 일정 카드(2026-11-17, 웹 docs/flows/activity.md와 같은 구성 · 문구): `GET /v1/activities/{id}/timeline?trackIds=`(로그인했으면 토큰을 붙여 내 구분과 진행 상태를 받는다)로 위 "일정" 묶음 자리에 고른 트랙 줄 → `선발 과정` → `일정`을 그립니다(`ActivityTimelineStore` · `ActivityTimelineLabels` · `ActivityTimelineSections`). 서버가 404이거나 받지 못하면 위의 옛 "일정" 묶음으로 되돌아갑니다.
  * 선발 과정: 방문자 · 다른 트랙을 둘러보는 지원자는 날짜 목록(모집 → 단계마다 진행 일시 · `… 발표`), 선발 중 · 탈락한 지원자는 접힌 모습(가로 진행 막대: 지난 칸 청록 · 지금 칸 민트에 청록 빗금과 굵은 이름 · 남은 칸 선 색 · 탈락 칸 빨강과 줄 그은 이름, 상태 한 줄 `코딩테스트 결과를 기다리고 있어요`, 다음 날짜 `11월 19일 (목) 발표 예정` + `D-2`)이고 머리 오른쪽 `날짜 보기` · `접기`로 펼칩니다. 펼친 목록에는 ` · 합격` · ` · 불합격` · ` · 결과를 기다리고 있어요`, 지원자의 모집 줄에는 ` · 지원했어요`가 붙고 탈락 뒤 단계는 흐립니다. 확정된 참가자(모든 단계 통과)에게는 없습니다. 단계가 하나면 막대 없이 `승인 대기`.
  * 일정: `활동` 배지 아래 개강 → 활동 일정(반복은 `매주 월·화·수·목·금 10:00 ~ 18:00`, 반복 일정이 하나면 이름이 `정규 일정`) → 수료, 온라인 링크가 있으면 `{일정} 온라인 링크`. 선발 중인 지원자에게는 `합격하면 일정이 내 캘린더에 자동으로 들어가요`. 반복 글자는 디자인 시스템 `formatRepeat`와 같게 앱이 짓습니다(공용 코어에 없음).
  * 트랙 고르기(`trackChoice.required`): 트랙을 고르기 전(`datesHidden`)이면 단계 이름 `서류 → 코딩테스트 → 면접`과 `트랙을 고르면 일정을 볼 수 있어요` · `트랙 고르기`. 시트 `트랙 고르기`는 구분마다 묶음, 고른 줄은 민트 면과 라디오, 지원자의 트랙에 `내 트랙`, 모두 골라야 `일정 보기`. 고르면 카드 위에 `서울 · AI 과정 … 바꾸기 ›` 줄. 고른 트랙은 UserDefaults `dearby-tracks-{활동 id}`에 기억합니다. 어느 트랙으로 받는지는 웹과 같습니다(이 화면에서 고른 것 → 로그인했으면 내 기록의 구분, 담지 않은 활동이면 기억한 것 → 로그아웃이면 기억한 것). 머리의 구분 메뉴(장소 · 자격 등 해석)와는 따로입니다(웹도 따로).
  * 홈의 지원 중 카드는 선발 일정 막대를 그립니다([홈의 내 활동](#홈의-내-활동시안-23)).
  * 가짜 상태: `DEARBY_FIXTURE_TIMELINE=visitor|selecting|failed|confirmed|hidden`(활동 상세 · `DEARBY_FIXTURE_SCREEN=activityTimeline`(이 묶음만, `DEARBY_FIXTURE_EXPAND=1`이면 펼침) · `trackSheet`). 주지 않으면 옛 일정 묶음입니다.
* 선발 결과(계약 02 "본인 기록", 2026-11-17): 지원함에 담은 외부 활동(`joinMode` `EXTERNAL`)이면 선발 과정 · 일정 다음에 `선발 결과` 묶음을 둡니다. 내 기록(`GET /v1/my-activities/{id}`)의 해석된 선발 일정 가운데 합격 · 불합격 선택지가 있는 것마다 `합격` · `불합격` 단추(고른 것은 청록 채움, 다시 누르면 지움)와 남긴 단계의 `본인이 기록함` 배지, 아래 `결과는 내가 남겨요. 주최 측이 확인한 것은 아니에요`. 단추는 선택지를 종류(`PASSED` · `FAILED`)로 찾아 `PUT /v1/stage-records/{scheduleId} {statusOptionId}`, 지우기는 `DELETE`이고, 돌려받은 내 활동으로 상태를 바꾼 뒤 타임라인을 다시 받습니다. 409 `NOT_APPLIED` · `STAGE_NOT_IN_MY_SCHEDULES`는 토스트로 알립니다. 시스템 알림 `STAGE_QUESTION`의 `통과` · `탈락` 행동(카테고리를 등록해 둠)도 같은 요청을 보내고 활동 상세를 엽니다. 가짜 상태 `DEARBY_FIXTURE_MINE=applied`(첫 활동을 지원함으로 담은 모습, 서류는 합격으로 기록됨). 수집 정보에 단계가 없을 때 본인이 단계를 더하는 것은 서버에 없어 넣지 않았습니다.
* 수료(서버 participation.md "수료", 2026-11-17): 내 활동 응답의 `completion`이 있으면 홈 · 참여 이력 · 내 프로필의 활동 행에 `수료 11월 17일 (화)` 줄(본인 기록이면 ` · 본인이 기록함`), 활동 상세의 선발 결과 다음에 `수료` 묶음(날짜 · `본인이 기록함` 또는 `주최 측이 표시함`). 수집한 활동(`EXTERNAL`)을 지원함에 담은 참가자(`selectionStatus: DONE`)이고 이벤트가 아니면 `수료로 기록`(`PUT /v1/my-activities/{id}/completion`)과 `수료 기록 지우기`(`DELETE`). 가짜 상태 `DEARBY_FIXTURE_MINE=completed` · `DEARBY_FIXTURE_SCREEN=completion`.
* 챕터와 과제(계약 02 "챕터와 과제", 서버 assignment.md, 시안 Curriculum · CurriculumPast · Assignment, 2026-11-17): 챕터나 과제가 있으면 시간표 다음에 `커리큘럼` 묶음(챕터가 없으면 `과제`, `CurriculumSection`). 맨 위 `지금 할 일`(`3주차 · 트랜잭션 과제 3개 중 1개를 냈어요` + 가장 가까운 마감의 남은 날) → 챕터마다 누르면 펼치는 줄(지금 챕터만 처음에 펼침: 오늘이 기간 안인 챕터, 없으면 다음에 시작하는 챕터. 지난 챕터 `과제 n개 냈어요`, 앞으로의 챕터는 시작 날짜, 지금 챕터는 기간과 `지금`) → 펼치면 속한 일정과 마감이 같은 과제 덩어리(`과제 3개 마감` · 마감 · `n개 냈어요` · `D-5`)와 과제 줄(`아직 안 냄` · `냈어요` · `늦게 냈어요` · `내지 않았어요`). 챕터에 들지 않은 과제는 `챕터 밖의 과제`. 과제는 확정된 참가자에게만 옵니다(`GET …/assignments`, 아니면 챕터만).
  * 과제 시트(`AssignmentSheet`): 챕터 · 제목 · 남은 날 · 상태, 마감 · 기간, 할 일, 내는 방법(`마감 전에는 몇 번이든 다시 낼 수 있어요.`), 내가 낸 것, 링크 3개(https) + 메모 500자로 `내기` · `다시 내기`(`PUT /v1/assignment-submissions/{id}`)와 `낸 것 거두기`(`DELETE`, 확인). 409 `ASSIGNMENT_CLOSED` · `ASSIGNMENT_NOT_OPEN`은 시트 안에 알립니다. 마감이 지났고 늦은 제출을 받지 않으면 내기 칸이 없습니다.
  * 과제 알림(`ASSIGNMENT_POSTED` · `ASSIGNMENT_DUE`)을 누르면 활동 상세를 열고 `data.assignmentId`의 과제 시트를 띄웁니다. 호스트 편집 · 제출 현황은 앱에 넣지 않았습니다(웹 · 어드민).
  * 가짜 상태: `DEARBY_FIXTURE_SCREEN=curriculum` · `assignment`(+ `DEARBY_FIXTURE_ASSIGNMENT=as-4`). 웹에는 아직 같은 화면이 없어(2026-11-17 origin/main) 문구는 계약 · 시안을 따랐습니다.
* 참가자 목록(계약 02 "참가자 목록에서 공유" · 05 "명함 건네기", 서버 contact-share.md, 2026-11-17): 로그인했으면 `GET /v1/my-activities/{id}/contact-share`를 묻고, 호스트가 켰고(`enabled`) 내가 확정된 참가자(`participant`)면 시간표 다음에 `참가자` 묶음(`참가자 목록 ›`, `목록에 내가 보여요` · `목록에 나 보이기가 꺼져 있어요` · `목록이 닫혔어요`)을 둡니다. 돌아올 때마다 다시 묻습니다.
  * 목록 화면(`ParticipantListView`, `ContactListStore`): 맨 위 `목록에 나 보이기` 스위치(켜기 `PUT`, 끄기 `DELETE`)와 닫히는 날 · 본인 기록 안내. 켤 때는 늘 알림창으로 묻고(닫는 쪽이 기본, 계약 "켤 때 이 사실을 알립니다": 사본이 남을 수 있음, 바깥 신청 활동이면 목록에 `본인이 기록함`이 함께 보인다는 것), 처음 들어왔는데 꺼져 있으면 한 번 저절로 묻습니다(서버 contact-share.md "처음 들어가면 묻기", #268: 내 공유 상태의 `asked`로 정하고, `나중에`는 `PATCH …/contact-share {asked: true}`, 켜기 · 끄기는 서버가 함께 남긴다. 기기를 바꿔도 다시 묻지 않는다).
  * 사람마다 머리 줄(사진 · 닉네임 · @핸들 · 공개 프로필 요약(목록 줄에 실려 오는 `bio` · `employmentStatus` · `currentJobs` · `desiredJobs` · `jobSeeking`으로 직업 요약, 없으면 소개 첫 줄, #265) · `받은 명함` · `본인이 기록함` 배지)과 `명함 주기` 칸. 머리 줄은 받은 명함이 있으면 받은 명함 상세, 없으면 공개 프로필로 갑니다.
  * `명함 주기` 칸은 받은 명함 상세의 `나도 명함 주기`와 같은 부품(`GiveCardPanel`)입니다: 나갈 명함 이름(`GET /v1/cards/suggested?activityId=`, 줄에서 `바꾸기`로 고르면 그 명함) → `명함 주기`(`POST /v1/activities/{id}/card-gifts {handle, cardId?}`, 직접 고르지 않았으면 `cardId` 없이). 건넨 뒤에는 `업무용 명함을 줬어요`와 `바꾸기`(같은 POST에 `cardId`) · `거두기`(`DELETE /v1/given-cards/{id}`, 확인). 건넨 명함의 이름은 목록 줄의 `givenCardName`입니다(#265, 줄마다 프로필 · 건넨 명함을 따로 부르지 않는다).
  * 409 `CONTACT_SHARE_OFF` · `CONTACT_LIST_CLOSED` · `CONTACT_SHARE_DISABLED` · `NOT_PARTICIPANT`는 목록 자리의 안내로, 404 `CONTACT_NOT_IN_LIST`는 그 줄을 빼고 토스트로 알립니다.
  * 가짜 상태: `DEARBY_FIXTURE_SCREEN=participants`(+ `DEARBY_FIXTURE_SHARE=off|closed|empty|none`). `activityOpen`에도 `참가자` 묶음이 보입니다.
* 관련 활동(계약 02 "관련 활동", 서버 activity.md "관련 활동", 2026-11-17): 활동 응답의 `related`가 있으면 머리 바로 아래에 `관련 활동` 한 칸(`RelatedActivitySection`). 활동을 가리키면 그 활동, 시리즈를 가리키면 `○○ 시리즈 · 지금 회차`와 서버가 고른 지금 회차이고 누르면 그 활동 상세로 갑니다(시리즈에 회차가 없으면 `아직 열린 회차가 없어요`와 시리즈 화면). `sameHost`가 false면 `회원이 연 활동` 배지와 `○○ 측이 운영하지 않는 활동이에요`를 답니다. `related`의 모양이 달라도 활동 전체는 읽습니다.
  * 거꾸로 이 활동(과 이 활동의 시리즈)을 고른 활동은 `이 활동과 이어진 활동`(`GET /v1/activities/{id}/related-activities`), 프로그램 화면에는 활동 묶음 다음에 `이 시리즈와 관련된 활동`(`GET /v1/programs/{id}/related-activities`)으로 보입니다(`RelatingActivitiesSection`). 같은 호스트가 아니면 줄에 `회원이 연 활동` 배지. 비었거나 받지 못하면 묶음이 없습니다.
  * 자격 제한(`eligibility`)은 서버가 늘 `NONE`이라 그리지 않습니다. 고르기 · 끊기(호스트 동작)는 앱에 넣지 않았습니다.
  * 가짜 상태: `DEARBY_FIXTURE_SCREEN=related`(두 묶음만) · `activityOpen` · `program`(SW 마에스트로 시리즈 화면, 가짜 프로그램과 활동 줄로 그림).
* 앱 참여 신청(서버 participation.md "앱 참여 신청" · "지원서 질문과 답변", 활동 API "트랙 설정", 계약 02 "신청의 상태" · "참가자의 트랙을 정하는 방식", 웹 docs/flows/hosting.md 참여 막대와 같은 글, 2026-11-17): `joinMode`가 `INSTANT` · `APPROVAL`이면 아래 버튼 자리가 참여 막대(`features/join-activity/JoinBar`)다.
  * 막대: 담지 않았고 모집 중이면 `참여하기`(바로 참여) · `참여 신청`(개설자 승인), 아니면 누를 수 없는 `모집 예정` · `모집 마감`. 대기 `승인 대기 중`, 승인 `참여 확정`(수료면 `수료했어요`), 거절 `참여하지 못했어요` · (모집 중이고 승인 방식이면) `다시 신청`. 신청한 뒤에는 `지원서`와 `신청 취소` · `참여 취소`(알림창 "취소하면 이 활동의 내 기록이 지워져요. 낸 지원서도 함께 지워져요", `DELETE /v1/my-activities/{id}`). 큰 글씨에서는 단추가 상태 글 아래로 내려간다. 로그아웃이면 로그인 시트, 프로필이 없으면 프로필 만들기를 먼저 연다. 개설자인지는 앱이 묻지 않아 개설자에게도 막대가 보인다.
  * 신청 시트(`ApplySheet`): "지원할 때 고름"(`mode` `APPLY`) 구분마다 트랙 하나(정원을 둔 트랙은 `정원 30명`) → 지원서 질문(짧은 답 · 긴 답 · 하나 고르기 · 여러 개 고르기 · 링크, 필수는 `필수`) → `개설자에게 이름 · 핸들 · 사진과 답이 보여요` → `신청`(바로 참여는 `참여`). 제목은 질문이 있으면 `지원서`, 없으면 `참여를 신청할까요` · `참여할까요`. 칸의 문제는 그 칸 아래(`꼭 답해 주세요` · `https로 시작하는 주소를 넣어 주세요` · 글자 수), 고르지 않은 구분은 머리 옆 `골라 주세요`. `POST /v1/activities/{id}/applications {trackIds, answers}`. 질문은 `GET …/questions`(토큰 없이)를 받은 뒤에만 시트를 연다. 팀으로 지원하기는 트랙 묶음과 지원서 사이에 묶음(`extraSections`)으로 더한다.
  * 정원: 서버가 남은 자리를 주지 않아 찬 트랙을 미리 알 수 없다. 409 `TRACK_FULL`이면 본문의 `trackName`으로 `서울 정원이 찼어요. 다른 트랙을 골라 주세요`(이름이 없는 옛 서버는 `고른 트랙의 정원이 찼어요. 다른 트랙을 골라 주세요`, 웹 join-flow와 같은 글)를 시트 아래에 두고, 본문의 `trackId`(옛 서버는 `detail` 끝의 id)를 `정원이 찼어요`로 표시해 고를 수 없게 한다. 오류 본문은 `ProblemDetail`의 `trackId` · `trackName`으로 읽고, 머리의 구분 메뉴로 트랙을 바꿀 때 · 팀으로 지원할 때의 같은 오류도 이 글이다. 그 밖의 실패는 웹과 같은 글(`FULL` "정원이 찼어요", `RECRUITMENT_NOT_OPEN` "모집 중이 아니에요" 뒤 활동을 다시 받음, `APPLICATION_REJECTED`, `APPLICATION_DECIDED`, `ANSWER_REQUIRED`는 그 칸에 "꼭 답해 주세요").
  * 내 지원서(`MyApplicationSheet`, `GET /v1/my-applications/{id}`): 고른 트랙 · 낸 답. 모집 중이고 대기 · 승인이면 `트랙 바꾸기`(답은 그대로, 계약 "모집 마감 전까지 지원자가 바꿀 수 있습니다"), 대기이고 모집 중이면 `답 고치기`. 토스트 `참여를 신청했어요` · `참여가 확정됐어요` · `트랙을 바꿨어요` · `지원서를 고쳤어요`.
  * 구분 카드의 트랙 이름 뒤 `· 정원 30명`, 일정 보기용 트랙 고르기 시트에도 정원 줄.
  * 다른 트랙의 일정 가리기(`hideOtherTracks`): 서버가 확정된 참가자에게 이미 걸러 주므로 화면은 빈 자리를 따로 두지 않는다. 확정된 참가자는 가린 구분을 일정 보기에서 바꿀 수 없다: 그 구분뿐이면 고른 트랙 줄에 `바꾸기` 대신 `호스트가 다른 트랙의 일정을 가렸어요`, 섞여 있으면 시트에서 그 구분은 내 트랙만 보이고 바닥에 `호스트가 다른 ○○의 일정을 가렸어요`.
  * 가짜 상태: `DEARBY_FIXTURE_SCREEN=activityOpen DEARBY_FIXTURE_JOIN=approval|instant`(+ `DEARBY_FIXTURE_APPLICATION=pending|approved|rejected`, `DEARBY_FIXTURE_TRACKS=capacity`), 시트만 `applySheet`(+ `DEARBY_FIXTURE_TRACKFULL=t-seoul DEARBY_FIXTURE_TRY=1`이면 정원이 찬 모습) · `myApplication`.
* 팀(서버 team.md #274~#277 · #279 · #283, 계약 02 "## 팀", 웹 entities/team/lib/messages.ts와 같은 실패 글, 2026-11-17): 앱 참여 활동에서 팀을 받거나(`applyMode` `TEAM` · `EITHER`) 활동 안 팀 꾸리기를 켰거나 내가 팀에 들었으면 상세에 `팀` 묶음(`views/team/TeamSection`)이 있다. 호스트 화면(팀 나누기 · 팀 승인 · 팀 설정)은 앱에 넣지 않았다(웹).
  * 묶음: 지원 방식 줄(`팀으로 지원할 수 있어요 · 2~4명` · `팀으로만 지원해요 · 2~4명` · `활동 안에서 팀을 꾸려요 · 11월 30일 (월)까지`) → 받은 초대 · 내 팀에 온 합류 요청(`○○님이 알파 팀에 초대했어요` · 메시지 · `답하기` → 수락 · 거절과 답 메시지 300자) → 내 팀 줄(팀원 수 · 상태 · `팀장`, 누르면 팀 화면) 또는 `팀 만들기`(이름 30자 · 소개 300자) → 활동 안 팀 꾸리기 기간의 확정된 참가자에게 `팀 찾기`(팀이 없는 참가자의 이름 · 한 줄 소개, 팀 목록과 `합류 요청`)와 `초대 받지 않기` 스위치.
  * 팀 화면(`TeamView`): 이름 · 소개 · 상태(`꾸리는 중` · `지원함` · `활동 중`) · 꾸린 쪽 배지 → 팀원(누르면 받은 명함, 없으면 공개 프로필. 팀장의 ⋯ `팀장 넘기기` · `내보내기`) → 기다리는 초대(`거두기`) → `팀원 초대하기`(지원 전 팀은 받은 명함의 사람이나 핸들, 활동 안 팀은 팀이 없는 참가자) · `이름 · 소개 고치기` · `팀으로 지원`(인원이 맞을 때) · `팀 지원 취소` · `팀에서 나가기`(팀장은 넘길 팀원을 고르고 나가며, 혼자면 `팀 해체`). 지원 전 팀은 팀원 줄 아래에 그 팀원의 연락처(서버 #279 팀원 줄의 `contacts`: 공개한 것과 내게 건넨 명함에 담은 것)를 이메일 · 전화 줄(누르면 복사, ↗ 메일 · 전화)과 메신저 로고 줄로 두고, 팀원을 누르면 `receivedCardId`의 받은 명함(없으면 공개 프로필)을 연다. 보이는 연락처가 없으면 `공개한 연락처가 없어요`, `receivedCardId`가 없으면 `○○님에게는 아직 명함을 받지 않았어요. 명함을 주고받으면 명함에 담은 연락처도 여기에 보여요`와 `명함 주고받기`(QR 탭의 내 QR)를 권한다(웹과 같은 글). 활동 안 · 호스트가 나눈 팀은 연락처가 자동으로 공개되지 않는다고 알린다.
  * 팀으로 지원: 신청 시트의 `extraSections`에 `지원 방식` 묶음(`TeamApplyChoice`: `혼자 지원` · `○○ 팀으로 지원`, 팀으로만 받으면 팀 줄 하나)을 붙이고 `POST /v1/teams/{id}/application`. 참여 막대는 팀으로만 받는 활동에서 팀이 없으면 `팀 만들기`, 팀장이면 `팀으로 지원`, 지원 전 팀의 팀원이면 누를 수 없는 `팀장이 지원해요`. 팀으로 낸 신청의 트랙 · 답은 팀장만 바꾼다.
  * 트랙 정원(#277): 활동 한 건의 `tracks[].full`이면 신청 시트 · 머리의 구분 메뉴에서 미리 `정원이 찼어요`로 막는다(지금 내 트랙은 그대로). 409 `TRACK_CHANGE_CLOSED` `모집이 끝나서 트랙을 바꿀 수 없어요. 바꾸려면 호스트에게 요청해 주세요`, `TEAM_APPLICATION` `팀으로 낸 신청은 팀장이 바꿔요`.
  * 관리하는 활동(`GET /v1/activities/{id}/my-permissions`에 `activity.edit`, 웹과 같은 판정)이면 참여 막대 대신 `내가 관리하는 활동이에요. 신청자 관리는 웹에서 해요`. 막대가 없어 취소할 곳이 없던 틈은 행동 줄의 담기 칸이 메운다(웹 #292와 같다): 관리하는 사람이 앱 참여 활동(`INSTANT` · `APPROVAL`)에 신청한 기록이 있으면 담기 칸이 꺼지지 않고 메뉴가 안내와 취소를 맡습니다. 대기는 `참여 신청한 활동이에요. 취소는 여기서 해요` + `신청 취소`, 확정(바로 참여)은 `참여가 확정된 활동이에요. 취소는 여기서 해요` + `참여 취소`(막대와 같은 알림창 `취소하면 이 활동의 내 기록이 지워져요. 낸 지원서도 함께 지워져요` → `DELETE /v1/my-activities/{id}` → 토스트 `신청을 취소했어요` · `참여를 취소했어요`, 실패하면 실패 토스트), 거절은 `참여하지 못한 신청이에요`만, 팀으로 낸 신청은 `팀으로 지원한 활동이에요. 취소는 팀 화면에서 해요`. 막대가 있는 사람은 담기 칸이 지금처럼 상태만 보입니다. 가짜 상태 `DEARBY_FIXTURE_SCREEN=activityOpen DEARBY_FIXTURE_JOIN=approval DEARBY_FIXTURE_APPLICATION=pending|approved|rejected DEARBY_FIXTURE_HOST=1`.
  * 수집한 활동의 팀(서버 team.md "수집한 활동의 팀", #283, 웹 docs/flows/team.md와 같은 글): 바깥 신청 활동(`EXTERNAL`)도 상세에 `팀` 묶음이 있고 모집 마감 전이면 누구나 `팀 만들기`(팀 설정 없이 지원 전 팀, 안내 `지원은 바깥 사이트에서 하고, 지원함 · 합격 · 불합격은 팀장이 팀의 기록으로 남겨요`). 팀 응답의 `selfRecorded`면 팀 화면에 상태 배지 · `팀으로 지원`이 없고 팀원 다음에 `팀 기록` 묶음이 있다.
    * 팀장: `지원함` `남기기`(남긴 뒤 `다시 남기기`, `PUT /v1/teams/{id}/record {trackIds}` — 팀장 자신의 고른 트랙) → 지원함이면 `단계 결과`(선발 단계마다 `합격` · `불합격`, 고른 것을 다시 누르면 되돌리기, 남긴 단계는 `팀 기록` 배지. `PUT …/stage-records {scheduleId, statusOptionId}` · `DELETE …/stage-records?scheduleId=`). 돌려받은 `myActivity`로 내 기록을 바꾸고 토스트 `팀원 n명의 기록에 지원함을 남겼어요` · `팀원 n명의 기록에 '합격'을 남겼어요` · `팀 기록을 되돌렸어요`. `skippedUserIds`가 있으면 묶음 아래 `○○님에게는 남기지 못했어요. 지원함으로 담지 않았거나 그 단계가 고른 트랙에 없어요. 그 팀원이 자기 기록에서 남길 수 있어요`.
    * 팀원: `지원은 바깥 사이트에서 해요. 팀장이 지원함 · 합격 · 불합격을 남기면 내 활동에도 똑같이 남고, 내 기록은 활동 화면에서 따로 고칠 수 있어요`. 나가기 확인은 `나가면 이 팀의 팀원이 아니에요. 내 활동 기록은 그대로예요`.
    * 실패: `NOT_APPLIED` · `MY_ACTIVITY_NOT_FOUND` `지원함을 먼저 남겨 주세요`, `STAGE_NOT_IN_MY_SCHEDULES` `팀장이 고른 트랙에 없는 단계예요`, `APP_JOIN_ACTIVITY` `앱으로 지원하는 활동의 팀은 팀 기록을 남기지 않아요`.
    * 가짜 상태: `DEARBY_FIXTURE_SCREEN=team DEARBY_FIXTURE_TEAM=external|externalMember`(+ `DEARBY_FIXTURE_MINE=applied`면 지원함을 남긴 모습, `DEARBY_FIXTURE_TEAMRECORD=skipped`면 건너뛴 팀원 안내), `teamSection` + `TEAM=externalNone`.
  * 초대 메시지 신고(서버 report.md "팀 초대", #282): 받은 초대 · 내 팀에 온 합류 요청 줄의 `⋯` › `메시지 신고하기`(메시지가 있을 때만). 신고 시트(`ReportSheet`)를 같이 쓰고 제목 `메시지 신고하기`, 안내는 `○○님이 보낸 메시지를 신고하는 까닭을 골라 주세요. 운영팀이 메시지를 함께 살펴봐요`(웹과 같은 글), `POST /v1/reports/team-invitations {invitationId, reason, detail?}`. 되면 토스트 `신고했어요. 운영팀이 살펴볼게요`와, 핸들을 아는 보낸 사람을 아직 차단하지 않았으면 `○○님도 차단할까요`. 409 `REPORT_ALREADY_PENDING` `이미 신고한 메시지예요. 운영팀이 살펴보고 있어요`, 404 `INVITATION_NOT_FOUND` `메시지를 찾을 수 없어요. 팀이 해체됐거나 초대가 사라졌어요`. 신고해도 초대는 그대로다.
  * `팀` 묶음의 시트(답하기 · 팀 만들기 · 신고)와 알림창은 묶음(`Section`)이 아니라 묶음 머리에 단다. 묶음에 달면 줄마다 붙어 서로 막아 시트가 열리지 않았다(가짜 상태에서 확인).
  * 알림 `TEAM_INVITED` · `TEAM_JOIN_REQUESTED` · `TEAM_ASSIGNED` · `TEAM_BELOW_MIN`은 기본 규칙대로 활동 상세를 열고, 받은 초대는 그 상세의 `팀` 묶음에 보인다(`invitationId`로 시트를 바로 띄우지는 않는다).
  * 가짜 상태: `DEARBY_FIXTURE_SCREEN=teamSection|team|teamFind`(+ `DEARBY_FIXTURE_TEAM=leader|member|applied|formation`, `DEARBY_FIXTURE_TEAMINVITE=1`(+ `DEARBY_FIXTURE_TEAMREPORT=sheet|afterReport|answer`: 메시지 신고 시트 · 신고 뒤 차단 묻기 · 답하기 시트). 팀원 하린은 연락처와 받은 명함이 있고 민지는 없다), 관리자 막대 `activityOpen` + `DEARBY_FIXTURE_JOIN=approval DEARBY_FIXTURE_HOST=1`.
* 그리지 않는 것: 소개 글(서버에 칸이 없음), 분야 태그(분야 화면은 서버가 없음), 내 활동에 추가 · 캘린더 연동 · 지도(#19), 선발 결과 선택지(`statusOptions`, 내 활동).

## 프로그램 화면

시안 ⑤ ⑥. `GET /v1/programs/{id}`(머리)와 `GET /v1/activities?programId={id}&size=100`(활동)을 로그인 없이 병렬로 받습니다. 활동을 열면 쓰던 요약의 프로그램(`ProgramDestination.summary`)으로 머리를 먼저 그립니다.

* 머리: 배너(345:170: 시안 틀 폭 353에서 화면 여백을 뺀 비율, 커버를 가운데 기준으로 자름, 없으면 브랜드 색만) → 배너에 걸친 76 로고 → 이름 → 조직 줄 → 종류 줄 → 태그 칩 → 개수 줄(`1 모집 중 0 모집 예정 0 지난 활동`, 서버 `activityCounts`). 마지막에 공식 사이트 줄(`websiteUrl`).
* 조직 줄: 상위 조직이 없으면 `›`이고 누르면 조직 화면, 있으면 `⌄`이고 `Menu`에 이 조직부터 위로의 사슬(최대 5단계, 시안의 규칙이고 서버는 자르지 않는다)이 나와 고른 조직 화면으로 갑니다. 메뉴 항목은 `Button`으로 만들어 `navigationDestination(item:)`으로 같은 스택에 push하는데, 루트의 `for:` 등록과 같은 타입이 겹치면 안쪽 선언이 무시되므로 `PushedProgram` · `PushedOrganization`으로 감싼 값을 씁니다.
* 활동 묶음: 서버가 모집 중 → 모집 예정 → 지난 활동 순으로 한 목록에 이어 주므로 항목의 `recruitmentStatus`로 나눕니다. 모르는 값(`UNKNOWN`)은 지난 활동에 둬서 개수 줄과 어긋나 사라지는 활동이 없게 합니다. 묶음마다 서울 날짜 소제목으로 묶고(모집 중은 마감일, 모집 예정은 시작일, 지난 활동은 서버가 정한 기준일: 활동 끝 → 활동 시작 → 모집 마감 → 모집 시작) 서버 순서를 지킵니다. 비는 묶음은 그리지 않습니다.
* 지난 활동은 서버가 모집이 끝난 활동을 모두(진행 중인 기수 포함, 미래 날짜 소제목이 맨 위에 올 수 있음) 주는 묶음입니다. 가르는 규칙은 서버 결정을 기다리므로 앱이 짓지 않습니다. 행은 모집 줄 · 장소 줄 · 구분 줄 없이 `활동 종료` 줄만 두는데(시안 ⑥), 기준일이 활동 기간의 끝이고 이미 지났을 때만 그립니다(진행 중인 기수에 `종료`라고 쓰지 않으려고).
* 100개를 넘으면(서버 최대) 마지막 행이 나타날 때 다음 쪽을 이어 받습니다. 더 있는지는 받은 쪽이 꽉 찼는지로 정합니다.
* 상태: 불러오는 중은 자리 표시 행, 실패는 `다시 시도` 줄, 프로그램이 없으면(404 · 400) `찾을 수 없는 프로그램이에요` 빈 상태 하나입니다. 활동이 하나도 없는 프로그램은 머리만 보입니다(안내할 동작이 없다).
* 오른쪽 위 `공유하기`(`DetailShareLink`, SF Symbol `square.and.arrow.up`)는 웹 주소 `{DEARBY_WEB_ORIGIN}/programs/{id}`와 `시리즈 이름 · Dearby` 문구를 공유 시트로 내보냅니다(계약 02 "상세의 주소와 공유하기"). 이름을 알기 전에는 단추를 두지 않습니다. 활동 · 조직 · 다른 사람 프로필(`/activities/{id}` · `/organizations/{id}` · `/users/{핸들}`) 상세 툴바도 같은 단추를 씁니다. 주소는 `DetailShareTarget`이 만들고 `DeepLink`가 받는 모양과 같아 앱이 깔린 기기에서는 유니버설 링크로 같은 상세가 열립니다. Debug 빌드는 웹 주소가 localhost라 그 주소를 내보냅니다.
* 팔로우 버튼(서버 #107)은 서버가 없어 그리지 않았고 자리는 로고 줄 오른쪽입니다.

## 조직 화면

시안 ⑦. `GET /v1/organizations/{id}`(머리) · `/programs`(개수 줄과 프로그램 행) · `/children`(하위 조직 행)을 로그인 없이 병렬로 받습니다.

* 머리: 브랜드 색 배너 → 로고 → 이름 → 조직 경로 줄(`삼성 › 삼성전자`: 상위 조직은 청록 글자로 누르면 그 조직 화면, 현재 조직은 굵게) → 개수 줄(`프로그램 수 · 모집 중 · 지난 활동` = `totalCount` · `activityCounts.open` · `closed`, 프로그램 목록의 첫 쪽에서). 조직 응답이 오기 전에는 가진 요약의 이름과 로고만 그리고 경로 줄은 없습니다.
* 프로그램 행(`OrganizationProgramRow`): 종류 라벨 + 64 썸네일, 조직 줄(오른쪽에 모집 중이 있으면 `모집 중 n` 캡슐) → 프로그램 이름 → `최근 활동 2026년 10월`(`latestActivityDate`의 연월). 서버가 최근 활동 순으로 주고, 끝에서 20개씩 이어 받습니다. 서버의 날짜가 오늘이 속한 달 뒤면 `최근`이라 쓰지 않고 `활동 2027년 7월`이라고만 씁니다(없던 일을 지난 일처럼 말하지 않으려고). 누르면 프로그램 화면.
* 하위 조직 행: 로고 또는 첫 글자 썸네일 + 이름, 누르면 그 조직 화면. 한 번에 100곳까지 받고 이어 받기는 없습니다.
* 프로그램이나 하위 조직이 없으면 그 묶음을 그리지 않습니다. 시안 ⑦의 `하위 조직이 없어요` 줄은 누를 곳이 없는 설명이라 뺐습니다.
* 상태와 공유는 프로그램 화면과 같습니다(`찾을 수 없는 조직이에요`, 공유 주소 `/organizations/{id}`). 이동은 값 기반이라 활동 상세 ↔ 프로그램 ↔ 조직 ↔ 하위 조직이 한 `NavigationStack`에서 이어지고, 도착지 셋은 스택 루트에 `dearbyDetailDestinations(zoomSource:)`로 한 번에 답니다.


## 팔로우

계약 `dearby-contracts/product/02-states-policies.md` "팔로우", 서버 [팔로우 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/follow.md)(계약의 "시리즈"는 서버의 프로그램). 웹은 아직 팔로우 문구를 정하지 않아(`docs/flows`에 자리만 있음) 이 앱의 문구가 먼저입니다. 웹이 정하면 맞춥니다.

* 조직 화면 · 프로그램(시리즈) 화면 머리에 팔로우 줄(`FollowRow`): 왼쪽 `팔로워 1,284명`, 오른쪽 `+ 팔로우`(청록 채움) · `✓ 팔로잉`(조작 면). 서버 문서는 "로고 줄 오른쪽"이라 했지만 로고 줄 오른쪽은 배너 아래 38pt뿐이라 큰 글씨에서 겹쳐서, 이름 · 경로 줄 아래 한 줄로 두었습니다(큰 글씨에서는 단추가 글자 아래로 내려옵니다). 페이지 응답이 오기 전에는 그리지 않습니다.
* 누르면 먼저 바꿔 보입니다(`following` 뒤집기 · 수 ±1, `FollowStore`). `PUT`의 응답 `followerCount`로 수를 맞추고 `DELETE`는 본문이 없어 ±1 그대로 둡니다. 실패하면 되돌리고 토스트(`팔로우하지 못했어요. 잠시 뒤 다시 시도해 주세요` · `팔로우를 취소하지 못했어요. …`)입니다. 가는 중에 다시 눌러도 무시합니다.
* 비로그인이면 누를 때 로그인 시트를 올립니다. 로그인 · 로그아웃하면 페이지를 다시 받아 `following`을 채웁니다.
* `following`은 토큰이 있어야 채워져서 `PublicDetailStore`가 로그인했으면 토큰을 붙여 부릅니다(로그아웃 상태이거나 401이면 토큰 없이 다시 불러 화면은 그대로 열립니다). 다른 공개 조회는 그대로 토큰을 붙이지 않습니다.
* 설정 › `팔로우한 곳`(`FollowedPlacesView`, `GET /v1/follows/me`): `조직` · `시리즈` 두 묶음, 최근 순. 줄을 누르면 그 화면, 왼쪽으로 밀면 `팔로우 취소`(확인 없이 `DELETE`, 실패하면 줄을 되돌리고 토스트). 비면 `팔로우한 곳이 없어요`.
* 새 모집 알림(`NEW_RECRUITMENT`, `data.followed` · `programId` · `organizationId`): 누르면 `activityId`의 활동 상세입니다. 알림 목록과 푸시가 같은 `NotificationTarget` 규칙을 쓰고 새로 더한 분기는 없습니다(`activityId`가 있으면 활동). 끄는 곳은 설정 › 알림의 `새 모집 알림` 하나입니다.
* 가짜 데이터: `DEARBY_FIXTURE_SCREEN=organization|program|followedPlaces`, `DEARBY_FIXTURE_FOLLOW=on|anon`, `DEARBY_FIXTURE_FOLLOWS=empty`.
## 색 역할

> 다크 면의 단계(2026-11-16, 디자인 시스템 확정 값): 바탕 `ScreenBackground` `#0F1112` → 카드 면 `Card` `#171A1B`(바깥 0.5pt 흰색 6% 선) → 조작 면 `Control` `#1F2325`(누르는 흰 면: 보조 버튼 · 행동 줄의 칸 · 아이콘 버튼. 바깥 0.5pt 흰색 6% 선 + 위쪽 안쪽 1pt 흰색 8% 선 `ControlHighlight`). 토스트도 `#1F2325`에 흰색 15% 선입니다. 민트 채움 버튼과 켜진 칸에는 위쪽 밝은 선만 더합니다. 묶음(`DearbyGroup`) · 입력 칸 · 칩 · 테두리 배지는 면을 올리지 않고 흰색 8% 선만 쓰고 테두리 배지의 바탕은 투명입니다. 라이트 값은 그대로입니다(조작 면 = 카드 면 = 흰색, 위쪽 선은 투명). 카드는 `dearbyCardSurface()`, 조작 면은 `dearbyControlSurface()`, 위쪽 선은 `dearbyTopHighlight(in:)`입니다. 시스템이 그리는 것(탭 막대 · 내비게이션 막대의 유리, 시트 · 메뉴 · 대화상자의 면, 분할 전환)은 그대로 두었습니다.


`Assets.xcassets`의 색 asset이 라이트(Any)와 다크(Dark)를 함께 가집니다. 다크는 기본으로 시스템 설정을 따르고, 설정 › 화면 모드에서 라이트 · 다크로 고정할 수 있습니다([설정 화면](#설정-화면)). 값은 웹 [디자인 시스템](https://github.com/fixabley/dearby-design-system)의 `src/styles.css`와 같습니다(2026-11-16부터 값의 원천은 웹. [AGENTS.md](AGENTS.md) "디자인"). 코드에서는 `Color(.screenBackground)`처럼 asset 이름으로 씁니다.

| asset | 라이트 | 다크 | 웹 토큰 · 쓰임 |
| --- | --- | --- | --- |
| `ScreenBackground` | `#FFFFFF` | `#0F1112` | background, 화면 바탕 · 목록 줄 · 시트 |
| `Card` | `#FFFFFF` | `#0F1112` | card, 카드 면. 바탕과 같은 색이고 경계는 그림자(라이트) · 0.5pt 테두리(다크) |
| `TextPrimary` | `#111113` | `#F2F4F5` | foreground, 글자 |
| `TextSecondary` | `#6C6C71` | `#9AA3A8` | muted-foreground, 보조 글자 |
| `Divider` | `#D8D8DC` | 흰색 8% | border, 구분선 · 묶음과 선 배지의 1pt 테두리 |
| `AccentColor` | `#007F80` | `#2FB3B4` | accent-foreground, 바탕 · 카드 위 청록 글자와 아이콘. 앱 tint |
| `TealFill` | `#007F80` | `#007F80` | primary, 청록 채움 면(CTA · D-day 배지 · 진행 트랙). 두 모드 같고 흰 글자. 글자색으로 쓰지 않는다 |
| `TealSoft` | `#E2F1F0` | 청록 16% | accent, 민트 면(태그 칩 · 민트 배지 · 빈 상태 원 · 자리 표시 · 트랙의 남은 칸) |
| `MintSolid` | `#E2F1F0` | `#142B2C` | mint, 민트 채움 컨트롤(민트 버튼 · 담긴 담기 버튼). 다크는 뒤가 비치지 않게 불투명 |
| `MintForeground` | `#007172` | `#2FB3B4` | mint-foreground, 민트 면 위 청록 글자(대비 5.01 · 5.83) |
| `Amber` | `#9A5B00` | `#F0B44C` | amber, 호박(선발 중 같은 상태) |
| `Danger` | `#D93025` | `#FF6B5F` | destructive, 탈락 · 오류 |
| `LogoTile` | `#FFFFFF` | `#FFFFFF` | 로고 상자(아래 설명) |
| `CardShadow` | 검정 계열 8% | 투명 | shadow-control, 카드 · 컨트롤 그림자(0 2 14) |
| `CardBorder` | 검정 3% | 흰색 6% | shadow-control의 0.5pt 테두리 |
| `PrimaryShadow` | 청록 25% | 투명 | shadow-primary, 청록 채움 버튼 아래 그림자(0 4 16) |
| `ToastBackground` | 검정 85% | `#0F1112` | toast, 토스트 캡슐 |
| `ToastBorder` | 투명 | 흰색 15% | 다크 토스트의 1pt 테두리 |

* 회색 채움 면은 쓰지 않습니다(웹 `muted` = 바탕색). 옛 `Surface`(#F1F1F4 · #1A1D1F) asset은 없앴고, 구분은 선 · 여백 · 그림자로 냅니다. 시스템이 깔아 주는 회색도 덮습니다: `Form` 바탕(`dearbyForm()`), 목록 줄의 면(`dearbyRowSurface()`. 시스템 기본은 다크에서 순검정이라 바탕 #0F1112와 어긋납니다), 로그인 시트 바탕. 남은 시스템 회색은 내 프로필의 분할 `Picker` 트랙과 `searchable` 검색 칸입니다(네이티브 컨트롤이라 그대로 둠).
* 청록 글자는 놓이는 바탕으로 고릅니다(웹 DESIGN.md "색"): 바탕 · 카드 위는 `AccentColor`, 민트 면 위는 `MintForeground`, 청록 채움 위는 흰색. `TealFill`은 다크 바탕에서 대비가 3.92:1이라 글자색으로 쓰지 않습니다.
* `LogoTile`만 웹과 다릅니다: 웹 Thumbnail의 안쪽 상자는 다크에서 바탕색이지만, 받는 로고 그림에 흰 바탕이 들어 있는 것이 많아 다크에서 어두운 상자 안에 흰 네모가 떠 보입니다(시뮬레이터에서 확인, 2026-11-16). 그래서 두 모드 모두 흰 상자입니다.
* `TextSecondary` 라이트 `#6C6C71`은 흰 바탕 대비 5.22:1, 묶음 면(`GroupFill` `#F1F1F4`) 위 4.63:1입니다(시안 `#86868B`는 3.6:1이라 2026-11-13에 `#6E6E73`으로 바꿨는데 묶음 면 위에서 4.499:1로 4.5에 못 미쳐 2026-11-18 인터페이스 점검에서 `#6C6C71`로 한 단계 진하게 했습니다. 웹은 아직 `#6E6E73`).
* asset 이름을 웹 토큰 이름(`background` · `foreground` · `border` · `destructive`)과 다르게 한 까닭: Xcode가 만드는 `Color(.label)` 같은 심볼이 `UIColor.label`·`UIColor.red`와 겹쳐 컴파일러가 고르지 못하고, `background`는 SwiftUI의 `ShapeStyle.background`와 겹쳐 `.fill(.background)` 같은 곳에서 엉뚱하게 풀립니다. Android·웹과 대응할 때는 위 표의 웹 토큰 열을 기준으로 합니다.
* 그림자 대신 테두리: `dearbyCardSurface()`(`shared/ui/DearbySurface.swift`)가 `CardShadow`와 `CardBorder`를 함께 쓰고, 다크에서는 그림자 색이 투명이라 0.5pt 테두리만 남습니다. 모드를 코드에서 나누지 않습니다(맞춤 대기열 카드의 그러데이션만 `colorScheme`으로 나눕니다: 라이트 `#E3F3F2` → `#F4F8F8`, 다크는 카드 면).
* 스위치는 시스템 `Toggle` 그대로입니다(켬 초록은 웹 success `#34C759`와 같은 iOS 기본값).

## 모서리와 부품

웹 `--radius-*`와 부품의 모양을 `shared/ui`에 한 번씩만 둡니다.

| 값 · 부품 | 모양 | 쓰는 곳 |
| --- | --- | --- |
| `DearbyRadius.mark` 6 | sm | 작은 마크(대기열 커버 더미) |
| `DearbyRadius.control` 12 | md | 썸네일(56~76) · 기본 버튼 · 메뉴 · 목록 묶음 · 입력 상자 |
| `DearbyRadius.cta` 14 | 웹 Button `lg` | 높이 52 고정 CTA와 그 옆 정사각 버튼 |
| `DearbyRadius.section` 16 | lg | 섹션 카드, 96 이상 썸네일 |
| `DearbyRadius.card` 20 | xl | 커버 · 배너 · 카드 |
| `.buttonStyle(.dearby(kind, size:, fillsWidth:))` | `primary` 청록 채움 + 흰 글자(라이트만 청록 그림자) · `mint` 민트 + `MintForeground` · `outline` 바탕 + 글자색 + 카드 그림자. `large` 52/14/17 · `regular` 44/12/15 · `small` 32 캡슐/13 | 고정 CTA(`DearbyBottomCTAButton`), 빈 상태 · 실패의 다시 불러오기, 대기열 행동 줄, 실패 줄의 다시 시도 |
| `DearbyBadge(text, kind:)` | 높이 24 캡슐, 12/700. `primary` 청록 채움 · `mint` 민트 · `muted` 바탕 + 1pt 선 + 보조 글자 | 남은 시간(`primary`), 모집 상태 · `직접 입력`(`muted`), `모집 중 n` · `출시`(`mint`) |
| `DearbyGroup` · `DearbyGroupSection` | 바탕색 면 + 1pt 선 + 모서리 12, 줄 사이 0.5pt 선, 줄 제목 17 · 값 15 | 설정 · 계정 · 권한 · 화면 모드 · 직업 화면 |
| `DearbyEmptyLine` | 56 민트 원 + 26 아이콘 + 17/600 글 | 목록 안의 빈 묶음 |

* 버튼은 캡슐이 아닙니다. 캡슐은 로그인 버튼 · 배지와 칩 · 작은 버튼(`small`)과 아이콘 버튼에만 씁니다.
* 채움 버튼은 `.borderedProminent`를 쓰지 않습니다(tint를 빼먹으면 다크에서 `#2FB3B4`가 됩니다). 면을 직접 칠하므로 눌린 동안은 60%로 흐려지고 꺼지면 50%입니다. `small`은 보이는 높이가 32지만 누르는 자리는 44입니다.
* 웹과 다르게 둔 곳: 프로필 수정의 묶음은 줄을 밀어 지우는 `List`라 선 테두리 없이 바탕색 줄 + 구분선이고(`dearbyInsetList()`), 화면 전체의 빈 상태는 시스템 `ContentUnavailableView`이며, 선 배지의 글자는 500 굵기 글꼴 파일이 없어 700입니다.

## 글자 계층

`dearbyText(_:)`로 웹 디자인 시스템의 글자 계층을 씁니다(`Text("활동명").dearbyText(.headline)`). 새 크기를 만들지 않습니다. `relativeTo`로 Dynamic Type을 따라 커집니다.

| 스타일 | 크기/굵기 | 줄 높이 | 쓰임 |
| --- | --- | --- | --- |
| `title` | 26/700 | 1.22 | 화면 제목 |
| `section` | 22/700 | 1.25 | 섹션 제목 |
| `headline` | 17/600 | 1.28 | 소제목·행 제목·고정 CTA |
| `bodyLarge` | 17/400 | 1.4 | 입력 칸·목록 묶음의 줄 제목(웹 body-lg) |
| `innerTitle` | 15/600 | 1.6 | 행 안 제목·기본 버튼 |
| `body` | 15/400 | 1.6 | 본문 |
| `caption` | 13/400 | 1.4 | 보조(메타 줄·날짜·안내) |
| `controlLabel` | 13/600 | 1.4 | 컨트롤 라벨(작은 버튼·칩·링크) |
| `badge` | 12/700 | 1 | 배지 |
| `micro` | 12/400 | 1.2 | 마이크로(트랙 이름) |
| `microSemibold` | 12/600 | 1.2 | 종류 라벨 |
| `microBold` | 12/700 | 1.2 | 마이크로(현재 단계·진행 일수·알림 수, `LIVE` 알약, 달력의 `+n`). 판단에 쓰는 라벨은 12pt 밑으로 두지 않는다 |

* 줄 높이: `dearbyText`가 글꼴과 함께 줄 간격(`lineSpacing`)을 줍니다. 값은 `크기 × (웹 줄 높이 − 1.193)`이고 1.193은 Pretendard 파일에서 잰 글꼴 자체의 줄 높이입니다(본문 15pt는 약 6.1pt). Dynamic Type 배율을 함께 따릅니다. 줄 간격은 여러 줄일 때 줄 사이에만 더해져서 한 줄짜리 글의 높이는 웹보다 낮습니다(본문 한 줄 약 18pt, 웹 24px): 줄 사이 간격을 여백 값으로 잡아 둔 화면이 많아 한 줄 높이는 바꾸지 않았습니다. 글꼴의 줄 높이가 웹 값보다 큰 배지 · 마이크로는 0입니다.
* `Font.dearby(_:)`는 글꼴만 줍니다. `Text`를 `+`로 이어 붙이거나 조건으로 계층을 고르는 곳에서만 씁니다.
* 웹의 display(34/800)는 쓰는 화면이 없고 800 굵기 파일도 넣지 않아 없습니다.
* 글꼴은 [Pretendard](https://github.com/orioncactus/pretendard) 1.3.9 정적 세 굵기(Regular 400·SemiBold 600·Bold 700)입니다. 가변 글꼴 대신 정적 파일을 쓴 까닭은 SwiftUI `Font.custom`에서 굵기를 고르기 쉽고 설치 크기가 작기 때문입니다(옛 모노레포가 같은 파일로 측정: 정적 3굵기 설치 +4.7MB, 가변 +6.7MB).
* 출처: 옛 모노레포 `shared/assets/fonts/pretendard`의 복사본(npm `pretendard` 1.3.9에서 온 것, SHA-256은 그 폴더 README의 값과 같음). 라이선스 전문은 디자인 시스템 저장소 `static/fonts/pretendard/LICENSE.txt`(SIL OFL 1.1, 예약 글꼴 이름과 Adobe·Inter·M+ 저작권 줄 포함)를 `Dearby/shared/assets/fonts/pretendard/Pretendard-LICENSE.txt`로 그대로 복사했고 앱에도 함께 들어갑니다. 글꼴 파일은 바꾸지 않습니다(OFL은 예약 글꼴 이름 `Pretendard`를 바꾼 파일에 쓰지 못하게 합니다).
* 한국어 줄바꿈(시안은 iOS `hangulWordPriority`로 어절 단위): SwiftUI `Text`에는 `lineBreakStrategy` API가 없어 뼈대에는 아무것도 넣지 않았습니다. macOS SwiftUI에서는 기본으로 어절 단위로 끊기는 것을 확인했지만 iOS는 확인 전입니다. 긴 글이 많은 첫 화면(홈 · 활동 상세)을 실기기로 볼 때 음절 단위로 끊기면 그 문단만 UIKit 래퍼 등으로 해결합니다.

## 큰 글씨 · 동작 줄이기 · 토스트(2026-11-18 인터페이스 점검 반영)

* **접근성 글자 크기(AX1~, `dynamicTypeSize.isAccessibilitySize`)에서는 고정 폭 틀에 글을 가두지 않습니다.** 목록 행(`ActivityRowShell`)은 64 폭 왼쪽 열에 종류 · 상태 · `LIVE`가 들어가지 않아 썸네일만 왼쪽에 두고 셋을 글 열 맨 위 메타 줄로 올립니다(조직 화면의 프로그램 행도 같다). 칩 · 알약(`지금` · `다음` 칩, `LIVE`)은 `minWidth`/`minHeight` + `fixedSize`로 글자와 함께 커지고, 채움 버튼(`DearbyButtonStyle`)은 한 줄 말줄임 대신 여러 줄로 늘어납니다. 옆에 못 앉는 `고르기 ›` · `LIVE` 알약은 글 아래로 내립니다. `WrappingHStack`은 칸 하나가 한 줄 폭보다 넓으면 그 폭을 제안해 안쪽 글이 줄바꿈하게 합니다. `DearbyCountLine`은 항목 안을 한 글로 이어 낱말 단위로만 줄바꿈합니다.
* **크기가 정해진 면은 상한을 둡니다.** 맞춤 대기열 카드(9:16)의 글은 `.dynamicTypeSize(...accessibility1)`까지 키우고, 이유 칩 · 카드 안 칩은 두 줄까지(자르지 않음)입니다. 이유 칩 줄은 높이를 그린 뒤 재서 카드 폭을 줄입니다. 아래 행동 줄은 글이 한 줄에 안 들어가면 아이콘만 있는 줄로 바뀝니다(`ViewThatFits`, 이름은 화면 읽기 이름으로 남음). 모집 예정 · 마감 카드는 단추가 넷이라 중간 단계가 하나 더 있습니다(주된 행동 `열리면 알림` · `시리즈 팔로우`만 글을 남기고 나머지는 아이콘). 일정 달력은 칸이 7등분이라 날짜 · 막대 크기를 `ScaledMetric`으로 키우되 접근성 크기에서는 막대 대신 점 · 개수입니다.
* **동작 줄이기**: 시간표를 열자마자 일어나는 자동 스크롤(`TimetableGridView` · `TimetableAllList`)은 `withAnimation(reduceMotion ? nil : .default)`입니다(내 시간표의 처음 스크롤 · 대기열 넘김 · 소개 화면은 원래 지킵니다).
* **토스트**: 실패 안내(`ToastMessage.failure(_)`)는 6초 떠 있고(성공 2초) 눌러서 바로 닫을 수 있습니다(누르는 자리 44pt). 서버 · 네트워크 오류 문구는 `.failure`로 만들고 성공 문구는 `ToastMessage("…")`입니다.
* **큰 글씨로 화면 캡처하기**: 시뮬레이터에서 `xcrun simctl ui <기기> content_size accessibility-extra-large`(AX3. 보통은 `large`, `accessibility-medium`이 AX1, `accessibility-extra-extra-extra-large`가 AX5)를 주고 앱을 다시 띄웁니다(`SIMCTL_CHILD_DEARBY_FIXTURES=1 …`). 점검 도구 메모: 환경 변수 `DEARBY_FIXTURE_TEXT=large`는 앱 루트의 크기만 바꿔서 **`fullScreenCover`로 뜨는 화면(맞춤 대기열)에는 닿지 않습니다**. 그런 화면은 위 `simctl ui`로 찍습니다. 라이트 · 다크는 `xcrun simctl ui <기기> appearance light|dark`. `simctl`로 누르기가 안 되므로 누르려면 `axe touch -x -y --down` 다음 `--up`(0.1초 사이)을 씁니다(`axe tap`은 SwiftUI 단추에 먹지 않는 일이 있었습니다). 대비는 `TextSecondary`처럼 색을 바꿀 때 그 자리에서 다시 계산합니다(상대 휘도 기준 4.5:1).

## 딥 링크

앱이 받는 주소는 둘이고 같은 경로를 같은 화면으로 잇습니다(`app/DeepLink.swift` → `AppRouter.open(_:)`).

* **유니버설 링크**: `https://dearby.wid.io.kr/…`. Associated Domains(`Config/Dearby.entitlements`의 `applinks:dearby.wid.io.kr`)와 웹의 `/.well-known/apple-app-site-association`(appID `4V9FVN3VQF.io.wid.dearby`)이 맞으면 기본 카메라 · 메모 · 메시지에서 그 주소를 열 때 앱이 열립니다. 앱이 없으면 웹이 열립니다. `onContinueUserActivity(NSUserActivityTypeBrowsingWeb)`와 장면 대리자(`LinkInbox`: 앱이 꺼져 있다가 링크로 켜졌을 때)가 받습니다.
* **`dearby://` 스킴**: 호스트가 첫 조각입니다(`dearby://activities/{id}`). `onOpenURL`이 받습니다.

| 경로 | 가는 곳 |
| --- | --- |
| `/x#<코드>`(명함 QR) | QR 탭으로 옮겨 찍은 뒤와 같이 바로 받고 연락처 탭의 상세로 간다. 로그아웃이면 로그인한 뒤, 프로필이 없으면 만든 뒤에 이어 뜬다. 코드 모양은 공용 코어 `exchangeCodeFromUrl`이 본다 |
| `/claim#<코드>` | 웹에서 가입하지 않고 받아 둔 명함(게스트)을 계정으로 옮긴다: 로그아웃이면 로그인 시트 → 프로필이 없으면 프로필 만들기 → `POST /v1/guest/claims` `{code}` → 연락처 탭에서 `받아 둔 명함 n장을 연락처함으로 옮겼어요`(0장이면 토스트 없이 탭만). 옮기는 동안 `받아 둔 명함을 연락처함으로 옮기고 있어요`, 실패(400 `GUEST_CLAIM_INVALID` 등) `받아 둔 명함을 옮기지 못했어요. 웹의 받은 명함 화면에서 다시 눌러 주세요`. 코드는 메모리에만 두고(로그 · 저장소에 남기지 않는다) 로그인 시트를 로그인하지 않고 닫거나 프로필 만들기를 닫으면 버린다(`GuestClaimCoordinator`). 가짜 상태에서는 `fail`로 시작하는 코드가 실패, `none`으로 시작하면 0장이다 |
| `/activities/{id}` · `/programs/{id}` · `/organizations/{id}` | 그 상세를 루트의 시트로(닫기 버튼, 그 안에서 이어지는 상세는 시트 안에서 push) |
| `/activities/{id}/timetable` | 그 활동의 오늘 "내 일정"(시간표를 루트의 시트로, 여러 날이면 오늘의 쪽). 라이브 액티비티를 누르면 `dearby://`로 온다 |
| `/users/{handle}` | 그 사람의 프로필 시트 |
| `/discover` · `/qr`(옛 `/cards`) · `/contacts` · `/profile` · `/`(`/home`) | 그 탭(QR · 연락처 · 내 프로필은 로그아웃이면 로그인 시트) |
| 그 밖(`/cards/…`, 모르는 경로, 모양이 틀린 id) | 가장 가까운 탭의 첫 화면. Safari로 넘기지 않는다(웹이 다시 앱을 열어 왕복하지 않게) |

* 받는 호스트는 운영 웹(`dearby.wid.io.kr`)과 빌드의 `DEARBY_WEB_ORIGIN` 호스트입니다. Debug 빌드(웹 주소 localhost)도 운영 호스트의 링크를 받지만 API가 다른 서버면 그 코드나 id는 그 서버에 없을 수 있습니다(교환은 `쓸 수 없는 QR이에요`, 상세는 `찾을 수 없는…`). 다른 호스트의 https 주소는 받지 않습니다.
* 같은 주소가 두 길(`onContinueUserActivity`와 장면 대리자)로 함께 와도 1초 안의 같은 주소는 한 번만 엽니다.
* 로그인은 `dearby://` 딥 링크를 쓰지 않습니다. 디스코드의 돌아오는 주소는 `ASWebAuthenticationSession`이 직접 받고 Google의 돌아오는 주소는 `onOpenURL`이 SDK에 넘기며([로그인](#로그인)), 서버의 `dearby://auth/apple`은 Android 웹 방식 전용입니다. GitHub 인가 콜백(`dearby://social-links/…`)은 라우터가 버립니다.
* 확인: 시뮬레이터에서는 `xcrun simctl openurl booted "dearby://x#<코드>"`처럼 스킴 주소로 화면 이동을 봅니다. `https://` 주소는 웹의 연결 파일이 운영에 있어야 앱으로 오고, 없으면 Safari가 엽니다. 개발 중 연결 파일을 바로 읽게 하는 `applinks:…?mode=developer`는 넣지 않았습니다(기기의 개발자 설정 "연결된 도메인 개발"을 켠 기기에서만 뜻이 있고 배포 빌드에서는 무시됩니다. 연결 파일이 CDN에 늦게 반영될 때만 잠깐 넣어 봅니다).

## API 클라이언트

`shared/api`의 `APIClient`가 `URLSession`으로 JSON(camelCase)을 주고받습니다. 경로는 서버 문서와 같게 `/v1/...`을 그대로 적습니다.

```swift
// 로그인한 사용자용 경로는 세션을 거친다(토큰을 붙이고 401이면 refresh)
let profile: MyProfile = try await session.send(APIRequest(method: .get, path: "/v1/profiles/me"))
```

* 오류는 `APIError`입니다. `http(status:problem:)`은 서버 ProblemDetail(`status`·`detail`·`code`)을 담고, 앱은 상태 코드와 `code`로 나눕니다. 네트워크 오류는 `transport`, 본문이 기대와 다르면 `decoding`입니다. 작업이 취소되면 `CancellationError`입니다.
* 모든 요청에 `Accept-Language: ko`를 붙입니다. 서버가 헤더로 직무 · 직급 이름의 언어를 고르고 헤더가 없으면 영어 이름을 먼저 주는데, 앱 문구가 한국어뿐이라 기기 언어를 따르지 않습니다(웹 · Android와 같게).
* 시각은 ISO 8601로 읽고 보냅니다. `2026-11-10T09:07:24.584065+09:00` · `…25.1033+09:00` · `…28Z`(서버 문서 예시의 세 모양)가 모두 읽히는 것을 확인했습니다. 연 · 월(`2025-03`)이나 날짜만(`yyyy-MM-dd`) 있는 칸은 `Date`로 받을 수 없으니 그 모델은 `String`이나 별도 타입으로 둡니다.
* 토큰 보관, 401일 때 refresh 한 번, 동시 요청의 refresh 합치기는 세션(`SessionStore`)이 이 위에 얹습니다([로그인](#로그인)). 로그인·refresh·nonce 요청에는 `accessToken`을 주지 않습니다.
* 로그인이 필요한 호출은 `SessionStore.send`를 거치고, 화면(뷰)에서 `APIClient`를 직접 부르지 않습니다(401 refresh를 한 곳에서 하려고).
* 로그인 없이 부르는 공개 경로(`GET /v1/profiles/{handle}` 같은 것)는 `SessionStore.sendPublic`으로 부릅니다. 로그인한 상태여도 토큰을 붙이지 않습니다: 서버는 공개 경로에서도 잘못됐거나 만료된 Bearer를 401로 거절하고, access token은 1분이면 만료되기 때문입니다.
* `shared/api`의 모델과 클라이언트는 모두 `nonisolated`입니다(중첩 타입도). 이 프로젝트는 기본 격리가 MainActor라 서버 모델이 MainActor에 묶이지 않게 `nonisolated struct … Sendable`로 적습니다.

## 로그인

Apple · Google · 디스코드 세 가지입니다([서버 auth.md](https://github.com/fixabley/dearby-server/blob/main/docs/api/auth.md)). 로그인 시트와 프로필 만들기 시트는 루트(`RootView`)에 하나씩 있고, 아래 화면은 환경 값 `openLogin()` · `openCreateProfile()`로 엽니다. 내 프로필 탭은 로그아웃 상태면 `로그인`을 보이고, 로그인 상태면 프로필과 `로그아웃`을 보입니다([프로필](#프로필)).

| 제공자 | 흐름 | 필요한 설정 |
| --- | --- | --- |
| Apple | 직접 그린 버튼(`AppleSignInButton`). 누르면 `POST /v1/auth/apple/nonce`로 nonce를 받아 해시하지 않고 그대로 넣고 시스템 Apple 창(`@Environment(\.authorizationController)`)을 연다. `{idToken, nonce, code, displayName}`을 보낸다 | Sign in with Apple entitlement. 번들 id가 서버 `APPLE_CLIENT_IDS`에 있어야 한다 |
| Google | 공식 SDK [GoogleSignIn-iOS](https://github.com/google/GoogleSignIn-iOS)(SPM). 버튼을 누르면 `POST /v1/auth/google/nonce`로 nonce를 받아 `GIDSignIn.signIn(withPresenting:hint:additionalScopes:nonce:)`에 넣고, 돌아온 `idToken`과 nonce를 `{idToken, nonce}`로 보낸다(연결은 `POST /v1/identities/google`). 돌아오는 주소는 앱의 `onOpenURL`이 `GIDSignIn.handle(_:)`로 SDK에 넘긴다. 버튼은 SDK의 `GIDSignInButton`이 아니라 우리 `GoogleSignInButton`이다 | `DEARBY_GOOGLE_CLIENT_PREFIX`(iOS 유형 OAuth 클라이언트 id의 `<번호>-<값>`). client id(`<앞부분>.apps.googleusercontent.com`)는 코드가, URL 스킴(`com.googleusercontent.apps.<앞부분>`)은 Info.plist가 이 한 값에서 만든다. 스킴은 Info.plist URL Types로 들어간다. 같은 client id가 서버 `GOOGLE_CLIENT_IDS`에 있어야 한다(ID 토큰의 `aud`) |
| 디스코드 | 같은 브라우저 세션으로 인가 코드 + PKCE(scope `openid identify email`), `{code, codeVerifier, redirectUri}`를 보낸다. 리디렉션은 `discord-<Client ID>:/authorize/callback` | `DEARBY_DISCORD_CLIENT_ID`. 그 리디렉션이 디스코드 포털과 서버 `DISCORD_REDIRECT_URIS`에 있어야 한다 |

* 레포의 xcconfig에는 client id가 비어 있습니다. 이 Mac에서 빌드할 때는 `Config/Local.xcconfig`(Git 제외)에 적고, `Debug.xcconfig`와 `Release.xcconfig`가 모두 이 파일을 있을 때만 읽습니다(Release가 읽지 않아 Release로 설치한 시뮬레이터 앱에서 Google · 디스코드 버튼이 숨겨진 일이 있었습니다). `Local.xcconfig`에 서버 주소도 적었다면 Release 빌드도 그 주소를 쓰니 주의합니다.
* client id는 공개 값이라 `Config/Debug.xcconfig` · `Config/Release.xcconfig`의 빌드 설정으로 받고 Info.plist(`DearbyGoogleClientPrefix` · `DearbyDiscordClientID`)를 거쳐 `SignInProviderConfig`가 읽습니다. 비어 있거나 모양이 틀리면(구글은 숫자·영문·`-`, 디스코드는 숫자) 그 버튼을 숨깁니다. Google은 앞부분이 비어도 Info.plist에 스킴 항목이 `com.googleusercontent.apps.`(자리값)로 들어가 빈 스킴은 생기지 않고, 버튼이 숨어 SDK는 불리지 않습니다(SDK는 스킴이 없으면 예외로 앱을 멈추는데 스킴과 client id가 한 값에서 나와 어긋날 수 없습니다). Debug에서 잠깐 바꿀 때는 `Config/Local.xcconfig`에 같은 이름으로 적습니다.
* 서버가 꺼 둔 제공자(503 `PROVIDER_DISABLED`)는 그 버튼을 숨깁니다. Apple · Google은 누른 뒤 nonce를 받을 때, 디스코드는 마지막 로그인 요청에서 압니다.
* 디스코드 · GitHub: 돌아온 주소는 scheme · `state`(요청마다 32바이트 무작위) · `iss`(있을 때만, RFC 9207)를 확인하고 맞지 않으면 버립니다. `error=access_denied`와 브라우저 시트의 취소는 안내 없이 끝냅니다. 콜백 scheme은 `ASWebAuthenticationSession`이 직접 받으므로 Info.plist에 등록하지 않습니다. 브라우저 세션은 시스템 기본(비임시)이라 제공자 로그인 쿠키를 공유하고, 열 때마다 "로그인하기 위해 … 사용하려고 합니다" 시스템 확인이 뜹니다.
* Google SDK: 취소(`GIDSignInError.canceled`)는 안내 없이 끝냅니다. SDK가 키체인에 남기는 Google 인증 상태는 서버에 ID 토큰만 보내므로 받은 즉시 `signOut()`으로 지웁니다. 옛 방식의 `prompt=select_account`는 SDK에 넣을 방법이 없어서, 로그아웃 뒤 계정 고르기가 어떻게 뜨는지는 실기기 확인 전입니다.
* 로그인 버튼 셋은 보이는 높이 40의 캡슐이고 한 칸은 44입니다(누르는 자리). 높이가 40인 까닭: Apple 지침(HIG "Sign in with Apple")이 제목 크기를 버튼 높이의 43%로 정해서, 40이어야 Apple 버튼의 글자가 Google · 디스코드의 17pt와 같은 크기가 됩니다(56일 때는 Apple만 24pt쯤). Apple 버튼은 시스템 `SignInWithAppleButton`이 아니라 다른 두 버튼과 같은 부품으로 직접 그린 맞춤 버튼입니다(`AppleSignInButton`: Pretendard 17/600, SF Symbol `apple.logo`, 라이트 검정 면 + 흰 글자 · 다크 흰 면 + 검정 글자. 사용자 결정 2026-11-16). HIG의 공식 로고 자산 조건(Apple Design Resources의 로고만 쓴다)과 43% 글자 크기 규칙을 그대로 따르지 않은 맞춤 버튼이며, 심사에서 지적되면 시스템 버튼으로 되돌립니다: 이 버튼을 넣은 커밋(`feat(auth): Apple 로그인 버튼을 직접 그린다`)을 `git revert`하면 `SignInWithAppleButton(.continue)`와 미리 받는 nonce 흐름이 돌아옵니다.
* Google · 디스코드 버튼은 각 회사 지침의 로고와 행동 문구를 씁니다. Google "G"는 Google이 공개한 [signin-assets.zip](https://developers.google.com/identity/branding-guidelines)의 `PNG @4x` 라이트 · 다크 버튼에서 G 영역 80×80만 잘라 낸 그림(옛 모노레포 `shared/assets/prototype/google-sign-in`과 같은 파일, SHA-256 라이트 `232f08aa…1fd2da` · 다크 `778712f3…eacd14`)이고 모서리에 바탕색이 들어 있어 버튼 바탕은 라이트 #FFFFFF · 다크 #131314만 씁니다. 디스코드 심볼은 디자인 시스템 `icons.ts`의 `discord` 경로(디스코드 브랜드 페이지 공식 심볼)를 그대로 옮긴 단색 SVG이고 블러플 바탕 위에 흰색으로 그립니다.

### 세션과 토큰

* `entities/session/SessionStore`가 로그인 상태(`userID`)와 토큰을 가집니다. 화면은 `SessionStore.send`로 로그인한 사용자용 경로를 부르고, 로그인 · 로그아웃도 세션을 거칩니다(`nonce(for:)` · `signIn(_:)` · `signOut()`).
* 토큰은 키체인 한 항목(JSON: access · refresh token, 사용자 id, access token을 새로 받을 시각)에 둡니다. `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`(백업 · 다른 기기로 옮겨지지 않음), iCloud 동기화 · 접근 그룹 없음. 로그나 UserDefaults에는 남기지 않습니다. 앱을 지웠다 다시 깔 때 남은 키체인을 지우는 처리는 넣지 않았습니다.
* access token(1분)은 JWT의 `exp` − `iat`(수명)를 받은 때부터 세어 10초 일찍 먼저 refresh합니다. 서버 시각을 기기 시계와 바로 비교하지 않아 기기 시계가 틀려도 refresh가 잦아지지 않습니다. 그래도 401을 받으면 refresh를 한 번 하고 같은 요청을 한 번만 다시 보냅니다(401은 핸들러에 닿기 전이라 POST도 다시 보내도 됩니다). 403은 그대로 던집니다.
* 여러 요청이 함께 401을 받아도 refresh는 한 번입니다. 진행 중인 refresh를 그때 보낸 refresh token과 함께 두고, 같은 토큰으로 온 요청만 그것을 기다리며, 이미 바뀌었으면 새 토큰으로 바로 다시 보냅니다. refresh는 구조 밖 `Task`라 부른 쪽이 취소돼도 끝까지 가서 회전된 토큰을 저장합니다.
* refresh가 401이면 토큰을 지우고 로그아웃 상태가 됩니다(`SessionError.signedOut`). 네트워크 오류 · 5xx면 토큰을 남기고 오류를 던집니다. refresh가 도는 사이 로그아웃했으면 받은 새 쌍은 쓰지 않고 그 refresh token도 서버에서 무효로 합니다.
* 로그아웃은 이 기기의 토큰을 먼저 지우고 `POST /v1/auth/logout`을 기다리지 않고 보냅니다(실패해도 로그아웃은 됩니다).
* 알려진 한계: 서버가 refresh token을 돌린 뒤 응답을 받지 못했거나 키체인에 쓰기 전에 앱이 끝나면 저장된 옛 토큰은 이미 폐기돼 다음 실행에서 로그아웃됩니다. 서버에 재사용 유예가 없어 앱에서는 막을 수 없습니다.

### 처음 프로필 만들기

* 로그인 직후(로그아웃 → 로그인)에 `GET /v1/profiles/me`가 404 `PROFILE_NOT_FOUND`면 로그인 시트가 닫힌 뒤(`onDismiss`) 만들기 시트를 엽니다. 저장된 세션으로 앱을 시작했을 때는 띄우지 않고 내 프로필 탭의 `프로필 만들기`로 엽니다(웹과 같음).
* 핸들과 이름만 받습니다. 핸들은 소문자로 바꿔 20자까지 받고, 형식(`HandleRule`, 서버 profile.md "핸들")을 먼저 본 뒤 맞으면 입력이 0.3초 멈추면 `GET /v1/profiles/handle/{handle}`로 묻습니다. 쓸 수 있으면 초록 체크, 아니면 칸 아래 안내가 빨강으로 바뀝니다. 이름은 연결된 로그인의 이름(`GET /v1/identities/me`의 `displayName`)으로 미리 채우고 30자(code point)까지 받습니다.
* `나중에`나 아래로 쓸어 닫습니다. 409 `PROFILE_ALREADY_EXISTS`면 다시 불러와 닫습니다.

## 알림과 푸시

서버 [알림 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/notification.md). 서버는 FCM으로 보내고 FCM이 APNs로 넘기므로 앱은 Firebase Messaging(SPM `firebase-ios-sdk`, 제품 `FirebaseMessaging`만)이 준 **FCM 등록 토큰**을 올립니다(APNs 기기 토큰을 그대로 올리면 FCM이 받지 않습니다).

* 토큰(`features/push/PushCenter`): 앱이 켜질 때 알림 대리자를 걸고, `GoogleService-Info.plist`가 앱에 있으면 Firebase를 켭니다. 권한이 있고 로그인했으면 실행마다 `POST /v1/push-tokens {token, platform: "IOS"}`, 받은 `id`(토큰 값이 아님)만 UserDefaults에 둡니다. 로그아웃은 `DELETE /v1/push-tokens/{id}`를 3초까지 기다린 뒤 합니다. 권한이 꺼졌으면 다음 동기화에서 지우고, 탈퇴 · refresh 거절로 세션이 끝나면 이 기기의 id만 지웁니다(서버가 탈퇴 계정 토큰을 지운다). 503 `PROVIDER_DISABLED`면 알림 받기를 숨깁니다. 스위즐링은 끄고(`FirebaseAppDelegateProxyEnabled` NO) `AppDelegate`가 APNs 토큰을 Messaging에 넘깁니다.
* 권한은 알림이 필요한 동작 직후에 묻습니다: "열리면 알림"을 처음 걸었을 때(활동 상세 · 발견), 설정 › 알림의 `알림 받기`. 이미 정했으면 다시 묻지 않습니다.
* 선발 결과(`SELECTION_RESULT`: `data.result` `ADVANCED` · `CONFIRMED` · `REJECTED`)와 과제 알림은 기본 규칙대로 활동 상세를 엽니다.
* 누르면 열 곳(`NotificationTarget`, 목록의 줄과 시스템 알림이 같은 규칙): `CARD_EXCHANGED`는 게스트(`data.guest`)면 QR 탭, `receivedCardId`가 있으면 연락처 탭의 받은 명함, 없으면 상대 프로필(`handle`). 그 밖(`RECRUITMENT_OPENED`, 모르는 종류)은 `activityId`의 활동 상세(시스템 알림은 링크처럼 시트, 목록은 push). 누르면 `PATCH /v1/notifications/{id} {read: true}`. 앱이 앞에 있어도 배너를 띄우고 종 배지를 다시 셉니다.
* 알림 목록(`views/notifications/NotificationsView`, 홈 오른쪽 위 종 · 안 읽은 수 배지 `GET /v1/notifications/me/unread-count`): 보낸 날(서울) 소제목 → 줄(안 읽음 청록 점 · 44 원형 그림 또는 `subject` 첫 글자 · 굵은 `subject` + 나머지 글 · 시각 · 있으면 48 썸네일). 20개씩 이어 받고 id로 겹친 것을 거릅니다. 누른 것만 읽음이고 안 읽은 알림이 있으면 오른쪽 위 `모두 읽음`(`PATCH /v1/notifications/me`, 시안에는 없는 단추). 종류 배지와 행 안 버튼(통과 · 탈락 등)은 보내는 기능이 아직 없어 그리지 않았습니다.
* 설정 › 알림(`NotificationSettingsView`): 권한이 아직이면 `알림 받기`, 꺼져 있으면 `알림이 꺼져 있어요 · 설정 열기`(시스템 알림 설정), 아래 `새 모집 알림` · `선발 결과 묻기` 스위치(`PATCH /v1/notification-settings/me`에 바꾼 칸만). `eventInProgress`는 Android 진행 중 알림 스위치라 iOS에는 그리지 않습니다.
* **실제로 오려면** Firebase 프로젝트에 APNs 인증 키가 올라가 있어야 하고(서버 #100) 서버에 `FCM_SERVICE_ACCOUNT_PATH`가 있어야 합니다. 앱 쪽 Push Notifications는 자동 서명이 `aps-environment`를 받아 들입니다(2026-11-17 Release 기기 빌드의 프로필에 `aps-environment` 확인). 엔타이틀먼트 값은 `development`이고 배포용 내보내기에서 Xcode가 `production`으로 바꿉니다.
* 가짜 상태: `DEARBY_FIXTURE_SCREEN=notifications` · `notificationSettings`(+ `DEARBY_FIXTURE_PUSH=denied`), `DEARBY_FIXTURE_NOTIFICATIONS=empty`. 홈 종 배지도 가짜 목록의 안 읽은 수입니다.
* 선발 결과 묻기 `STAGE_QUESTION`(서버 notification.md "선발 결과 묻기", 2026-11-17부터 실제로 나간다): `data`의 `scheduleId` · `passedStatusOptionId` · `failedStatusOptionId`(탈락 선택지가 없으면 빠짐) · `round`. 시스템 알림 행동 `통과` · `탈락`과 알림 목록에서 아직 읽지 않은 줄 아래의 `통과` · `탈락` · `아직 몰라요`가 실린 선택지로 `PUT /v1/stage-records/{scheduleId}`를 바로 보내고 읽음으로 합니다(선택지가 없던 옛 알림은 내 활동을 물어 종류로 찾는다). `아직 몰라요`는 읽음만(서버가 다음 날 다시 묻는다). 목록에서 답하면 그 자리에 `통과로 남겼어요` · `탈락으로 남겼어요`(Android #147과 같은 동작).
* 지난 활동 추가의 알림 `CONFIRMATION_REQUESTED` · `CONFIRMATION_RESULT` · `PAST_ACTIVITY_REQUEST_RESULT`는 [지난 활동 추가](#지난-활동-추가)에 있습니다(반려는 시스템 알림도 지난 활동 추가를 시트로 엽니다).
* 동아리 등록 요청 결과 `CLUB_REQUEST_RESULT`(`data.result` · `organizationId`): 승인이면 그 조직 화면, 거절이면 설정 › 소속의 내 요청(시스템 알림은 시트로 연다).
* 아직 없는 것: 세션 이동 알림(기기 로컬), 푸시 그림(Notification Service Extension), 앱 아이콘 배지 수.

## 설정 화면

내 프로필 탭 우상단 톱니(`gearshape`, 로그인했을 때)에서 push합니다(시안 ㉗-h · ㉗-hK · ㉗-c · ㉗-c2 · ㉗-e · ㉗-f). 프로필이 없어도 열립니다. 목록은 `ScrollView` 안의 선 묶음(`DearbyGroupSection` · 줄 `SettingsRow`: 회색 채움 없이 1pt 선과 모서리 12, 웹 ListGroup과 같은 모양)이고, 줄은 `Button` · `NavigationLink`라 눌림 표시는 기본 흐림입니다. 안쪽 화면은 탭 막대를 숨깁니다.

| 화면 | 줄 | API |
| --- | --- | --- |
| 설정(`views/settings/SettingsView`) | 사진 · 이름 카드(프로필 수정으로) → 계정 설정 → 환경설정(알림 · 권한 · 화면 모드 값) → 리소스(스토어 리뷰하러 가기 · 지원팀 문의하기) → 로그아웃(확인 대화상자) → 바닥 줄 버전 · 이용약관 · 개인정보 처리방침 · 오픈소스 라이선스 | `POST /v1/inquiries`(문의 시트) |
| 계정(`AccountSettingsView`) | 핸들(시트) → 연결된 로그인(연결 · 해제) → 계정 삭제(확인 대화상자) · 가입일 | `PATCH /v1/profiles/me`, `GET /v1/identities/me`, `POST · DELETE /v1/identities/{provider}`, `DELETE /v1/users/me` |
| 권한(`PermissionsView`) | 캘린더 접근: 지금 상태, 누르면 시스템 설정 | 없음(`EKEventStore.authorizationStatus`로 읽기만) |
| 화면 모드(`ThemeModeView`) | 시스템 · 라이트 · 다크 라디오 줄 | 없음 |

* 연결 추가는 로그인 시트와 같은 증표 받기(`features/auth/CredentialSource`)를 쓰고 `IdentityStore.link`가 `/v1/identities/{provider}`로 보냅니다. Apple은 로그인 시트와 연결 줄 모두 누를 때 nonce를 받아 `@Environment(\.authorizationController)`로 시스템 창을 엽니다. client id가 비어 숨기는 제공자는 연결 줄도 숨기고, 누른 뒤 503 `PROVIDER_DISABLED`면 이 화면 동안 숨깁니다. 연결 · 해제가 끝나면 목록과 프로필(디스코드 연락처)을 다시 불러옵니다.
* 해제는 연결이 둘 이상일 때만 보이고 확인 대화상자를 거칩니다. 서버 409 `LAST_SIGN_IN_METHOD`는 알림창, 404(이미 끊김)는 목록을 다시 불러옵니다. 이 세션을 연 제공자를 해제해도 세션은 유지됩니다(서버 auth.md).
* 탈퇴(`SessionStore.deleteAccount`)는 복구 없음 · 모든 로그인 수단 끊김 · 30일 뒤 파기 · 핸들 2년 못 씀을 알리는 확인(파괴적 역할)을 받은 뒤 `DELETE /v1/users/me`, 204면 `signOut()`입니다. 이미 탈퇴해 refresh가 거절되면(`signedOut`) 성공으로 봅니다. 네트워크 · 서버 오류면 로그인을 유지하고 알림창으로 알립니다.
* 핸들 바꾸기(`features/change-handle`)는 프로필 만들기와 같은 입력 묶음(`entities/profile/HandleFieldSection`)을 쓰고 `MyProfileStore.changeHandle`로 저장합니다. 지금 핸들과 같으면 변경 버튼이 꺼집니다.
* 화면 모드는 `@AppStorage("dearby-theme-mode")`(UserDefaults, 이 기기에만. 토큰이 아님)에 `system` · `light` · `dark`로 두고 `RootView`가 `preferredColorScheme`으로 적용합니다.
* 권한 줄은 허용됨 · 추가만 허용됨 · 허용 안 됨 · 제한됨이면 시스템 설정으로 보냅니다. 앱이 아직 묻지 않았으면(`notDetermined`) 설정 앱에 이 앱의 캘린더 항목이 없어 누를 수 없는 줄입니다. 권한 요청은 캘린더를 쓰는 기능(겹침 확인, [캘린더 구독](#캘린더-구독))이 한다.
* 스토어 리뷰는 `https://apps.apple.com/app/id{DEARBY_APP_STORE_ID}?action=write-review`입니다. 앱 id가 비어 있으면 줄을 숨깁니다(저장소에서 앱 id를 알 수 없었음).
* 바닥 줄 약관 링크는 `DEARBY_WEB_ORIGIN` 기준 `/terms` · `/privacy` · `/licenses`를 브라우저로 엽니다(웹 페이지는 웹 #40).
* 지원팀 문의는 이메일(프로필 이메일 연락처로 미리 채움)과 내용(2000자)을 보냅니다. 입력이 있으면 아래로 쓸어 닫지 못하고 취소가 한 번 묻습니다. 429는 "지금은 문의를 받지 못해요" 안내입니다.
* 알림 줄은 [알림과 푸시](#알림과-푸시)의 설정 › 알림입니다. 로그아웃은 푸시 토큰을 먼저 지웁니다.
* 아직 없는 것: 사용 통계 · 광고 데이터 공유(Q13).

## 신고와 차단

서버 [차단 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/block.md)(#273), 계약 02 "QR 교환"의 "차단한 상대와는 교환되지 않습니다" · "참가자 목록에서 공유"의 "신고 · 차단한 상대에게는 내 카드가 보이지 않습니다".

* 들어가는 곳: 다른 사람 프로필 · 받은 명함 상세의 오른쪽 위 `⋯`, 참가자 목록 머리 줄 오른쪽 `⋯`(로그인했고 내가 아닐 때). 메뉴는 `신고하기`와 `차단하기`(차단했으면 `차단 풀기`)이고 `BlockMenuButton` 하나를 같이 쓴다(웹 docs/flows/cards.md "신고와 차단"과 같은 순서 · 글). 차단 여부는 앱에 하나 있는 `BlocksStore`(`GET /v1/blocks/me`)로 안다.
* 차단하기는 알림창으로 묻는다(`○○님을 차단할까요` · `서로 명함을 주고받을 수 없고, 참가자 목록에서 서로 보이지 않아요. 상대에게는 알리지 않아요.` 줄바꿈 `설정 › 차단한 사람에서 언제든 풀 수 있어요` · `취소` · `차단하기`). 확인 대화상자는 iOS 26에서 붙인 뷰(목록 전체)의 가운데를 가리키는 말풍선이 되어 알림창으로 했다. `PUT /v1/blocks/{handle}` 뒤 토스트 `○○님을 차단했어요`(실패 `차단하지 못했어요. 다시 시도해 주세요`), 참가자 목록은 그 줄을 바로 뺀다. 풀기는 묻지 않고 `DELETE`, 토스트 `○○님의 차단을 풀었어요`.
* 신고하기(`ReportSheet`, 서버 report.md `POST /v1/reports/profiles`): `@핸들 님을 신고하는 까닭을 골라 주세요. 운영팀이 살펴봐요` → 까닭 하나(`나나 다른 사람을 사칭해요` · `스팸이나 광고예요` · `부적절한 내용이 있어요` · `기타`) → `자세한 내용(선택)`(기타면 꼭, 500자) → `신고하기`. 보내는 동안 · 쓴 글이 있으면 쓸어 닫지 못한다. 되면 토스트 `신고했어요. 운영팀이 살펴볼게요`, 아직 차단하지 않은 사람이면 이어서 `○○님도 차단할까요`(`신고와 차단은 따로예요. 차단하면 …`). 409 `REPORT_ALREADY_PENDING` `이미 신고한 사람이에요. 운영팀이 살펴보고 있어요`, 404 `프로필을 찾을 수 없어요. 핸들이 바뀌었거나 탈퇴한 사람이에요`, 그 밖 `신고하지 못했어요. 다시 시도해 주세요`는 시트 안에.
* 설정 › `차단한 사람`(`BlockedUsersView`): 최근에 차단한 순으로 사진 · 닉네임 · @핸들 · 차단한 날과 `풀기`. 비면 `차단한 사람이 없어요`.
* 막힌 요청(409 `USER_BLOCKED`): QR 찍기(같은 코드는 다시 보내지 않는다) · 나도 명함 주기 · 목록에서 건네기 모두 `차단한 사람과는 명함을 주고받을 수 없어요. 설정 › 차단한 사람에서 풀 수 있어요`(웹과 같다). 상대가 나를 차단한 경우는 서버가 못 쓰는 코드(400) · 없는 받은 명함(404) · 목록에 없는 사람(404)으로 답해 기존 문구 그대로다(차단 사실을 드러내지 않는다).
* 참가자 목록 머리 줄은 누르는 곳이 둘(줄 · `⋯`)이라 `NavigationLink` 대신 `.borderless` 버튼 둘과 `navigationDestination(item:)`으로 연다.
* 가짜 상태: `DEARBY_FIXTURE_SCREEN=blockedUsers`(+ `DEARBY_FIXTURE_BLOCKS=empty`), 받은 명함 상세에서 `DEARBY_FIXTURE_SCREEN=received` + `DEARBY_FIXTURE_BLOCK=confirm|report|afterReport`(차단 확인 · 신고 시트 · 신고 뒤 차단 묻기), 줄의 `⋯`는 `participants`.

### 소속

계약 02 "조직"의 "소속" · "동아리" · "조직 페이지", 서버 [소속 인증과 활동 등록 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/affiliation.md)(#264, 2026-11-17). 설정 › 계정 설정 아래 `소속`(`views/affiliation/AffiliationsView`).

* 목록(`GET /v1/affiliations/me` · `GET /v1/club-requests/me`): `이메일로 인증한 소속`(조직 · 상위 경로 · `도메인 · 2027년 11월 17일 (수)까지`, 기한이 지났으면 `기한 지남` 배지와 `다시 인증하면 이어져요`, 30일 안이면 `곧 기한`), 줄의 `…` 메뉴에 `다시 인증` · `지우기`(묻고 `DELETE /v1/affiliations/{id}`), `소속 추가`. `동아리`(참가 기록으로 생긴 소속, 본인 기록이면 `본인이 기록함`), `동아리 등록 요청`(요청마다 `확인하고 있어요` · `등록됐어요` · `등록하지 않았어요`와 거절 까닭, `동아리 등록 요청` 시트).
* 소속 추가(`AffiliationAddSheet` · `AffiliationAddModel`): 조직 검색(직업 화면의 `OrganizationPickerView`, 이름으로 넣기 없이) → 기관 이메일 → 인증 메일 → 메일의 링크로 → `POST /v1/affiliations {organizationId, idToken}`. 메일은 프로필 이메일 인증(웹 docs/flows/contact-verification.md)과 같은 Firebase 이메일 링크인데 앱에 FirebaseAuth SDK를 붙이지 않고 같은 일을 하는 Identity Toolkit REST(`accounts:sendOobCode` · `signInWithEmailLink` · `delete`, `features/affiliation/EmailLink`)를 부릅니다. 키는 푸시와 같은 `GoogleService-Info.plist`의 `API_KEY`이고, 없으면(CI처럼 설정 파일이 없는 빌드) 시작하지 않고 `지금은 소속 인증을 할 수 없어요`(서버 503도 같은 문장).
  * 링크가 돌아오는 주소는 `{DEARBY_WEB_ORIGIN}/verify-affiliation?organizationId=<조직>`(웹 #253과 같은 주소, 웹의 연결 파일에 이 경로가 있다)이고 유니버설 링크로 앱이 받으면(`DeepLink.affiliationLink`) 코드를 꺼내 열린 시트가 잇거나 루트가 시트를 엽니다. 앱이 열리지 않으면 링크를 길게 눌러 복사해 붙여 넣습니다(붙여넣기 단추). 보낸 주소 · 조직은 이 기기에 1시간(UserDefaults `dearby-affiliation-pending`, 다른 계정이 보낸 것은 쓰지 않음), 다시 보내기는 60초 뒤. 링크에 `organizationId`가 있으면 그 조직으로 잇고(이름은 `GET /v1/organizations/{id}`), 이 기기에 보낸 상태가 없으면(웹에서 보낸 링크) 링크를 받은 주소를 물어 `인증하기`로 마칩니다. 가짜 상태에서는 `DEARBY_FIXTURE_LINK=<주소>`로 받은 링크처럼 엽니다.
  * 성공하거나 다시 받아야 하는 오류(도메인이 맞지 않음 · 토큰 만료)면 Firebase 사용자를 지웁니다(웹과 같다). 서버 오류는 문장으로(`ORGANIZATION_NOT_LEAF` 학과처럼 가장 아래 단계를 고르라고, `EMAIL_DOMAIN_MISMATCH`, `ORGANIZATION_HAS_NO_DOMAIN`, `CLUB_USES_PARTICIPATION`, 429 하루 5번).
* 동아리 등록 요청(`ClubRequestSheet`, `POST /v1/club-requests`): 이름(100자) · 소개(1000자, 선택) · 공식 링크(https, 스킴이 없으면 붙임) · 교내 동아리면 대학(조직 검색).
* 조직 화면: 프로그램 묶음 뒤에 `이 조직에 등록된 활동`(`GET /v1/organizations/{id}/registered-programs`, `소속 회원이 연 활동이에요. 조직이 공식으로 주최한 것은 아니에요`), 프로그램 행은 조직 화면의 것 그대로.
* 가짜 상태: `DEARBY_FIXTURE_SCREEN=affiliations`(+ `DEARBY_FIXTURE_AFFILIATION=add|email|sent|club`, 붙여 넣은 링크의 `oobCode`가 `expired`면 만료) · `organizationRegistered`. 가짜 상태에서는 조직 화면의 조직이 연 프로그램 · 하위 조직이 비어 있습니다.
* 확인 못 한 것과 빈 곳: 실제 Firebase 메일과 링크 모양, 실기기에서 `/verify-affiliation`이 앱으로 오는지(앱이 열리지 않으면 붙여 넣기로 잇는다), Firebase 콘솔의 승인된 도메인 · iOS 키 제한, 활동을 조직에 등록하기(호스트 화면은 앱에 없음).

## 프로필

서버 [프로필 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/profile.md) · [프로젝트 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/project.md)를 씁니다. 배치와 규칙은 시안 ㉗-a · ㉗-aK · ㉗-i와 웹(`entities/profile/lib/link.ts`)을 따르고 표현은 iOS 기본 컴포넌트(`List` · `Section` · `Link` · `AsyncImage` · SF Symbols)입니다. 수정은 [프로필 수정](#프로필-수정)에 있습니다.

| 화면 | 보이는 것 | 부르는 API |
| --- | --- | --- |
| 내 프로필 탭(`MyProfileView`) | 머리(이니셜 원 · 이름 · @핸들 · 직업 · 소개 3줄 · 가입 시기) → "연락처" · "SNS" 로고 버튼 줄 → 이메일 · 전화 → 프로젝트. 우상단 `수정`은 프로필 수정, 톱니는 설정. 로그아웃 상태 · 프로필 없음 · 불러오기 실패는 각각 `로그인` · `프로필 만들기` · `다시 불러오기`. 아래로 당겨 새로 고침 | `GET /v1/profiles/me`, `GET /v1/projects/me` |
| 프로젝트 상세(`ProjectDetailView`, 읽기 전용) | 이름 · 기간 → 관련 앱(바깥 링크) → GitHub 저장소(역할 · 확인됨 · 내 커밋 · PR · 이슈 수와 센 날) | 목록 응답에 이미 있어 따로 부르지 않음 |
| 다른 사람 프로필(`PublicProfileView`) | 머리(가입 시기 없음) → 로고 줄 → 이메일 · 전화. 주인이 공개로 켠 항목만 오고 비로그인도 본다 | `GET /v1/profiles/{handle}`(토큰 없이) |

* 다른 사람 프로필 열기: `AppRouter.openProfile(handle:)`이 루트의 시트(`PublicProfileSheet`, 좁은 화면은 쓸어 닫고 넓은 화면에만 닫기 버튼)로 띄우고, 한 탭 안에서 들어가는 화면(참여자 목록 같은 것)은 `NavigationStack`에 `PublicProfileView(handle:)`를 push합니다. `dearby://` 경로는 계약에 아직 없어 `DeepLink` case를 만들지 않았습니다. 형식이 틀린 핸들(`HandleRule`)은 요청 없이 "찾을 수 없는 프로필"입니다.
* 아이콘 줄: 연락처 묶음(디스코드 · LINE · WhatsApp) 다음 SNS 묶음(GitHub · LinkedIn · Behance · Pinterest · Threads · TikTok · Facebook · X · Instagram · Notion, 끝에 사용자가 넣은 링크는 링크 기호)입니다. 메신저 · 통화가 주류면 연락처, 피드에 콘텐츠를 공유하면 SNS이고(2026-11-10 사용자 결정) Instagram은 API에서는 연락처지만 화면에서는 SNS입니다. 항목이 없는 묶음은 라벨도 그리지 않습니다. 분류와 순서는 `ProfileService`(`entities/profile/ProfileLinks.swift`) 한 곳에 있고 종류가 늘면 case 하나를 더합니다.
* 주소는 서버가 아니라 앱이 붙입니다(`ProfileLinks`): 사용자 이름은 `encodeURIComponent`와 같은 규칙으로 인코딩하고 Threads · TikTok은 `@`가 붙습니다. LINE은 `https://line.me/R/ti/p/~{ID}`, WhatsApp은 `https://wa.me/{숫자}`, 디스코드는 사용자 이름 주소가 없어 `externalId`로 `https://discord.com/users/{id}`(id가 없으면 아이콘을 그리지 않음), 이메일은 `mailto:`, 전화는 숫자와 `+`만 남긴 `tel:`입니다. 바깥 링크는 `Link`(시스템 `openURL`)로 열고 Notion과 사용자 링크는 http · https만 엽니다(`URL.web`). 서버 문서대로 이메일 · 전화 · 입력 종류는 본인 확인을 하지 않으니 확인 표시를 붙이지 않습니다.
* 이메일 · 전화 줄은 값을 누르면 복사하고 앱 안 토스트(`dearbyToast`, 성공은 2초)로 "복사했어요"를 알리며, 오른쪽 ↗가 메일 쓰기 · 전화 걸기입니다. 목록 줄 안의 버튼은 `.buttonStyle(.borderless)`로 자기만 눌리게 합니다.
* 내 프로필은 주인이라 직업 · 소개를 공개 여부와 상관없이 모두 보입니다(공개 여부 스위치는 직업은 [직업 화면](#직업), 소개는 [프로필 수정](#프로필-수정)). 모델은 `type`을 문자열로 받아 앱이 모르는 소셜 링크 · 연락처 종류가 와도 프로필 전체가 깨지지 않고 그 항목만 빠집니다.
* 프로젝트 목록은 프로필과 따로 불러옵니다(`ProjectsStore`, 앱 루트가 하나 가지고 내 프로필 탭과 프로필 수정이 함께 씁니다. 로그아웃 · 계정 전환 때 `RootView`가 비웁니다): 목록이 실패해도 프로필은 보이고 `프로젝트를 다시 불러오기`가 나옵니다. 프로젝트가 없으면 묶음 자체를 그리지 않습니다(추가는 프로필 수정에서 하므로 이 화면에는 빈 상태 글을 두지 않음). 행은 이름 · 기간 · 관련 앱 아이콘 3개까지 · 저장소 수(시안 ㉙-u0)이고 누르면 읽기 전용 상세입니다. 역할 · 확인됨 · 기여 수는 시안의 행에 없어 상세에 둡니다. 시안의 분할 전환 활동 | 팔로우 | 프로젝트는 팔로우 서버 API가 없어 `활동 | 프로젝트`만 있고(네이티브 분할 `Picker`, 처음은 활동), 팔로우는 서버 API가 생기면 가운데에 더합니다(#23). 활동 탭은 `GET /v1/profiles/me/activities`(참가자인 활동만, 서버 participation.md)의 두 섹션 `참여 중`(다음 일정이 가까운 순) → `지난 활동`(끝난 날이 최근인 순)이고 순서는 서버가 정합니다. 행은 홈의 내 활동 행(`MyActivityRow`)이며 누르면 활동 상세로 갑니다. 비어 있는 섹션은 그리지 않고 둘 다 비면 `아직 참여한 활동이 없어요` 한 줄입니다(찜 · 선발 중 · 탈락한 활동은 어느 섹션에도 없음). 상세의 관련 앱 줄에는 시안 ㉙-u7처럼 `출시` · `직접 입력` 캡슐이 붙습니다.
* 로그아웃은 설정 화면에 있습니다(내 프로필 탭 우상단 톱니).

### 서비스 로고

로고 12개(`Logo…` asset)는 디자인 시스템 저장소 `src/icons.ts`의 SVG 경로를 그대로 가져왔고(경로와 viewBox 값은 바꾸지 않음) 웹과 같은 24 격자 안 위치(`x · y · 크기`)를 `<g transform>`으로 옮겼습니다. 단색 템플릿으로 라이트 검정 · 다크 흰색(`.primary`)으로 그립니다(각 회사 지침이 흑백만 허용). 디스코드는 로그인 버튼의 `DiscordSymbol`을 같이 씁니다. 출처와 조건은 디자인 시스템 README "서비스 로고"를 따릅니다.

| 로고 | 원천 |
| --- | --- |
| GitHub · Discord · LinkedIn · Pinterest · X | 각 회사가 공개한 공식 자료(디자인 시스템 README의 절별 원천) |
| Instagram · Threads · Facebook · TikTok · Notion · Behance | simple-icons 16.37.0(CC0-1.0)의 경로, 사용자 결정(2026-11-10) |
| LINE · WhatsApp | Bootstrap Icons v1.13.2(MIT)의 경로, 사용자 지시(2026-11-10). 상표 사용 조건은 확인하지 않았습니다 |

LINE · WhatsApp이 요구하는 MIT 고지는 `Dearby/shared/assets/BootstrapIcons-LICENSE.txt`로 앱에 함께 들어갑니다. 상표권은 각 회사에 있고, 회사가 요청하면 그 로고를 내립니다. 로고는 그 서비스의 프로필로 잇는 버튼에만 씁니다.

## 프로필 수정

내 프로필 우상단 `수정`(시안 ㉗-a) 또는 설정 맨 위 사진 · 이름 카드(㉗-h)에서 push합니다(시안 ㉗-b, `views/profile-edit`). 서버 [프로필 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/profile.md) "고치기"를 따르고 웹(`features/edit-profile`)과 같은 뜻으로 저장합니다. 서버 문서와 컨트롤러 · 요청 DTO는 같았습니다.

| 영역 | 동작 | API |
| --- | --- | --- |
| 이니셜 원 | 눌리지 않는다(사진 바꾸기는 업로드가 붙은 뒤) | 없음 |
| 핸들 | 줄을 누르면 `ChangeHandleSheet`(view 계층에서 조립) | `PATCH /v1/profiles/me`의 `handle` |
| 기본 | 이름 * · 직업 · 소개. 이름 · 소개는 작은 라벨 위, 값 아래이고 소개 줄 오른쪽 끝에 공개 스위치(값이 비면 꺼지고 눌리지 않는다). `완료`가 이름 · 소개 · 소개 공개를 한 번에 저장하고 닫는다. `직업` 줄은 값(`조직 · 직무 · 직급 외 N`)을 보이고 [직업 화면](#직업)으로 간다 | `PATCH /v1/profiles/me`의 `name` `bio` `bioPublic` |
| 연락처 | 이메일 · 전화 · 디스코드 · LINE · WhatsApp | `contacts` 배열 |
| SNS | GitHub · LinkedIn · Behance · Pinterest · Threads · TikTok · Facebook · X · Instagram · Notion | `socialLinks` 배열(Instagram만 `contacts`) |
| 링크 | 개인 사이트 · 블로그, 5개까지 | `links` 배열 |

* 항목 묶음은 넣은 것만 줄(아이콘 · 값, 비공개면 자물쇠)이고 아래에 "추가" 줄이 있습니다. 추가 줄은 아직 안 넣은 종류를 `Menu`로 고르고(남은 종류가 하나면 바로 시트) 줄을 누르면 고치기 시트입니다. 줄을 밀면 빨간 `지우기`가 나오고 그것을 누르는 것이 확인입니다. 시트 안의 지우기는 한 번 더 묻습니다.
* 항목 시트는 값 + 공개 스위치 → `추가` · `저장`입니다. 입력이 바뀌면 아래로 쓸어 닫지 못하고 취소가 한 번 묻습니다. 저장은 그 배열만 바로 보내고(화면의 `완료`와 따로) 성공하면 닫습니다. 새로 넣은 항목은 비공개로 시작합니다.
* 편집 화면이라 뒤로 가기를 숨기고 `취소 | 완료`를 둡니다. 쓸어 뒤로가기도 함께 막힙니다. 초안이 바뀌었을 때만 취소가 확인을 묻습니다.
* 서버 규칙: 배열은 통째로 바뀌므로 한 항목을 바꿔도 나머지를 지금의 공개 여부와 함께 다시 보냅니다(`ProfileEditing`). `socialLinks`에서 github, `contacts`에서 discord는 빼고 보냅니다(넣으면 400). 앱이 모르는 종류는 지우지 않고 그대로 돌려보냅니다. 링크와 Notion 페이지 주소는 스킴이 없으면 `https://`를 붙이고(서버는 붙여 주지 않아 400) 링크 고치기 · 지우기는 보내는 순간 주소로 다시 찾습니다. 소개를 비울 때는 빈 문자열을 보냅니다. 옛 자유 글 `job`은 서버가 읽지 않아 보내지 않습니다.
* 입력 정리는 앱이 입력 도중 바로 고칠 수 있는 것만 합니다: 길이(유니코드 문자 수), 소개 3줄, 줄바꿈 · 제어 문자 빼기, 프로필 주소를 통째로 붙여 넣으면 사용자 이름만 남기기(`linkedin.com/in/` 등. 옛 주소 `threads.net/@` `twitter.com/` `line.me/ti/p/~`, Facebook `profile.php?id=`, 퍼센트 인코딩 풀기 포함). 서비스별 사용자 이름 규칙과 LINE 소문자 · WhatsApp 숫자만 같은 정리는 서버가 하고 400의 `detail`을 그대로 보입니다.
* GitHub · 디스코드는 연결돼 있을 때만 줄이 나오고 시트에서 공개 여부만 바꿉니다(`PATCH /v1/social-links/github` · `PATCH /v1/contacts/discord`, 응답이 항목 하나뿐이라 프로필은 로컬에서 치환). 디스코드 연결 · 해제는 설정 › 계정입니다. GitHub는 프로젝트의 저장소 추가에서 연결하며 끊기는 아직 없습니다.
* 저장은 `MyProfileStore.update`가 한 번에 하나만 보냅니다(가는 중이면 `ProfileUpdateError.busy`, 화면도 그동안 입력을 막습니다). 프로필이 바뀔 때마다 세대 번호를 올려 늦게 온 옛 `GET`이 새 프로필을 덮지 않게 합니다.
* 저장 실패 문구(`ProfileSaveFailure`): 네트워크 "인터넷 연결을 확인하고 다시 시도해 주세요", 400 서버 `detail`(없으면 "입력한 내용을 확인해 주세요"), 401 "로그인이 만료됐어요. 다시 로그인해 주세요"(세션이 refresh로 먼저 흡수해 거의 닿지 않고, 끝난 세션은 화면을 닫습니다), 404(프로필이 사라졌거나 GitHub · 디스코드 연결이 끊김)는 프로필을 다시 불러온 뒤 닫습니다(프로필이 없어지면 수정 화면도 닫힙니다), 409 서버 `detail`, 429 "요청이 너무 많아요", 나머지 "저장하지 못했어요. 잠시 뒤 다시 시도해 주세요". 시트 안은 빨간 글과 화면 읽기 낭독, 화면(완료 · 밀어 지우기)은 알림창입니다.
* 아직 없는 것: 사진 바꾸기(업로드 #130), 활동 이력 · 내 정보(시안 ㉗-b의 나머지). 프로젝트는 아래 [프로젝트](#프로젝트)에 있습니다.

## 직업

프로필 수정의 `직업` 줄에서 push하는 화면입니다(`views/profile-job`). 서버 [프로필 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/profile.md) "직업" · [직무 분류](https://github.com/fixabley/dearby-server/blob/main/docs/api/job-category.md) · [조직](https://github.com/fixabley/dearby-server/blob/main/docs/api/organization.md) "GET /v1/organizations"를 따르고, 시안(2026-11-13 직업 섹션 시안)에 맞춰 흰 바탕 + 선 묶음(`DearbyGroup`)으로 그립니다. 고를 때마다 바로 저장하고(프로필 수정의 `완료`와 따로) 가는 중이면 화면을 막습니다.

| 묶음 | 동작 | API |
| --- | --- | --- |
| 지금 상태 · 구직 중 | 메뉴로 재직 · 학생 · 프리랜서 · 무직 · 선택 안 함을 고르고, 구직 중은 지금 상태와 따로 켭니다(재직 + 구직 중은 직업 줄에 "이직 중"). 무직으로 바꿀 때 현직업이 있으면 한 번 묻고 함께 지웁니다(서버 규칙, 취소하면 선택이 그대로) | `employmentStatus` `jobSeeking` (`currentJobs: []`) |
| 현직업 | 줄(`삼성 › 삼성전자` / `백엔드 · 대리`)을 누르면 시트. 5개까지. 무직이면 묶음을 숨김 | `currentJobs`(통째) |
| 희망 직무 | 고른 직무 줄(누르는 곳 없음), `희망 직무 추가`를 누르면 고른 것이 체크된 고르기(5개까지, 체크를 풀어 뺌) | `desiredJobIds`(통째) |
| 공개 | 지금 상태 · 현직업 · 희망 직무 · 구직 중을 함께 공개. 직업이 하나도 없으면 줄을 숨김(서버가 늘 끈다) | `jobPublic` |

* 현직업 시트(`CurrentJobSheet`): 조직 · 직무 줄을 누르면 시트 안에서 고르기 화면이 push되고(그동안 시트는 큰 크기), 아래에 (고치기면 왼쪽 휴지통과) `저장` · `추가`입니다. 조직은 이름 검색(`GET /v1/organizations?q=`, 300ms 멈춘 뒤, 20개씩, 이름 아래 `상위 › 상위 · 지역`)으로 고르고, 목록에 없으면 검색어를 `이름으로 넣기`로 새 조직(`organizationName`, 미확인 조직)을 만듭니다(같은 이름의 결과가 있으면 그 줄은 숨김). 직무는 직무 나무(`GET /v1/job-categories`)에서 이름 · 별칭으로 검색해 하나를 고르고 맨 위 `선택 안 함`으로 비웁니다. 직급은 같은 모양의 직급 나무(`GET /v1/rank-categories`)에서 고릅니다. 조직을 다른 조직으로 바꾸면 직급은 비우고 직무는 둡니다. 서버의 400(같은 조직 · 직무 두 번, 6개째)은 안내문을 시트 안에 그대로 보입니다.
* 직급 고르기(`RankPickerView`): 맨 위 검색(이름 · 별칭, 전체 나무에서 찾고 이름 아래 갈래 사슬) → `선택 안 함` → 조직 id가 있으면 그 조직에서 쓸 직급(`GET /v1/organizations/{id}/rank-categories`)을 먼저 보입니다. 제목이 곧 출처입니다: 조직이나 상위 조직에 붙인 직급이면 `○○에서 쓰는 직급`, 종류 기본값이면 갈래 이름(`회사`)이고 제목은 15/600입니다. 그 아래 `다른 직급`에 나머지 갈래(정부기관 · 대학교 · 학교 · 동아리 …)를 소제목으로 나눠 보입니다. 위 묶음에 나온 줄만 뺍니다: 갈래 전체가 위에 나왔으면 그 갈래가 통째로 빠지고, 조직에 잎 하나(인턴)만 붙었으면 같은 갈래의 나머지 직급(사원 · 대리 · 부장 …)은 남아 그 조직에서도 고를 수 있습니다. 쓸 직급이 없거나(null) 불러오지 못했거나 조직을 이름으로 더하는 중(id 없음)이면 위 묶음 없이 갈래별로 전체를 보입니다. 갈래(맨 위 노드)는 소제목이라 고르지 않고, 자식이 없는 맨 위 노드는 고를 수 있는 줄입니다.
* 현직업은 배열을 통째로 보내므로 한 줄을 바꿔도 나머지 줄의 `organizationId` · `jobId` · `rankId`를 지금 값 그대로 다시 보냅니다(`rankId`를 빼면 직급이 지워집니다). 줄은 보내는 순간의 최신 프로필에서 (조직, 직무)로 다시 찾고(`ProfileEditing`), 이미 없으면 프로필을 다시 불러온 뒤 닫습니다.
* 직업 줄의 글(`ProfileJobText`, 프로필 머리와 프로필 수정이 같이 씁니다): 첫 현직업 `조직 · 직무 · 직급 외 N`(상위 사슬 없음, 학교 안 단위면 `서울대학교 컴퓨터공학부`처럼 학교 이름을 앞에), 구직 중이면 끝에 ` · 이직 중` / ` · 구직 중`, 현직업이 없으면 구직 중 글자만(꺼져 있으면 지금 상태 글자). 분류 이름은 `Accept-Language: ko`로 받습니다(앱 문구가 한국어뿐인 동안 모든 요청에 붙입니다).

## 프로젝트

서버 [프로젝트 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/project.md)와 [프로필 API](https://github.com/fixabley/dearby-server/blob/main/docs/api/profile.md)의 "GitHub 연결" · "GitHub 저장소 목록·가져오기" · "GitHub 기여 수"를 씁니다. 배치는 시안 ㉙-u · ㉙-u2 · ㉙-u8, 동작과 문구는 웹(`features/edit-project`)을 따르고 표현은 iOS 기본 컴포넌트입니다. 서버 문서와 컨트롤러 · 요청 DTO는 같았고, 코드가 문서보다 넓은 곳은 아래에 적었습니다.

| 화면 | 동작 | API |
| --- | --- | --- |
| 프로필 수정의 프로젝트 묶음(`ProjectEditSection`) | 프로젝트 줄(내 프로필 탭과 같은 줄) + `프로젝트 추가`(20개에서 숨김). 줄을 누르면 고치기 시트, 밀면 `지우기`(되돌릴 수 없어 확인 대화상자를 한 번 거침) | `GET /v1/projects/me`, `DELETE /v1/projects/{id}` |
| 프로젝트 시트(`ProjectSheet`) | 이름 → 작업 기간 → 관련 앱 → GitHub 저장소. 만들기는 `추가`, 고치기는 `저장` + 맨 아래 빨간 `프로젝트 지우기`(확인). 폼 통째로 보낸다 | `POST /v1/projects`, `PUT /v1/projects/{id}` |
| 링크로 앱 추가(`AppAddSheet`) | 링크를 넣고 0.4초 멈추면 미리 보기 줄(아이콘 · 이름 · 플랫폼 · 링크 종류 · `출시` · `직접 입력`). 이름이 없으면(Google Play · 웹 · App Store에서 못 찾음) 이름 칸이 나온다. 같은 앱(App Store는 앱 번호, 그 밖은 주소)은 막는다 | `GET /v1/related-apps/preview?url=` |
| 저장소 추가(`RepositoryAddSheet`) | `GitHub에서 고르기`(검색 + 여러 개 체크) / `직접 입력`(`소유자/저장소`). 비공개 · 조직 저장소는 `더 가져오기` | 아래 "GitHub" |

* 작업 기간: 시작 행을 누르면 그 자리에서 연 · 월 휠이 펼쳐집니다. `UIDatePicker`의 `.yearAndMonth`를 감싼 것(`YearMonthWheel`)입니다: SwiftUI `DatePicker`에는 월만 고르는 모드가 없습니다. 시작 기본값은 이번 달, `진행 중` 스위치를 끄면 끝 행이 나오고(처음 값은 이번 달과 시작 중 늦은 쪽) 끝이 시작보다 앞서면 빨간 안내와 함께 저장할 수 없습니다(같은 달은 됩니다). 연도는 2000년부터 올해까지입니다. 펼치기 · 접기는 0.25초이고 동작 줄이기를 켜면 움직이지 않습니다.
* 관련 앱 · 저장소는 시트 위에 시트로 넣고 줄을 밀어 뺍니다(저장해야 서버에 반영됨). 각 10개까지이고 차면 추가 줄을 숨깁니다. 고치기 본문에는 저장된 앱 이름을 늘 함께 보냅니다(이름만 저장된 앱은 이름이 없으면 400). 역할 · 확인됨 · 출처 · 기여 수는 서버가 정하므로 보내지 않습니다.
* 입력이 있으면 아래로 쓸어 닫지 못하고 `취소`가 한 번 묻습니다(`EntrySheetFrame`, 프로필 항목 시트와 같은 틀). 프로젝트 시트와 저장소 추가 시트는 `.large` 하나만 둡니다(링크로 앱 추가는 기본 `.medium` · `.large`). 시트는 연 때의 프로젝트를 들고 있어서 저장 중 다른 곳에서 지워져도 비지 않고, 저장 중 404 · 403이면 목록을 다시 받고 닫습니다. 저장 · 지우기는 한 번에 하나만 가고(`ProjectsStore.isUpdating`, 겹치면 `ProfileUpdateError.busy`) 성공 응답으로 목록을 제자리에서 바꿉니다. 저장이 끝날 때마다 세대 번호를 올려 늦게 온 옛 `GET`이 새 목록을 덮지 않게 합니다. 목록을 아직 못 받은 채 저장하면 저장 뒤 다시 받습니다. 지우기에서 이미 없으면(404) 지운 것으로 봅니다.
* 저장 실패 문구(`ProjectFailure`): 네트워크 "인터넷 연결을 확인하고 다시 시도해 주세요", 400 서버 `detail`(없으면 "입력한 내용을 확인해 주세요"), 401 "로그인이 만료됐어요"(세션이 refresh로 먼저 흡수), 409 `PROJECT_LIMIT_REACHED` "프로젝트는 20개까지 만들 수 있어요", 429, 502(App Store 조회 실패), 나머지 "저장하지 못했어요. 잠시 뒤 다시 시도해 주세요". 시트 안은 빨간 글과 화면 읽기 낭독, 밀어 지우기는 알림창입니다.
* 쿼리 값 안의 `+`는 `APIClient`가 `%2B`로 바꿔 보냅니다(`URLComponents`는 `+`를 그대로 두고 Spring은 공백으로 읽어, 주소가 든 미리 보기 요청이 바뀝니다). `&` · `=`는 `URLComponents`가 인코딩하는 것을 하네스로 확인했습니다.

### GitHub

| 단계 | 흐름 | 필요한 설정 |
| --- | --- | --- |
| 공개 저장소 목록 | GitHub가 연결돼 있으면(프로필 소셜 링크에 github) `GET /v1/social-links/github/repositories?page=`: 최근 push 순, 쪽마다 100개. 검색하는 동안 남은 쪽을 5쪽까지 이어 받고 그 뒤는 `저장소 더 보기`. 이 호출은 앱 설정값이 필요 없다 | 없음(연결만) |
| GitHub 연결 | 연결 안 돼 있으면 `GitHub 연결하고 가져오기`: `ASWebAuthenticationSession`, PKCE, scope 없음, `prompt=select_account`, 리디렉션 `dearby://social-links/github` → `POST /v1/social-links/github {code, codeVerifier, redirectUri}` 뒤 프로필을 다시 받는다 | `DEARBY_GITHUB_CLIENT_ID` |
| 비공개 · 조직 저장소 | 연결된 상태에서 `비공개 · 조직 저장소 더 가져오기`: 같은 PKCE 흐름(GitHub App의 client id, 계정 고르기 없음) → `POST /v1/social-links/github/repositories`. 결과는 목록 맨 위에 합친다(같은 이름은 한 번). 가져온 뒤에는(비어 있어도) 안내 글과 `GitHub에서 저장소 고르기`(설치 화면을 브라우저로 열기)가 나오고, 돌아와서 `다시 가져오기`를 누른다 | `DEARBY_GITHUB_APP_CLIENT_ID`, 설치 화면 열기는 `DEARBY_GITHUB_APP_NAME`도 |
| 기여 수 | 저장소를 넣으면 `POST /v1/social-links/github/contributions`로 센다. 연달아 넣은 것은 1초 모아 한 번에(10개씩 끊음), 서버 제한이 10분에 5번이라서. 줄에 `내 커밋 N · PR N · 이슈 N`, 세는 중 · 세지 못함, 볼 수 없으면(`importRequired`) 가져오기 안내, 얻지 못한 칸이 있으면 `기여 수 세기`. 서버가 센 숫자를 7일 기록했다가 저장할 때 붙이므로 저장 전에 세는 중인 요청을 최대 8초 기다리고(실패해도 저장은 막지 않음, 넘으면 그냥 저장하며 서버 기록은 7일 남아 다음 저장에 붙음) 새로 센 숫자가 있으면 고치기에서 바뀐 것으로 칩니다. GitHub 연결이 없으면 부르지 않습니다 | 없음 |

* 설정 값 세 개는 `Config/Debug.xcconfig` · `Release.xcconfig`에 빈 값으로 있고 Info.plist(`DearbyGitHubClientID` · `DearbyGitHubAppClientID` · `DearbyGitHubAppName`)를 거쳐 `AppConfig`가 읽습니다. 비어 있거나 모양이 틀리면 해당 진입을 숨깁니다: GitHub가 연결돼 있지 않고 `DEARBY_GITHUB_CLIENT_ID`도 없으면 저장소 추가는 `직접 입력`만 보입니다(로그인의 Google · 디스코드 숨김과 같음). 연결돼 있으면 공개 목록은 설정 없이 나오고, `DEARBY_GITHUB_APP_CLIENT_ID`가 없으면 비공개 · 조직 버튼만 숨깁니다. 서버가 꺼 두었다고 답하면(503 `PROVIDER_DISABLED`) 그 시트가 열려 있는 동안 버튼을 숨깁니다.
* 리디렉션 `dearby://social-links/github`는 서버 문서의 앱 예시값입니다. 아래 네 곳이 글자 그대로 같아야 하고, 하나라도 다르면 서버가 400으로 거절합니다. GitHub가 앱 스킴 콜백 주소를 등록받는지는 서버 문서도 확인 전이라 실제 인가로 확인해야 합니다.

| 자리 | 값 |
| --- | --- |
| GitHub OAuth 앱의 Authorization callback URL | `dearby://social-links/github` |
| GitHub App의 Callback URL | `dearby://social-links/github` |
| 서버 `GITHUB_REDIRECT_URIS` · `GITHUB_APP_REDIRECT_URIS` | `dearby://social-links/github` |
| 앱 (`GitHubAuthorization.redirectPath`) | `//social-links/github`(앞에 `dearby:`가 붙는다) |

* 앱이 하지 않는 것: 웹의 "GitHub App 설치 직후 GitHub가 돌려준 code를 PKCE 없이 바로 서버에 보내기"(설치 화면에서 돌아온 code). 설치를 마친 뒤 어디로 돌아오는지는 GitHub App 설정의 첫 번째 Callback URL이 정하고(앱이 정할 수 없음), 설치 주소에 실은 `state`가 설치 뒤 콜백에 그대로 오는지도 서버 문서에 미확인으로 남아 있어서입니다. 대신 설치 화면을 브라우저로 열고 돌아와 `다시 가져오기`로 PKCE 인가를 거칩니다(서버 문서 흐름의 1번 → 2번). 웹 콜백이 첫 번째 주소면 설치 뒤에는 Safari의 웹 페이지에 남고 앱으로는 손으로 돌아옵니다.
* `dearby://social-links/…` 주소는 인증 브라우저 세션이 직접 받습니다. 그래도 `onOpenURL`로 들어오면(설치 화면이 앱 스킴으로 돌려보낸 경우) `DeepLink`가 버려서 1회용 code가 `AppRouter.pendingLink`에 남지 않습니다.
* 인증 브라우저는 비임시 세션이라 열 때마다 "Dearby에서 github.com을 사용해 로그인하려고 합니다" 시스템 확인이 뜹니다(가져오기 · 다시 가져오기마다).
* `response_type=code`도 함께 보내는데(`OAuthAuthorization` 공통 모양) GitHub가 모르는 칸을 무시한다고 보고 확인 전입니다. 돌아온 주소의 `iss`는 있을 때만 `https://github.com`과 견줍니다.
* 서버 코드가 문서보다 넓은 곳: 저장소 목록의 `createdAt`은 코드에서 null일 수 있어(문서는 늘 있다고 적음) 앱은 선택 칸으로 읽습니다(지금은 쓰지 않음). 서버 `origin/main`에는 관련 앱 `iconUploadId`(아이콘 바꾸기, #130)가 더 있지만 이 작업 폴더가 읽은 서버 체크아웃에는 없고, 앱은 쓰지 않습니다.
* 아직 없는 것: 작업 기간 제안(웹은 가져온 저장소의 만든 날 · App Store 첫 출시일로 제안하지만 시안에 없고 웹에서도 사용자 확정 전), App Store Connect · Play Console에서 앱 불러오기(웹 전용), 아이콘 직접 올리기, 프로젝트 순서 바꾸기(서버 API 없음), 다른 사람 프로필에 프로젝트 보이기(서버가 명함 도메인 뒤로 미룸), GitHub 연결 끊기.

## 맞춤 대기열

서버 `GET /v1/discover/queue`(서버 recommendation.md)를 받아 그립니다. 예시 데이터(`QueueSamples`)와 `Queue/` 에셋은 없앴고 Debug 가짜 데이터(`shared/api/DebugQueueFixtures.swift`)만 남았습니다.

* 상태는 앱에 하나인 `MatchQueueModel`(`entities/queue`)이고 `DearbyApp`이 환경으로 줍니다. 진입 카드(`QueueEntryCard`, 홈 · 발견)가 받고(5분 안이면 다시 받지 않음), 전체 화면 커버는 `RootView`에 하나 있습니다. 로그인한 회원에게만 카드가 보이고 계정이 바뀌면 비웁니다. 홈의 카드는 내 활동이 하나도 없을 때만, 발견은 늘 맨 위입니다.
* 카드 하나가 활동 하나입니다(`QueueItem`: `activity` · `program` · `fields` · `reasons` · `bookmarked`(옛 `liked`도 같은 값) · `seen`). 이유 칩은 `reasons`를 받은 그대로(`… 마감`은 깃발, 나머지는 반짝이)이고 카드의 칩은 활동 기간 · 장소 · 이유에 없는 분야입니다.
* 이어 보기는 `seen == false`인 첫 카드부터이고, 모두 봤으면 끝 화면, 오늘 아직 아무 반응도 없고 이번에 처음이면 진입 화면입니다. 위쪽 `3 / 7`은 지금 카드의 자리 / 전체입니다(서버의 `seen + 1`과 같은 곳에서 시작하지만 위로 되돌아가면 그 카드의 자리를 보입니다).
* 카드는 세로 9:16이고 한 장씩 위아래로 넘깁니다: 세로 페이징 `ScrollView`(`scrollTargetBehavior(.paging)` + `scrollPosition(id:)`)이고 마지막 카드 아래 한 쪽이 끝 화면입니다. 쓸기와 `건너뛰기`가 같은 스크롤이고 자동으로 넘기지 않습니다. 동작 줄이기면 움직임 없이 바꿉니다. 넘김이 멈춘 뒤(`onScrollPhaseChange` `.idle`) 앞으로 넘어갔으면 떠난 카드에 3초 안이면 `SKIP_EARLY`, 아니면 `COMPLETE`를 남깁니다. 뒤 카드가 살짝 비치던 그림은 페이징과 맞지 않아 뺐습니다.
* 신호: `POST /v1/me/recommendation-signals`를 순서대로 보냅니다(앞 요청이 끝나면 다음). 관심 없어요 · 지원 자격이 안 돼요 · 이 프로그램 숨기기(같은 시리즈 카드도 함께 빠짐)는 다음 카드로 넘긴 뒤 묶음에서 빼고 전체 · 본 수가 줄어듭니다. 분야 덜 보기는 ⋯ 메뉴에 그 카드의 분야마다 한 줄(`tagId`를 보냄)이고 카드는 남습니다. 단추 이름은 `관심 있어요`(하트, 채워져 있으면 눌러 취소하는 `DELETE …?kind=LIKE`, 넘기지 않음)로 바꿨습니다(계약: 하트는 팔로우와 별개). 카드 전체는 `Button`이라 한 번 누르면 두 번 누르기를 기다리지 않고 바로 열립니다(2026-11-18 점검. 그래서 두 번 눌러 찜은 없앴고 찜은 아래 `찜` 단추와 화면 읽기 동작 `찜`으로 합니다). 카드나 ⓘ는 `OPEN_DETAIL` 뒤 프로그램 화면(`ProgramDetailView`)을 시트로 엽니다(모집 중 행은 시트 안에서 활동 상세로 이어집니다). 실패하면 관심은 하트를 되돌리고 토스트, 카드 빼기는 서버 묶음을 다시 받습니다.
* 끝 화면의 `더 받기`는 `POST /v1/discover/queue/refill`이고 늘 누를 수 있습니다. 응답에 `seen < totalCount`면 본 것으로 세지 않은 첫 카드로 가고, 아니면 `오늘 더 고를 활동이 없어요`입니다. 받지 못하면 `다시 받기`. 닫기 단추는 홈에서 열면 `홈으로`, 발견에서 열면 `닫기`입니다.
* 가짜 상태: `DEARBY_FIXTURES=1`에 `DEARBY_FIXTURE_QUEUE=seen3`(앞 세 장을 본 모습) · `empty` · `fail` · `none`(다음 묶음이 늘 그대로), `DEARBY_FIXTURE_QUEUEFAIL=1`(신호 실패). 신호는 서버로 나가지 않고 `[queue-signal]` 줄을 로그에 남깁니다. 다음 묶음은 처음엔 새 카드 셋, 그다음엔 앞 카드 셋을 `seen: false`로 뒤에 다시 넣습니다.

## 홈의 내 활동(시안 ① 간결 행)

2026-11-17 결정(모든 클라이언트를 NT7 시안 기준으로 다시 만든다)으로 시안 ①의 간결 행입니다. 위에서부터 빠른 단추 `오늘 시간표` → `오늘`(구역 소제목 + 날짜, 오늘 행) → `내 활동 ›`(참여 이력으로) → 날짜 묶음(`오늘` · `내일` · `11월 25일 (수)` … · `날짜 없음`, 계약 02 "내 활동 줄의 날짜 묶음", 2026-11-23) → `지원할 수 있는 활동`입니다. 지원 중 · 참가 중 묶음 제목은 없애고 줄의 상태 글리프로 가릅니다(날짜 묶음 안은 다음 일정이 가까운 순, 지원 중과 참가 중 각각 다섯 줄까지). 시안 맨 위의 `내 활동` 제목과 `QR 교환` 단추는 뺐습니다(계약상 QR은 홈 빠른 단추에서 빠짐). 같은 날의 "평평한 카드 · 23번 카드"는 폐기했습니다.

* 행은 `MyActivityRow`(`widgets/activity-list`) 하나이고 참여 이력 · 내 프로필 활동과 같습니다. 왼쪽 64 폭 열: 종류(아이콘 + 이름 12/600) → 64×64 썸네일(모서리 12) → 상태 글리프 줄(12/700: 빈 원 → 반 찬 원 → 고리 + 점 → 꽉 찬 원) → 오늘 진행 중이면 `LIVE` 알약(`DearbyLivePill` 최소 56×28, 청록 그림자, 글자는 `microBold` 12). 글 열: 16 조직 로고(없으면 민트 면 첫 글자)와 `조직 · 시리즈` 13 보조색 → 활동 이름 17/600 → 정보 줄(굵은 이름표 + 값, D-n은 청록 12/700) → 아래 진행 막대(`MyActivityTrackBar`, 칸 막대 6 + 단계 이름). 줄 사이 선은 글 열(왼쪽 76)부터이고 위아래 여백은 10 · 12입니다. 누르면 활동 상세(기본 push, 오른쪽 꺾쇠는 계약 02의 "누를 수 있음 신호"라 그대로 둠).
* 데이터: 내 활동 `GET /v1/my-activities?status=PARTICIPATING,WAITING,SELECTING&sort=STATUS&size=20`(홈이 스무 건), 오늘 `GET /v1/timetables/me/today`, 과제 `GET /v1/activities/{id}/chapters` · `/assignments`(참가 중 행 다섯 개까지, `MyActivityTasksStore`가 `CurriculumStore`로 받음. 못 받아도 과제 줄만 빠짐). 서버에 없는 값은 없습니다.
* 오늘 행(계약 02 "오늘"): 간결 행 모양에 정보 줄 `오늘 10:00 ~ 18:00` · `장소 서울 강남구`, 글 열(왼쪽 76)에 맞춰 `지금`(민트 칩) · `다음`(선 칩) 줄과 `고를 항목 n개` + 오른쪽 `고르기 ›`, 상태 글리프 아래에 토글인 `LIVE` 알약(끝난 카드에는 없음). 종류 · 썸네일 · 조직 · 상태는 서버 오늘 응답에 없어 내 활동에서 같은 활동을 찾아 쓰고 못 찾으면 이름과 오른쪽 위 `LIVE` 알약만 보입니다. 행은 둘까지.
* 지원 중(`status=SELECTING`, 다음 일정이 가까운 순, 다섯 개까지): 정보 줄 `D-3 · 코딩테스트 발표`(`D-n · 무엇`은 `DayCount`, 14일을 넘으면 날짜, 오늘은 `오늘`). 승인 대기는 글리프가 `승인 대기`입니다. 시안의 오른쪽 `시간표` 타일은 그리지 않았습니다(계약상 홈의 시간표 입구는 빠른 단추 `오늘 시간표`).
* 참가 중(참여 중 · 대기 중 가운데 오늘 행에 나오지 않은 것, 다음 일정이 가까운 순, 다섯 개까지): 정보 줄에 `과제 3주차 4개 중 1개를 냈어요`(지금 챕터의 과제를 셈, 없으면 이 줄 없음)가 더해지고 진행 막대는 지원 · 선발 · 활동 일정 가운데 보이는 4칸(`MyActivityTrack`)입니다.
* 맞춤 대기열 카드(시안 `.qc`: 민트 그러데이션 + 부드러운 그림자): 로그아웃이면 홈에 로그인 안내(`나에게 맞는 활동을 골라 드려요` + `로그인`)로 있고, 로그인했으면 오늘 · 지원 중 · 참가 중이 모두 비었을 때만 있습니다(계약: 제자리는 발견 맨 위).
* 가짜 상태: `DEARBY_FIXTURES=1 DEARBY_FIXTURE_MINE=home`이면 선발 3단계 · 승인 대기 · 과제가 있는 참가 중 · 다음 일정만 있는 참가 중 행이 나옵니다(`shared/api/DebugHomeFixtures.swift`). `DEARBY_FIXTURE_TODAY=none`이면 오늘 행이 없습니다. 맞춤 대기열을 바로 여는 `DEARBY_FIXTURE_QUEUE_OPEN=intro|cards|end`가 있습니다.
## 화면 모양(NT7 시안 기준, 2026-11-17 결정)

2026-11-17 오후 결정으로 같은 날의 "평평하게 · 회색 바탕 · 옅은 카드 면 `#F4F6F6` · 내 활동 23번 카드"를 폐기하고 시안 NT7의 모양을 그대로 따릅니다. 기능 · 문구는 최신 계약입니다.

* **유리**: 탭 막대는 시스템 `TabView`의 iOS 26 Liquid Glass 그대로이고(`tabBarMinimizeBehavior(.onScrollDown)`로 스크롤하면 줄어듦, 시안 ①-s), 내비게이션 막대 항목(종 · 닫기 · 더보기)도 시스템 유리 바탕을 그대로 씁니다. 직접 그리던 `DearbyTabBar`와 `.sharedBackgroundVisibility(.hidden)`는 걷어냈습니다. 맞춤 대기열의 닫기 · 위치 · 더보기 · ⓘ는 `glassEffect`, 하단 고정 막대의 스크롤 가장자리는 `.soft`입니다. 화면 제목은 시안처럼 내비게이션 막대 가운데의 시스템 제목(17/600)이고 `dearbyLeadingTitle`이 이를 맡습니다(이름은 이전 왼쪽 제목의 것).
* **그림자**: 카드 · 조작 면 · 보조 버튼 · 대기열 진입 카드 · QR 면은 부드러운 그림자(`0 2 14 rgba(20,32,31,.08)` → `CardShadow`, `.shadow(radius: 7, y: 2)`)와 0.5pt `CardBorder`(라이트 검정 3%, 다크 흰색 6%)이고 다크는 그림자가 투명이라 테두리만 남고 조작 면 · 보조 버튼 위쪽에 안쪽 흰색 선(`ControlHighlight`)이 얹힙니다. 청록 채움 버튼은 라이트에서만 청록 그림자(`PrimaryShadow`)입니다.
* **바탕**: 라이트 바탕 `ScreenBackground`는 흰색, 카드(`Card`) · 조작 면(`Control`)도 흰색이고 구분은 구분선 목록과 그림자입니다(다크: 바탕 `#0F1112` → 카드 `#171A1B` → 조작 면 `#1F2325`). 줄 묶음 · 입력 칸은 흰 면에 1pt 선입니다.
* **프로그램 · 조직 화면**(시안 ⑤⑥⑦): 묶음(모집 중 · 모집 예정 · 지난 활동 · 프로그램 · 이 조직에 등록된 활동 · 하위 조직 · 관련 활동 · 공식 사이트)은 `ScrollView` 안의 `DearbySectionCard`(흰 면 + 부드러운 그림자, 모서리 16, 안쪽 18/20, 제목 15/600, 묶음 사이 28)에 담고 행 사이 선은 `DearbyCardRowDivider`(글 열부터)입니다. 팔로우 단추는 팔로우 전이 민트(`+ 팔로우`), 한 뒤는 선 단추(`팔로잉`)입니다. 활동 상세는 시안 ③처럼 제목 없이 시스템 유리 뒤로 가기만 두고, 그 안의 일정 · 선발 과정 같은 묶음은 `List`의 소제목 + 구분선 그대로입니다(시안은 카드이지만 줄이 서로 다른 `Section` 수십 개라 카드로 묶으려면 화면 전체를 `ScrollView`로 다시 짜야 해 이번 묶음에서는 하지 않았습니다).
* **묶음 목록 · 분할 전환**(시안 ㉗ · `.igrp` · `.seg`): `DearbyGroup`(설정 · 명함 · 프로필 수정의 입력)은 회색 면(`GroupFill` `#F1F1F4`, 다크 `#171A1B`) 모서리 12에 테두리 없이 줄 사이 0.5pt 선이고, 분할 전환(`DearbySegmentedControl`)은 같은 회색 알약 바닥 위에 고른 칸이 흰 알약(다크 `Control`) + 작은 그림자입니다(칸 높이 38 + 안쪽 3으로 누르는 자리 44). 내 프로필 우상단은 연필(수정) · 톱니(설정) · 종(알림)이 유리 알약 하나입니다.
* **활동 상세의 카드**(시안 ③): 일정 · 선발 과정 · 시간표 · 참가자 · 커리큘럼 · 선발 결과 · 수료 · 관련 활동 · 자격 · 장소 · 주최 · 구분 · 참여비 · 혜택은 `List`의 한 줄에 `DearbyListCard`(흰 면 + 부드러운 그림자 카드)로 놓입니다(예전 `Section` + 소제목 자리). 팀 묶음은 시트 · 알림창을 머리에 달고 있어 그대로 둡니다.
* **선발 결과 묻기**(시안 ㉖, Android와 같은 규칙, `StagePrompt`): 지원함에 담은 활동의 지금 선발 단계(`currentStageId`)에 합격 · 불합격 선택지가 있고 결과를 남기지 않았고 발표 시각(시각이 있으면 그 시각, 날짜만이면 그날 18:00)이 지났으면, 홈 지원 중 · 참여 이력 행 아래 글 열에 민트 면 `○○ 결과를 남겨 주세요`와 `통과`(청록 채움) · `탈락`(선) · `아직 몰라요`(글자), 활동 상세는 머리 아래 일정 카드 위 첫 카드(`D-DAY · 서류 발표`, 지났으면 `1일 지남 · …`)가 묻습니다. 답하면 `PUT /v1/stage-records/{scheduleId}`로 남기고 서버가 돌려준 내 활동으로 목록을 바꿉니다(`StageAnswerModel`). `아직 몰라요`는 이 실행 동안만 접고(다음 날 같은 시각의 알림은 서버가 한 번 다시 보냄) 탈락 뒤 `되돌리기`는 따로 두지 않았습니다(활동 상세의 선발 결과에서 지울 수 있음). 가짜 상태 `DEARBY_FIXTURE_MINE=home DEARBY_FIXTURE_STAGEQ=1`.
* **일정 달력**(계약 02 "활동의 시간표" 달력 보기, DECISIONS 2026-11-17 "구글 캘린더처럼", `ActivityMonthCalendarView`): 활동 상세의 `일정` 카드 안에 놓입니다: 카드 제목 줄 오른쪽 아이콘 단추 둘(`달력으로 보기` · `목록으로 보기`, `DearbyViewModeButtons`. 같은 일정을 다른 모양으로 보는 전환이라 분할 전환이 아니다, 2026-11-18 결정. 웹 · Android와 같다)로 달력과 목록을 바꿔 봅니다. 처음 보기는 계약 02대로 프로그램(이벤트가 아님)이고 날짜 있는 일정이 있으면 달력, 아니면 목록입니다(`defaultScheduleView`, 고르고 나면 고른 것). 이벤트에도 전환 단추는 있고 처음만 목록입니다. 격자는 카드 안쪽 여백을 넘어 카드 폭을 다 씁니다. 한 달을 칸 구분선 격자(일요일부터)로 그리고 날짜 숫자는 칸 위, 칸 안에 일정 막대(모서리 4, 높이 18, 제목 12/600 한 줄 말줄임)를 놓습니다. 색은 일정 청록 채움 + 흰 글자, 바뀐 일정 · 보강 호박, 취소 빨강 + 취소선, 과제 마감 짙은 색(다크는 밝은 면 + 어두운 글자), 쉬는 날은 칸 바탕을 옅게 칠하고 날짜 옆에 `moon.zzz` 기호를 답니다(색만으로 구분하지 않는다. 옅은 칠은 1.13:1). 칸 높이 · 막대 · 날짜 원은 `ScaledMetric`으로 글자와 함께 커지고, 접근성 글자 크기(AX1~)에서는 막대 대신 그날 있는 종류별 점과 일정 개수(쉬는 날은 `moon.zzz`)를 보입니다(제목은 아래 그날 목록). 여러 날 일정은 주 안에서 이어진 막대, 한 칸에 막대 셋을 넘으면 `+n`, 칸 폭은 7등분이라 좁아도 막대는 늘 보이고 제목만 줄어듭니다. 날짜를 누르면 아래에 그날 목록(제목 · 종류 · 시각 · 장소, 쉬는 날 이름), 오늘은 청록 원, 고른 날은 청록 테두리 원이고 범례는 색 막대 견본입니다. 처음 달은 일정이 이번 달에 걸치면 이번 달, 아니면 가장 이른 일정의 달입니다. 재료는 활동 일정(`timeline.schedules`) · 과제 마감(`CurriculumStore`) · 쉬는 날(`/holidays`)이고(`ScheduleCalendar`), 반복 일정의 회차는 서버가 오늘부터 92일 안만 줘서 그 밖은 매일 · 매주(간격 1) 규칙을 앱이 펼쳐 채웁니다(매월 · 매년 · 간격이 큰 매주는 서버 회차만). 이전에는 iOS에 월 달력이 없어(내 시간표의 요일 줄만 점을 씀) 새로 만들었습니다. 가짜 상태 `DEARBY_FIXTURE_SCREEN=scheduleCalendar DEARBY_FIXTURE_TIMELINE=confirmed`(달력만), 일정 카드는 `DEARBY_FIXTURE_SCREEN=activityTimeline`(`DEARBY_FIXTURE_SCHEDULEVIEW=list`면 처음을 목록으로 강제).
* **시간표 칸**: 격자의 세션 칸은 시안처럼 흰 면 + 부드러운 그림자 + 0.5pt 선이고 담은 칸만 민트 면에 청록 선입니다(그림자는 칸 밖으로 번지도록 글만 칸에서 자릅니다).
* **간결 행**: 위 "홈의 내 활동"의 행 모양을 활동 목록(홈 · 발견 · 프로그램 · 찜 · 참여 이력 · 내 프로필)이 모두 `ActivityRowFrame`으로 같게 쓰고, 조직 · 프로그램 행도 위아래 여백과 줄 사이 선 시작(왼쪽 76)을 같이 맞춥니다(`dearbyCompactRow()`).
* **발견**(시안 ⑬ · ⑬-s): 검색은 시스템 검색(`searchable` + `searchToolbarBehavior(.minimize)`)이라 내비게이션 막대 오른쪽 위 유리 돋보기로 줄어 있고 누르면 펼쳐집니다. 시안의 탭 막대 위 하단 검색 캡슐은 탭이 다섯 개인 `TabView`에서 시스템이 그 자리에 놓지 못해(검색 전용 탭이 있어야 함) 쓰지 않았습니다. 시안의 프로그램 | 이벤트 전환 · 필터 버튼과 필터 시트(⑭)는 계약 02 "발견"(맞춤 대기열 · 분야로 찾기 · 곧 모집해요 · 조직)과 서버 발견 API(`recruitmentStatus` · `fieldId`만 받음)에 없어 그리지 않았습니다. 분야로 거르기는 칩이 맡습니다.
* 전환은 `NavigationStack` push · pop, `.sheet` · `.presentationDetents`, `List` · `ForEach` 넣고 빼기의 기본 애니메이션, `.navigationTransition(.zoom)`을 그대로 씁니다. 직접 만든 애니메이션은 모두 0.3초 안입니다. 동작 줄이기면 대기열은 움직임 없이 바꿉니다.

## 사용성 보완(2026-11-17 평가 반영)

평가 보고서(2.1 · 2.5 · 2.9 · 3절)를 받아 고친 것입니다.

* **눌림 상태**: 직접 만든 누르는 면은 눌린 동안 한 단계 진해집니다. `DearbyPressStyle`(`.buttonStyle(.dearbyPress)`, 라이트 검정 · 다크 흰색 7%)을 이전의 `.plain` 자리에 쓰고, `DearbyButtonStyle`은 흐리게 하지 않고 면을 14% 어둡게 합니다.
* **탭 막대**: 시스템 `TabView`가 탭 막대 특성과 고른 탭을 화면 읽기에 읽습니다. 이미 고른 탭을 다시 누르면 그 탭의 스크롤을 맨 위로 올립니다(`ScrollToTop`: 맨 앞 창의 가장 큰 세로 `UIScrollView`).
* **홈 행**: 오늘 행의 `고르기 ›`는 행(시간표로 가는 링크)과 따로 눌리는 44pt 단추이고, 다른 화면으로 가는 내 활동 행에는 오른쪽 꺾쇠가 있습니다.
* **D-n**(`DayCount`, 2026-11-18 결정): 늘 `D-n · 무엇`(마감 · 모집 시작 · 발표 · 과제 · 일정 이름)으로 쓰고, 당일은 `오늘 · 무엇`, 14일을 넘게 남으면 날짜(`12월 23일 (수) · 모집 시작`)로 씁니다. 하루 안으로 남은 `4시간 19분 후`는 코어가 만든 시간 · 분 그대로 둡니다(`4시간 19분 후 · 마감`). 활동 머리 · 대기열 카드(`D-12 · 마감`, 모집 예정은 `D-2 · 모집 시작`) · 발견 목록 줄 · 과제 · 선발 과정 · 홈 행 · 선발 결과 묻기 카드(`오늘 · 서류 발표`)가 모두 이 규칙을 씁니다. 화면에서 `"D-\(n)"`을 직접 이어 붙이지 않습니다. 날짜 소제목 옆 `D-5`는 날짜가 이미 보여 14일 안에서만 씁니다.
* **누르는 자리 44pt · 대비**: 분할 전환은 시스템 `Picker(.segmented)`(높이 32, 비선택 글자 4.36:1) 대신 직접 만든 `DearbySegmentedControl`(높이 44, 고른 칸 민트 면 · 안 고른 칸 보조색 5:1, 칸마다 `isSelected`)입니다. 캘린더 파일 줄 · `날짜 보기` · 대기열 ⓘ 등을 44까지 넓혔습니다. 판단에 쓰는 작은 글(`micro` 계열)은 11에서 12로 키웠습니다. 달력의 오늘 날짜는 어두워진 `AccentColor`로 4.5:1을 넘습니다.
* **찜**(2026-11-17 결정 "북마크로 바꾸자"): 찜과 관심 있어요는 북마크 "찜" 하나입니다. 대기열의 단추도 `찜`(북마크, 채워지면 `찜 취소`)이고 서버 신호가 아니라 `PUT` · `DELETE /v1/bookmarks/{activityId}`로 보냅니다(서버가 추천에 +0.4로 반영, 관심 없어요를 남기면 찜이 지워짐). 활동 상세 `내 활동에 추가`의 `찜`도 같은 기록입니다. 시간표에 담는 표시는 체크 모양(`checkmark.circle`)입니다. **QR 문구**: "이 QR을 찍은 사람이 내 명함을 받아요."
* **라이브 액티비티**(`TodayLiveActivityController`): 자동 시작은 첫 일정 30분 전부터이고(예약 알림 `30분 뒤 시작해요`), 한 번에 8시간을 넘지 않게 8시간을 넘는 날은 뒤에 30분 이상 빈 시간이 오는 항목 끝에서 끊어 조각마다 띄웁니다(앞 조각이 끝난 빈 시간에는 내려 두고 다음 조각을 30분 전에 다시 띄움). 사용자가 내린 활동은 그날 다시 띄우지 않는 것은 그대로입니다.
* **대기열 끝 화면**: 이번 묶음의 `bookmarked` 항목을 "이번 묶음에서 찜한 활동" 목록으로 보여 주고, 누르면 그 활동의 상세를 시트로 엽니다.

## 찜한 활동

내 프로필 탭의 `내 명함` 줄 아래 `찜한 활동` 줄(북마크 아이콘)이 여는 화면입니다(`views/profile/BookmarkedActivitiesView.swift`, 계약 02: 찜과 관심 있어요는 북마크 "찜" 하나이고 다시 볼 곳은 이 화면 하나). 서버 `GET /v1/bookmarks/me?size=20&cursor=`(찜한 때 `bookmarkedAt` 최근 순, `nextCursor`를 그대로 돌려보내 이어 받음, 겹친 줄은 id로 거름)를 `BookmarksStore`(`entities/queue`)가 받습니다. 한 줄은 발견 목록의 줄(`ActivityRow`, 모집이 끝난 활동도 남아 줄이 상태를 말함)이고 누르면 활동 상세, 줄을 왼쪽으로 밀면(또는 화면 읽기 동작 `찜 취소`) `DELETE /v1/bookmarks/{activityId}`로 취소하며 실패하면 제자리에 되돌리고 토스트를 띄웁니다. 비었으면 "아직 찜한 활동이 없어요"와 안내 한 줄, 받지 못하면 다시 시도 줄입니다. 가짜 상태: `DEARBY_FIXTURE_SCREEN=bookmarkedActivities`(+ `DEARBY_FIXTURE_BOOKMARKS=empty|fail`, 둘째 쪽까지 열 개). 옛 길(`recommendation-signals` `LIKE`, `GET /v1/me/liked-activities`)은 쓰지 않습니다.

* 대기열의 이유 칩은 서버 이유가 근거형으로 길어져(최대 약 22자, 예: `찜한 'Spring 백엔드 스터디'와 비슷해요`) 한 줄로 그리고(`lineLimit(1)`) 카드 폭을 넘는 칩은 가립니다. 가짜 데이터에 긴 이유를 넣어 확인했습니다.
