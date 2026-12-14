/// Runs of the same work, one at a time, as the app's looks through the rips folder and the
/// library are. A run asked for while one is under way does not start beside it; one more
/// follows, since the run under way may have missed what the caller just changed. What a
/// caller wants done after its run waits for a run that starts after it asked.
public struct OneAtATime<Completion> {
    private var isRunning = false
    private var runsAgain = false
    private var waiting: [Completion] = []

    public init() {}

    /// Asks for a run, with what to do after it. True if the caller starts one now, with
    /// `begin`; false while one is under way: another follows it.
    public mutating func request(then completion: Completion? = nil) -> Bool {
        if let completion { waiting.append(completion) }
        if isRunning { runsAgain = true }
        return !isRunning
    }

    /// Starts a run, and gives what to do when it ends: what was asked for before it started.
    public mutating func begin() -> [Completion] {
        isRunning = true
        runsAgain = false
        defer { waiting = [] }
        return waiting
    }

    /// Ends the run. True if the caller starts another now: one was asked for meanwhile.
    public mutating func end() -> Bool {
        isRunning = false
        return runsAgain
    }
}
