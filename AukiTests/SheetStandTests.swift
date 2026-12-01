import SwiftUI
import Testing
@testable import Auki

/// Where the sheets stand: what is drawn for a new place is drawn once the sheet has come to rest in it.
@MainActor
struct SheetStandTests {
    @Test func whatIsDrawnForANewPlaceWaitsForTheSheetToRest() async {
        let stand = SheetStand(rest: .card, details: .medium)
        var drawn: [ResultsView.Rest] = []
        stand.move(to: .list)
        stand.whenAtRest { drawn.append(stand.rest) }
        // The system's spring is still going.
        try? await Task.sleep(for: .seconds(SheetStand.settle / 2))
        #expect(drawn.isEmpty)
        try? await Task.sleep(for: .seconds(SheetStand.settle))
        #expect(drawn == [.list])
    }

    @Test func aSheetMovedAgainMeanwhileIsDrawnOnceForItsLastPlace() async {
        let stand = SheetStand(rest: .card, details: .medium)
        var drawn: [ResultsView.Rest] = []
        stand.move(to: .list)
        stand.whenAtRest { drawn.append(stand.rest) }
        try? await Task.sleep(for: .seconds(0.1))
        stand.move(to: .peek)
        stand.whenAtRest { drawn.append(stand.rest) }
        try? await Task.sleep(for: .seconds(SheetStand.settle * 2))
        #expect(drawn == [.peek])
    }

    @Test func comingDownFromTheListScrollsToTheCardAndNothingElseDoes() {
        let stand = SheetStand(rest: .peek, details: .medium)
        var scrolled = 0
        stand.toTop = { scrolled += 1 }
        stand.move(to: .card)
        stand.move(to: .list)
        #expect(scrolled == 0)
        stand.move(to: .list)
        #expect(scrolled == 0)
        stand.move(to: .card)
        #expect(scrolled == 1)
    }
}
