import Foundation

extension ReceivedCard {
  /// 미리보기용 가짜 받은 명함(서버 데이터가 아니다)
  static let samples: [ReceivedCard] = [
    ReceivedCard(
      id: "sample-1", metAt: Date(timeIntervalSince1970: 1_794_800_000),
      activity: MetActivity(id: "a1", name: "1일차", programName: "테크 컨퍼런스 2026"),
      memo: "온디바이스 AI 세션 뒤에 이야기 나눔.\n다음 주에 커피챗 하기로 함",
      profile: ReceivedProfile(
        handle: "harin", name: "하린", realName: "정하린", employmentStatus: "EMPLOYED",
        jobSeeking: false, bio: "제품을 만드는 디자이너예요.",
        socialLinks: [SocialLink(type: "github", username: "harin", url: nil, isPublic: nil)],
        links: [ProfileLink(url: "https://harin.design", title: "포트폴리오", isPublic: nil)],
        contacts: [
          Contact(
            type: "email", value: "harin@example.com", externalId: nil, isPublic: nil,
            verified: true),
          Contact(
            type: "phone", value: "010-1234-5678", externalId: nil, isPublic: nil, verified: nil),
          Contact(
            type: "instagram", value: "harin.design", externalId: nil, isPublic: nil,
            verified: nil),
        ])),
    ReceivedCard(
      id: "sample-2", metAt: Date(timeIntervalSince1970: 1_790_000_000), activity: nil, memo: nil,
      profile: ReceivedProfile(handle: "doyun", name: "도윤")),
  ]
}
