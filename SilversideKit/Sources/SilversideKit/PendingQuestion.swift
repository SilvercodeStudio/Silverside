/// A question that waits for its answer, as a rip's questions do in the app: what the asker
/// shows, and the continuation that the rip waits in. The continuation is resumed once,
/// whatever comes: an answer, a second answer (two clicks, or a stop as a sheet closes), or
/// another question in this one's place.
public struct PendingQuestion<Question, Answer: Sendable> {
    /// The question that waits, to show; nil when none does.
    public private(set) var question: Question?
    /// The answer when nobody gives one: a stop's, and that of a question that another replaced.
    public let unanswered: Answer
    private var continuation: CheckedContinuation<Answer, Never>?

    public init(unanswered: Answer) {
        self.unanswered = unanswered
    }

    /// Puts the question; `continuation` waits for its answer. A question that still waits
    /// gets `unanswered`.
    public mutating func ask(_ question: Question, _ continuation: CheckedContinuation<Answer, Never>) {
        self.continuation?.resume(returning: unanswered)
        self.question = question
        self.continuation = continuation
    }

    /// Gives the answer to the question that waits, and takes the question away. False, and
    /// nothing is done, when none waits.
    @discardableResult
    public mutating func answer(_ answer: Answer) -> Bool {
        guard let continuation else { return false }
        self.continuation = nil
        question = nil
        continuation.resume(returning: answer)
        return true
    }
}
