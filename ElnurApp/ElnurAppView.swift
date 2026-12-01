import SwiftUI
import AVFoundation
import ElnurKit

/// ElnurTTS ana ekrani: Android surumundeki gibi her dil icin ayri bolum —
/// varsayilan ses (acilir menu), ornegi dinle, otomatik dil gecisi, ses yuksekligi, hiz.
struct ElnurAppView: View {
    let config: VoiceAppConfig
    /// Motor adi -> ses
    let voices: [VoiceItem]

    @State private var settings: [String: ElnurSettings.Language] = [:]
    @State private var text = ""
    @State private var tryVoiceID = ""
    @State private var errorText = ""
    @StateObject private var player = SamplePlayer()
    @StateObject private var store = ElnurStore()
    @Environment(\.scenePhase) private var scenePhase

    private var languages: [String] {
        let device = String((Locale.preferredLanguages.first ?? "en").prefix(2))
        var order: [String] = []
        for v in voices {
            let l = String(v.language.prefix(2))
            if !order.contains(l) { order.append(l) }
        }
        return order.filter { $0 == device } + order.filter { $0 != device }
    }

    private func voices(of lang: String) -> [VoiceItem] {
        voices.filter { $0.language.hasPrefix(lang) }
    }

    /// Dilin secili (varsayilan) sesi.
    private func selectedVoice(_ lang: String) -> VoiceItem? {
        let list = voices(of: lang)
        let name = settings[lang]?.voice
        return list.first { $0.name == name } ?? list.first
    }

    private func binding(_ lang: String) -> Binding<ElnurSettings.Language> {
        Binding(
            get: { settings[lang] ?? .default },
            set: { value in
                settings[lang] = value
                ElnurSettings.setLanguage(lang, value)
            })
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    Section {
                        Text(L("app.subtitle.elnur"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .listRowBackground(Color.clear)
                        if !ElnurSettings.isShared {
                            Label(L("settings.unavailable"), systemImage: "exclamationmark.triangle")
                                .font(.footnote)
                                .foregroundStyle(.orange)
                        }
                    }

                    SubscriptionSection(store: store).id("sub")

                    ForEach(languages, id: \.self) { lang in
                        languageSection(lang)
                    }

                    tryItSection.id("try")

                    Section {
                        NavigationLink {
                            ElnurAboutView(voiceCount: voices.count)
                        } label: {
                            Label(L("about.title"), systemImage: "info.circle")
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .navigationTitle(config.appName)
                .task { await store.load() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { Task { await store.refresh() } }
                }
                .onAppear {
                    start()
                    if let target = UserDefaults.standard.string(forKey: "demoScroll") {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { proxy.scrollTo(target, anchor: .top) }
                    }
                }
            }
        }
    }

    // MARK: - Dil bolumu

    private func languageSection(_ lang: String) -> some View {
        let list = voices(of: lang)
        let current = selectedVoice(lang)
        let b = binding(lang)
        return Section {
            Picker(L("lang.voice"), selection: Binding(
                get: { current?.name ?? "" },
                set: { name in
                    var s = b.wrappedValue
                    s.voice = name
                    b.wrappedValue = s
                    if let v = list.first(where: { $0.name == name }) { tryVoiceID = v.id }
                })) {
                ForEach(list) { v in
                    Text("\(v.name), \(L(v.gender == "male" ? "gender.male" : "gender.female"))").tag(v.name)
                }
            }
            .pickerStyle(.menu)

            if let v = current {
                Button {
                    play(SampleSentences.text(for: v), voiceID: v.id)
                } label: {
                    Label(isPlaying(v.id) ? L("button.stop") : L("lang.sample"),
                          systemImage: isPlaying(v.id) ? "stop.fill" : "play.circle")
                }
            }

            if voices.count > list.count {
                Toggle(isOn: Binding(get: { b.wrappedValue.detect },
                                     set: { var s = b.wrappedValue; s.detect = $0; b.wrappedValue = s })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("lang.detect.title"))
                        Text(L("lang.detect.desc")).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }

            sliderRow(title: L("lang.volume"),
                      value: Binding(get: { b.wrappedValue.volumeDB },
                                     set: { var s = b.wrappedValue; s.volumeDB = $0.rounded(); b.wrappedValue = s }),
                      range: ElnurSettings.volumeRange, step: 1,
                      text: Self.dbText(b.wrappedValue.volumeDB))

            sliderRow(title: L("lang.rate"),
                      value: Binding(get: { b.wrappedValue.ratePercent },
                                     set: { var s = b.wrappedValue; s.ratePercent = ($0 / 5).rounded() * 5; b.wrappedValue = s }),
                      range: ElnurSettings.rateRange, step: 5,
                      text: "\(Int(b.wrappedValue.ratePercent))%")
        } header: {
            Text(VoiceAppView.languageName(lang))
        }
    }

    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>,
                           step: Double, text: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title)
                Spacer()
                Text(text).monospacedDigit().foregroundStyle(.secondary)
            }
            .accessibilityHidden(true)
            Slider(value: value, in: range, step: step)
                .accessibilityLabel(title)
                .accessibilityValue(text)
        }
    }

    // MARK: - Deneme

    private var tryItSection: some View {
        Section {
            Picker(L("try.voice"), selection: $tryVoiceID) {
                ForEach(voices) { v in
                    Text("\(v.name) — \(VoiceAppView.languageName(v.language))").tag(v.id)
                }
            }
            .pickerStyle(.menu)
            .onChange(of: tryVoiceID) { old, new in
                // Kullanici kendi metnini yazmadiysa ornek cumleyi yeni sesin diline cevir.
                let oldSample = voices.first { $0.id == old }.map(SampleSentences.text(for:))
                if let v = voices.first(where: { $0.id == new }), text.isEmpty || text == oldSample {
                    text = SampleSentences.text(for: v)
                }
            }

            TextField(L("try.placeholder"), text: $text, axis: .vertical)
                .lineLimit(3...8)
                .accessibilityLabel(L("try.placeholder"))

            Button {
                if player.isPlaying || player.isLoading {
                    player.stop()
                } else {
                    play(text, voiceID: tryVoiceID)
                }
            } label: {
                HStack {
                    Spacer()
                    Label(player.isPlaying || player.isLoading ? L("button.stop") : L("button.play"),
                          systemImage: player.isPlaying || player.isLoading ? "stop.fill" : "play.fill")
                        .font(.headline)
                    Spacer()
                }
                .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
            .disabled(tryVoiceID.isEmpty)

            if !errorText.isEmpty {
                Text(errorText).font(.footnote).foregroundStyle(.red)
            }
        } header: {
            Text(L("try.title"))
        }
    }

    // MARK: - Islemler

    private func isPlaying(_ id: String) -> Bool {
        (player.isPlaying || player.isLoading) && player.playingVoiceID == id
    }

    private func start() {
        AVSpeechSynthesisProviderVoice.updateSpeechVoices()
        var s: [String: ElnurSettings.Language] = [:]
        for l in languages { s[l] = ElnurSettings.language(l) }
        settings = s
        if tryVoiceID.isEmpty, let first = languages.first, let v = selectedVoice(first) {
            tryVoiceID = v.id
            text = SampleSentences.text(for: v)
        }
        if let prepare = config.prepare {
            let id = tryVoiceID
            DispatchQueue.global(qos: .utility).async { prepare(id) }
        }
    }

    private func play(_ text: String, voiceID: String) {
        if isPlaying(voiceID) {
            player.stop()
            return
        }
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        errorText = ""
        let synthesize = config.synthesize
        player.load(voiceID: voiceID) {
            try synthesize(t, voiceID, 1)
        } onError: { message in
            errorText = String(format: L("error.play"), message)
        }
    }

    static func dbText(_ db: Double) -> String {
        let v = Int(db.rounded())
        return (v > 0 ? "+" : "") + "\(v) dB"
    }
}

/// Haqqinda: kullanim bilgisi (VoiceOver, rotor, Seslendirilen Icerik, dil ayarlari).
struct ElnurAboutView: View {
    let voiceCount: Int

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-"
    }

    var body: some View {
        List {
            Section {
                LabeledContent(L("about.version"), value: version)
                LabeledContent(L("about.voices"), value: "\(voiceCount)")
            }
            Section(L("about.vo.title")) {
                step(1, L("about.vo.1"))
                step(2, L("about.vo.2"))
            }
            Section(L("about.rotor.title")) {
                step(1, L("about.rotor.1"))
                step(2, L("about.rotor.2"))
                step(3, L("about.rotor.3"))
            }
            Section(L("about.spoken.title")) {
                Text(L("about.spoken.1")).font(.subheadline)
            }
            Section(L("about.lang.title")) {
                Text(L("about.lang.text")).font(.subheadline)
            }
            Section(L("about.missing.title")) {
                Text(L("vo.footer")).font(.subheadline)
            }
            Section {
                NavigationLink {
                    LicensesView()
                } label: {
                    Label(L("licenses.title"), systemImage: "doc.text")
                }
            }
            Section {
                Label {
                    Text(L("about.offline"))
                } icon: {
                    Image(systemName: "lock.shield").foregroundStyle(.tint)
                }
            }
        }
        .navigationTitle(L("about.title"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(n)")
                .font(.footnote.bold())
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Circle().fill(Color.accentColor))
                .accessibilityHidden(true)
            Text(text).font(.subheadline)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(n). \(text)")
    }
}
