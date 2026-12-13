import SwiftUI
import UIKit
import ElnurKit

/// Etkinlestirme durumu (uygulama tarafi). Gecerli kodu App Group'a yazar; VoiceOver ses
/// eklentisi oradan okur (bkz. ElnurLicense).
@MainActor
final class ActivationModel: ObservableObject {
    let device: String
    @Published private(set) var info: ElnurLicense.Info?
    @Published var message: String?

    init() {
        device = ElnurLicense.deviceCode()
        if case .info(let i) = ElnurLicense.read(), i.device == device,
           ElnurLicense.status(.info(i)) == .ok {
            info = i
        } else {
            info = nil
            // Baska cihazdan/yedekten gelen ya da iptal edilmis kayit: temizle.
            if case .info = ElnurLicense.read() { ElnurLicense.save(nil) }
        }
    }

    var active: Bool { info != nil }

    /// Metin ya da baglantidaki kodu dogrular ve etkinlestirir.
    func activate(_ text: String) {
        guard let code = ElnurLicense.parse(text) else {
            message = L("act.err.format")
            return
        }
        switch ElnurLicense.verify(code, device: device) {
        case .success(let c):
            let i = ElnurLicense.Info(device: device, code: c.text, serial: c.serial, expires: c.expires)
            ElnurLicense.save(i)
            info = i
            message = L("act.done")
        case .failure(let e):
            switch e {
            case .wrongDevice: message = L("act.err.device")
            case .expired: message = L("act.err.expired")
            case .revoked: message = L("act.err.revoked")
            case .noKey, .format: message = L("act.err.format")
            }
        }
    }

    static func expiryText(_ yyyymmdd: Int) -> String {
        var c = DateComponents()
        c.year = yyyymmdd / 10000
        c.month = (yyyymmdd / 100) % 100
        c.day = yyyymmdd % 100
        guard let d = Calendar(identifier: .gregorian).date(from: c) else { return "\(yyyymmdd)" }
        return d.formatted(date: .long, time: .omitted)
    }
}

/// Ana ekranin en ustundeki etkinlestirme bolumu.
struct ActivationSection: View {
    @ObservedObject var model: ActivationModel
    @State private var input = ""

    private var deviceText: String { ElnurLicense.formatDeviceCode(model.device) }
    /// VoiceOver kodu harf harf okusun.
    private var deviceSpoken: String { model.device.map(String.init).joined(separator: " ") }

    var body: some View {
        Section {
            if let info = model.info {
                Label(L("act.active"), systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                LabeledContent(L("act.serial"), value: "\(info.serial)")
                if info.expires != 0 {
                    LabeledContent(L("act.expires"), value: ActivationModel.expiryText(info.expires))
                }
            } else {
                Text(L("act.desc")).font(.subheadline).foregroundStyle(.secondary)

                LabeledContent(L("act.device"), value: deviceText)
                    .font(.body.monospaced())
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(L("act.device"))
                    .accessibilityValue(deviceSpoken)

                ShareLink(item: String(format: L("act.share.text"), deviceText)) {
                    Label(L("act.share"), systemImage: "square.and.arrow.up")
                }
                Button {
                    UIPasteboard.general.string = deviceText
                    model.message = L("act.copied")
                } label: {
                    Label(L("act.copy"), systemImage: "doc.on.doc")
                }

                PasteButton(payloadType: String.self) { strings in
                    let text = strings.joined(separator: " ")
                    Task { @MainActor in model.activate(text) }
                }
                .labelStyle(.titleAndIcon)

                TextField(L("act.input"), text: $input, axis: .vertical)
                    .lineLimit(1...4)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.footnote.monospaced())
                Button(L("act.button")) { model.activate(input) }
                    .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        } header: {
            Text(L("act.header"))
        }
        .alert(model.message ?? "", isPresented: Binding(get: { model.message != nil },
                                                          set: { if !$0 { model.message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }
}
