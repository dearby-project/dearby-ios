import SwiftUI

/// 목록 묶음(웹 디자인 시스템 ListGroup): 옅은 면(`Card`)에 테두리 없이(다크는 가는 선), 모서리 12, 줄 사이는 0.5pt 선.
/// 줄은 `DearbyGroupRow`처럼 폭을 채우는 뷰를 그대로 넣는다. 누르는 줄은 부르는 쪽이 `Button`으로 감싼다
struct DearbyGroup<Content: View>: View {
  /// 입력 칸 상자: 흰 면 + 1pt 선(2026-11-17 결정: 입력칸은 흰 면 + 테두리). 아니면 옅은 면에 테두리 없음(다크는 가는 선)
  var isField = false
  @ViewBuilder let content: Content

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: DearbyRadius.control, style: .continuous)
    VStack(spacing: 0) {
      Group(subviews: content) { rows in
        ForEach(rows) { row in
          row
          if row.id != rows.last?.id {
            Rectangle().fill(Color(.divider)).frame(height: 0.5)
          }
        }
      }
    }
    .frame(maxWidth: .infinity)
    .background(Color(isField ? .screenBackground : .card), in: shape)
    .clipShape(shape)
    .overlay { shape.strokeBorder(Color(isField ? .divider : .cardBorder), lineWidth: 1) }
  }
}

/// 제목(있으면)과 묶음 하나. 앞 묶음과 20 떨어진다(제목이 있으면 제목의 위 여백이 그 간격이다)
struct DearbyGroupSection<Content: View>: View {
  var title: String?
  @ViewBuilder let content: Content

  init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
    self.title = title
    self.content = content()
  }

  var body: some View {
    VStack(spacing: 0) {
      if let title { DearbyGroupTitle(title) }
      DearbyGroup { content }
        .padding(.top, title == nil ? 20 : 0)
    }
  }
}

/// 묶음 위의 작은 제목(13pt, 보조 색)
struct DearbyGroupTitle: View {
  let title: String

  init(_ title: String) {
    self.title = title
  }

  var body: some View {
    Text(title)
      .dearbyText(.caption)
      .foregroundStyle(Color(.textSecondary))
      .padding(.horizontal, 16)
      .padding(.top, 20)
      .padding(.bottom, 6)
      .frame(maxWidth: .infinity, alignment: .leading)
      .accessibilityAddTraits(.isHeader)
  }
}

/// 줄 끝의 `>` 표시(누르면 다음 화면이나 시트가 열린다)
struct DearbyChevron: View {
  var body: some View {
    Image(systemName: "chevron.right")
      .font(.footnote.weight(.semibold))
      .foregroundStyle(Color(.textSecondary))
      .accessibilityHidden(true)
  }
}

/// 묶음 안 줄의 틀: 왼쪽 내용 + 오른쪽 내용, 최소 높이 48(`minHeight`로 바꾼다), 좌우 16
struct DearbyGroupRow<Leading: View, Trailing: View>: View {
  var minHeight: CGFloat = 48
  @ViewBuilder let leading: Leading
  @ViewBuilder let trailing: Trailing

  var body: some View {
    HStack(spacing: 12) {
      leading.frame(maxWidth: .infinity, alignment: .leading)
      trailing
    }
    .padding(.horizontal, 16)
    .frame(minHeight: minHeight)
    .contentShape(.rect)
  }
}

/// 이름 | 값(보조 색) | `>` 줄. 값이 길면 말줄임
struct DearbyValueRow: View {
  let title: String
  let value: String?

  var body: some View {
    DearbyGroupRow {
      Text(title)
        .dearbyText(.bodyLarge)
        .foregroundStyle(Color(.textPrimary))
        .lineLimit(1)
    } trailing: {
      if let value {
        Text(value)
          .dearbyText(.body)
          .foregroundStyle(Color(.textSecondary))
          .lineLimit(1)
      }
      DearbyChevron()
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(value.map { "\(title) \($0)" } ?? title)
  }
}

/// `+` 아이콘 | 제목(강조색) | `>` 줄(추가)
struct DearbyAddRow: View {
  let title: String

  var body: some View {
    DearbyGroupRow {
      Label(title, systemImage: "plus.circle")
        .dearbyText(.bodyLarge)
        .foregroundStyle(Color.accentColor)
        .lineLimit(1)
    } trailing: {
      DearbyChevron()
    }
  }
}

/// 두 줄 줄: 위는 굵게(앞에 `prefix`가 있으면 보통 굵기 보조 색으로 붙임), 아래는 보조 색
struct DearbyTitledRow: View {
  /// 굵게 보이는 이름 앞의 보통 굵기 부분("삼성 › "). 없으면 `nil`
  var prefix: String?
  let title: String
  var detail: String?
  var showsChevron = false

  var body: some View {
    DearbyGroupRow {
      VStack(alignment: .leading, spacing: 1) {
        (Text(prefix ?? "").font(.dearby(.body)).foregroundStyle(Color(.textSecondary))
          + Text(title).font(.dearby(.innerTitle)).foregroundStyle(Color(.textPrimary)))
          .lineLimit(1)
          .truncationMode(.middle)
        if let detail {
          Text(detail)
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
            .lineLimit(1)
        }
      }
      .padding(.vertical, 8)
    } trailing: {
      if showsChevron { DearbyChevron() }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      [prefix, title, detail].compactMap { $0 }.joined(separator: " ").replacing("›", with: ""))
  }
}
