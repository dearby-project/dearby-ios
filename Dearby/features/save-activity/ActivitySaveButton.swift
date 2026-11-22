import SwiftUI

/// 행동 줄의 담기(시안 ③ ④ ③-g): 담지 않았으면 `내 활동에 추가`, 담았으면 `지원했어요` · `찜했어요`(민트 면).
/// 누르면 드롭다운: 지원함(신청했어요) · 찜(나중에 볼게요)에 지금 담긴 쪽을 체크하고, 담겼으면 맨 아래 `내 활동에서 빼기`.
/// 앱에서 참여하는 활동은 지원함이 참여 신청이라(서버 409 `USE_APPLICATION` · `APPLICATION_EXISTS`) 찜만 두고,
/// 신청해서 지원함이 된 기록은 상태만 보인다(취소는 참여 막대가 한다).
/// 참여 막대가 없는 사람(활동을 관리하는 개설자)은 막대에서 취소할 수 없어 이 메뉴가 안내와 취소를 맡는다(`BarlessApplication`, 웹 #292와 같다)
struct ActivitySaveButton: View {
  /// 참여 막대가 없는 사람의 신청 기록에 대한 안내와 취소
  struct BarlessApplication {
    /// 메뉴 맨 위 안내(`참여 신청한 활동이에요. 취소는 여기서 해요` · `참여하지 못한 신청이에요`)
    let note: String
    /// 취소 줄의 이름(`신청 취소` · `참여 취소`). 취소할 수 없으면(거절 · 팀 신청) nil이고 안내만 보인다
    let cancelTitle: String?
    let cancel: () -> Void
  }

  /// 내 활동에 담긴 방식. 담지 않았으면 nil
  let saveType: MySaveType?
  /// 바깥 신청 링크로 지원하는 활동이다(`joinMode` `EXTERNAL`)
  let appliesOutside: Bool
  let isBusy: Bool
  let save: (MySaveType) -> Void
  let remove: () -> Void
  var application: BarlessApplication?

  var body: some View {
    Menu {
      if let application {
        Button(application.note) {}.disabled(true)
        if let cancelTitle = application.cancelTitle {
          Section {
            Button(
              cancelTitle, systemImage: "xmark.circle", role: .destructive,
              action: application.cancel)
          }
        }
      } else if appliesOutside {
        choice(.applied, title: "지원함", subtitle: "신청했어요", systemImage: "paperplane")
      }
      if application == nil {
        choice(.bookmarked, title: "찜", subtitle: "나중에 볼게요", systemImage: "bookmark")
        if saveType != nil {
          Section {
            Button("내 활동에서 빼기", systemImage: "minus.circle", role: .destructive, action: remove)
          }
        }
      }
    } label: {
      DearbyActionTile(title: title, systemImage: symbol, isOn: saveType != nil)
    }
    .buttonStyle(.borderless)
    .disabled(isBusy || (!appliesOutside && saveType == .applied && application == nil))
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
    case .bookmarked: "bookmark.fill"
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
