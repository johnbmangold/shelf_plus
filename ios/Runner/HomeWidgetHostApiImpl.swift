import Foundation
import WidgetKit

final class HomeWidgetHostApiImpl: HomeWidgetHostApi {
  private enum Keys {
    static let itemId = "shelf_widget_item_id"
    static let title = "shelf_widget_title"
    static let author = "shelf_widget_author"
    static let chapterTitle = "shelf_widget_chapter_title"
    static let progressRatio = "shelf_widget_progress_ratio"
    static let remainingSec = "shelf_widget_remaining_sec"
    static let isPlaying = "shelf_widget_is_playing"
    static let coverPath = "shelf_widget_cover_path"
    static let updatedAtMs = "shelf_widget_updated_at_ms"
  }

  private var sharedDefaults: UserDefaults {
    if let bundleId = Bundle.main.bundleIdentifier,
      let groupDefaults = UserDefaults(suiteName: "group.\(bundleId)")
    {
      return groupDefaults
    }
    return .standard
  }

  func updateWidget(payload: HomeWidgetPayload) throws {
    let defaults = sharedDefaults
    defaults.set(payload.itemId, forKey: Keys.itemId)
    defaults.set(payload.title, forKey: Keys.title)
    defaults.set(payload.author, forKey: Keys.author)
    defaults.set(payload.chapterTitle, forKey: Keys.chapterTitle)
    defaults.set(payload.progressRatio, forKey: Keys.progressRatio)
    defaults.set(payload.remainingSec, forKey: Keys.remainingSec)
    defaults.set(payload.isPlaying, forKey: Keys.isPlaying)
    defaults.set(payload.coverPath, forKey: Keys.coverPath)
    defaults.set(payload.updatedAtMs, forKey: Keys.updatedAtMs)
    if #available(iOS 14.0, *) {
      WidgetCenter.shared.reloadAllTimelines()
    }
  }

  func clearWidget() throws {
    let defaults = sharedDefaults
    [
      Keys.itemId,
      Keys.title,
      Keys.author,
      Keys.chapterTitle,
      Keys.progressRatio,
      Keys.remainingSec,
      Keys.isPlaying,
      Keys.coverPath,
      Keys.updatedAtMs,
    ].forEach { defaults.removeObject(forKey: $0) }
    if #available(iOS 14.0, *) {
      WidgetCenter.shared.reloadAllTimelines()
    }
  }
}
