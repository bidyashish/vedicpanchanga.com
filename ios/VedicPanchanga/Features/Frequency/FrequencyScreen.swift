import SwiftUI

/// Sine / square / saw / triangle tones and white / pink / brown noise.
struct FrequencyScreen: View {
    @Environment(I18n.self) private var i18n
    @State private var synth = Synth()

    private struct Preset: Identifiable { var hz: Double; var label: String?; var id: String { "\(hz)\(label ?? "")" } }
    private struct Group: Identifiable { var title: String; var presets: [Preset]; var id: String { title } }

    private var groups: [Group] {
        func keyed(_ items: [(Double, String?)]) -> [Preset] { items.map { Preset(hz: $0.0, label: $0.1.map(i18n.t)) } }
        return [
            Group(title: i18n.t("freq_most_popular"), presets: keyed([(432, nil), (528, nil), (288, "freq_sacral")])),
            Group(title: i18n.t("freq_vedic"), presets: keyed([(136.1, "freq_om"), (110, "freq_temple"), (40, "freq_gamma")])),
            Group(title: i18n.t("freq_navagraha"), presets: [
                (126.22, "Sun"), (210.42, "Moon"), (144.72, "Mars"), (141.27, "Mercury"), (183.58, "Jupiter"),
                (221.23, "Venus"), (147.85, "Saturn"),
            ].map { Preset(hz: $0.0, label: i18n.planet($0.1)) }),
            Group(title: i18n.t("freq_solfeggio"), presets: keyed([
                (174, "freq_solf_foundation"), (285, "freq_solf_healing"), (396, "freq_solf_liberation"),
                (417, "freq_solf_change"), (528, "freq_solf_love"), (639, "freq_solf_connection"),
                (741, "freq_solf_expression"), (852, "freq_solf_intuition"), (963, "freq_solf_oneness"),
            ])),
            Group(title: i18n.t("freq_chakra"), presets: keyed([
                (256, "freq_root"), (288, "freq_sacral"), (320, "freq_solar_plexus"), (341, "freq_heart"),
                (384, "freq_throat"), (448, "freq_third_eye"), (480, "freq_crown"),
            ])),
            Group(title: i18n.t("freq_stellar"), presets: keyed([
                (263, "freq_sirius"), (292, "freq_vega"), (194.18, "freq_earth_day"), (172.06, "freq_platonic_year"),
            ])),
            Group(title: i18n.t("freq_pulsar"), presets: keyed([
                (30, "freq_crab_pulsar"), (89, "freq_vela_pulsar"), (642, "freq_millisecond_pulsar"), (716, "freq_fastest_pulsar"),
            ])),
            Group(title: i18n.t("freq_cosmic"), presets: keyed([
                (7.83, "freq_schumann"), (33, "freq_black_hole"), (528, "freq_cosmic_dna"), (963, "freq_cosmic_unity"),
            ])),
        ]
    }

    private func hz(_ value: Double) -> String {
        let number = value == value.rounded() ? String(Int(value)) : String(format: "%.2f", value).replacingOccurrences(of: "0$", with: "", options: .regularExpression)
        return "\(number) \(i18n.t("freq_hz"))"
    }

    var body: some View {
        @Bindable var synth = synth
        List {
            Section {
                VStack(spacing: 14) {
                    Text(hz(synth.frequency))
                        .font(.system(size: 44, weight: .semibold, design: .rounded).monospacedDigit())
                        .contentTransition(.numericText())
                    Slider(value: $synth.frequency, in: 1...2000, step: 1) {
                        Text(i18n.t("freq_custom"))
                    } minimumValueLabel: {
                        Text("1").font(.caption)
                    } maximumValueLabel: {
                        Text("2000").font(.caption)
                    }
                    Picker(i18n.t("freq_waveform"), selection: $synth.waveform) {
                        ForEach(Array(Synth.waveKeys.enumerated()), id: \.offset) { index, key in
                            Text(i18n.t(key)).tag(index)
                        }
                    }
                    .pickerStyle(.segmented)
                    Button {
                        synth.toggleTone()
                    } label: {
                        Label(i18n.t(synth.tonePlaying ? "freq_pause" : "freq_play"),
                              systemImage: synth.tonePlaying ? "pause.fill" : "play.fill")
                            .fontWeight(.semibold).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
                .padding(.vertical, 6)
                LabeledContent {
                    Slider(value: $synth.volume, in: 0...1)
                } label: {
                    Label(i18n.t("freq_volume"), systemImage: "speaker.wave.2.fill").labelStyle(.iconOnly)
                }
            } header: {
                Text(i18n.t("freq_generator"))
            } footer: {
                Text(i18n.t("freq_subtitle"))
            }

            ForEach(groups) { group in
                Section(group.title) {
                    FlowLayout(spacing: 8) {
                        ForEach(group.presets) { preset in
                            let on = synth.tonePlaying && synth.frequency == preset.hz
                            Button {
                                synth.frequency = preset.hz
                                synth.playTone()
                            } label: {
                                VStack(spacing: 1) {
                                    Text(hz(preset.hz)).font(.subheadline.weight(.semibold).monospacedDigit())
                                    if let label = preset.label { Text(label).font(.caption2) }
                                }
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .foregroundStyle(on ? Color.white : Color.primary)
                                .background(on ? Color.vpPrimary : Color(.tertiarySystemFill), in: .rect(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            Section(i18n.t("freq_noise")) {
                ForEach(Synth.Noise.allCases, id: \.self) { kind in
                    Button { synth.toggle(kind) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(i18n.t("freq_\(kind.rawValue)_noise")).foregroundStyle(.primary)
                                Text(i18n.t("freq_\(kind.rawValue)_desc")).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: synth.noise == kind ? "pause.circle.fill" : "play.circle.fill").font(.title2)
                        }
                    }
                }
            }
        }
        .navigationTitle(i18n.t("nav_frequency"))
        .onDisappear { synth.shutdown() }
    }
}
