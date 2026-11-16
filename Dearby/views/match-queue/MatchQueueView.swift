import SwiftUI

/// 맞춤 대기열 전체 화면(시안 ㉒-0 → ㉒ → ㉒-b, 홈 위에 전체 화면 커버로). 흐름은 `MatchQueueModel`이 맡고 이 화면은 그린다.
/// 쓸어 내려 닫을 수 없는 커버라 모든 단계에 닫기 버튼이 있다. 카드를 넘기면 위로 날아간 뒤 다음 카드가 나온다(동작 줄이기면 바로 바뀐다).
/// 프로그램 화면은 카드나 ⓘ를 누르면 시트로 올라온다. 로그인 시트처럼 루트에 붙은 화면은 이 커버 위에 뜨지 않으니 여기서 열지 않는다
struct MatchQueueView: View {
  @Bindable var model: MatchQueueModel
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isStacked = false

  var body: some View {
    ZStack {
      background
      switch model.stage {
      case .intro:
        QueueIntroView(programs: model.stack, isStacked: isStacked, onStart: model.startCards)
        closeButton.padding(16)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
      case .cards, .end:
        cardsScreen
      }
    }
    .sheet(isPresented: $model.isSheetOpen) {
      if let program = model.current {
        QueueProgramSheet(program: program)
          .presentationDetents([.medium, .large])
      }
    }
    .task {
      guard model.stage == .intro else { return }
      try? await Task.sleep(for: .milliseconds(60))
      isStacked = true
    }
  }

  // MARK: 바탕과 닫기

  @ViewBuilder
  private var background: some View {
    if model.stage == .intro {
      LinearGradient(
        stops: [
          .init(color: Color(.screenBackground), location: 0),
          .init(color: Color(.screenBackground), location: 0.4),
          .init(color: Color(.tealSoft), location: 1),
        ], startPoint: .top, endPoint: .bottom
      )
      .ignoresSafeArea()
    } else {
      Color(.screenBackground).ignoresSafeArea()
    }
  }

  private var closeButton: some View {
    Button {
      model.close()
    } label: {
      Image(systemName: "xmark")
        .font(.system(size: 16, weight: .semibold))
        .foregroundStyle(Color(.textPrimary))
        .frame(width: 44, height: 44)
        .glassEffect(.regular.interactive(), in: .circle)
    }
    .accessibilityLabel("닫기")
  }

  // MARK: 카드와 끝 화면

  private var cardsScreen: some View {
    VStack(spacing: 0) {
      topBar
      Group {
        if model.stage == .end || model.current == nil {
          QueueEndView()
        } else if let program = model.current {
          cardArea(program)
        }
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.top, 12)
      actionRow
    }
  }

  private var topBar: some View {
    HStack {
      closeButton
      Spacer()
      Text("\(model.position) / \(model.total)")
        .dearbyText(.controlLabel)
        .monospacedDigit()
        .foregroundStyle(Color(.textPrimary))
        .padding(.horizontal, 14)
        .frame(height: 36)
        .glassEffect(.regular, in: .capsule)
        .accessibilityLabel("\(model.total)개 중 \(model.position)번째")
      Spacer()
      Menu {
        Button("관심 없어요") { leave(.dismiss) }
        Button("이 분야는 덜 보기") { leave(.lessField) }
        Button("이 프로그램 숨기기") { leave(nil) }
      } label: {
        Image(systemName: "ellipsis")
          .font(.system(size: 16, weight: .semibold))
          .foregroundStyle(Color(.textPrimary))
          .frame(width: 44, height: 44)
          .glassEffect(.regular.interactive(), in: .circle)
      }
      .disabled(model.stage == .end)
      .accessibilityLabel("더 보기")
    }
    .padding(.horizontal, 16)
    .padding(.top, 4)
  }

  private func cardArea(_ program: QueueProgram) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      WrappingHStack(spacing: 6) {
        ForEach(program.reasons, id: \.text) { reason in
          Label(reason.text, systemImage: reason.kind == .follow ? "sparkles" : "heart")
            .dearbyText(.controlLabel)
            .foregroundStyle(Color(.mintForeground))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color(.tealSoft), in: .capsule)
        }
      }
      ZStack {
        // 뒤에 살짝 보이는 다음 카드
        if model.index + 1 < model.total {
          RoundedRectangle(cornerRadius: DearbyRadius.card, style: .continuous)
            .fill(Color(.card))
            .shadow(color: Color(.cardShadow), radius: 7, y: 2)
            .overlay {
              RoundedRectangle(cornerRadius: DearbyRadius.card, style: .continuous)
                .strokeBorder(Color(.cardBorder), lineWidth: 0.5)
            }
            .padding(.horizontal, 12)
            .padding(.top, 14)
            .padding(.bottom, -14)
            .accessibilityHidden(true)
        }
        QueueProgramCard(
          program: program, onOpen: { open(program) }, onFollow: { leave(.like) },
          onSkip: skip, onDismiss: { leave(.dismiss) }
        )
        .id(program.id)
        .offset(y: model.isLeaving ? -900 : 0)
        .transition(.opacity)
      }
      .padding(.bottom, 14)
    }
  }

  // MARK: 행동 줄

  /// 웹과 같게 같은 폭으로 나눈 높이 52 버튼 줄: 덜 중요한 행동은 선 버튼, 주된 행동은 청록 채움
  private var actionRow: some View {
    HStack(spacing: 8) {
      if model.stage == .end {
        Button("더 받기", action: model.refill)
          .buttonStyle(.dearby(.outline, size: .large, fillsWidth: true))
        Button("홈으로", action: model.close)
          .buttonStyle(.dearby(size: .large, fillsWidth: true))
      } else {
        Button {
          leave(.dismiss)
        } label: {
          Label("관심 없음", systemImage: "xmark")
        }
        .buttonStyle(.dearby(.outline, size: .large, fillsWidth: true))
        Button(action: skip) { Label("건너뛰기", systemImage: "chevron.right") }
          .buttonStyle(.dearby(.outline, size: .large, fillsWidth: true))
        Button {
          leave(.like)
        } label: {
          Label("팔로우", systemImage: "plus.circle")
        }
        .buttonStyle(.dearby(size: .large, fillsWidth: true))
      }
    }
    .labelStyle(.titleAndIcon)
    .padding(.horizontal, DearbyMetrics.screenHorizontal)
    .padding(.bottom, 8)
  }

  // MARK: 카드 넘기기

  private func skip() {
    flyAway { model.skip(animated: !reduceMotion) }
  }

  private func leave(_ signal: QueueSignal?) {
    flyAway { model.leave(signal, animated: !reduceMotion) }
  }

  /// 두 번 누르기를 기다리느라 늦게 온 누르기가 이미 넘어간 카드의 시트를 열지 않게 한다
  private func open(_ program: QueueProgram) {
    guard model.current?.id == program.id else { return }
    model.openDetail()
  }

  /// 날아가는 동안 두 번 넘기지 않는다. 날아가기가 끝나면 다음 카드로 간다(동작 줄이기면 움직임 없이 바로)
  private func flyAway(_ change: () -> Void) {
    guard !model.isLeaving else { return }
    if reduceMotion {
      change()
      return
    }
    withAnimation(.easeIn(duration: 0.2)) {
      change()
    } completion: {
      withAnimation(.easeOut(duration: 0.1)) { model.finishLeaving() }
    }
  }
}
