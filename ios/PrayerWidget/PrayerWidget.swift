import SwiftUI
import WidgetKit

private struct PrayerEvent: Decodable {
    let at: Double
    let name: String
    let city: String
    let label: String
    let zone: String
    var date: Date { Date(timeIntervalSince1970: at / 1000) }
}

private struct PrayerEntry: TimelineEntry {
    let date: Date
    let event: PrayerEvent?
}

private struct PrayerProvider: TimelineProvider {
    private func events() -> [PrayerEvent] {
        let defaults = UserDefaults(suiteName: "group.com.adhkari.adhkari")
        guard let raw = defaults?.string(forKey: "prayer_timeline"),
              let data = raw.data(using: .utf8),
              let events = try? JSONDecoder().decode([PrayerEvent].self, from: data) else { return [] }
        return events.sorted { $0.date < $1.date }
    }
    func placeholder(in context: Context) -> PrayerEntry {
        PrayerEntry(date: Date(), event: nil)
    }
    func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) {
        let now = Date()
        completion(PrayerEntry(date: now, event: events().first { $0.date > now }))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
        let now = Date()
        let future = events().filter { $0.date > now }
        var entries = [PrayerEntry(date: now, event: future.first)]
        for i in future.indices {
            entries.append(PrayerEntry(date: future[i].date.addingTimeInterval(1),
                event: i + 1 < future.count ? future[i + 1] : nil))
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

private struct PrayerWidgetView: View {
    let entry: PrayerEntry
    private func time(_ event: PrayerEvent) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(identifier: event.zone)
        formatter.timeStyle = .short
        return formatter.string(from: event.date)
    }
    var content: some View {
        VStack(spacing: 4) {
            Text(entry.event?.label ?? "اذكاري").font(.caption)
            Text(entry.event?.name ?? "افتح التطبيق").font(.title2.bold())
                .foregroundColor(Color(red: 0.77, green: 0.65, blue: 0.35))
            if let event = entry.event {
                Text(event.city + " · " + time(event)).font(.caption)
            }
        }.foregroundColor(.white).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    var body: some View {
        if #available(iOS 17.0, *) {
            content.containerBackground(for: .widget) {
                Color(red: 0.07, green: 0.24, blue: 0.20)
            }
        } else {
            content.background(Color(red: 0.07, green: 0.24, blue: 0.20))
        }
    }
}

@main
struct AdhkariPrayerWidget: Widget {
    let kind = "AdhkariPrayerWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PrayerProvider()) { entry in
            PrayerWidgetView(entry: entry)
        }
        .configurationDisplayName("اذكاري")
        .description("الصلاة القادمة")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
