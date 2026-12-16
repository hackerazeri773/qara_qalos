import XCTest
@testable import ElnurKit

/// Abonelik kurallari: ses hicbir zaman susmaz, yalnizca hatirlatma okunur.
final class LicenseTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private let hour: TimeInterval = 3600

    func testStatus() {
        typealias I = ElnurLicense.Info
        XCTAssertEqual(ElnurLicense.status(.locked, now: now), .ok, "kilit acilmadan once kisitlama yok")
        XCTAssertEqual(ElnurLicense.status(.missing, now: now), .inactive)
        XCTAssertEqual(ElnurLicense.status(I(active: false, expires: nil, willRenew: false), now: now), .inactive)
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now + 100 * hour, willRenew: true), now: now), .ok)
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now + 100 * hour, willRenew: false), now: now), .ok)
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now + 20 * hour, willRenew: false), now: now), .endsSoon)
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now + 20 * hour, willRenew: true), now: now), .ok)
        // Otomatik yenilenen abonelik, uygulama acilmadan bitis tarihini gecebilir.
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now - 5 * 24 * hour, willRenew: true), now: now), .ok)
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now - 40 * 24 * hour, willRenew: true), now: now), .inactive)
        XCTAssertEqual(ElnurLicense.status(I(active: true, expires: now - hour, willRenew: false), now: now), .inactive)
    }

    func testReminderGate() {
        let gate = ElnurReminderGate()
        XCTAssertEqual(gate.action(.ok, now: now), .none)
        // Abonelik yok: 30 sn normal, 30 sn yalnizca hatirlatma, sonra yine normal.
        XCTAssertEqual(gate.action(.inactive, now: now), .none)
        XCTAssertEqual(gate.action(.inactive, now: now + 29), .none)
        XCTAssertEqual(gate.action(.inactive, now: now + 31), .replace)
        XCTAssertEqual(gate.action(.inactive, now: now + 59), .replace)
        XCTAssertEqual(gate.action(.inactive, now: now + 61), .none)
        XCTAssertEqual(gate.action(.inactive, now: now + 95), .replace)
        // Abonelik bitiyor: 6 saatte bir once uyari.
        XCTAssertEqual(gate.action(.endsSoon, now: now), .prefix)
        XCTAssertEqual(gate.action(.endsSoon, now: now + hour), .none)
        XCTAssertEqual(gate.action(.endsSoon, now: now + 7 * hour), .prefix)
    }

    func testReminderText() {
        XCTAssertEqual(ElnurLicense.reminder(.inactive, language: "az-AZ"), "ElnurTTS abunəliyi aktiv deyil. Abunə olmaq üçün başqa səsə keçin və ElnurTTS tətbiqini açın.")
        XCTAssertEqual(ElnurLicense.reminder(.inactive, language: "tr-TR"), "ElnurTTS aboneliği etkin değil. Abone olmak için başka bir sese geçin ve ElnurTTS uygulamasını açın.")
        XCTAssertNil(ElnurLicense.reminder(.ok, language: "ru-RU"))
    }
}
