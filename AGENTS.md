# dearby-ios 작업 기준

## 디자인

* 모양은 claude.ai 아티팩트 시안 [NT7wjjRMjWdSkQn3D4GzS6](https://claude.ai/artifact/NT7wjjRMjWdSkQn3D4GzS6)을 그대로 따릅니다(사용자 결정 2026-11-17: 모든 클라이언트를 NT7 기준으로 다시 만든다). 유리 탭 막대 · 내비게이션(iOS 26 시스템 Liquid Glass), 부드러운 그림자, 흰 바탕 + 구분선 목록, 간결 행(왼쪽 64 열: 종류 → 썸네일 → 상태 → LIVE, 글 열: 조직 줄 → 제목 → 정보 줄 → 진행 막대)이 기준이고 정확한 수치는 시안 안의 CSS입니다. 같은 날 앞서 정한 "평평하게 · 회색 바탕 · 옅은 카드 면"은 폐기됐습니다.
* 동작 · 문구 · 상태는 최신 계약(`dearby-contracts/product`)과 `DECISIONS.md`를 따릅니다. 시안과 계약이 다르면 계약입니다(예: 대기열 주 단추는 북마크 `찜`). 서버에 값이 없는 시안 요소는 지어내지 않고 그리지 않습니다. 색 토큰 규칙은 웹 [DESIGN.md](https://github.com/fixabley/dearby-web/blob/main/DESIGN.md)와 같습니다: 청록 채움(`TealFill`)은 글자색으로 쓰지 않고, 민트 면 위 청록 글자는 `MintForeground`입니다. 옛 모노레포(fixabley/dearby)의 iOS 앱은 참고하지 않습니다.
* 탭 막대 · 내비게이션 · 애니메이션은 iOS 관례를 따릅니다: `TabView`, `NavigationStack`과 툴바, 시스템 전환과 시트, 시스템 애니메이션을 그대로 쓰고 아이콘은 SF Symbols입니다. 탭 막대를 직접 그리지 않습니다. Dynamic Type · 누르는 자리 44pt · 대비처럼 시안 값을 그대로 옮기면 iOS 관례나 접근성이 깨지는 곳은 iOS 쪽을 지키고 README에 적습니다.
* 같은 모양을 화면마다 다시 그리지 않습니다. 채움 버튼은 `.buttonStyle(.dearby(…))`, 배지는 `DearbyBadge`, 카드 면은 `dearbyCardSurface()`, 목록 묶음은 `DearbyGroup`, 글자는 `dearbyText(_:)`를 씁니다(`shared/ui`).
* 누름 표현은 SwiftUI `Button` · `NavigationLink` · `List` 줄의 기본 강조를 그대로 씁니다. 눌린 바탕을 직접 그리지 않고, 누르는 곳은 `onTapGesture` 대신 `Button`으로 만듭니다. 면을 직접 칠하는 버튼(`DearbyButtonStyle`, 로그인 버튼)만 시스템 강조를 쓸 수 없어 눌린 동안 흐리게 합니다.
* 값을 복사하면 iOS는 시스템 확인 표시가 없으니 앱 안 토스트로 "복사했어요"를 알립니다.

## 구조(FSD)

* 폴더는 웹과 같은 FSD 계층 이름으로 나눕니다: `app` · `views` · `widgets` · `features` · `entities` · `shared`. 뜻은 [웹 README](https://github.com/fixabley/dearby-web#구조fsd)와 같습니다.
* 빈 폴더는 미리 만들지 않고, 그 계층에 처음 파일을 둘 때 만듭니다.
* 계층은 아래로만 참조합니다: shared < entities < features < widgets < views < app. 앱이 한 모듈이라 컴파일러가 막지 않으니 리뷰에서 지킵니다.
* Swift 파일 이름은 타깃 전체에서 겹치면 안 됩니다. 폴더가 달라도 같은 모듈에 같은 이름이 있으면 컴파일 오류(`filename used twice`)가 납니다. 웹의 `index.ts`처럼 조각마다 같은 이름을 쓰지 말고 `SessionStore.swift`처럼 조각 이름을 붙입니다.

## 확인

* 화면 확인은 실기기 원격 디버깅으로만 합니다. 시뮬레이터는 띄우지 않고, 기기가 연결되어 있지 않으면 화면 확인을 건너뛰고 못 했다고 적습니다. `generic/platform=iOS Simulator` 빌드처럼 기기를 띄우지 않는 빌드 검사는 씁니다.
* 사용자와 합의하기 전에는 새 자동 테스트를 만들지 않습니다.

## 비밀 값

* 서명 파일(인증서 · 프로비저닝 프로필 · `.p8` · `.p12`)과 비밀 값은 커밋하지 않습니다. 자동 서명이라 레포에는 팀 id만 적습니다.
