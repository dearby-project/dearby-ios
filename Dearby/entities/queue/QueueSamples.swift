import Foundation

/// 오늘의 맞춤 대기열 예시(웹 `QUEUE_PROGRAMS`, 시안 ㉒-0의 카드 더미 7장). 태그 칩과 이유 칩이 시안에 그려진 것은 SSAFY 한 장뿐이고
/// 나머지는 시안의 다른 화면에 있는 값만 옮겼다. 서버 API가 생기면 이 파일을 지운다
nonisolated enum QueueSamples {
  private static let similar = [
    QueueProgram.Reason(kind: .similar, text: "관심 표시한 프로그램과 비슷해요")
  ]
  private static let followSamsung = QueueProgram.Reason(kind: .follow, text: "삼성을 팔로우해요")

  static let programs: [QueueProgram] = [
    QueueProgram(
      id: "22", kind: "BOOTCAMP", title: "카카오테크 부트캠프", organization: "카카오",
      logo: "Queue/Logo22", cover: "Queue/Cover22", color: "#F7D800", reasons: similar,
      deadlineText: "마감 D-12"),
    QueueProgram(
      id: "42", kind: "BOOTCAMP", title: "크래프톤 정글", organization: "크래프톤",
      cover: "Queue/Cover42", color: "#14171C", reasons: similar, deadlineText: "D-55"),
    QueueProgram(
      id: "13", kind: "BOOTCAMP", title: "SSAFY", organization: "삼성",
      logo: "Queue/Logo13", cover: "Queue/Cover13", color: "#1428A0",
      tags: [
        .init(systemImage: "graduationcap", label: "자격", text: "전공 무관"),
        .init(systemImage: "calendar", label: "활동", text: "2027년 1월 · 1년"),
        .init(systemImage: "wonsign.circle", text: "무료"),
        .init(systemImage: "sparkles", text: "월 지원금"),
        .init(systemImage: "tablecells", text: "데이터·AI"),
      ],
      reasons: [followSamsung, similar[0]], deadlineText: "마감 D-6"),
    QueueProgram(
      id: "62", kind: "CONFERENCE", title: "삼성 AI 포럼", organization: "삼성전자",
      cover: "Queue/Cover62", color: "#1428A0", reasons: [followSamsung]),
    QueueProgram(
      id: "21", kind: "BOOTCAMP", title: "현대자동차그룹 소프티어 부트캠프",
      organization: "현대자동차그룹", cover: "Queue/Cover21", color: "#002C5F", reasons: similar,
      deadlineText: "마감 4시간 19분 후"),
    QueueProgram(
      id: "41", kind: "BOOTCAMP", title: "SKT FLY AI Challenger", organization: "SK텔레콤",
      logo: "Queue/Logo41", color: "#EAAB4A", reasons: similar,
      deadlineText: "마감 D-5"),
    QueueProgram(
      id: "43", kind: "BOOTCAMP", title: "AIGEN", organization: "SK",
      logo: "Queue/Logosk", color: "#D0102A", reasons: similar,
      deadlineText: "마감 D-12"),
  ]

  /// 오늘 본 카드 수. 보고 있던 카드까지 센다(시안 ①의 "7개 중 3개 봤어요", ㉒의 3 / 7)
  static let seen = 3
}
