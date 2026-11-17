import SwiftUI

/// 동아리 등록 요청 시트(계약 02 "동아리": 이름, 소개, 공식 링크(홈페이지나 SNS), 교내 동아리이면 대학. 서버 `POST /v1/club-requests`).
/// Dearby 운영자가 실제로 있는지 · 겹치지 않는지 확인해 만들고, 결과는 소속 화면의 요청 줄에 보인다(알림은 아직 없다)
struct ClubRequestSheet: View {
  @Environment(SessionStore.self) private var session
  @Environment(\.dismiss) private var dismiss
  let store: AffiliationStore
  var onDone: () -> Void = {}
  @State private var name = ""
  @State private var description = ""
  @State private var officialURL = ""
  @State private var school: (id: String, name: String)?
  @State private var isPickingSchool = false
  @State private var isBusy = false
  @State private var errorMessage: String?

  private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

  /// 공식 링크: 스킴이 없으면 `https://`를 붙인다(서버는 https만 받는다)
  private var normalizedURL: String? {
    let text = officialURL.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return nil }
    let full = text.contains("://") ? text : "https://\(text)"
    return URL.web(full).flatMap { $0.scheme == "https" ? full : nil }
  }

  private var canSave: Bool { !trimmedName.isEmpty && normalizedURL != nil }

  var body: some View {
    EntrySheetFrame(
      title: "동아리 등록 요청", saveTitle: "요청하기",
      hasChanges: !name.isEmpty || !description.isEmpty || !officialURL.isEmpty || school != nil,
      canSave: canSave, isBusy: isBusy, errorMessage: errorMessage, detents: [.large],
      onSave: save
    ) {
      Section {
        TextField("동아리 이름", text: $name)
          .onChange(of: name) { name = String(name.prefix(100)) }
          .dearbyFieldRow()
      } header: {
        Text("이름")
      }
      Section {
        TextField("어떤 동아리인지", text: $description, axis: .vertical)
          .lineLimit(3...6)
          .onChange(of: description) { description = String(description.prefix(1000)) }
          .dearbyFieldRow()
      } header: {
        Text("소개 (선택)")
      }
      Section {
        TextField("홈페이지나 SNS 주소", text: $officialURL)
          .keyboardType(.URL)
          .textContentType(.URL)
          .textInputAutocapitalization(.never)
          .autocorrectionDisabled()
          .dearbyFieldRow()
      } header: {
        Text("공식 링크")
      } footer: {
        if !officialURL.isEmpty, normalizedURL == nil {
          Text("https로 시작하는 주소를 넣어 주세요").foregroundStyle(Color(.danger))
        }
      }
      Section {
        Button {
          isPickingSchool = true
        } label: {
          HStack {
            Text(school?.name ?? "대학 고르기")
              .foregroundStyle(school == nil ? Color.accentColor : Color(.textPrimary))
            Spacer()
            DearbyChevron()
          }
          .contentShape(.rect)
        }
        .buttonStyle(.dearbyPress)
        if school != nil {
          Button("대학 빼기", role: .destructive) { school = nil }
        }
      } header: {
        Text("교내 동아리면 대학")
      } footer: {
        Text("여러 대학 학생이 모이는 연합동아리는 비워 두세요. 운영자가 확인한 뒤 등록하고, 결과는 소속 화면에서 볼 수 있어요.")
      }
    }
    .sheet(isPresented: $isPickingSchool) {
      NavigationStack {
        OrganizationPickerView(current: nil, allowsNamed: false, prompt: "대학 검색") { picked in
          if case .listed(let id, let name) = picked { school = (id, name) }
          isPickingSchool = false
        }
        .toolbar {
          ToolbarItem(placement: .cancellationAction) {
            Button {
              isPickingSchool = false
            } label: {
              DearbyToolbarLabel("취소")
            }
          }
          .sharedBackgroundVisibility(.hidden)
        }
      }
    }
  }

  private func save() async {
    guard let url = normalizedURL else { return }
    isBusy = true
    defer { isBusy = false }
    errorMessage = nil
    let trimmedDescription = description.trimmingCharacters(in: .whitespacesAndNewlines)
    do {
      try await store.requestClub(
        ClubRequestBody(
          name: trimmedName, description: trimmedDescription.isEmpty ? nil : trimmedDescription,
          officialUrl: url, parentOrganizationId: school?.id),
        using: session)
      onDone()
      dismiss()
    } catch {
      errorMessage = error.message
    }
  }
}
