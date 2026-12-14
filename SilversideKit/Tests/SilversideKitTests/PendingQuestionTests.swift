import Testing

@testable import SilversideKit

@MainActor struct PendingQuestionTests {
    /// Asks as the app's rip does: a question on the main actor, and a task that waits.
    @MainActor final class Asker {
        var pending = PendingQuestion<String, Int>(unanswered: -1)

        func ask(_ question: String) async -> Int {
            await withCheckedContinuation { pending.ask(question, $0) }
        }

        func answer(_ answer: Int) -> Bool { pending.answer(answer) }

        /// Asks in a task of its own, and comes back when the question waits.
        func asking(_ question: String) async -> Task<Int, Never> {
            let task = Task { await ask(question) }
            while pending.question != question { await Task.yield() }
            return task
        }
    }

    /// The answer goes to the task that waits, and the question goes away.
    @Test func givesTheAnswerToTheAsker() async {
        let asker = Asker()
        let asked = await asker.asking("Replace the files?")
        #expect(asker.answer(1))
        #expect(asker.pending.question == nil)
        #expect(await asked.value == 1)
    }

    /// A second answer, or an answer with no question, does nothing: resuming a continuation
    /// twice is a crash.
    @Test func answersOnlyOnce() async {
        let asker = Asker()
        #expect(!asker.answer(1))
        let asked = await asker.asking("Decode HDCD?")
        #expect(asker.answer(2))
        #expect(!asker.answer(3))
        #expect(await asked.value == 2)
    }

    /// A question put while another waits takes its place, and the first asker is not left
    /// waiting: it gets the answer for a question that nobody answered.
    @Test func aReplacedQuestionIsAnswered() async {
        let asker = Asker()
        let first = await asker.asking("first")
        let second = await asker.asking("second")
        #expect(await first.value == -1)
        #expect(asker.answer(7))
        #expect(await second.value == 7)
    }

    /// Stop answers the question that waits, and a question that comes after it (the rip
    /// asked before it heard of the stop) is answered at once and never shown.
    @Test func noQuestionIsShownAfterStop() async {
        let asker = Asker()
        let waiting = await asker.asking("Replace the files?")
        asker.pending.stopAsking()
        #expect(await waiting.value == -1 && asker.pending.question == nil)

        var shown: Bool?
        let late = await withCheckedContinuation { shown = asker.pending.ask("Decode HDCD?", $0) }
        #expect(late == -1 && shown == false && asker.pending.question == nil)
        // Nothing waits, so an answer does nothing.
        #expect(!asker.answer(1))
    }
}
