import SwiftUI

/// 맞춤 대기열의 카드(시안 ㉒ "소개팅 앱 카드식"): 카드 한 장이 활동 하나다. 프로그램 커버(없으면 브랜드 색 위 로고) 전면에 아래 스크림(검정 0 → 85%)을 깔고
/// 종류 · 여는 쪽 → 활동 이름(글자 계층 title) → 유리 칩(활동 기간 · 장소 · 이유 칩에 없는 분야) → 마감 캡슐과 ⓘ.
/// 비율은 세로 9:16이고 크기는 부르는 쪽이 정한다(계약 "맞춤 대기열 화면"). 위아래로 넘기는 일은 감싼 스크롤이 맡는다.
/// 누르기와 두 번 누르기는 부르는 쪽이 받을 동작으로 넘긴다. 화면 읽기에는 한 덩어리로 읽고
/// 자세히 · 관심 있어요 · 건너뛰기 · 관심 없어요를 동작으로 제공한다(두 번 탭이 '활성화'인 화면 읽기에서는 제스처가 닿지 않는다)
struct QueueActivityCard: View {
  let item: QueueItem
  let onOpen: () -> Void
  let onLike: () -> Void
  let onSkip: () -> Void
  let onDismiss: () -> Void

  private struct Chip: Hashable {
    let systemImage: String
    var label: String?
    let text: String
  }

  private var program: Program { item.program }
  private var host: String { program.hostName ?? program.name }

  /// 활동 기간 · 장소 · 이유 칩에 없는 분야
  private var chips: [Chip] {
    var chips: [Chip] = []
    if let period = ActivityLabels.headPeriod(item.activity.period, today: .today()) {
      chips.append(Chip(systemImage: "calendar", label: "활동", text: period))
    }
    if let place = ActivityLabels.placeLine(item.activity.place) {
      chips.append(Chip(systemImage: "mappin", text: place))
    }
    chips += item.fields.filter { !item.reasons.contains($0.name) }.map {
      Chip(systemImage: "tablecells", text: $0.name)
    }
    return chips
  }

  private var countdown: (text: String, spoken: String)? {
    ActivityLabels.headCountdown(
      status: item.activity.recruitmentStatus, recruitment: item.activity.recruitment, now: .now)
  }

  var body: some View {
    ZStack(alignment: .bottomLeading) {
      QueueCoverTile(program: program, logoSize: 76)
        .padding(.bottom, program.cover == nil ? 200 : 0)
      VStack(alignment: .leading, spacing: 8) {
        kindLine
        Text(item.activity.name)
          .dearbyText(.title)
          .lineSpacing(0)
          .fixedSize(horizontal: false, vertical: true)
        if !chips.isEmpty {
          WrappingHStack(spacing: 6) {
            ForEach(chips, id: \.self) { chip in
              chipView(chip)
            }
          }
          .frame(maxHeight: 66, alignment: .top)
          .clipped()
        }
        HStack {
          if let countdown {
            Label("마감 \(countdown.text)", systemImage: "flag")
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
              .scrimChip(in: .circle)
              // 눈에 보이는 원은 36이고 누르는 자리는 44까지 넓힌다
              .frame(minWidth: 44, minHeight: 44)
              .contentShape(.rect)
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
    .overlay {
      RoundedRectangle(cornerRadius: 20, style: .continuous)
        .strokeBorder(Color(.divider), lineWidth: 1)
    }
    .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    .onTapGesture(count: 2, perform: onLike)
    .onTapGesture(perform: onOpen)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(item.activity.name), \(host)")
    .accessibilityValue(spokenDetails)
    .accessibilityAddTraits(.isButton)
    .accessibilityAction(named: "자세히", onOpen)
    .accessibilityAction(named: item.liked ? "관심 취소" : "관심 있어요", onLike)
    .accessibilityAction(named: "건너뛰기", onSkip)
    .accessibilityAction(named: "관심 없어요", onDismiss)
    .accessibilityAction(.default, onOpen)
  }

  /// 화면 읽기에는 종류 · 태그 · 마감까지 한 덩어리로 읽는다
  private var spokenDetails: String {
    var parts = [ProgramKind.label(for: program.kind)].compactMap { $0 }
    parts += chips.map { [$0.label, $0.text].compactMap { $0 }.joined(separator: " ") }
    parts += item.reasons
    if let countdown { parts.append(countdown.spoken) }
    return parts.joined(separator: ", ")
  }

  private var kindLine: some View {
    HStack(spacing: 5) {
      Image(systemName: ProgramKind.symbol(for: program.kind))
      Text("\(ProgramKind.label(for: program.kind) ?? "") · \(host)")
    }
    .dearbyText(.controlLabel)
    .foregroundStyle(.white.opacity(0.8))
  }

  private func chipView(_ tag: Chip) -> some View {
    HStack(spacing: 5) {
      Image(systemName: tag.systemImage)
      if let label = tag.label {
        Text(label).fontWeight(.semibold)
      }
      Text(tag.text)
    }
    .dearbyText(.caption)
    .foregroundStyle(.white)
    .padding(.horizontal, 11)
    .frame(height: 30)
    .scrimChip(in: .capsule)
    .lineLimit(1)
  }
}

extension View {
  /// 커버 위 칩 · 단추 면: 유리 대신 불투명한 짙은 면(그림자 · 반투명 없음)
  fileprivate func scrimChip(in shape: some InsettableShape) -> some View {
    background(Color(white: 0.18), in: shape)
  }
}
