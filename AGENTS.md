# dearby-ios 작업 기준

## 디자인

* 디자인 원천은 claude.ai 아티팩트 시안 [NT7wjjRMjWdSkQn3D4GzS6](https://claude.ai/artifact/NT7wjjRMjWdSkQn3D4GzS6)입니다. 옛 모노레포(fixabley/dearby)의 iOS 앱은 참고하지 않습니다.
* 플랫폼 네이티브 디자인을 지향합니다. 같은 역할의 SwiftUI 기본 컴포넌트가 있으면 그것을 쓰고, 아이콘은 SF Symbols, 움직임은 시스템 애니메이션을 씁니다. 시안과 iOS 관례가 다르면 구조와 정보 배치는 시안을, 표현은 iOS를 따릅니다.
* 누름 표현은 SwiftUI `Button` · `NavigationLink` · `List` 줄의 기본 강조를 그대로 씁니다. 눌린 바탕을 직접 그리지 않고, 누르는 곳은 `onTapGesture` 대신 `Button`으로 만듭니다.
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
