import AppKit

struct WidgetError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

// Widget files are data only. No executable callbacks, URLs, file references or interpolation.
struct CustomWidget: Decodable, Equatable {
    enum Mode: String, Decodable { case text, clock, countdown }
    let version: Int
    let id: String
    let title: String
    let symbol: String
    let color: String
    let type: Mode
    let caption: String
    let value: String?
    let progress: Double?
    let timeZone: String?
    let target: Date?
    let detail: String?
    let detailCaption: String?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case version, id, title, symbol, color, type, caption, value, progress, timeZone, target, detail,
            detailCaption
    }

    static func validID(_ id: String) -> Bool {
        id.range(of: #"\A[a-z][a-z0-9-]{0,39}\z"#, options: .regularExpression) != nil
    }

    static func decode(_ data: Data) throws -> Self {
        guard data.count <= 16384 else { throw WidgetError("Maximum file size is 16 KiB.") }
        guard let fields = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw WidgetError("Expected a JSON object.")
        }
        let allowed = Set(CodingKeys.allCases.map(\.rawValue))
        if let key = fields.keys.sorted().first(where: { !allowed.contains($0) }) {
            throw WidgetError("Unknown field ‘\(key.prefix(60))’.")
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let widget: Self
        do { widget = try decoder.decode(Self.self, from: data) } catch DecodingError.keyNotFound(let key, _) {
            throw WidgetError("Missing field ‘\(key.stringValue)’.")
        } catch DecodingError.typeMismatch(_, let context), DecodingError.dataCorrupted(let context),
            DecodingError.valueNotFound(_, let context)
        {
            throw WidgetError(
                "Invalid ‘\(context.codingPath.last?.stringValue ?? "widget")’. \(context.debugDescription)")
        }
        try widget.validate()
        return widget
    }

    private func validate() throws {
        guard version == 1 else { throw WidgetError("Expected version 1.") }
        guard Self.validID(id) else {
            throw WidgetError("Use a lowercase ID starting with a letter, up to 40 letters, digits or hyphens.")
        }
        func checkText(_ text: String, _ key: String, max: Int) throws {
            guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                text.count <= max, text.utf8.count <= max * 16,
                text.unicodeScalars.allSatisfy({
                    !CharacterSet.newlines.contains($0) && $0.properties.generalCategory != .control
                        && !$0.properties.isBidiControl
                })
            else { throw WidgetError("‘\(key)’ must be one line of 1–\(max) characters.") }
        }
        try checkText(title, "title", max: 28)
        try checkText(caption, "caption", max: 36)
        guard color.range(of: #"\A#[a-fA-F0-9]{6}\z"#, options: .regularExpression) != nil else {
            throw WidgetError("Use #RRGGBB for color.")
        }
        guard symbol.count <= 80, NSImage(systemSymbolName: symbol, accessibilityDescription: nil) != nil else {
            throw WidgetError("Use a valid SF Symbol, such as star.fill.")
        }
        if let detail { try checkText(detail, "detail", max: 48) }
        if let detailCaption { try checkText(detailCaption, "detailCaption", max: 36) }
        guard (detail == nil) == (detailCaption == nil) else {
            throw WidgetError("Supply both detail and detailCaption, or omit both.")
        }
        switch type {
        case .text:
            guard let value, timeZone == nil, target == nil else {
                throw WidgetError("Text needs value and no timeZone or target.")
            }
            try checkText(value, "value", max: 48)
            if let progress, !(0...1).contains(progress) { throw WidgetError("Progress must be from 0 to 1.") }
        case .clock:
            guard let timeZone, TimeZone(identifier: timeZone) != nil,
                target == nil, value == nil, progress == nil
            else {
                throw WidgetError("Clock needs a timeZone like Asia/Tokyo and no target, value or progress.")
            }
        case .countdown:
            guard let target, (Date.distantPast...Date.distantFuture).contains(target),
                timeZone == nil, value == nil, progress == nil
            else {
                throw WidgetError("Countdown needs an ISO 8601 target and no timeZone, value or progress.")
            }
        }
    }

    var accent: Int { Int(color.dropFirst(), radix: 16) ?? 0x7edaff }

    func reading(at date: Date) -> Reading {
        var display = value ?? "—"
        var secondary = detail
        var label = detailCaption
        if let timeZone, let zone = TimeZone(identifier: timeZone) {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = zone
            display = String(
                format: "%02d:%02d", calendar.component(.hour, from: date), calendar.component(.minute, from: date)
            )
            if detail == nil {
                var style = Date.FormatStyle.dateTime.weekday(.abbreviated).month(.abbreviated).day()
                style.timeZone = zone
                secondary = date.formatted(style)
                label = title
            }
        } else if let target {
            let minutes = Int(ceil(target.timeIntervalSince(date) / 60))
            if minutes <= 0 {
                display = "Now"
            } else if minutes >= 1440 {
                display = "\(minutes / 1440)d \((minutes / 60) % 24)h"
            } else {
                display = Reading.duration(Double(minutes * 60))
            }
            if detail == nil {
                secondary = target.formatted(date: .abbreviated, time: .shortened)
                label = title
            }
        }
        return Reading(display, caption, progress, long: display.count > 10, extra: secondary, label: label)
    }
}
