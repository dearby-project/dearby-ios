import SwiftUI

/// 내 명함 주기 칸(계약 02 "QR 교환" · "참가자 목록에서 공유", 05 "명함 건네기"). 받은 명함 상세의 `나도 명함 주기`와
/// 참가자 목록의 줄마다 `명함 주기`가 같은 칸을 쓴다. 상태는 셋이다:
/// * 건네기 전: 나갈 명함의 이름과 `바꾸기`(내 명함이 여러 장일 때), 아래 채움 버튼
/// * 건넨 뒤: `○○ 명함을 줬어요`와 `바꾸기` · `거두기`
/// * 내 명함이 한 장도 없음: 안내와 `명함 만들기`(부르는 쪽이 가는 길을 준다)
///
/// 묶음(`Section`)과 제목은 부르는 쪽이 정한다
nonisolated enum GiveCardPhase: Equatable, Sendable {
  /// 건네기 전. 나갈 명함의 이름(아직 모르면 nil)
  case ready(cardName: String?)
  /// 건넨 뒤. 건넨 명함의 이름(모르면 nil)
  case given(cardName: String?)
  /// 내 명함이 한 장도 없다
  case noCards
}

struct GiveCardPanel<CreateCard: View>: View {
  let phase: GiveCardPhase
  /// 받는 사람의 닉네임(명함이 없을 때의 안내와 화면 읽기에 쓴다)
  let recipientName: String
  /// 채움 버튼의 글자. 받은 명함 상세는 `나도 명함 주기`, 참가자 목록은 `명함 주기`
  var giveTitle = "나도 명함 주기"
  /// 내 명함이 여러 장이다(`바꾸기`를 보인다)
  var canChangeCard = true
  var isWorking = false
  let onGive: () -> Void
  let onPickCard: () -> Void
  let onWithdraw: () -> Void
  /// 명함 만들기로 가는 링크(채움 버튼 모양은 이 칸이 입힌다)
  @ViewBuilder let createCard: () -> CreateCard

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      switch phase {
      case .given(let cardName):
        Label {
          Text(cardName.map { "\($0) 명함을 줬어요" } ?? "명함을 줬어요")
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
            .fixedSize(horizontal: false, vertical: true)
        } icon: {
          Image(systemName: "checkmark.circle.fill")
            .foregroundStyle(Color(.tealFill))
            .accessibilityHidden(true)
        }
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 8) { givenActions }
          VStack(alignment: .leading, spacing: 4) { givenActions }
        }
      case .noCards:
        Text("\(recipientName)님에게 줄 명함이 아직 없어요")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
        createCard()
          .navigationLinkIndicatorVisibility(.hidden)
          .buttonStyle(.dearby(fillsWidth: true))
      case .ready(let cardName):
        HStack(spacing: 6) {
          Text(cardName.map { "\($0) 명함" } ?? "마지막에 건넨 명함")
            .dearbyText(.innerTitle)
            .foregroundStyle(Color(.textPrimary))
            .fixedSize(horizontal: false, vertical: true)
          Spacer(minLength: 8)
          if canChangeCard {
            Button("바꾸기", action: onPickCard)
              .buttonStyle(.dearby(.mint, size: .small))
              .disabled(isWorking)
              .accessibilityLabel("줄 명함 바꾸기")
          }
        }
        Button(giveTitle, action: onGive)
          .buttonStyle(.dearby(fillsWidth: true))
          .disabled(isWorking)
          .accessibilityHint(
            cardName.map { "\(recipientName)님에게 \($0) 명함을 줘요" } ?? "\(recipientName)님에게 내 명함을 줘요")
      }
    }
    .padding(.vertical, 4)
  }

  @ViewBuilder
  private var givenActions: some View {
    if canChangeCard {
      Button("바꾸기", action: onPickCard)
        .buttonStyle(.dearby(.mint, size: .small))
        .disabled(isWorking)
        .accessibilityLabel("건넨 명함 바꾸기")
    }
    Button("거두기", action: onWithdraw)
      .buttonStyle(.dearby(.outline, size: .small))
      .disabled(isWorking)
  }
}
