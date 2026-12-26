import SwiftUI
import StoreKit
import UIKit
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
    /// Az once dogrulanmis satin alma: StoreKit'in "currentEntitlements" listesi bazen birkac
    /// saniye gec guncellenir; bu sirada abonelik kaybolmus gibi gorunmesin.
    private var purchasedExpiry: Date?

    init() {
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result {
                    if t.productID == ElnurLicense.productID, t.revocationDate == nil,
                       let e = t.expirationDate, e > Date() {
                        self?.purchasedExpiry = e
                    }
                    await t.finish()
                }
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
        if !isActive, let e = purchasedExpiry, e > Date() {
            isActive = true
            expiry = e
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
        guard !busy else { return }
        if product == nil { await load() }
        guard let product else {
            message = L("sub.unavailable")
            return
        }
        busy = true
        defer { busy = false }
        do {
            let result: Product.PurchaseResult
            // iPad'de (ve birden cok pencereli ortamlarda) satin alma onayi hangi pencerede
            // gosterilecegini bilmelidir; sahne verilmeden yapilan satin alma basarisiz olabiliyor.
            if #available(iOS 18.2, *), let scene = Self.activeScene() {
                result = try await product.purchase(confirmIn: scene)
            } else {
                result = try await product.purchase()
            }
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let t):
                    await t.finish()
                    active = true
                    purchasedExpiry = t.expirationDate ?? Date().addingTimeInterval(3600)
                    expires = purchasedExpiry
                case .unverified(let t, _):
                    await t.finish()
                }
                await refresh()
                if !active { message = L("sub.verifyLater") }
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

    private static func activeScene() -> UIWindowScene? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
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
}

/// Ana ekranin en ustundeki abonelik bolumu.
struct SubscriptionSection: View {
    @ObservedObject var store: ElnurStore
    @State private var manage = false
    @State private var redeem = false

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
                } else if let demo = UserDefaults.standard.string(forKey: "demoPrice") {
                    // Yalnizca App Store ekran goruntuleri icin (simulatorde urun yuklenemez).
                    Button {} label: {
                        HStack {
                            Spacer()
                            Text(String(format: L("sub.buy"), demo)).font(.headline)
                            Spacer()
                        }
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    Text(L("sub.autorenew")).font(.footnote).foregroundStyle(.secondary)
                } else if store.loadFailed {
                    Button(L("sub.retry")) { Task { await store.load() } }
                } else {
                    ProgressView()
                }
                Button(L("sub.redeem")) { redeem = true }
                    .disabled(store.busy)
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
        .offerCodeRedemption(isPresented: $redeem) { _ in
            Task { await store.refresh() }
        }
        .alert(store.message ?? "", isPresented: Binding(get: { store.message != nil },
                                                          set: { if !$0 { store.message = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }
}
