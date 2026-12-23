import SwiftUI
import WidgetKit

struct ShelfWidgetEntry: TimelineEntry {
  let date: Date
  let itemId: String?
  let title: String
  let subtitle: String
  let progressRatio: Double
  let remainingSec: Int
  let isPlaying: Bool
}

struct ShelfWidgetProvider: TimelineProvider {
  private var sharedDefaults: UserDefaults {
    let appBundleId = (Bundle.main.bundleIdentifier ?? "com.shcworks.shelfplus")
      .replacingOccurrences(of: ".ShelfPlusWidget", with: "")
    return UserDefaults(suiteName: "group.\(appBundleId)") ?? .standard
  }

  func placeholder(in context: Context) -> ShelfWidgetEntry {
    ShelfWidgetEntry(
      date: Date(),
      itemId: "placeholder",
      title: "Project Hail Mary",
      subtitle: "Chapter 1",
      progressRatio: 0.35,
      remainingSec: 5400,
      isPlaying: true
    )
  }

  func getSnapshot(
    in context: Context,
    completion: @escaping (ShelfWidgetEntry) -> Void
  ) {
    completion(loadEntry())
  }

  func getTimeline(
    in context: Context,
    completion: @escaping (Timeline<ShelfWidgetEntry>) -> Void
  ) {
    let entry = loadEntry()
    completion(Timeline(entries: [entry], policy: .never))
  }

  private func loadEntry() -> ShelfWidgetEntry {
    let defaults = sharedDefaults
    let itemId = defaults.string(forKey: "shelf_widget_item_id")
    let title = defaults.string(forKey: "shelf_widget_title") ?? "Shelf Plus"
    let chapter = defaults.string(forKey: "shelf_widget_chapter_title")
    let author = defaults.string(forKey: "shelf_widget_author")
    let subtitle = (chapter?.isEmpty == false ? chapter : author) ?? "Tap to open library"
    let progress = defaults.double(forKey: "shelf_widget_progress_ratio")
    let remaining = defaults.integer(forKey: "shelf_widget_remaining_sec")
    let playing = defaults.bool(forKey: "shelf_widget_is_playing")
    return ShelfWidgetEntry(
      date: Date(),
      itemId: itemId,
      title: title,
      subtitle: subtitle,
      progressRatio: min(max(progress, 0.0), 1.0),
      remainingSec: max(remaining, 0),
      isPlaying: playing
    )
  }
}

struct ShelfPlusWidgetEntryView: View {
  @Environment(\.widgetFamily) private var family
  var entry: ShelfWidgetProvider.Entry

  var body: some View {
    switch family {
    case .accessoryInline:
      Text(entry.title)
    case .accessoryRectangular:
      VStack(alignment: .leading, spacing: 2) {
        Text(entry.title)
          .font(.headline)
          .lineLimit(1)
        Text(entry.subtitle)
          .font(.caption)
          .lineLimit(1)
        ProgressView(value: entry.progressRatio)
      }
    default:
      VStack(alignment: .leading, spacing: 6) {
        HStack {
          Image(systemName: entry.isPlaying ? "pause.circle.fill" : "play.circle.fill")
            .font(.title2)
            .foregroundColor(Color(red: 0.58, green: 0.25, blue: 0.11))
          VStack(alignment: .leading, spacing: 2) {
            Text(entry.title)
              .font(.headline)
              .lineLimit(1)
            Text(entry.subtitle)
              .font(.caption)
              .foregroundColor(.secondary)
              .lineLimit(1)
          }
          Spacer()
        }
        Spacer(minLength: 4)
        ProgressView(value: entry.progressRatio)
          .tint(Color(red: 0.58, green: 0.25, blue: 0.11))
        if entry.remainingSec > 0 {
          Text(formatRemaining(entry.remainingSec))
            .font(.caption2)
            .foregroundColor(.secondary)
        }
      }
      .padding(12)
    }
  }

  private func formatRemaining(_ seconds: Int) -> String {
    if seconds < 60 { return "<1m left" }
    let totalMin = seconds / 60
    let hours = totalMin / 60
    let mins = totalMin % 60
    return hours > 0 ? "\(hours)h \(mins)m left" : "\(mins)m left"
  }
}

@main
struct ShelfPlusWidget: Widget {
  let kind: String = "ShelfPlusWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: ShelfWidgetProvider()) { entry in
      ShelfPlusWidgetEntryView(entry: entry)
    }
    .configurationDisplayName("Shelf Plus")
    .description("View your current audiobook progress and resume listening.")
    .supportedFamilies([
      .systemSmall,
      .systemMedium,
      .accessoryRectangular,
      .accessoryInline,
    ])
  }
}
