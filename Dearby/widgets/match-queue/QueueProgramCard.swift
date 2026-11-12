import SwiftUI

/// 맞춤 대기열의 프로그램 카드(시안 ㉒ "소개팅 앱 카드식"): 브랜드 색 바탕 위쪽에 흰 상자의 로고, 아래 스크림(검정 0 → 85%) 위에
/// 종류 · 조직 → 프로그램 이름 26/700(글자 계층 title) → 유리 태그 칩 → 마감 캡슐과 ⓘ.
/// 누르기와 두 번 누르기와 위로 쓸기는 부르는 쪽이 받을 동작으로 넘긴다. 화면 읽기에는 한 덩어리로 읽고
/// 자세히 · 팔로우 · 건너뛰기 · 관심 없음을 동작으로 제공한다(두 번 탭이 '활성화'인 화면 읽기에서는 제스처가 닿지 않는다)
struct QueueProgramCard: View {
  let program: QueueProgram
  let onOpen: () -> Void
  let onFollow: () -> Void
  let onSkip: () -> Void
  let onDismiss: () -> Void

  var body: some View {
    ZStack(alignment: .bottomLeading) {
      QueueCoverTile(program: program, logoSize: 76)
        .padding(.bottom, program.cover == nil ? 200 : 0)
      VStack(alignment: .leading, spacing: 8) {
        kindLine
        Text(program.title)
          .font(.dearby(.title))
          .lineSpacing(0)
          .fixedSize(horizontal: false, vertical: true)
        if !program.tags.isEmpty {
          WrappingHStack(spacing: 6) {
            ForEach(program.tags, id: \.text) { tag in
              chip(tag)
            }
          }
          .frame(maxHeight: 66, alignment: .top)
          .clipped()
        }
        HStack {
          if let deadline = program.deadlineText {
            Label(deadline, systemImage: "flag")
              .font(.dearby(.badge))
              .foregroundStyle(.white)
              .padding(.horizontal, 12)
              .frame(height: 32)
              .background(Color(.tealFill), in: Capsule())
          }
          Spacer()
          Button(action: onOpen) {
            Image(systemName: "info")
              .font(.system(size: 16, weight: .semibold))
              .foregroundStyle(.white)
              .frame(width: 36, height: 36)
              .glassEffect(.regular, in: .circle)
          }
          .accessibilityLabel("자세히")
        }
        .padding(.top, 4)
      }
      .foregroundStyle(.white)
      .padding(18)
      .padding(.top, 40)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(
        LinearGradient(
          stops: [
            .init(color: .black.opacity(0), location: 0),
            .init(color: .black.opacity(0.8), location: 0.3),
            .init(color: .black.opacity(0.85), location: 1),
          ], startPoint: .top, endPoint: .bottom))
    }
    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    .shadow(color: Color(.cardShadow), radius: 10, y: 4)
    .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    .onTapGesture(count: 2, perform: onFollow)
    .onTapGesture(perform: onOpen)
    .simultaneousGesture(
      DragGesture(minimumDistance: 24).onEnded { value in
        if value.translation.height < -60 { onSkip() }
      }
    )
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(program.title), \(program.organization)")
    .accessibilityValue(spokenDetails)
    .accessibilityAddTraits(.isButton)
    .accessibilityAction(named: "자세히", onOpen)
    .accessibilityAction(named: "팔로우", onFollow)
    .accessibilityAction(named: "건너뛰기", onSkip)
    .accessibilityAction(named: "관심 없음", onDismiss)
    .accessibilityAction(.default, onOpen)
  }

  /// 화면 읽기에는 종류 · 태그 · 마감까지 한 덩어리로 읽는다
  private var spokenDetails: String {
    var parts = [ProgramKind.label(for: program.kind)].compactMap { $0 }
    parts += program.tags.map { [$0.label, $0.text].compactMap { $0 }.joined(separator: " ") }
    if let deadline = program.deadlineText { parts.append(deadline) }
    return parts.joined(separator: ", ")
  }

  private var kindLine: some View {
    HStack(spacing: 5) {
      Image(systemName: ProgramKind.symbol(for: program.kind))
      Text("\(ProgramKind.label(for: program.kind) ?? "") · \(program.organization)")
    }
    .font(.dearby(.controlLabel))
    .foregroundStyle(.white.opacity(0.8))
  }

  private func chip(_ tag: QueueProgram.Tag) -> some View {
    HStack(spacing: 5) {
      Image(systemName: tag.systemImage)
      if let label = tag.label {
        Text(label).fontWeight(.semibold)
      }
      Text(tag.text)
    }
    .font(.dearby(.caption))
    .foregroundStyle(.white)
    .padding(.horizontal, 11)
    .frame(height: 30)
    .glassEffect(.regular, in: .capsule)
    .lineLimit(1)
  }
}
