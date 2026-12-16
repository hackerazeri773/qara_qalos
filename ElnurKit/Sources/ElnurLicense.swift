import Foundation

/// Abonelik durumu: uygulama (StoreKit) yazar, VoiceOver ses eklentisi okur.
///
/// Kurallar (gorme engelli kullanici telefonunu kullanamaz hale gelmesin diye ses ASLA susmaz):
/// - Abonelik aktif: normal konusur. Otomatik yenileme kapaliysa, bitime 24 saat kala
///   arada bir "abonelik yarin bitiyor" hatirlatmasi okunur.
/// - Abonelik yok ya da bitti: normal konusur, ama 30 saniyede bir kisa hatirlatma okur.
/// - Telefon yeniden baslatilip kilit ilk kez acilmadan once dosya okunamaz: normal konusur.
///
/// Eklenti bu dosyaya hic YAZMAZ (kilit ekraninda dosya yazmak eklentiyi susturuyordu).
public enum ElnurLicense {
    public static let productID = "az.elnurtts.yearly"

    public struct Info: Codable, Equatable {
        public var active: Bool
        public var expires: Date?
        public var willRenew: Bool
        public var checked: Date

        public init(active: Bool, expires: Date?, willRenew: Bool, checked: Date = Date()) {
            self.active = active
            self.expires = expires
            self.willRenew = willRenew
            self.checked = checked
        }
    }

    public enum Stored: Equatable {
        /// Kilit henuz acilmadi (dosya korumali): abonelik bilinemiyor.
        case locked
        /// Uygulama hic acilmadi / abonelik bilgisi yok.
        case missing
        case info(Info)
    }

    public enum Status: Equatable {
        case ok
        /// Otomatik yenileme kapali ve abonelik 24 saat icinde bitiyor.
        case endsSoon
        /// Abonelik yok ya da bitti.
        case inactive
    }

    /// Otomatik yenilenen abonelik, uygulama acilmadan once de yenilenmis olabilir:
    /// bitis tarihinden sonra bu kadar sure daha "aktif" sayilir (eklenti StoreKit'ten de dogrular).
    static let renewGrace: TimeInterval = 30 * 24 * 3600
    static let endsSoonWindow: TimeInterval = 24 * 3600

    static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: ElnurSettings.groupID)?
            .appendingPathComponent("license.json")
    }

    /// Yalnizca uygulama cagirir.
    public static func save(_ info: Info) {
        guard let url = fileURL, let data = try? JSONEncoder().encode(info) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    public static func read() -> Stored {
        guard let url = fileURL else { return .missing }
        do {
            let data = try Data(contentsOf: url)
            guard let info = try? JSONDecoder().decode(Info.self, from: data) else { return .missing }
            return .info(info)
        } catch {
            let ns = error as NSError
            if ns.domain == NSCocoaErrorDomain && ns.code == NSFileReadNoSuchFileError { return .missing }
            if let posix = ns.userInfo[NSUnderlyingErrorKey] as? NSError,
               posix.domain == NSPOSIXErrorDomain && posix.code == Int(ENOENT) { return .missing }
            // Izin hatasi vb.: kilit henuz acilmadi. Bu durumda ses asla kisitlanmaz.
            return .locked
        }
    }

    public static func status(_ stored: Stored, now: Date = Date()) -> Status {
        switch stored {
        case .locked:
            return .ok
        case .missing:
            return .inactive
        case .info(let info):
            return status(info, now: now)
        }
    }

    public static func status(_ info: Info, now: Date = Date()) -> Status {
        guard info.active else { return .inactive }
        guard let expires = info.expires else { return .ok }
        if now < expires {
            if !info.willRenew && expires.timeIntervalSince(now) <= endsSoonWindow { return .endsSoon }
            return .ok
        }
        if info.willRenew && now < expires.addingTimeInterval(renewGrace) { return .ok }
        return .inactive
    }

    /// Hatirlatma metni, sesin kendi dilinde.
    public static func reminder(_ status: Status, language: String) -> String? {
        let l = String(language.prefix(2))
        switch status {
        case .ok:
            return nil
        case .inactive:
            switch l {
            case "tr": return "ElnurTTS aboneliği etkin değil. Abone olmak için başka bir sese geçin ve ElnurTTS uygulamasını açın."
            case "ru": return "Подписка ElnurTTS не активна. Чтобы оформить подписку, переключитесь на другой голос и откройте приложение ElnurTTS."
            default: return "ElnurTTS abunəliyi aktiv deyil. Abunə olmaq üçün başqa səsə keçin və ElnurTTS tətbiqini açın."
            }
        case .endsSoon:
            switch l {
            case "tr": return "ElnurTTS aboneliğiniz yarın bitiyor."
            case "ru": return "Подписка ElnurTTS заканчивается завтра."
            default: return "ElnurTTS abunəliyiniz sabah bitir."
            }
        }
    }
}

/// Eklentide hatirlatmanin ne zaman okunacagina karar verir (yalnizca bellekte).
///
/// Abonelik yokken 60 saniyelik bir dongu isler: ilk 30 saniye ses normal konusur, sonraki
/// 30 saniye boyunca her istekte metin yerine yalnizca hatirlatma okunur. Ses hicbir zaman
/// tamamen susmaz; kullanici normal bolumde baska bir sese gecip aboneligi satin alabilir.
public final class ElnurReminderGate {
    public enum Action: Equatable {
        /// Normal oku.
        case none
        /// Once hatirlatma, sonra metin ("abonelik yarin bitiyor").
        case prefix
        /// Metin yerine yalnizca hatirlatma.
        case replace
    }

    /// Abonelik yokken normal konusma suresi.
    public static let normalWindow: TimeInterval = 30
    /// Abonelik yokken yalnizca hatirlatma okunan sure.
    public static let reminderWindow: TimeInterval = 30
    /// "Yarin bitiyor" hatirlatmasi arasindaki en kisa sure.
    public static let endsSoonInterval: TimeInterval = 6 * 3600

    private let lock = NSLock()
    private var cycleStart: Date?
    private var lastEndsSoon: Date?

    public init() {}

    public func action(_ status: ElnurLicense.Status, now: Date = Date()) -> Action {
        lock.lock()
        defer { lock.unlock() }
        switch status {
        case .ok:
            cycleStart = nil
            return .none
        case .endsSoon:
            cycleStart = nil
            if let t = lastEndsSoon, now.timeIntervalSince(t) < Self.endsSoonInterval { return .none }
            lastEndsSoon = now
            return .prefix
        case .inactive:
            let start = cycleStart ?? now
            cycleStart = start
            let period = Self.normalWindow + Self.reminderWindow
            let phase = max(0, now.timeIntervalSince(start)).truncatingRemainder(dividingBy: period)
            return phase < Self.normalWindow ? .none : .replace
        }
    }
}
