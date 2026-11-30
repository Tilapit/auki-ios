import Foundation
import Testing
@testable import Auki

/// Work that doesn't end when it is called off, as Apple's directions don't (`Deadline`).
enum Stubborn {
    /// Never returns, whatever happens to the task.
    static func never() async {
        await withUnsafeContinuation { (_: UnsafeContinuation<Void, Never>) in }
    }

    /// Returns after so long, also when the task has been called off meanwhile.
    static func after(_ seconds: Double) async {
        await withUnsafeContinuation { (continuation: UnsafeContinuation<Void, Never>) in
            DispatchQueue.global().asyncAfter(deadline: .now() + seconds) { continuation.resume() }
        }
    }
}

/// A wait that ends on time, whatever the work does.
struct DeadlineTests {
    @Test func anAnswerInTimeIsGiven() async {
        #expect(await Deadline.value(within: 5) { 7 } == 7)
        let started = ContinuousClock.now
        let late = await Deadline.value(within: 5) { () -> Int in
            await Stubborn.after(0.05)
            return 8
        }
        #expect(late == 8)
        // Not held until the time is up.
        #expect(started.duration(to: .now) < .seconds(3))
    }

    @Test func workThatNeverReturnsAndCanNotBeCalledOffIsNotWaitedFor() async {
        let started = ContinuousClock.now
        let value = await Deadline.value(within: 0.2) { () -> Int in
            await Stubborn.never()
            return 1
        }
        #expect(value == nil)
        // On time, with room for a busy CI runner; a task group would stand here for good.
        #expect(started.duration(to: .now) < .seconds(10))
    }

    @Test func anAnswerThatComesAfterTheTimeIsDropped() async {
        let value = await Deadline.value(within: 0.1) { () -> Int in
            await Stubborn.after(0.4)
            return 1
        }
        #expect(value == nil)
    }

    @Test func aCallerThatIsCalledOffStopsWaitingAtOnce() async {
        let started = ContinuousClock.now
        let waiting = Task {
            await Deadline.value(within: 60) { () -> Int in
                await Stubborn.never()
                return 1
            }
        }
        try? await Task.sleep(for: .seconds(0.05))
        waiting.cancel()
        #expect(await waiting.value == nil)
        #expect(started.duration(to: .now) < .seconds(10))
    }

    @Test func theFirstAnswerCountsAndTheLaterOnesAreDropped() async {
        let once = Once<Int>()
        once.resume(1)
        once.resume(2)
        #expect(await withCheckedContinuation { once.wait($0) } == 1)
    }
}
