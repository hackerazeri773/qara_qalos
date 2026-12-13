import XCTest
@testable import ElnurKit

/// Etkinlestirme kurallari. Test vektorleri, kod uretici (tools/kod-uretici.html) ile ayni
/// yontemle (WebCrypto ECDSA P-256) Node.js'te uretildi: tarayicinin imzasini CryptoKit dogruluyor mu?
final class LicenseTests: XCTestCase {
    private let key = ["BN53Nh9lXroCKAyBd90h44O65neGV1gJtynNIIfbR6MkIt2KrPuwgjRwHbuOCwFteVWjFn7WD8/hJavjdis4pzQ="]
    private let deviceCode = "1.7.0.d.1-2Gu9LXej6KvqKiJ7ltnwN45tqWwRPfGGqNn_TNLrBqBPHKczf8ENiRFy7bu_WBw8tRiOCIn6-NdDfkcClYyw"
    private let universal = "1.900.20991231.u.7BOfgJZ4VzgDfZU-bv4Sp6qIha8bBE26PvXxzSjCnHIZlO7y2vRkgeCLKeOiYRuQnxo3lRwaw9k3bI1d3L5HfA"
    private let universalExpired = "1.901.20200101.u.KdCgTtSbTH3VBUuXGPnF9AScnQDkiyawX9r2iTu6rMNlnRCfNXSBCOdTU7BAKXel_BCKUMLm5FKWKuxOWRj07g"

    private func verify(_ text: String, device: String) -> Result<ElnurLicense.Code, ElnurLicense.CodeError> {
        guard let code = ElnurLicense.parse(text) else { return .failure(.format) }
        return ElnurLicense.verify(code, device: device, keys: key)
    }

    func testDeviceBoundCode() {
        XCTAssertEqual(try? verify(deviceCode, device: "K7M4Q2XP").get().serial, 7)
        // Yazim farklari: tire, kucuk harf, O/0 karisikligi
        XCTAssertNotNil(try? verify(deviceCode, device: "k7m4-q2xp").get())
        // Baska telefon
        XCTAssertEqual(verify(deviceCode, device: "K7M4Q2XQ"), .failure(.wrongDevice))
    }

    func testCodeInsideMessageOrLink() {
        XCTAssertNotNil(try? verify("Kodunuz: \(deviceCode) — salamlar", device: "K7M4Q2XP").get())
        XCTAssertNotNil(try? verify("elnurtts://aktiv?kod=\(deviceCode)", device: "K7M4Q2XP").get())
    }

    func testTamperedCode() {
        let tampered = deviceCode.replacingOccurrences(of: "1.7.0.d.", with: "1.8.0.d.")
        XCTAssertEqual(verify(tampered, device: "K7M4Q2XP"), .failure(.wrongDevice))
        XCTAssertNil(ElnurLicense.parse("salam"))
    }

    func testUniversalCode() {
        XCTAssertEqual(try? verify(universal, device: "ANYTHING").get().serial, 900)
        XCTAssertEqual(verify(universalExpired, device: "ANYTHING"), .failure(.expired))
    }

    func testNoKeyConfigured() {
        let code = ElnurLicense.parse(deviceCode)!
        XCTAssertEqual(ElnurLicense.verify(code, device: "K7M4Q2XP", keys: []), .failure(.noKey))
    }

    func testStatus() {
        let now = Date()
        XCTAssertEqual(ElnurLicense.status(.locked, now: now), .ok, "kilit acilmadan once kisitlama yok")
        XCTAssertEqual(ElnurLicense.status(.missing, now: now), .inactive)
        let i = ElnurLicense.Info(device: "K7M4Q2XP", code: deviceCode, serial: 7, expires: 0)
        XCTAssertEqual(ElnurLicense.status(.info(i), now: now), .ok)
        var e = i
        e.expires = 20200101
        XCTAssertEqual(ElnurLicense.status(.info(e), now: now), .inactive)
    }

    func testDeviceCodeFormat() {
        XCTAssertEqual(ElnurLicense.formatDeviceCode("K7M4Q2XP"), "K7M4-Q2XP")
        XCTAssertEqual(ElnurLicense.normalizeDeviceCode(" k7m4-q2xp "), "K7M4Q2XP")
        XCTAssertEqual(ElnurLicense.normalizeDeviceCode("OIL"), "011")
    }

    func testReminderGate() {
        let gate = ElnurReminderGate()
        let now = Date()
        XCTAssertFalse(gate.shouldRemind(.ok, now: now))
        XCTAssertTrue(gate.shouldRemind(.inactive, now: now))
        XCTAssertFalse(gate.shouldRemind(.inactive, now: now + 20))
        XCTAssertTrue(gate.shouldRemind(.inactive, now: now + 31))
    }

    func testReminderText() {
        XCTAssertEqual(ElnurLicense.reminder(.inactive, language: "az-AZ"), "ElnurTTS aktivləşdirilməyib.")
        XCTAssertEqual(ElnurLicense.reminder(.inactive, language: "tr-TR"), "ElnurTTS etkinleştirilmemiş.")
        XCTAssertNil(ElnurLicense.reminder(.ok, language: "ru-RU"))
    }
}
