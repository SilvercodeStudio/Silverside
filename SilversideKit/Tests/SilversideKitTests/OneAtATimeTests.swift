import Testing

@testable import SilversideKit

/// The app's looks through the rips folder and the library: one at a time, and one more when
/// asked for meanwhile.
struct OneAtATimeTests {
    /// Runs as the app does: `work` is called for each run with the run's number, and may ask
    /// for more runs; what each caller wanted done is recorded with the run it followed.
    private struct Runner {
        var runs = OneAtATime<String>()
        var count = 0
        var done: [(completion: String, afterRun: Int)] = []

        mutating func request(_ completion: String? = nil, during work: (inout Runner, Int) -> Void = { _, _ in }) {
            guard runs.request(then: completion) else { return }
            var again = true
            while again {
                let completions = runs.begin()
                count += 1
                work(&self, count)
                for completion in completions { done.append((completion, count)) }
                again = runs.end()
            }
        }
    }

    @Test func aRunStartsAtOnceWhenNoneIsUnderWay() {
        var runner = Runner()
        runner.request("first")
        runner.request("second")
        #expect(runner.count == 2)
        #expect(runner.done.map(\.completion) == ["first", "second"] && runner.done.map(\.afterRun) == [1, 2])
    }

    /// Check Again on many rips asks for the lists after each: the requests that come during
    /// one run share the next, and none starts beside it.
    @Test func requestsDuringARunShareOneMore() {
        var runner = Runner()
        runner.request("first") { runner, run in
            guard run == 1 else { return }
            for name in ["a", "b", "c"] { runner.request(name) }
            runner.request()
        }
        #expect(runner.count == 2)
        // Each waits for a run that started after it asked: the first run may have missed its change.
        #expect(runner.done.map(\.completion) == ["first", "a", "b", "c"])
        #expect(runner.done.map(\.afterRun) == [1, 2, 2, 2])
    }

    /// A request during the second run makes a third, and so on, one at a time.
    @Test func eachRunCanBeFollowedByAnother() {
        var runner = Runner()
        runner.request { runner, run in
            if run < 4 { runner.request("during \(run)") }
        }
        #expect(runner.count == 4)
        #expect(runner.done.map(\.afterRun) == [2, 3, 4])
    }

    /// The pieces, as the caller uses them.
    @Test func saysWhenToStartARun() {
        var runs = OneAtATime<Int>()
        let startsFirst = runs.request(then: 1)
        let first = runs.begin()
        let startsBeside = [runs.request(then: 2), runs.request()]
        let followsFirst = runs.end()
        let second = runs.begin()
        let followsSecond = runs.end()
        #expect(startsFirst && first == [1] && startsBeside == [false, false] && followsFirst)
        #expect(second == [2] && !followsSecond)
        let startsLater = runs.request()
        #expect(startsLater)
    }
}
