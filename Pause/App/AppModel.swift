import Foundation
import SwiftUI
import Combine

@MainActor
final class AppModel: ObservableObject {
    enum Route: Equatable { case home, routines, guides, insights, demoStory, appSelection, plan, aiPlanner, profile, active, reflection, dashboard, settings, adaptiveFocus, focusLab, studyPlanner, focusPrivacy, promises }

    @Published var route: Route = .home
    private(set) var studyBackRoute: Route = .adaptiveFocus
    @Published private(set) var activeSession: SessionDraft?
    @Published private(set) var sessionPausedAt: Date?
    @Published var showingError = false
    @Published var errorMessage = ""

    let preferences = PreferencesStore()
    let screenTime: ScreenTimeControlling
    let notifications = NotificationService()
    let care = CareStore()
    let planner = AIPlanningService()
    let focusStudy = FocusStudyStore()
    #if PAUSE_SOCIAL
    let social = SocialStore()
    let auth = AuthService()
    private var socialObservation: AnyCancellable?
    #endif
    private var careObservation: AnyCancellable?

    init(screenTime: ScreenTimeControlling = ScreenTimeServiceFactory.make()) {
        self.screenTime = screenTime
        self.activeSession = SessionRecoveryStore.load()
        self.sessionPausedAt = activeSession?.timerPausedAt
        #if PAUSE_SOCIAL
        socialObservation = social.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        #endif
        careObservation = care.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }
        if ProcessInfo.processInfo.arguments.contains("-ui-demo") {
            care.loadPresentationDemo()
            route = .demoStory
        }
    }

    func openStudyPage(_ destination: Route, from origin: Route) {
        studyBackRoute = origin
        route = destination
    }

    func updateNickname(_ value: String) {
        preferences.nickname = value
        objectWillChange.send()
    }

    func start(_ draft: SessionDraft) async {
        guard activeSession == nil else {
            presentError("A session is already active.")
            return
        }
        activeSession = draft
        SessionRecoveryStore.save(draft)
        do {
            try await screenTime.beginIntentionalSession(until: draft.plannedEnd)
            await notifications.scheduleSessionEnd(at: draft.plannedEnd)
            route = .active
        } catch {
            focusStudy.recordStartFailure(enrollmentID: draft.researchEnrollmentID, promptCount: draft.focusPromptCount ?? 0)
            activeSession = nil
            SessionRecoveryStore.clear()
            presentError(error.localizedDescription)
        }
    }

    func extendSession(minutes: Int = 5) async {
        guard var session = activeSession, session.actualEnd == nil else { return }
        session.plannedEnd = session.plannedEnd.addingTimeInterval(TimeInterval(minutes * 60))
        session.extensionMinutes += minutes
        activeSession = session
        SessionRecoveryStore.save(session)
        guard sessionPausedAt == nil else { return }
        await notifications.scheduleSessionEnd(at: session.plannedEnd)
        do { try await screenTime.beginIntentionalSession(until: session.plannedEnd) }
        catch { presentError(error.localizedDescription) }
    }

    func togglePause() async {
        guard var session = activeSession, session.actualEnd == nil else { return }
        if let pausedAt = sessionPausedAt {
            let paused = max(0, Date.now.timeIntervalSince(pausedAt))
            session.plannedEnd = session.plannedEnd.addingTimeInterval(paused)
            session.accumulatedPauseSeconds = (session.accumulatedPauseSeconds ?? 0) + paused
            session.timerPausedAt = nil
            activeSession = session
            sessionPausedAt = nil
            SessionRecoveryStore.save(session)
            await notifications.scheduleSessionEnd(at: session.plannedEnd)
        } else {
            let now = Date.now
            sessionPausedAt = now
            session.timerPausedAt = now
            activeSession = session
            SessionRecoveryStore.save(session)
            notifications.cancelSessionNotifications()
        }
    }

    func finishSession() async {
        guard var session = activeSession, session.actualEnd == nil else { return }
        session.actualEnd = min(session.timerPausedAt ?? .now, session.plannedEnd)
        activeSession = session
        SessionRecoveryStore.save(session)
        await screenTime.endIntentionalSession()
        notifications.cancelSessionNotifications()
        route = .reflection
    }

    func cancelSession() async {
        await screenTime.endIntentionalSession()
        notifications.cancelSessionNotifications()
        activeSession = nil
        sessionPausedAt = nil
        SessionRecoveryStore.clear()
        route = .home
    }

    func completeReflection() {
        let wasCoached = activeSession?.focusDecision != nil
        activeSession = nil
        sessionPausedAt = nil
        SessionRecoveryStore.clear()
        route = wasCoached ? .adaptiveFocus : .home
    }

    func clearPrivateState() async {
        await screenTime.endIntentionalSession()
        notifications.cancelSessionNotifications()
        activeSession = nil
        sessionPausedAt = nil
        SessionRecoveryStore.clear()
        focusStudy.delete()
        preferences.reset()
        route = .home
        objectWillChange.send()
    }

    func reconcileSession() async {
        guard var session = activeSession else { return }
        if session.actualEnd != nil || (sessionPausedAt == nil && session.plannedEnd <= .now) {
            if session.actualEnd == nil { session.actualEnd = session.plannedEnd }
            activeSession = session
            SessionRecoveryStore.save(session)
            await screenTime.endIntentionalSession()
            route = .reflection
        } else {
            route = .active
        }
    }

    func presentError(_ message: String) {
        errorMessage = message
        showingError = true
    }
}
