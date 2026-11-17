import SwiftUI
import UIKit

/// 구독 주소(서버 calendar-feed.md)
nonisolated struct CalendarFeed: Decodable, Equatable, Sendable {
  /// 캘린더 앱의 "URL로 구독"에 넣는 주소(Google 캘린더 · Outlook)
  let url: String
  /// 누르면 기기의 캘린더 앱이 구독 창을 연다
  let webcalUrl: String
  let createdAt: Date
}

/// 캘린더 구독(계약 02 "캘린더로 내보내기", 서버 calendar-feed.md): 담은 활동의 일정을 캘린더 앱이 주기적으로 가져가는 주소 하나.
/// `iPhone 캘린더에 구독`은 `webcalUrl`을 열어 시스템 구독 창을 띄우고, `주소 복사`는 다른 캘린더 앱에 넣을 `url`을 복사한다.
/// `새 주소 만들기`는 이전 주소가 바로 끊긴다고 묻은 뒤 `POST /v1/calendar-feeds/me`. 주소는 처음 볼 때 서버가 만든다(`GET`)
struct CalendarSubscriptionView: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.openURL) private var openURL
  @State private var feed: CalendarFeed?
  @State private var loadFailed = false
  @State private var isRenewing = false
  @State private var confirmsRenewal = false
  @State private var toast: ToastMessage?

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Text("내 활동에 담은 활동의 일정을 캘린더 앱이 가져가요. 상태가 바뀌면 따로 누르지 않아도 캘린더가 바뀌어요.")
          .dearbyText(.body)
          .foregroundStyle(Color(.textPrimary))
          .padding(.top, 8)
        content
        DearbyGroupSection("캘린더에 들어가는 것") {
          explanation("참여가 확정된 활동", "활동 일정")
          explanation("선발 중인 활동", "지금 단계의 일정과 발표 예정일")
          explanation("찜한 활동", "지원 마감일")
        }
        Text("캘린더 앱이 주소를 가져가는 주기만큼(몇 분에서 길면 하루) 늦게 보일 수 있어요.")
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
          .padding(.top, 12)
      }
      .padding(.horizontal, DearbyMetrics.screenHorizontal)
      .padding(.bottom, 40)
    }
    .buttonStyle(.dearbyPress)
    .background(Color(.screenBackground))
    .dearbyLeadingTitle("캘린더 구독")
    .toolbarVisibility(.hidden, for: .tabBar)
    .dearbyToast($toast)
    .task { await load() }
    .confirmationDialog("새 주소를 만들까요?", isPresented: $confirmsRenewal, titleVisibility: .visible) {
      Button("새 주소 만들기", role: .destructive) { Task { await renew() } }
    } message: {
      Text("지금 주소는 바로 끊겨요. 캘린더 앱에 넣어 둔 주소를 새 주소로 바꿔 넣어야 해요.")
    }
  }

  @ViewBuilder
  private var content: some View {
    if let feed {
      DearbyGroupSection {
        Button {
          if let url = URL(string: feed.webcalUrl) { openURL(url) }
        } label: {
          SettingsRow(title: "iPhone 캘린더에 구독", systemImage: "calendar.badge.plus", isExternal: true)
        }
        .accessibilityHint("캘린더 앱의 구독 창을 열어요")
        Button {
          UIPasteboard.general.string = feed.url
          toast = ToastMessage("복사했어요")
        } label: {
          SettingsRow(title: "주소 복사", systemImage: "doc.on.doc")
        }
      }
      Text("Google 캘린더 · Outlook에는 복사한 주소를 \u{2018}URL로 구독\u{2019}에 넣어요. 주소를 아는 사람은 내 일정을 볼 수 있어요.")
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .padding(.top, 8)
      DearbyGroupSection {
        Button {
          confirmsRenewal = true
        } label: {
          SettingsRow(title: "새 주소 만들기", systemImage: "arrow.triangle.2.circlepath")
        }
        .disabled(isRenewing)
        .accessibilityHint("지금 주소는 끊겨요")
      }
    } else if loadFailed {
      DearbyGroupSection {
        DearbyFailureRow(message: "구독 주소를 불러오지 못했어요") { Task { await load() } }
          .padding(.vertical, 12)
      }
    } else {
      ProgressView()
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
  }

  private func explanation(_ title: String, _ value: String) -> some View {
    DearbyGroupRow(minHeight: 56) {
      VStack(alignment: .leading, spacing: 2) {
        Text(title)
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
        Text(value)
          .dearbyText(.caption)
          .foregroundStyle(Color(.textSecondary))
      }
      .padding(.vertical, 6)
    } trailing: {
    }
    .accessibilityElement(children: .combine)
  }

  private func load() async {
    loadFailed = false
    #if DEBUG
      if DebugFixtures.isOn {
        feed = DebugFixtures.decode(DebugFixtures.calendarFeed, as: CalendarFeed.self)
        return
      }
    #endif
    do {
      feed = try await session.send(APIRequest(method: .get, path: "/v1/calendar-feeds/me"))
    } catch {
      if feed == nil { loadFailed = true }
    }
  }

  private func renew() async {
    isRenewing = true
    defer { isRenewing = false }
    #if DEBUG
      if DebugFixtures.isOn {
        toast = ToastMessage("새 주소를 만들었어요")
        return
      }
    #endif
    do {
      feed = try await session.send(APIRequest(method: .post, path: "/v1/calendar-feeds/me"))
      toast = ToastMessage("새 주소를 만들었어요. 캘린더 앱에 다시 구독해 주세요")
    } catch {
      toast = ToastMessage("새 주소를 만들지 못했어요. 잠시 뒤 다시 시도해 주세요")
    }
  }
}
