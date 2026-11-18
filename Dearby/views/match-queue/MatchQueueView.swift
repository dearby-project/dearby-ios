import SwiftUI

/// 맞춤 대기열 전체 화면(시안 ㉒-0 → ㉒ → ㉒-b, 앱 위에 전체 화면 커버로). 흐름은 `MatchQueueModel`이 맡고 이 화면은 그린다.
/// 카드는 세로 9:16이고 쇼츠처럼 한 장씩 위아래로 넘긴다(계약 "맞춤 대기열 화면"): 상단 줄과 행동 줄 사이가 세로 페이징 스크롤이고 한 장이 그 자리 높이다.
/// 쓸어 넘기기와 "건너뛰기"가 같은 스크롤로 넘어가고, 마지막 카드 아래 한 장이 끝 화면이다. 시간이 지나 저절로 넘어가는 동작은 없다.
/// 쓸어 내리면 지난 카드를 다시 본다. 동작 줄이기면 넘길 때 움직임 없이 바로 바뀐다.
/// 쓸어 내릴 수 없는 커버라 모든 단계에 닫기 버튼이 있다. 프로그램 화면은 카드나 ⓘ를 누르면 시트로 올라온다.
/// 로그인 시트처럼 루트에 붙은 화면은 이 커버 위에 뜨지 않으니 여기서 열지 않는다
struct MatchQueueView: View {
  @Bindable var model: MatchQueueModel
  @Environment(SessionStore.self) private var session
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isStacked = false
  /// 카드별 이유 칩 줄의 잰 높이(큰 글씨에서 칩이 여러 줄이 되면 카드 폭을 그만큼 줄인다)
  @State private var chipsHeights: [String: CGFloat] = [:]
  /// 끝 화면의 찜한 활동을 눌렀을 때 여는 활동 상세
  @State private var detailItem: QueueItem?

  var body: some View {
    ZStack {
      background
      if model.showsIntro {
        QueueIntroView(
          items: model.items, isPersonalized: model.isPersonalized, isStacked: isStacked,
          onStart: model.startCards)
        closeButton.padding(16)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
      } else {
        cardsScreen
      }
    }
    .sheet(isPresented: $model.isSheetOpen) {
      if let item = model.current {
        NavigationStack {
          ProgramDetailView(destination: ProgramDestination(item.program))
            .dearbyDetailDestinations()
        }
        .presentationDetents([.medium, .large])
      }
    }
    .sheet(item: $detailItem) { item in
      NavigationStack {
        ActivityDetailView(destination: ActivityDestination(item.activity))
          .dearbyDetailDestinations()
      }
    }
    .dearbyToast($model.toast)
    .task {
      guard model.showsIntro else { return }
      try? await Task.sleep(for: .milliseconds(60))
      isStacked = true
    }
  }

  // MARK: 바탕과 닫기

  @ViewBuilder
  private var background: some View {
    if model.showsIntro {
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
      pager
        .padding(.horizontal, DearbyMetrics.screenHorizontal)
        .padding(.top, 12)
      actionRow
    }
  }

  private var topBar: some View {
    HStack {
      closeButton
      Spacer()
      Text("\(model.displayPosition) / \(model.total)")
        .dearbyText(.controlLabel)
        .monospacedDigit()
        .foregroundStyle(Color(.textPrimary))
        .padding(.horizontal, 14)
        .frame(height: 36)
        .glassEffect(.regular, in: .capsule)
        .accessibilityLabel("\(model.total)개 중 \(model.displayPosition)번째")
      Spacer()
      Menu {
        if let item = model.current {
          Button("관심 없어요") { react(.dismiss, to: item) }
          ForEach(item.fields) { field in
            Button("\(field.name) 분야 덜 보기") { react(.lessField, to: item, tag: field) }
          }
          Button("지원 자격이 안 돼요") { react(.ineligible, to: item) }
          Button("이 프로그램 숨기기") { react(.hideProgram, to: item) }
        }
      } label: {
        Image(systemName: "ellipsis")
          .font(.system(size: 16, weight: .semibold))
          .foregroundStyle(Color(.textPrimary))
          .frame(width: 44, height: 44)
          .glassEffect(.regular.interactive(), in: .circle)
      }
      .disabled(model.isAtEnd)
      .accessibilityLabel("더 보기")
    }
    .padding(.horizontal, 16)
    .padding(.top, 4)
  }

  /// 세로로 한 장씩 넘기는 자리: 카드마다 한 쪽이고 마지막에 끝 화면 한 쪽이 붙는다
  private var pager: some View {
    ScrollView(.vertical) {
      LazyVStack(spacing: 0) {
        ForEach(model.items) { item in
          page(item)
            .containerRelativeFrame(.vertical)
            .id(item.id)
        }
        QueueEndView(
          title: model.endTitle, bookmarked: model.items.filter(\.bookmarked),
          onOpen: { detailItem = $0 }
        )
        .containerRelativeFrame(.vertical)
        .id(MatchQueueModel.endID)
      }
      .scrollTargetLayout()
    }
    .scrollTargetBehavior(.paging)
    .scrollPosition(id: $model.position)
    .scrollIndicators(.hidden)
    .onScrollPhaseChange { _, phase in
      if phase == .idle { model.settle(using: session) }
    }
  }

  /// 이유 칩과 세로 9:16 카드 한 장. 칩 줄의 높이는 글자 크기와 줄 수에 따라 달라 그린 뒤 잰다(`chipsHeights`).
  /// 칩 줄 폭은 칩이 한 줄일 때의 카드 폭이고, 카드 폭은 자리의 폭과 (자리 높이 − 잰 칩 줄) × 9/16 가운데 작은 쪽이다. 가운데에 둔다
  private func page(_ item: QueueItem) -> some View {
    GeometryReader { geometry in
      let nominalChipsHeight: CGFloat = 32
      let gap: CGFloat = 12
      let chipsHeight = max(chipsHeights[item.id] ?? nominalChipsHeight, nominalChipsHeight)
      let chipsWidth = min(
        geometry.size.width, max(geometry.size.height - nominalChipsHeight - gap - 14, 0) * 9 / 16)
      let available = max(geometry.size.height - chipsHeight - gap - 14, 0)
      let width = min(chipsWidth, available * 9 / 16)
      VStack(spacing: gap) {
        reasonChips(item)
          .frame(width: chipsWidth, alignment: .topLeading)
          .onGeometryChange(for: CGFloat.self) {
            $0.size.height
          } action: {
            chipsHeights[item.id] = $0
          }
        QueueActivityCard(
          item: item,
          onOpen: { open(item) },
          onLike: { bookmark(item, unbookmarks: false) },
          onSkip: skip,
          onDismiss: { react(.dismiss, to: item) }
        )
        .frame(width: width, height: width * 16 / 9)
      }
      .frame(width: geometry.size.width, height: geometry.size.height)
    }
  }

  /// 서버의 `reasons`를 받은 그대로 칩으로 그린다. 마감 이유("11월 18일 마감")는 깃발, 나머지는 반짝이.
  /// 큰 글씨에서도 자르지 않고(두 줄까지) 글자 크기는 접근성 1단계까지 키운다
  private func reasonChips(_ item: QueueItem) -> some View {
    WrappingHStack(spacing: 6) {
      ForEach(item.reasons, id: \.self) { reason in
        Label(reason, systemImage: reason.hasSuffix(" 마감") ? "flag" : "sparkles")
          .dearbyText(.controlLabel)
          .lineLimit(2)
          .multilineTextAlignment(.leading)
          .foregroundStyle(Color(.mintForeground))
          .padding(.horizontal, 10)
          .padding(.vertical, 6)
          .background(Color(.tealSoft), in: .rect(cornerRadius: 16, style: .continuous))
      }
    }
    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
  }

  // MARK: 행동 줄

  /// 같은 폭으로 나눈 높이 52 버튼 줄: 덜 중요한 행동은 선 버튼, 주된 행동은 청록 채움.
  /// 큰 글씨에서 글이 한 줄에 안 들어가면 아이콘만 있는 줄로 바뀐다(`ViewThatFits`, 이름은 화면 읽기 이름으로 남는다)
  private var actionRow: some View {
    ViewThatFits(in: .horizontal) {
      actionButtons.labelStyle(.titleAndIcon)
      actionButtons.labelStyle(.iconOnly)
    }
    .padding(.horizontal, DearbyMetrics.screenHorizontal)
    .padding(.bottom, 8)
  }

  private var actionButtons: some View {
    HStack(spacing: 8) {
      if model.isAtEnd {
        Button(model.refillFailed ? "다시 받기" : "더 받기") {
          Task { await model.refill(using: session) }
        }
        .buttonStyle(.dearby(.mint, size: .large, fillsWidth: true))
        .disabled(model.isRefilling)
        Button(model.closeTitle, action: model.close)
          .buttonStyle(.dearby(size: .large, fillsWidth: true))
      } else {
        let item = model.current
        Button {
          if let item { react(.dismiss, to: item) }
        } label: {
          Label("관심 없음", systemImage: "xmark")
        }
        .buttonStyle(.dearby(.outline, size: .large, fillsWidth: true))
        Button(action: skip) { Label("건너뛰기", systemImage: "chevron.right") }
          .buttonStyle(.dearby(.outline, size: .large, fillsWidth: true))
        Button {
          if let item { bookmark(item, unbookmarks: true) }
        } label: {
          Label("찜", systemImage: item?.bookmarked == true ? "bookmark.fill" : "bookmark")
        }
        .accessibilityLabel(item?.bookmarked == true ? "찜 취소" : "찜")
        .buttonStyle(.dearby(size: .large, fillsWidth: true))
        .accessibilityAddTraits(item?.bookmarked == true ? .isSelected : [])
      }
    }
  }

  // MARK: 카드 넘기기

  /// 다음 쪽으로 넘긴다. 떠나는 카드에는 넘김이 멈춘 뒤 `SKIP_EARLY` · `COMPLETE`가 남는다
  private func skip() {
    guard let item = model.current else { return }
    go(to: model.nextID(after: item.id))
  }

  private func react(_ signal: QueueSignal, to item: QueueItem, tag: ProgramTag? = nil) {
    guard item.id == model.current?.id else { return }
    if let target = model.react(signal, to: item, tag: tag, leaving: true, using: session) {
      go(to: target)
    }
  }

  /// 찜: 북마크를 채우고 다음 카드로. 이미 찜한 카드에서 단추를 누르면 취소하고 넘기지 않는다(화면 읽기 동작 `찜`은 찜하기만)
  private func bookmark(_ item: QueueItem, unbookmarks: Bool) {
    guard item.id == model.current?.id else { return }
    if item.bookmarked {
      if unbookmarks { model.unbookmark(item, using: session) }
    } else {
      react(.bookmark, to: item)
    }
  }

  /// 이미 넘어간 카드의 늦은 누르기가 시트를 열지 않게 한다
  private func open(_ item: QueueItem) {
    guard model.current?.id == item.id else { return }
    model.openDetail(using: session)
  }

  /// 옮긴다. 동작 줄이기면 움직임 없이 바로 바꾸고 그 자리에서 넘김을 마친다(스크롤이 쉬면 모델이 마친다)
  private func go(to id: String) {
    if reduceMotion {
      model.position = id
      model.settle(using: session)
    } else {
      withAnimation(.easeInOut(duration: 0.25)) { model.position = id }
    }
  }
}
