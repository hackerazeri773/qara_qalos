import Foundation
import CryptoKit
import Security

/// ElnurTTS etkinlestirme (aktivləşdirmə).
///
/// Uygulama ucretsizdir; gorme engelliler toplulugu uyelerine telefona ozel bir etkinlestirme
/// kodu verir:
/// 1. Uygulama bu telefona ozel rastgele bir **cihaz kodu** uretir (ornegin `K7M4-Q2XP`) ve
///    Keychain'de saklar (uygulama silinip yeniden kurulsa da genelde korunur; yedekten baska
///    telefona gecmez).
/// 2. Uye cihaz kodunu topluluga gonderir; topluluk kod uretici araciyla (tools/kod-uretici.html)
///    gizli anahtariyla bu cihaz koduna ozel bir **etkinlestirme kodu** imzalar.
/// 3. Uygulama imzayi gomulu acik anahtarla dogrular. Kod baska telefonda calismaz.
///
/// Apple incelemesi gibi durumlar icin topluluk "her cihazda gecerli, sureli" bir kod da
/// uretebilir (cihaz alani `*`, bitis tarihi zorunlu).
///
/// Etkinlestirilmemis uygulamada ses ASLA susmaz (gorme engelli kullanici telefonunu kullanamaz
/// hale gelmesin): 30 saniyede bir kisa bir hatirlatma okunur. Telefon yeniden baslatilip kilit
/// ilk kez acilmadan once durum okunamaz: o zaman hic hatirlatma yapilmaz.
///
/// Durumu uygulama App Group'taki dosyaya yazar, VoiceOver ses eklentisi yalnizca OKUR
/// (kilit ekraninda dosya yazmak eklentiyi susturuyordu).
public enum ElnurLicense {

    // MARK: - Anahtarlar

    /// Toplulugun acik anahtar(lar)i: P-256, ham (X9.63, 65 bayt) base64. Kod uretici ilk
    /// acildiginda gosterir. Acik anahtar gizli degildir; yalnizca dogrulamaya yarar.
    public static let publicKeys: [String] = [
    ]

    /// Iptal edilen kod sira numaralari (kod baskasina verildiyse buraya eklenir).
    public static let revokedSerials: Set<Int> = []

    // MARK: - Cihaz kodu

    static let deviceAlphabet = Array("0123456789ABCDEFGHJKMNPQRSTVWXYZ") // Crockford base32
    static let keychainService = "az.elnurtts.device"

    /// Bu telefonun cihaz kodu, bicimsiz (8 karakter). Yoksa uretilip Keychain'e yazilir.
    /// Yalnizca uygulama cagirir.
    public static func deviceCode() -> String {
        if let existing = keychainRead() { return existing }
        var bytes = [UInt8](repeating: 0, count: 8)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let code = String(bytes.map { deviceAlphabet[Int($0) % deviceAlphabet.count] })
        keychainWrite(code)
        return keychainRead() ?? code
    }

    /// "K7M4Q2XP" -> "K7M4-Q2XP"
    public static func formatDeviceCode(_ code: String) -> String {
        guard code.count == 8 else { return code }
        return String(code.prefix(4)) + "-" + String(code.suffix(4))
    }

    /// Kullanicinin/toplulugun yazdigi cihaz kodunu duzeltir: buyuk harf, tire ve bosluk
    /// atilir, karistirilabilen harfler (O->0, I/L->1) cevrilir.
    public static func normalizeDeviceCode(_ s: String) -> String {
        var out = ""
        for ch in s.uppercased() {
            switch ch {
            case "O": out.append("0")
            case "I", "L": out.append("1")
            case "-", " ", "\u{00A0}": continue
            default: out.append(ch)
            }
        }
        return out
    }

    private static func keychainQuery() -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: keychainService,
         kSecAttrAccount as String: "device"]
    }

    private static func keychainRead() -> String? {
        var q = keychainQuery()
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data, let s = String(data: data, encoding: .utf8), s.count == 8 else { return nil }
        return s
    }

    private static func keychainWrite(_ code: String) {
        var q = keychainQuery()
        q[kSecValueData as String] = Data(code.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }

    // MARK: - Etkinlestirme kodu

    /// Etkinlestirme kodu: `1.<sira>.<bitis yyyymmdd ya da 0>.<d|u>.<imza base64url>`
    /// d = bu cihaza ozel, u = her cihazda (bitis tarihi zorunlu).
    /// Imzalanan metin: `ElnurTTS|1|<cihaz kodu ya da *>|<sira>|<bitis>`
    public struct Code: Equatable {
        public var serial: Int
        public var expires: Int   // yyyymmdd, 0 = suresiz
        public var universal: Bool
        public var signature: Data
        public var text: String
    }

    public enum CodeError: Error, Equatable {
        case format, wrongDevice, expired, revoked, noKey
    }

    private static let codePattern = try! NSRegularExpression(pattern: #"1\.\d{1,9}\.\d{1,8}\.[du]\.[A-Za-z0-9_-]{80,90}"#)

    /// Kodu metinden ya da bir baglantidan (elnurtts://aktiv?kod=...) cikarir.
    public static func parse(_ text: String) -> Code? {
        let ns = text as NSString
        guard let m = codePattern.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }
        let s = ns.substring(with: m.range)
        let parts = s.split(separator: ".").map(String.init)
        guard parts.count == 5, let serial = Int(parts[1]), let expires = Int(parts[2]),
              let sig = base64URLDecode(parts[4]), sig.count == 64 else { return nil }
        return Code(serial: serial, expires: expires, universal: parts[3] == "u", signature: sig, text: s)
    }

    static func message(device: String, serial: Int, expires: Int) -> Data {
        Data("ElnurTTS|1|\(device)|\(serial)|\(expires)".utf8)
    }

    /// yyyymmdd (yerel saat)
    static func dayNumber(_ date: Date) -> Int {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return (c.year ?? 0) * 10000 + (c.month ?? 0) * 100 + (c.day ?? 0)
    }

    /// Kodu bu cihaz icin dogrular. `keys` testlerde degistirilebilir.
    public static func verify(_ code: Code, device: String, now: Date = Date(),
                              keys: [String] = publicKeys) -> Result<Code, CodeError> {
        let pubs = keys.compactMap { Data(base64Encoded: $0) }
            .compactMap { try? P256.Signing.PublicKey(x963Representation: $0) }
        guard !pubs.isEmpty else { return .failure(.noKey) }
        guard let sig = try? P256.Signing.ECDSASignature(rawRepresentation: code.signature) else {
            return .failure(.format)
        }
        if code.universal && code.expires == 0 { return .failure(.format) }
        let msgDevice = code.universal ? "*" : normalizeDeviceCode(device)
        let msg = message(device: msgDevice, serial: code.serial, expires: code.expires)
        guard pubs.contains(where: { $0.isValidSignature(sig, for: msg) }) else {
            // Gecerli bicimde bir kod ama bu telefonun cihaz koduyla imzalanmamis.
            return .failure(code.universal ? .format : .wrongDevice)
        }
        if revokedSerials.contains(code.serial) { return .failure(.revoked) }
        if code.expires != 0 && dayNumber(now) > code.expires { return .failure(.expired) }
        return .success(code)
    }

    // MARK: - Kaydedilen durum (App Group)

    public struct Info: Codable, Equatable {
        public var device: String
        public var code: String
        public var serial: Int
        public var expires: Int

        public init(device: String, code: String, serial: Int, expires: Int) {
            self.device = device
            self.code = code
            self.serial = serial
            self.expires = expires
        }
    }

    public enum Stored: Equatable {
        /// Kilit henuz acilmadi (dosya korumali): durum bilinemiyor.
        case locked
        /// Etkinlestirilmemis.
        case missing
        case info(Info)
    }

    public enum Status: Equatable {
        case ok
        case inactive
    }

    static var fileURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: ElnurSettings.groupID)?
            .appendingPathComponent("activation.json")
    }

    /// Yalnizca uygulama cagirir (kod dogrulandiktan sonra). nil: etkinlestirmeyi siler.
    public static func save(_ info: Info?) {
        guard let url = fileURL else { return }
        guard let info, let data = try? JSONEncoder().encode(info) else {
            try? FileManager.default.removeItem(at: url)
            return
        }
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
            if revokedSerials.contains(info.serial) { return .inactive }
            if info.expires != 0 && dayNumber(now) > info.expires { return .inactive }
            return .ok
        }
    }

    /// Hatirlatma metni, sesin kendi dilinde.
    public static func reminder(_ status: Status, language: String) -> String? {
        guard status == .inactive else { return nil }
        switch String(language.prefix(2)) {
        case "tr": return "ElnurTTS etkinleştirilmemiş."
        case "ru": return "ElnurTTS не активирован."
        default: return "ElnurTTS aktivləşdirilməyib."
        }
    }

    // MARK: - Yardimcilar

    static func base64URLDecode(_ s: String) -> Data? {
        var b = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b.count % 4 != 0 { b += "=" }
        return Data(base64Encoded: b)
    }
}

/// Eklentide hatirlatmanin ne siklikla okunacagina karar verir (yalnizca bellekte).
public final class ElnurReminderGate {
    /// Etkinlestirilmemisken iki hatirlatma arasindaki en kisa sure.
    public static let inactiveInterval: TimeInterval = 30

    private let lock = NSLock()
    private var last: Date?

    public init() {}

    /// Bu istekte hatirlatma okunmali mi? Okunmaliysa zamani kaydeder.
    public func shouldRemind(_ status: ElnurLicense.Status, now: Date = Date()) -> Bool {
        guard status == .inactive else { return false }
        lock.lock()
        defer { lock.unlock() }
        if let t = last, now.timeIntervalSince(t) < Self.inactiveInterval { return false }
        last = now
        return true
    }
}
