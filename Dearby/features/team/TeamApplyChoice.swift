import SwiftUI

/// 신청 시트의 지원 방식 묶음(서버 team.md "팀으로 지원하기", 계약 02 "팀으로 지원하기"): 내가 팀장인 팀이 있을 때
/// `혼자 지원` · `○○ 팀으로 지원`(개인 또는 팀을 받는 활동) 가운데 하나, 팀으로만 받으면 팀 줄 하나. 팀으로 지원하면 팀원마다 신청이 생기고
/// 내가 고른 트랙과 답이 팀원 모두에게 간다
struct TeamApplyChoice: View {
  let team: Team
  let allowsIndividual: Bool
  @Binding var asTeam: Bool

  var body: some View {
    Section {
      if allowsIndividual {
        row(title: "혼자 지원", detail: nil, selected: !asTeam) { asTeam = false }
      }
      row(
        title: "\(team.name) 팀으로 지원",
        detail: "팀원 \(team.members.count)명 모두 함께 신청돼요. 고른 트랙과 답이 팀원 모두에게 가요",
        selected: asTeam
      ) { asTeam = true }
      if asTeam, !team.hasValidSize {
        Text(sizeProblem)
          .dearbyText(.caption)
          .foregroundStyle(Color(.danger))
          .listRowSeparator(.hidden)
      }
    } header: {
      DearbyListCaption("지원 방식")
    }
  }

  private var sizeProblem: String {
    let range =
      switch (team.minMembers, team.maxMembers) {
      case (let min?, let max?): "\(min)~\(max)명"
      case (let min?, nil): "\(min)명 이상"
      case (nil, let max?): "\(max)명 이하"
      default: ""
      }
    return "팀원이 \(range)일 때 지원할 수 있어요. 지금 \(team.members.count)명이에요"
  }

  private func row(title: String, detail: String?, selected: Bool, action: @escaping () -> Void)
    -> some View
  {
    Button(action: action) {
      HStack(spacing: 12) {
        VStack(alignment: .leading, spacing: 2) {
          Text(title).dearbyText(.bodyLarge).foregroundStyle(Color(.textPrimary))
          if let detail {
            Text(detail).dearbyText(.caption).foregroundStyle(Color(.textSecondary))
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        DearbyRadio(isSelected: selected)
      }
      .frame(minHeight: 44)
      .contentShape(.rect)
    }
    .listRowBackground(Color(selected ? .mintSolid : .screenBackground))
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}
