import SwiftUI

/// Previous day / date picker / next day, plus a "Today" shortcut. `day` is a
/// `yyyy-MM-dd` calendar day at the chosen place, not a device-local Date.
struct DayStepper: View {
    @Environment(I18n.self) private var i18n
    @Binding var day: String
    var tz: TimeZone

    private var today: String { VPDate.dayString(.now, in: tz) }

    private var date: Binding<Date> {
        Binding {
            VPDate.date(day: day, in: tz) ?? .now
        } set: { new in
            day = VPDate.dayString(new, in: tz)
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            Button(i18n.t("calendar_prev_day"), systemImage: "chevron.backward") {
                day = VPDate.addDays(-1, to: day, in: tz)
            }
            Spacer(minLength: 0)
            DatePicker(i18n.t("date"), selection: date, displayedComponents: .date)
                .labelsHidden()
                .environment(\.timeZone, tz)
            if day != today {
                Button(i18n.t("transits_today")) { day = today }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
            }
            Spacer(minLength: 0)
            Button(i18n.t("calendar_next_day"), systemImage: "chevron.forward") {
                day = VPDate.addDays(1, to: day, in: tz)
            }
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
    }
}
