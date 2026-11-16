import SwiftUI

/// 행동 줄의 담기(시안 ③ ④ ③-g): 담지 않았으면 `내 활동에 추가`, 담았으면 `지원했어요` · `찜했어요`(민트 면).
/// 누르면 드롭다운: 지원함(신청했어요) · 찜(나중에 볼게요)에 지금 담긴 쪽을 체크하고, 담겼으면 맨 아래 `내 활동에서 빼기`.
/// 앱에서 참여하는 활동은 지원함이 참여 신청이라(서버 409 `USE_APPLICATION` · `APPLICATION_EXISTS`) 찜만 두고,
/// 신청해서 지원함이 된 기록은 상태만 보인다(취소는 참여 막대가 한다)
struct ActivitySaveButton: View {
  /// 내 활동에 담긴 방식. 담지 않았으면 nil
  let saveType: MySaveType?
  /// 바깥 신청 링크로 지원하는 활동이다(`joinMode` `EXTERNAL`)
  let appliesOutside: Bool
  let isBusy: Bool
  let save: (MySaveType) -> Void
  let remove: () -> Void

  var body: some View {
    Menu {
      if appliesOutside {
        choice(.applied, title: "지원함", subtitle: "신청했어요", systemImage: "paperplane")
      }
      choice(.bookmarked, title: "찜", subtitle: "나중에 볼게요", systemImage: "heart")
      if saveType != nil {
        Section {
          Button("내 활동에서 빼기", systemImage: "minus.circle", role: .destructive, action: remove)
        }
      }
    } label: {
      VStack(spacing: 5) {
        Image(systemName: symbol)
          .font(.system(size: 22))
          .foregroundStyle(saveType == nil ? Color.accentColor : Color(.mintForeground))
          .accessibilityHidden(true)
        Text(title)
          .dearbyText(.controlLabel)
          .foregroundStyle(saveType == nil ? Color(.textPrimary) : Color(.mintForeground))
      }
      .frame(maxWidth: .infinity, minHeight: 66)
      .dearbyCardSurface(
        cornerRadius: DearbyRadius.control,
        fill: saveType == nil ? Color(.card) : Color(.mintSolid)
      )
      .contentShape(.rect)
    }
    .buttonStyle(.borderless)
    .disabled(isBusy || (!appliesOutside && saveType == .applied))
    .accessibilityHint("내 활동에 담는 방식 고르기")
  }

  private var title: String {
    switch saveType {
    case .applied: "지원했어요"
    case .bookmarked: "찜했어요"
    default: "내 활동에 추가"
    }
  }

  private var symbol: String {
    switch saveType {
    case .applied: "paperplane.fill"
    case .bookmarked: "heart.fill"
    default: "plus.circle"
    }
  }

  /// 담는 방식 하나. 지금 담긴 쪽에 체크가 붙고, 다시 눌러도 바뀌지 않는다
  private func choice(_ type: MySaveType, title: String, subtitle: String, systemImage: String)
    -> some View
  {
    Toggle(
      isOn: Binding(
        get: { saveType == type },
        set: { _ in if saveType != type { save(type) } })
    ) {
      Label(title, systemImage: systemImage)
      Text(subtitle)
    }
  }
}
