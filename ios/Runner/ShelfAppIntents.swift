import AppIntents
import Foundation

@available(iOS 16.0, *)
struct ResumeAudiobookIntent: AppIntent {
  static var title: LocalizedStringResource = "Resume Audiobook"
  static var description = IntentDescription("Resumes your current audiobook in Shelf Plus.")
  static var openAppWhenRun: Bool = true

  @MainActor
  func perform() async throws -> some IntentResult {
    try? await CarPlayBridgeRegistry.shared.flutterApi?.playFromSearch(query: "")
    return .result()
  }
}

@available(iOS 16.0, *)
struct PlayAudiobookIntent: AppIntent {
  static var title: LocalizedStringResource = "Play Audiobook"
  static var description = IntentDescription("Searches and plays an audiobook in Shelf Plus.")
  static var openAppWhenRun: Bool = true

  @Parameter(title: "Book Title")
  var bookTitle: String

  @MainActor
  func perform() async throws -> some IntentResult {
    try? await CarPlayBridgeRegistry.shared.flutterApi?.playFromSearch(query: bookTitle)
    return .result()
  }
}

@available(iOS 16.0, *)
struct PauseAudiobookIntent: AppIntent {
  static var title: LocalizedStringResource = "Pause Audiobook"
  static var description = IntentDescription("Pauses or resumes playback in Shelf Plus.")
  static var openAppWhenRun: Bool = false

  @MainActor
  func perform() async throws -> some IntentResult {
    try? await CarPlayBridgeRegistry.shared.flutterApi?.togglePlayPause()
    return .result()
  }
}

@available(iOS 16.0, *)
struct ShelfAppShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] {
    AppShortcut(
      intent: ResumeAudiobookIntent(),
      phrases: [
        "Resume my audiobook in \(.applicationName)",
        "Continue listening in \(.applicationName)",
      ],
      shortTitle: "Resume Audiobook",
      systemImageName: "play.circle"
    )
    AppShortcut(
      intent: PlayAudiobookIntent(),
      phrases: [
        "Play an audiobook in \(.applicationName)",
      ],
      shortTitle: "Play Audiobook",
      systemImageName: "books.vertical"
    )
    AppShortcut(
      intent: PauseAudiobookIntent(),
      phrases: [
        "Pause my audiobook in \(.applicationName)",
      ],
      shortTitle: "Pause Audiobook",
      systemImageName: "pause.circle"
    )
  }
}
