import Foundation
import Testing
@testable import RungCore

@Test func reversedOffsetsStillMatch() {
    let quiz = Ladder.quiz
    #expect(Ladder.matching(Array(quiz.triggers.reversed())) == quiz)
    #expect(Ladder.named("  QUIZ ") == quiz)
    #expect(Ladder.matching(Array(quiz.triggers.dropLast())) == nil)
}
