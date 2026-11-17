import SwiftUI

/// `List` 안에 놓는 이메일 · 전화 묶음. 왼쪽 종류 기호와 값, 오른쪽에 따로 누르는 ↗(메일 쓰기 · 전화 걸기).
/// 값 쪽을 누르면 값을 복사하고 앱 안 토스트로 알린다. 시안 ㉗-a · ㉗-i에 인증 표시가 없어 "인증됨"은 붙이지 않는다(프로필 수정 줄에만 있다).
/// 줄이 없으면 묶음도 없다
struct ProfileContactSection: View {
  let rows: [ProfileContactRow]
  @Binding var toast: ToastMessage?

  var body: some View {
    if !rows.isEmpty {
      Section {
        ForEach(rows) { row in
          ProfileContactLine(row: row, toast: $toast)
        }
      }
    }
  }
}

/// 이메일 · 전화 한 줄: 값을 누르면 복사, ↗는 메일 쓰기 · 전화 걸기(팀 화면의 팀원 연락처도 같은 줄)
struct ProfileContactLine: View {
  let row: ProfileContactRow
  @Binding var toast: ToastMessage?

  var body: some View {
    HStack(spacing: 12) {
      // 목록 줄 안의 버튼은 `.borderless`여야 줄 전체가 아니라 자기만 눌린다
      Button {
        UIPasteboard.general.string = row.value
        toast = ToastMessage("복사했어요")
      } label: {
        Label {
          Text(row.value).dearbyText(.body).lineLimit(1).truncationMode(.middle)
        } icon: {
          Image(systemName: row.kind == .email ? "envelope" : "phone")
            .foregroundStyle(Color.accentColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
      }
      .buttonStyle(.borderless)
      .foregroundStyle(.primary)
      .accessibilityLabel("\(row.label) \(row.value)")
      .accessibilityHint("복사해요")

      if let url = row.url {
        Link(destination: url) {
          Image(systemName: "arrow.up.right")
            .font(.system(size: 15, weight: .semibold))
            .frame(width: 44, height: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(row.kind == .email ? "이메일 보내기" : "전화 걸기")
      }
    }
  }
}
