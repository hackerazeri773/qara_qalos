import SwiftUI
import StoreKit
import ElnurKit

/// Illik abonelik (StoreKit 2). Durumu App Group'taki dosyaya yazar; VoiceOver ses eklentisi
/// oradan okur (bkz. ElnurLicense).
@MainActor
final class ElnurStore: ObservableObject {
    @Published private(set) var product: Product?
    @Published private(set) var loadFailed = false
    @Published private(set) var active = false
    @Published private(set) var expires: Date?
    @Published private(set) var willRenew = true
    @Published private(set) var busy = false
    @Published var message: String?

    private var updates: Task<Void, Never>?

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refresh()
            }
        }
    }

    deinit { updates?.cancel() }

    var status: ElnurLicense.Status {
        ElnurLicense.status(ElnurLicense.Info(active: active, expires: expires, willRenew: willRenew))
    }

    func load() async {
        loadFailed = false
        do {
            product = try await Product.products(for: [ElnurLicense.productID]).first
            loadFailed = product == nil
        } catch {
            loadFailed = true
        }
        await refresh()
    }

    func refresh() async {
        var isActive = false
        var expiry: Date?
        for await result in Transaction.currentEntitlements {
            guard case .verified(let t) = result, t.productID == ElnurLicense.productID,
                  t.revocationDate == nil else { continue }
            if let e = t.expirationDate, e <= Date() { continue }
            isActive = true
            if let e = t.expirationDate { expiry = max(expiry ?? e, e) }
        }
        var renew = true
        if let statuses = try? await product?.subscription?.status {
            for s in statuses {
                if case .verified(let info) = s.renewalInfo, info.currentProductID == ElnurLicense.productID {
                    renew = info.willAutoRenew
                }
            }
        }
        active = isActive
        expires = expiry
        willRenew = renew
        ElnurLicense.save(ElnurLicense.Info(active: isActive, expires: expiry, willRenew: renew))
    }

    func purchase() async {
        guard let product, !busy else { return }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let verification):
                if case .verified(let t) = verification { await t.finish() }
                await refresh()
            case .pending:
                message = L("sub.pending")
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = String(format: L("sub.error"), error.localizedDescription)
        }
    }

    func restore() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            try await AppStore.sync()
            await refresh()
            message = active ? L("sub.restored") : L("sub.notFound")
        } catch {
            message = String(format: L("sub.error"), error.localizedDescription)
        }
    }
}

enum ElnurLinks {
    static let terms = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!
    static let privacy = URL(string: "https://github.com/hackerazeri773/qara_qalos/blob/main/PRIVACY.md")!
    static let source = URL(string: "https://github.com/hackerazeri773/qara_qalos")!
}

/// Ana ekranin en ustundeki abonelik bolumu.
struct SubscriptionSection: View {
    @ObservedObject var store: ElnurStore
    @State private var manage = false

    var body: some View {
        Section {
            if store.active {
                Label(L("sub.active"), systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.green)
                if let e = store.expires {
                    LabeledContent(store.willRenew ? L("sub.renews") : L("sub.ends"),
                                   value: e.formatted(date: .long, time: .omitted))
                }
                if store.status == .endsSoon {
                    Label(L("sub.endsSoon"), systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
                Button(L("sub.manage")) { manage = true }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("sub.title")).font(.headline)
                    Text(L("sub.desc")).font(.subheadline).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                if let p = store.product {
                    Button {
                        Task { await store.purchase() }
                    } label: {
                        HStack {
                            Spacer()
                            if store.busy { ProgressView() }
                            Text(String(format: L("sub.buy"), p.displayPrice)).font(.headline)
                            Spacer()
                        }
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .disabled(store.busy)
                    Text(L("sub.autorenew")).font(.footnote).foregroundStyle(.secondary)
                } else if store.loadFailed {
                    Button(L("sub.retry")) { Task { await store.load() } }
                } else {
                    ProgressView()
                }
                Button(L("sub.restore")) { Task { await store.restore() } }
                    .disabled(store.busy)
            }
            HStack(spacing: 20) {
                Link(L("sub.terms"), destination: ElnurLinks.terms)
                Link(L("sub.privacy"), destination: ElnurLinks.privacy)
            }
            .font(.footnote)
            .buttonStyle(.borderless)
        } header: {
            Text(L("sub.header"))
        }
        .manageSubscriptionsSheet(isPresented: $manage)
        .alert(store.message ?? "", isPresented: Binding(get: { store.message != nil },
                                                          set: { if !$0 { store.message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }
}

/// Lisanslar: RHVoice izni ve acik kaynak bilesenleri. Kaynak kod GitHub'da acik.
struct LicensesView: View {
    private let items: [(String, String)] = [
        ("RHVoice", "© Olga Yakovleva. GNU LGPL 2.1+ / GPL 3. App Store dağıtımı üçün müəllifin əlavə icazəsi (GPLv3 §7) ilə."),
        ("MAGE / pHTS", "© 2011 University of Mons (Numediart), Acapela Group. GNU GPL 3."),
        ("HTS Engine", "© Nagoya Institute of Technology. BSD 3-Clause."),
        ("Sonic", "© 2010 Bill Cox. Apache 2.0."),
        ("RapidXml", "© Marcin Kalicinski. Boost Software License 1.0 / MIT."),
        ("UTF8-CPP", "© Nemanja Trifunovic. Boost Software License 1.0."),
    ]

    var body: some View {
        List {
            Section {
                Text(L("licenses.intro")).font(.subheadline)
                Link(L("licenses.source"), destination: ElnurLinks.source)
            }
            Section {
                ForEach(items, id: \.0) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.0).font(.headline)
                        Text(item.1).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .navigationTitle(L("licenses.title"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
