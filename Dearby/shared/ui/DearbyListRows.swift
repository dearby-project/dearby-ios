import SwiftUI

extension EdgeInsets {
  /// 묶음 제목 줄의 안쪽 여백: 위 16, 좌우는 화면 여백
  fileprivate static let dearbySectionTitle = EdgeInsets(
    top: 16, leading: DearbyMetrics.screenHorizontal, bottom: 0,
    trailing: DearbyMetrics.screenHorizontal)
}

/// 목록에서 한 묶음이 시작하는 큰 제목 줄(시안 `h2`, 22/700). 날짜 머리가 고정되어도 이 제목이 함께 따라오지 않도록
/// 머리 없는 묶음의 한 줄로 둔다. `sub`는 정렬 기준 같은 보조 글(홈)
struct DearbySectionTitleRow: View {
  let title: String
  var sub: String?

  var body: some View {
    Section {
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .dearbyText(.section)
          .foregroundStyle(Color(.textPrimary))
          .accessibilityAddTraits(.isHeader)
        if let sub {
          Text(sub)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
        }
      }
      .listRowInsets(.dearbySectionTitle)
      .listRowSeparator(.hidden)
    }
  }
}

/// 눌러서 그 묶음의 전체 화면으로 가는 큰 제목 줄(시안 `h2` + 작은 오른쪽 꺾쇠, 홈 `내 활동 ›`).
/// `value`는 부르는 쪽 `NavigationStack`의 `navigationDestination(for:)`가 받는다
struct DearbySectionLinkRow<Value: Hashable>: View {
  let title: String
  let value: Value

  var body: some View {
    Section {
      NavigationLink(value: value) {
        HStack(spacing: 4) {
          Text(title)
            .dearbyText(.section)
            .foregroundStyle(Color(.textPrimary))
          Image(systemName: "chevron.right")
            .font(.footnote.weight(.bold))
            .foregroundStyle(Color(.textSecondary))
            .accessibilityHidden(true)
        }
      }
      .navigationLinkIndicatorVisibility(.hidden)
      .accessibilityAddTraits(.isHeader)
      .listRowInsets(.dearbySectionTitle)
      .listRowSeparator(.hidden)
    }
  }
}

/// 날짜 소제목(시안 `dh`, 17/600)
struct DearbyDayHeader: View {
  let title: String

  init(day: CalendarDay, today: CalendarDay) {
    title = day.text(.full, today: today)
  }

  /// 날짜 대신 고른 글(`오늘` · `내일` · `날짜 없음`)
  init(title: String) {
    self.title = title
  }

  var body: some View {
    Text(title)
      .dearbyText(.headline)
      .foregroundStyle(Color(.textPrimary))
      .textCase(nil)
  }
}

/// 실패 줄: 문구 + 다시 시도. 화면 전체가 실패일 때가 아니라 한 묶음만 실패했을 때 쓴다(전체면 `ContentUnavailableView`)
struct DearbyFailureRow: View {
  let message: String
  var retryTitle = "다시 시도"
  /// 홀로 놓이는 줄(홈의 묶음)은 가운데에 둔다
  var centered = false
  let retry: () -> Void

  var body: some View {
    VStack(alignment: centered ? .center : .leading, spacing: 10) {
      Text(message)
        .dearbyText(.body)
        .foregroundStyle(Color(.textSecondary))
        .multilineTextAlignment(centered ? .center : .leading)
      Button(retryTitle, action: retry)
        .buttonStyle(.dearby(.mint, size: .small))
    }
    .frame(maxWidth: .infinity, alignment: centered ? .center : .leading)
    .listRowInsets(.dearbyRow)
    .listRowSeparator(.hidden)
  }
}

/// 목록 끝의 이어 받기 줄: 받는 중이면 돌리는 표시, 실패했으면 실패 줄
struct DearbyMoreFooter: View {
  let state: LoadMoreState
  var centered = false
  let retry: () -> Void

  var body: some View {
    switch state {
    case .idle:
      EmptyView()
    case .loading:
      Section {
        ProgressView()
          .frame(maxWidth: .infinity)
          .listRowSeparator(.hidden)
          .accessibilityLabel("더 불러오는 중")
      }
    case .failed:
      Section {
        DearbyFailureRow(message: "더 불러오지 못했어요", centered: centered, retry: retry)
      }
    }
  }
}

/// `List` 묶음의 머리글 · 바닥글 글(13pt 보조색, Pretendard). 문자열만 주는 `Section("제목")`은 시스템 글꼴로 그려져서 이것을 쓴다
struct DearbyListCaption: View {
  let text: String

  init(_ text: String) {
    self.text = text
  }

  var body: some View {
    Text(text)
      .dearbyText(.caption)
      .foregroundStyle(Color(.textSecondary))
      .textCase(nil)
  }
}
