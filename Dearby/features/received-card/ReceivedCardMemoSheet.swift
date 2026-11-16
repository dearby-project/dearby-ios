import SwiftUI

/// 받은 명함의 메모 시트: 본인만 보는 메모 300자(줄바꿈 가능). 비우고 저장하면 메모가 지워진다.
/// 저장은 부르는 쪽(`save`)이 하고 실패 문구를 돌려주면 시트에 보인다
struct ReceivedCardMemoSheet: View {
  let original: String
  /// 저장하고 실패했으면 문구를, 성공했으면 nil을 돌려준다
  let save: (String) async -> String?

  @Environment(\.dismiss) private var dismiss
  @State private var memo: String
  @State private var isSaving = false
  @State private var errorMessage: String?
  @FocusState private var isFocused: Bool

  init(original: String?, save: @escaping (String) async -> String?) {
    self.original = original ?? ""
    self.save = save
    _memo = State(initialValue: original ?? "")
  }

  private var trimmed: String { memo.trimmingCharacters(in: .whitespacesAndNewlines) }

  var body: some View {
    EntrySheetFrame(
      title: "메모",
      saveTitle: "저장",
      hasChanges: trimmed != original,
      canSave: trimmed != original,
      isBusy: isSaving,
      errorMessage: errorMessage,
      onSave: {
        isSaving = true
        errorMessage = await save(trimmed)
        isSaving = false
        if errorMessage == nil { dismiss() }
      }
    ) {
      Section {
        TextField("어떤 이야기를 나눴는지 적어 두세요", text: $memo, axis: .vertical)
          .lineLimit(4...10)
          .focused($isFocused)
          .accessibilityLabel("메모")
          .padding(.vertical, 12)
          .dearbyFieldRow()
      } footer: {
        HStack {
          DearbyListCaption("본인만 봐요")
          Spacer()
          DearbyListCaption("\(memo.unicodeScalars.count)/\(CardLimits.memo)")
            .monospacedDigit()
            .accessibilityLabel("\(CardLimits.memo)자 가운데 \(memo.unicodeScalars.count)자")
        }
      }
    }
    .onChange(of: memo) {
      let fixed = Self.clean(memo)
      if fixed != memo { memo = fixed }
    }
    .onAppear { isFocused = true }
  }

  /// `\r\n`은 `\n`으로, 줄바꿈 밖의 제어 문자는 빼고 300자까지(서버 규칙)
  private static func clean(_ text: String) -> String {
    String(
      String.UnicodeScalarView(
        text.replacingOccurrences(of: "\r\n", with: "\n").unicodeScalars.filter {
          $0 == "\n" || $0.properties.generalCategory != .control
        })
    )
    .clamped(toScalars: CardLimits.memo)
  }
}

#Preview {
  ReceivedCardMemoSheet(original: "해커톤에서 만남") { _ in nil }
}
