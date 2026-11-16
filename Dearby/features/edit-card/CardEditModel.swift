import Observation
import SwiftUI

/// 명함 만들기 · 고치기의 초안(이름 · 기본 명함 · 담을 항목)과 저장 · 지우기 흐름.
/// 항목은 서버가 통째로 바꾸므로 고른 것 전부를 보낸다. 이 앱이 모르는 종류의 항목은 건드리지 않고 그대로 다시 보낸다
@Observable
final class CardEditModel {
  let original: ProfileCard?
  var name: String
  var isDefault: Bool
  /// 고른 항목의 열쇠(`CardItem.key`)
  private(set) var selected: Set<String>
  private(set) var isWorking = false
  var failure: String?
  /// 지우려는데 건넨 기록이 있다(409 `CARD_IN_USE`): 받은 사람들에게 무엇을 보일지 고르게 한다
  var isChoosingReplacement = false

  private let baseline: (name: String, isDefault: Bool, selected: Set<String>)

  init(original: ProfileCard?) {
    self.original = original
    let start = (
      name: original?.name ?? "", isDefault: original?.isDefault ?? false,
      selected: Set(original?.items.map(\.key) ?? [])
    )
    name = start.name
    isDefault = start.isDefault
    selected = start.selected
    baseline = start
  }

  private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

  var isDirty: Bool {
    trimmedName != baseline.name || isDefault != baseline.isDefault
      || selected != baseline.selected
  }

  var canSave: Bool { !trimmedName.isEmpty && !isWorking }

  func fixName() {
    let fixed = ProfileInput.line(name, max: CardLimits.name)
    if fixed != name { name = fixed }
  }

  func isSelected(_ option: CardItemOption) -> Bool { selected.contains(option.id) }

  func toggle(_ option: CardItemOption) {
    if selected.contains(option.id) {
      selected.remove(option.id)
    } else if option.isAvailable {
      selected.insert(option.id)
    }
  }

  /// 보낼 항목: 고른 줄(지금 프로필에 있는 것)과, 줄로 보이지 않는 원래 항목(앱이 모르는 종류)
  private func items(from sections: [CardItemSection]) -> [CardItem] {
    let options = sections.flatMap(\.options)
    let known = Set(options.map(\.id))
    let kept = original?.items.filter { !known.contains($0.key) } ?? []
    return options.filter { selected.contains($0.id) && $0.isAvailable }.map(\.item) + kept
  }

  func save(
    sections: [CardItemSection], using cards: CardsStore, dismiss: @escaping () -> Void
  ) {
    isWorking = true
    Task {
      defer { isWorking = false }
      guard isDirty || original == nil else { return dismiss() }
      var body = CardBody(name: trimmedName, items: items(from: sections))
      // 기본 명함을 끄는 것은 보낼 수 없다(409). 켤 때만 보낸다
      if isDefault, original?.isDefault != true { body.isDefault = true }
      do {
        try await cards.save(body, replacing: original)
        dismiss()
      } catch SessionError.signedOut {
        dismiss()
      } catch is CancellationError {
      } catch {
        if (error as? APIError)?.code == "CARD_NOT_FOUND" {
          await cards.load()
          dismiss()
        } else {
          failure = CardFailure.message(for: error)
        }
      }
    }
  }

  func delete(
    choice: CardDeletionChoice, using cards: CardsStore, dismiss: @escaping () -> Void
  ) {
    guard let original else { return }
    isWorking = true
    Task {
      defer { isWorking = false }
      do {
        try await cards.delete(original, choice: choice)
        dismiss()
      } catch SessionError.signedOut {
        dismiss()
      } catch is CancellationError {
      } catch {
        if CardFailure.isInUse(error) {
          isChoosingReplacement = true
        } else if (error as? APIError)?.code == "CARD_NOT_FOUND" {
          // 옮길 명함이 그 사이 지워졌다: 목록을 맞추고 다시 고르게 한다
          await cards.load()
          failure = "고른 명함을 찾을 수 없어요. 다시 시도해 주세요"
        } else {
          failure = CardFailure.message(for: error)
        }
      }
    }
  }
}
