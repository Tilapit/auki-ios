import SwiftUI
import Testing
@testable import Auki

/// Where the sheets stand: what is drawn for a new place is drawn once the sheet has come to rest in it.
@MainActor
struct SheetStandTests {
    /// The sheet's spring, which ends when the test says so: nothing here depends on how fast the machine is.
    @MainActor
    final class Spring {
        private var waiting: [CheckedContinuation<Void, Never>] = []
        private(set) var begun = 0

        func wait() async {
            begun += 1
            await withCheckedContinuation { waiting.append($0) }
        }

        /// Every spring that has begun ends.
        func end() {
            for continuation in waiting { continuation.resume() }
            waiting = []
        }
    }

    /// Waits for the condition, in the main actor's own turns: long enough for a slow machine, over at once on a fast one.
    private func until(_ condition: () -> Bool) async {
        for _ in 0..<100_000 where !condition() { await Task.yield() }
    }

    private func stand(_ spring: Spring) -> SheetStand {
        SheetStand(rest: .card, details: .fold, spring: { await spring.wait() })
    }

    @Test func whatIsDrawnForANewPlaceWaitsForTheSheetToRest() async {
        let spring = Spring()
        let stand = stand(spring)
        var drawn: [ResultsView.Rest] = []
        stand.move(to: .list)
        stand.whenAtRest { drawn.append(stand.rest) }
        await until { spring.begun == 1 }
        // The spring is still going.
        #expect(drawn.isEmpty)
        spring.end()
        await until { !drawn.isEmpty }
        #expect(drawn == [.list])
    }

    @Test func aSheetMovedAgainMeanwhileIsDrawnOnceForItsLastPlace() async {
        let spring = Spring()
        let stand = stand(spring)
        var drawn: [ResultsView.Rest] = []
        stand.move(to: .list)
        stand.whenAtRest { drawn.append(stand.rest) }
        await until { spring.begun == 1 }
        stand.move(to: .peek)
        stand.whenAtRest { drawn.append(stand.rest) }
        await until { spring.begun == 2 }
        // Both springs end, the one of the place it was sent away from too.
        spring.end()
        await until { !drawn.isEmpty }
        for _ in 0..<100 { await Task.yield() }
        #expect(drawn == [.peek])
    }

    @Test func comingDownFromTheListScrollsToTheCardAndNothingElseDoes() {
        let stand = SheetStand(rest: .peek, details: .fold)
        var scrolled = 0
        stand.toTop = { scrolled += 1 }
        stand.move(to: .card)
        stand.move(to: .list)
        #expect(scrolled == 0)
        stand.move(to: .list)
        #expect(scrolled == 0)
        stand.move(to: .card)
        #expect(scrolled == 1)
        // Down to half the screen: the card is in it there too. From there to the card nothing is left to scroll.
        stand.move(to: .list)
        stand.move(to: .half)
        #expect(scrolled == 2)
        stand.move(to: .card)
        stand.move(to: .half)
        #expect(scrolled == 2)
    }

    @Test func comingDownFromFullyUpScrollsThePharmacysDetailsToTheirTop() {
        let stand = SheetStand(rest: .card, details: .full)
        var scrolled = 0
        stand.detailsToTop = { scrolled += 1 }
        stand.move(details: .fold)
        #expect(scrolled == 1)
        stand.move(details: .down)
        stand.move(details: .fold)
        #expect(scrolled == 1)
        #expect(stand.rest == .card, "The results' own place is as it was")
    }

    @Test func whatWaitedForASheetTheAppMovesItselfIsNotDrawn() async {
        let spring = Spring()
        let stand = stand(spring)
        var drawn = 0
        stand.move(details: .down)
        stand.whenAtRest { drawn += 1 }
        await until { spring.begun == 1 }
        stand.cancelWaiting()
        spring.end()
        for _ in 0..<100 { await Task.yield() }
        #expect(drawn == 0)
    }
}
