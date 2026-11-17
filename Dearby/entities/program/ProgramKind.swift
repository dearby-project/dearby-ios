import Foundation

/// 프로그램 종류의 화면 이름과 아이콘(서버 program.md "종류"의 표). 서버가 종류를 늘리면 모르는 값은 글을 그리지 않는다
nonisolated enum ProgramKind {
  /// 고르는 화면의 순서(지난 활동 추가). 기타가 맨 끝이다
  static let choices = [
    "BOOTCAMP", "CLUB", "CONTEST", "HACKATHON", "STUDY", "CONFERENCE", "MEETUP", "LECTURE",
    "WORKSHOP", "OTHER",
  ]

  /// 화면 이름. 모르는 종류면 nil
  static func label(for kind: String) -> String? {
    switch kind {
    case "BOOTCAMP": "부트캠프"
    case "CLUB": "동아리"
    case "CONTEST": "공모전"
    case "HACKATHON": "해커톤"
    case "STUDY": "스터디"
    case "OTHER": "기타"
    case "CONFERENCE": "컨퍼런스"
    case "MEETUP": "밋업"
    case "LECTURE": "강연"
    case "WORKSHOP": "워크숍"
    default: nil
    }
  }

  /// SF Symbol 이름
  static func symbol(for kind: String) -> String {
    switch kind {
    case "BOOTCAMP": "graduationcap"
    case "CLUB": "person.3"
    case "CONTEST": "trophy"
    case "HACKATHON": "laptopcomputer"
    case "STUDY": "book"
    case "CONFERENCE": "mic"
    case "MEETUP": "person.2"
    case "LECTURE": "studentdesk"
    case "WORKSHOP": "wrench.and.screwdriver"
    default: "square.grid.2x2"
    }
  }
}
