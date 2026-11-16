# dearby-ios 작업 기준

## 디자인

* 눈에 보이는 값(색 · 글자 계층 · 모서리 · 여백 · 그림자)과 버튼 · 배지 · 카드 · 목록 묶음 같은 부품의 모양은 웹 [디자인 시스템](https://github.com/fixabley/dearby-design-system)(`src/styles.css`와 부품)을 따릅니다(사용자 지시 2026-11-16: iOS · Android 디자인을 웹과 비슷하게 통일). 색을 고르는 규칙은 웹 [DESIGN.md](https://github.com/fixabley/dearby-web/blob/main/DESIGN.md)와 같습니다: 회색 채움 면을 쓰지 않고(구분은 선 · 여백 · 그림자), 청록 채움(`TealFill`)은 글자색으로 쓰지 않으며, 민트 면 위 청록 글자는 `MintForeground`입니다.
* 화면의 구조와 정보 배치는 claude.ai 아티팩트 시안 [NT7wjjRMjWdSkQn3D4GzS6](https://claude.ai/artifact/NT7wjjRMjWdSkQn3D4GzS6)에서 왔습니다. 값이 시안과 웹에서 다르면 웹을 따릅니다. 옛 모노레포(fixabley/dearby)의 iOS 앱은 참고하지 않습니다.
* 탭 막대 · 내비게이션 · 애니메이션은 iOS 관례를 따릅니다: `TabView`, `NavigationStack`과 툴바, 시스템 전환과 시트, 시스템 애니메이션을 그대로 쓰고 아이콘은 SF Symbols입니다. Dynamic Type · 누르는 자리 44pt · 대비처럼 웹 값을 그대로 옮기면 iOS 관례나 접근성이 깨지는 곳은 iOS 쪽을 지키고 README에 적습니다.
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
