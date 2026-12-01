import Foundation
import Testing
@testable import Auki

/// A press that was a drag presses nothing.
@MainActor
struct SheetFingerTests {
    private final class Clock { var now: TimeInterval = 100 }

    private func pressed(_ finger: SheetFinger) -> Bool {
        var pressed = false
        finger.press { pressed = true }
        return pressed
    }

    @Test func aFingerThatStaysWhereItLandedPresses() {
        let finger = SheetFinger()
        #expect(pressed(finger), "Before any finger has landed: VoiceOver, a switch")
        finger.landed(at: 300)
        finger.moved(to: 306)
        finger.moved(to: 294)
        #expect(pressed(finger))
        finger.lifted()
        #expect(pressed(finger))
    }

    @Test func oneThatDragsTheSheetPressesNothingWhicheverComesFirstThePressOrTheLift() {
        let clock = Clock()
        let finger = SheetFinger(clock: { clock.now })
        finger.landed(at: 300)
        finger.moved(to: 312)
        #expect(!pressed(finger), "The press comes before the finger is said to have lifted")
        // Dragged down and back to where it landed: it has moved the sheet all the same.
        finger.moved(to: 300)
        finger.lifted()
        #expect(!pressed(finger), "Or just after")
        clock.now += SheetFinger.after + 0.01
        #expect(pressed(finger), "A press later is a press: VoiceOver's, with no finger on the sheet")
    }

    @Test func theNextFingerStartsAnew() {
        let finger = SheetFinger()
        finger.landed(at: 300)
        finger.moved(to: 500)
        finger.lifted()
        finger.landed(at: 500)
        #expect(pressed(finger), "Tapped right after a drag")
        finger.lifted()
        #expect(pressed(finger))
    }

    @Test func aSecondFingerIsNotWhereTheFirstOneIs() {
        let finger = SheetFinger()
        finger.landed(at: 300)
        finger.landed(at: 600)
        finger.moved(to: 303)
        #expect(pressed(finger))
    }
}
