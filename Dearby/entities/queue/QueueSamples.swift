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
      logo: "Queue/Logo22", cover: "Queue/Cover22", color: "#F7D800",
      reasons: similar, deadlineText: "마감 D-12",
      desc: "카카오 현업 멘토와 6개월 풀스택·AI·클라우드 집중 과정, 수료 뒤 채용 연계",
      counts: [1, 0, 0],
      openActivities: [
        .init(
          id: "1288", title: "카카오테크 부트캠프 5기", hostLine: "카카오 · 카카오테크 부트캠프",
          recruitment: "11월 15일 23:59 마감", place: "성남 분당구")
      ]),
    QueueProgram(
      id: "42", kind: "BOOTCAMP", title: "크래프톤 정글", organization: "크래프톤",
      cover: "Queue/Cover42", color: "#14171C", reasons: similar, deadlineText: "D-55",
      desc: "크래프톤이 만든 5개월 합숙 SW 개발자 양성 과정, 대전 유성 캠퍼스",
      counts: [0, 3, 0]),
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
      reasons: [followSamsung, similar[0]], deadlineText: "마감 D-6",
      fields: ["데이터·AI", "웹·앱"],
      desc: "삼성 청년 SW·AI 아카데미, 1년 무료 교육과 월 지원금, 수료 뒤 취업 지원까지",
      counts: [1, 0, 16],
      openActivities: [
        .init(
          id: "1287", title: "SSAFY 17기", hostLine: "삼성 · SSAFY",
          recruitment: "11월 9일 17:00 마감", place: "캠퍼스별로 달라요")
      ]),
    QueueProgram(
      id: "62", kind: "CONFERENCE", title: "삼성 AI 포럼", organization: "삼성전자",
      cover: "Queue/Cover62", color: "#1428A0", reasons: [followSamsung]),
    QueueProgram(
      id: "21", kind: "BOOTCAMP", title: "현대자동차그룹 소프티어 부트캠프",
      organization: "현대자동차그룹", cover: "Queue/Cover21", color: "#002C5F", reasons: similar,
      deadlineText: "마감 4시간 19분 후",
      desc: "현대자동차그룹 SW 인재 양성 부트캠프, 수료 뒤 현대차그룹 채용 전형 연계",
      counts: [1, 0, 0],
      openActivities: [
        .init(
          id: "1280", title: "현대자동차그룹 소프티어 부트캠프 9기",
          hostLine: "현대자동차그룹 · 소프티어 부트캠프", recruitment: "11월 3일 14:00 마감",
          place: "서울 강남구")
      ]),
    QueueProgram(
      id: "41", kind: "BOOTCAMP", title: "SKT FLY AI Challenger", organization: "SK텔레콤",
      logo: "Queue/Logo41", color: "#EAAB4A", reasons: similar, deadlineText: "마감 D-5",
      desc: "SK텔레콤 AI 인재 양성 10주 집중 과정, 이론·실습과 해커톤",
      counts: [1, 0, 0],
      openActivities: [
        .init(
          id: "1290", title: "FLY AI Challenger 10기", hostLine: "SK텔레콤 · SKT FLY AI Challenger",
          recruitment: "11월 8일 23:59 마감", place: "서울 관악구")
      ]),
    QueueProgram(
      id: "43", kind: "BOOTCAMP", title: "AIGEN", organization: "SK",
      logo: "Queue/Logosk", color: "#D0102A", reasons: similar, deadlineText: "마감 D-12",
      desc: "SK가 키우는 AI 전문가 2년 과정, 교육비 전액 지원",
      counts: [1, 0, 0],
      openActivities: [
        .init(
          id: "1295", title: "SK AIGEN 1기", hostLine: "SK · AIGEN",
          recruitment: "11월 15일 23:59 마감")
      ]),
  ]

  /// 오늘 본 카드 수. 보고 있던 카드까지 센다(시안 ①의 "7개 중 3개 봤어요", ㉒의 3 / 7)
  static let seen = 3
}
