import Foundation

/// Waiting for an answer for so long, and no longer.
///
/// A task group can't do this: leaving the group waits for every child, also for one that was
/// called off, and work that doesn't end when it is called off holds the group for good. Apple's
/// directions are such work: a request called off while it is on its way never answers
/// (measured on 30 Nov 2026, `DESIGN-LOG.md`). So the wait here ends on time whatever the work
/// does, and work that never returns is left behind, not waited for.
enum Deadline {
    /// What `work` gives, or nil when it hasn't come within `seconds`. The work is called off
    /// then, and whatever it gives later is dropped. Nil at once when the caller is called off.
    static func value<Value: Sendable>(within seconds: Double, of work: @escaping @Sendable () async -> Value) async -> Value? {
        let once = Once<Value?>()
        let task = Task { once.resume(await work()) }
        let timer = Task {
            // Ends at the time, or early when the caller is called off or the answer has come.
            try? await Task.sleep(for: .seconds(seconds))
            once.resume(nil)
            task.cancel()
        }
        return await withTaskCancellationHandler {
            let value = await withCheckedContinuation { once.wait($0) }
            timer.cancel()
            return value
        } onCancel: {
            timer.cancel()
        }
    }
}

/// One answer for one waiter: the first `resume` counts, wherever it comes from and whether
/// it comes before or after the waiting began. The later ones are dropped.
final class Once<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Value, Never>?
    private var answer: Value?
    private var answered = false

    /// Called once, by the waiter.
    func wait(_ continuation: CheckedContinuation<Value, Never>) {
        lock.lock()
        if answered, let answer {
            lock.unlock()
            continuation.resume(returning: answer)
        } else {
            self.continuation = continuation
            lock.unlock()
        }
    }

    func resume(_ value: Value) {
        lock.lock()
        guard !answered else { return lock.unlock() }
        answered = true
        if let continuation {
            self.continuation = nil
            lock.unlock()
            continuation.resume(returning: value)
        } else {
            answer = value
            lock.unlock()
        }
    }
}
