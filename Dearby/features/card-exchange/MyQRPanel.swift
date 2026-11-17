import SwiftUI

/// 내 QR(계약 02 "QR 교환"): 건넬 명함 칩 → QR → 닉네임과 핸들 → 남은 시간 → 만난 곳. 찍히면 맨 위에
/// "○○님이 내 명함을 받았어요"와 거두기를, 그 사람이 명함을 주면 "○○님이 명함을 줬어요"와 받은 명함으로 가는 길을 보인다. 코드 흐름은 `MyQRModel`이 맡고 이 뷰는 그리기만 한다.
/// QR을 누르면 화면 가득 크게 보는 것(`onZoom`)과 명함 · 활동 고르기 시트는 부르는 화면이 띄운다
struct MyQRPanel: View {
  let model: MyQRModel
  let name: String
  let handle: String
  let onPickCard: () -> Void
  let onPickActivity: () -> Void
  let onRefresh: () -> Void
  let onZoom: () -> Void
  let onOpenReceived: (String) -> Void
  let onWithdraw: () -> Void

  @State private var isConfirmingWithdraw = false

  var body: some View {
    VStack(spacing: 16) {
      if let redeemed = model.redeemed {
        redeemedCard(redeemed)
      }
      Text("이 QR을 찍은 사람이 내 명함을 받아요. 한 번 찍히면 바로 새 코드로 바뀌어요")
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .multilineTextAlignment(.center)

      Button(action: onPickCard) {
        HStack(spacing: 4) {
          Text(model.card.map { "\($0.name) 명함" } ?? "명함 고르는 중")
          Image(systemName: "chevron.down")
            .font(.caption2.weight(.bold))
            .accessibilityHidden(true)
        }
      }
      .buttonStyle(.dearby(.mint, size: .small))
      .disabled(model.card == nil)
      .accessibilityLabel(model.card.map { "건넬 명함 \($0.name)" } ?? "건넬 명함 고르는 중")
      .accessibilityHint("다른 명함으로 바꿔요")

      code

      VStack(spacing: 4) {
        Text("\(name) · @\(handle)")
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
          .lineLimit(1)
        status
      }
      .multilineTextAlignment(.center)

      // 만난 곳은 선 묶음이 아니라 교환 알림과 같은 카드 면이다(흰 면 + 옅은 그림자)
      Button(action: onPickActivity) {
        DearbyGroupRow(minHeight: 56) {
          HStack(spacing: 12) {
            Image(systemName: "mappin.and.ellipse")
              .foregroundStyle(Color.accentColor)
              .frame(width: 22)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
              Text(model.activity == nil ? "만난 곳" : "만난 곳으로 남아요")
                .dearbyText(.caption)
                .foregroundStyle(Color(.textSecondary))
              Text(model.activity?.title ?? "활동 없이 날짜만 남아요")
                .dearbyText(.innerTitle)
                .foregroundStyle(Color(.textPrimary))
                .lineLimit(2)
            }
            .padding(.vertical, 8)
          }
        } trailing: {
          Text(model.activity == nil ? "고르기" : "바꾸기")
            .dearbyText(.controlLabel)
            .foregroundStyle(Color.accentColor)
        }
      }
      .buttonStyle(.dearbyPress)
      .accessibilityElement(children: .combine)
      .accessibilityHint("만난 곳으로 남길 활동을 골라요")
      .dearbyControlSurface(cornerRadius: DearbyRadius.section)

      Text("이 화면에서는 밝기가 자동으로 올라가요")
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
        .multilineTextAlignment(.center)
    }
    .frame(maxWidth: .infinity)
    .confirmationDialog(
      "건넨 명함을 거둘까요?", isPresented: $isConfirmingWithdraw, titleVisibility: .visible
    ) {
      Button("거두기", role: .destructive, action: onWithdraw)
    } message: {
      Text(
        "거두면 \(model.redeemed?.person.map { "\($0.name)님에게는" } ?? (model.redeemed?.isGuest == true ? "그 사람에게는" : "상대에게는")) 공개 프로필만 보여요. 이미 본 내용은 되돌릴 수 없어요"
      )
    }
    .onChange(of: model.redeemed.map(Self.redeemedTitle)) { _, title in
      if let title { AccessibilityNotification.Announcement(title).post() }
    }
  }

  // MARK: QR

  @ViewBuilder
  private var code: some View {
    switch model.phase {
    case .active:
      Button(action: onZoom) {
        DearbyQRCode(image: model.image)
      }
      .buttonStyle(.dearbyPress)
      .frame(maxWidth: 240)
      .accessibilityLabel("내 QR")
      .accessibilityHint("화면 가득 크게 봐요")
    case .preparing:
      DearbyQRCode(image: nil)
        .overlay { ProgressView() }
        .frame(maxWidth: 240)
        .accessibilityLabel("QR을 만드는 중")
    case .failed:
      DearbyQRCode(image: nil)
        .overlay {
          Image(systemName: "wifi.slash")
            .font(.title)
            .foregroundStyle(Color(.textSecondary))
            .accessibilityHidden(true)
        }
        .frame(maxWidth: 240)
        .accessibilityHidden(true)
    }
  }

  @ViewBuilder
  private var status: some View {
    switch model.phase {
    case .active(let deadline):
      TimelineView(.periodic(from: .now, by: 1)) { context in
        let seconds = max(0, Int(deadline.timeIntervalSince(context.date).rounded(.up)))
        Text("\(seconds)초 뒤 새 코드로 바뀌어요")
          .monospacedDigit()
      }
      .dearbyText(.caption)
      .foregroundStyle(Color(.textSecondary))
      // 1초마다 읽지 않게 화면 읽기에는 고정된 글을 준다
      .accessibilityLabel("1분마다 새 코드로 바뀌어요")
    case .preparing:
      Text("새 코드를 만들고 있어요")
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
    case .failed(let message):
      Text(message)
        .dearbyText(.caption)
        .foregroundStyle(Color(.textSecondary))
      Button("새로 고침", action: onRefresh)
        .buttonStyle(.dearby(.mint, size: .small))
    }
  }

  // MARK: 찍힘

  /// 찍히면 `○○님이 내 명함을 받았어요`, 그 뒤 그 사람이 "나도 명함 주기"를 하면 `○○님이 명함을 줬어요`
  private static func redeemedTitle(_ redeemed: MyQRModel.Redeemed) -> String {
    if redeemed.isGuest { return "가입하지 않은 사람이 내 명함을 받았어요" }
    let name = redeemed.person.map { "\($0.name)님이" } ?? "누군가"
    return redeemed.gaveBack ? "\(name) 명함을 줬어요" : "\(name) 내 명함을 받았어요"
  }

  @ViewBuilder
  private func redeemedActions(_ redeemed: MyQRModel.Redeemed) -> some View {
    if let id = redeemed.receivedCardId {
      Button("받은 명함 보기") { onOpenReceived(id) }
        .buttonStyle(.dearby(.mint, size: .small))
    }
    if redeemed.givenCardId != nil, !redeemed.isWithdrawn {
      Button("거두기") { isConfirmingWithdraw = true }
        .buttonStyle(.dearby(.outline, size: .small))
        .disabled(model.isWithdrawing)
    }
  }

  private func redeemedCard(_ redeemed: MyQRModel.Redeemed) -> some View {
    HStack(alignment: .top, spacing: 12) {
      DearbyAvatar(
        name: redeemed.person?.name ?? (redeemed.isGuest ? "?" : ""),
        imageURL: URL.web(redeemed.person?.imageUrl),
        diameter: 40, style: .innerTitle)
      VStack(alignment: .leading, spacing: 8) {
        Text(Self.redeemedTitle(redeemed))
          .dearbyText(.innerTitle)
          .foregroundStyle(Color(.textPrimary))
          .fixedSize(horizontal: false, vertical: true)
        if redeemed.isWithdrawn {
          Text("건넨 명함을 거뒀어요")
            .dearbyText(.caption)
            .foregroundStyle(Color(.textSecondary))
        }
        // 큰 글씨에서 두 버튼이 한 줄에 들어가지 않으면 위아래로 쌓는다
        ViewThatFits(in: .horizontal) {
          HStack(spacing: 8) { redeemedActions(redeemed) }
          VStack(alignment: .leading, spacing: 4) { redeemedActions(redeemed) }
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      Button {
        model.redeemed = nil
      } label: {
        Image(systemName: "xmark")
          .font(.footnote.weight(.semibold))
          .foregroundStyle(Color(.textSecondary))
          .frame(width: 44, height: 44)
          .contentShape(.rect)
      }
      .buttonStyle(.dearbyPress)
      .padding(.top, -10)
      .padding(.trailing, -10)
      .accessibilityLabel("닫기")
    }
    .padding(16)
    .dearbyCardSurface(cornerRadius: DearbyRadius.section)
  }
}

#Preview("코드가 떠 있음") {
  ScrollView {
    MyQRPanel(
      model: MyQRModel(
        phase: .active(deadline: .now.addingTimeInterval(53)),
        image: DearbyQRCode.image(for: "https://dearby.wid.io.kr/x#preview"),
        card: ProfileCard(id: "1", name: "개발 행사용", isDefault: false, items: []),
        activity: MetActivity(id: "a", name: "1일차", programName: "테크 컨퍼런스 2026")),
      name: "도윤", handle: "doyun", onPickCard: {}, onPickActivity: {}, onRefresh: {}, onZoom: {},
      onOpenReceived: { _ in }, onWithdraw: {}
    )
    .padding(DearbyMetrics.screenHorizontal)
  }
  .background(Color(.screenBackground))
}

#Preview("찍힘 · 새 코드를 받지 못함") {
  ScrollView {
    MyQRPanel(
      model: MyQRModel(
        phase: .failed("새 코드를 받지 못했어요"),
        card: ProfileCard(id: "1", name: "기본", isDefault: true, items: []),
        redeemed: MyQRModel.Redeemed(
          person: CardPerson(handle: "harin", name: "하린", imageUrl: nil), receivedCardId: "r",
          givenCardId: "g")),
      name: "도윤", handle: "doyun", onPickCard: {}, onPickActivity: {}, onRefresh: {}, onZoom: {},
      onOpenReceived: { _ in }, onWithdraw: {}
    )
    .padding(DearbyMetrics.screenHorizontal)
  }
  .background(Color(.screenBackground))
  .preferredColorScheme(.dark)
}
