// szkolny-ios/Sources/SzkolnyApp/Features/Settings/BellSyncView.swift

import SwiftUI
import SzkolnyCore

public struct BellSyncView: View {
    @Environment(AppState.self) private var appState

    @State private var lessonRanges: [LessonRangeRecord] = []
    @State private var calibrationNote: String?

    public init() {}

    public var body: some View {
        @Bindable var settings = appState.settings

        List {
            Section {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let realTime = SchoolTime.now(date: context.date)
                    let adjustedTime = realTime.addingSeconds(settings.bellSyncOffsetSeconds)
                    let accent = AppTheme.accentColor(for: settings.colorTheme)

                    VStack(spacing: 14) {
                        HStack(spacing: 20) {
                            VStack(spacing: 4) {
                                Text("Czas systemowy")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(realTime.formattedHMS)
                                    .font(.title3.monospacedDigit())
                                    .fontWeight(.medium)
                            }
                            .frame(maxWidth: .infinity)

                            Image(systemName: "arrow.right")
                                .foregroundStyle(.secondary)

                            VStack(spacing: 4) {
                                Text("Czas dzwonków")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(adjustedTime.formattedHMS)
                                    .font(.title3.monospacedDigit())
                                    .fontWeight(.bold)
                                    .foregroundStyle(accent)
                            }
                            .frame(maxWidth: .infinity)
                        }

                        Text("Aktualne przesunięcie: \(formatOffset(settings.bellSyncOffsetSeconds))")
                            .font(.subheadline)
                            .fontWeight(.semibold)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(accent.opacity(0.12), in: Capsule())
                            .foregroundStyle(accent)

                        HStack(spacing: 10) {
                            adjustButton("-10 s", delta: -10, settings: settings)
                            adjustButton("-1 s", delta: -1, settings: settings)
                            adjustButton("+1 s", delta: 1, settings: settings)
                            adjustButton("+10 s", delta: 10, settings: settings)
                        }

                        Button {
                            calibrateBellNow(currentDate: context.date, settings: settings)
                        } label: {
                            Label("Dzwonek zabrzmiał teraz", systemImage: "bell.and.waves.left.and.right.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(lessonRanges.isEmpty)

                        if let calibrationNote {
                            Text(calibrationNote)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }

                        Button("Resetuj do 0 s", role: .destructive) {
                            settings.bellSyncOffsetSeconds = 0
                            calibrationNote = "Zresetowano przesunięcie dzwonków."
                        }
                        .buttonStyle(.bordered)
                        .disabled(settings.bellSyncOffsetSeconds == 0)
                    }
                    .padding(.vertical, 8)
                }
            } header: {
                Text("Kalibracja")
            } footer: {
                Text("Naciśnij „Dzwonek zabrzmiał teraz” w chwili usłyszenia dzwonka w szkole, aby dopasować odliczanie lekcji i przerw co do sekundy.")
            }

            if !lessonRanges.isEmpty {
                Section("Rozkład dzwonków (z korektą)") {
                    ForEach(lessonRanges) { range in
                        let start = range.start.addingSeconds(-settings.bellSyncOffsetSeconds)
                        let end = range.end.addingSeconds(-settings.bellSyncOffsetSeconds)
                        HStack {
                            Text("Lekcja \(range.lessonNumber)")
                                .font(.subheadline)
                                .fontWeight(.medium)
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(range.start.formattedHM) – \(range.end.formattedHM)")
                                    .font(.subheadline.monospacedDigit())
                                if settings.bellSyncOffsetSeconds != 0 {
                                    Text("Czas realny: \(start.formattedHMS) – \(end.formattedHMS)")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Synchronizacja dzwonków")
        .onAppear {
            loadRanges()
        }
        .onChange(of: appState.activeProfile?.id) { _, _ in
            loadRanges()
        }
    }

    private func adjustButton(_ label: String, delta: Int, settings: SettingsStore) -> some View {
        Button(label) {
            settings.bellSyncOffsetSeconds += delta
            calibrationNote = nil
        }
        .buttonStyle(.bordered)
        .font(.subheadline.monospacedDigit())
        .frame(maxWidth: .infinity)
    }

    private func formatOffset(_ seconds: Int) -> String {
        if seconds > 0 { return "+\(seconds) s" }
        return "\(seconds) s"
    }

    private func calibrateBellNow(currentDate: Date, settings: SettingsStore) {
        guard !lessonRanges.isEmpty else { return }
        let nowSec = SchoolTime.now(date: currentDate).inSeconds

        var bestDiff: Int?
        var bestLabel: String = ""

        for range in lessonRanges {
            let candidates: [(Int, String)] = [
                (range.start.inSeconds, "początek lekcji \(range.lessonNumber) (\(range.start.formattedHM))"),
                (range.end.inSeconds, "koniec lekcji \(range.lessonNumber) (\(range.end.formattedHM))")
            ]
            for (bellSec, label) in candidates {
                var diff = bellSec - nowSec
                if diff > 43_200 { diff -= 86_400 }
                if diff < -43_200 { diff += 86_400 }

                if let currentBest = bestDiff {
                    if abs(diff) < abs(currentBest) {
                        bestDiff = diff
                        bestLabel = label
                    }
                } else {
                    bestDiff = diff
                    bestLabel = label
                }
            }
        }

        if let bestDiff {
            settings.bellSyncOffsetSeconds = bestDiff
            calibrationNote = "Skalibrowano do: \(bestLabel) (\(formatOffset(bestDiff)))."
        }
    }

    private func loadRanges() {
        guard let profileId = appState.activeProfile?.id else {
            lessonRanges = []
            return
        }
        lessonRanges = (try? appState.timetableRepo.lessonRanges(profileId: profileId)) ?? []
    }
}
