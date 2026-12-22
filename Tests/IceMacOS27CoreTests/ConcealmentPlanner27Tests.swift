import Foundation
import Testing
@testable import IceMacOS27Core

@Suite("ConcealmentPlanner27")
struct ConcealmentPlanner27Tests {
    let layout: [String: MacOS27Section] = ["visible.app": .visible, "hidden.app": .hidden, "always.app": .alwaysHidden]

    @Test("Everything hidden conceals hidden and always-hidden apps")
    func allHidden() {
        #expect(ConcealmentPlanner27.concealedSets(layout: layout, state: .allHidden) == [["hidden.app", "always.app"]])
    }

    @Test("Revealing the hidden section conceals only always-hidden apps")
    func hiddenRevealed() {
        #expect(ConcealmentPlanner27.concealedSets(layout: layout, state: .hiddenRevealed) == [["always.app"]])
    }

    @Test("Revealing everything needs no assertion")
    func allRevealed() {
        #expect(ConcealmentPlanner27.concealedSets(layout: layout, state: .allRevealed).isEmpty)
    }

    @Test("Nothing to conceal needs no assertion")
    func nothingToConceal() {
        #expect(ConcealmentPlanner27.concealedSets(layout: ["a": .visible], state: .allHidden).isEmpty)
        #expect(ConcealmentPlanner27.concealedSets(layout: ["a": .hidden], state: .hiddenRevealed).isEmpty)
    }

    @Test("The allowlist is every running app except the concealed ones, sorted")
    func allowlist() {
        #expect(ConcealmentPlanner27.allowlist(concealing: ["b"], running: ["z", "a", "b"]) == ["a", "z"])
    }

    @Test("A saved visible app may publish its item while an old assertion is still active")
    func reopeningVisibleApp() {
        let candidates = ConcealmentPlanner27.assessmentCandidates(
            running: ["hidden.app"], launching: [], saved: layout
        )
        #expect(ConcealmentPlanner27.allowlist(concealing: ["hidden.app"], running: candidates) == ["visible.app"])
    }

    @Test("A first-time visible app is allowed before appearing in the running snapshot")
    func firstLaunchDoesNotRevealSavedHiddenApps() {
        let candidates = ConcealmentPlanner27.assessmentCandidates(
            running: ["existing.app", "hidden.app"],
            launching: ["new.app", "always.app"],
            saved: layout
        )
        #expect(ConcealmentPlanner27.allowlist(concealing: ["hidden.app"], running: candidates)
                == ["existing.app", "new.app", "visible.app"])
    }

    @Test("Default-visible owners are allowed before relaunch, stale visible positions cannot undo a move")
    func rememberedVisibleOwners() {
        let order = ["returning.app:Item-0", "returning.app:Named", "hidden.app:Item-0", "always.app:Old", "invalid"]
        let candidates = ConcealmentPlanner27.assessmentCandidates(
            running: [], launching: [], saved: layout, visibleOrder: order
        )
        #expect(candidates == ["returning.app", "visible.app"])
    }

    @Test("New processes can publish immediately without opening the bar when they have no item")
    func accessoryWithoutItem() {
        let launches = [pid_t(31): "com.apple.WebKit.Networking", 32: "new.app"]
        let candidates = ConcealmentPlanner27.assessmentCandidates(
            running: [], launching: Set(launches.values), saved: layout
        )
        #expect(candidates.isSuperset(of: launches.values))
        let owners = ConcealmentPlanner27.visibleItemOwners(saved: layout, visibleOrder: ["new.app.helper:Item-0"])
        #expect(owners.isDisjoint(with: launches.values))
        #expect(ConcealmentPlanner27.launchNeedingRecovery(
            pending: launches, initiallyMissing: [31, 32], stillMissing: [31, 32],
            visibleOwners: owners, currentBundleID: { launches[$0] }
        ) == nil)
    }

    @Test("Explicit and remembered visible owners can still recover after two missing reads")
    func missingOnRelaunch() {
        let owners = ConcealmentPlanner27.visibleItemOwners(saved: layout, visibleOrder: ["returning.app:Item-0"])
        for owner in ["visible.app", "returning.app"] {
            #expect(ConcealmentPlanner27.launchNeedingRecovery(
                pending: [5: owner], initiallyMissing: [5], stillMissing: [5],
                visibleOwners: owners, currentBundleID: { _ in owner }
            ) == owner)
        }
    }

    @Test("Late publication, a stale process, and a move to hidden cancel recovery")
    func cancelledRecovery() {
        func recovery(_ first: Set<pid_t>, _ second: Set<pid_t>, owner: String? = "visible.app",
                      visible: Set<String> = ["visible.app"]) -> String? {
            ConcealmentPlanner27.launchNeedingRecovery(
                pending: [5: "visible.app"], initiallyMissing: first, stillMissing: second,
                visibleOwners: visible, currentBundleID: { _ in owner }
            )
        }
        #expect(recovery([5], []) == nil)
        #expect(recovery([], [5]) == nil)
        #expect(recovery([5], [5], owner: nil) == nil)
        #expect(recovery([5], [5], owner: "other.app") == nil)
        #expect(recovery([5], [5], visible: []) == nil)
    }

    @Test("Live assertions conceal only what all of them conceal")
    func effectivelyConcealed() {
        #expect(ConcealmentPlanner27.effectivelyConcealed(sets: [["b", "c"], ["c"]]) == ["c"])
        #expect(ConcealmentPlanner27.effectivelyConcealed(sets: []).isEmpty)
    }
}
