import Foundation
import Testing
@testable import UsageKit

// Deliberately synthetic. Never put account pages or network captures in the test suite.
private let waiting = """
<div id="data-usage-section">
    <p>AVAILABLE THIS PERIOD</p><span>Up to</span><span>20GB</span>
    <div class="progress processing-sim-data-usage"></div>
</div>
"""

private let ready = """
<div>Upgrade to 99GB</div>
<div id="data-usage-section">
    <div class="card-body">
        <p>REMAINING THIS PERIOD</p>
        <div><p><span>13.6GB</span></p><p>20GB plan</p></div>
        <p>Renews 01 Mar 2032</p>
        <p data-date-of-lookup-utc="2032-02-28 16:30">As of 16:30</p>
        <div><small>6.4GB used</small><small>20GB</small></div>
    </div>
</div>
<small>99GB</small>
"""

@Test func readsOnlyTheCompletedCard() throws {
    guard case let .complete(data) = try Portal.parse(ready) else {
        Issue.record("Expected a completed card")
        return
    }
    #expect(data.remainingGB == 13.6)
    #expect(data.usedGB == 6.4)
    #expect(data.totalGB == 20)
    #expect(abs(data.fraction - 0.68) < 0.001)
    #expect(data.asOf == ISO8601DateFormatter().date(from: "2032-02-28T16:30:00Z"))
    #expect(data.renewal == ISO8601DateFormatter().date(from: "2032-02-29T15:00:00Z"))
    #expect(data.daysLeft(at: data.asOf) == 1)
    #expect(data.dailyBudget(at: data.asOf) == 13.6)
    #expect(data.dailyBudget(at: data.renewal) == nil)
    #expect(data.isStale(at: data.renewal))
    #expect(!data.isStale(at: data.asOf))
}

@Test func supportsSmallBalancesAndZero() throws {
    for (label, value) in [("250 MB", 0.25), ("0GB", 0), ("750KB", 0.00075)] {
        let html = ready.replacingOccurrences(of: "13.6GB", with: label)
            .replacingOccurrences(of: "6.4GB", with: "20GB")
        guard case let .complete(data) = try Portal.parse(html) else {
            Issue.record("Expected a balance")
            return
        }
        #expect(data.remainingGB == value)
    }
}

@Test func rejectsAmbiguousResults() throws {
    #expect(try Portal.parse(waiting) == .pending)
    #expect(throws: PortalError.signIn) { try Portal.parse("<input type='password'>") }
    for html in ["", "<p>100GB</p>", ready.replacingOccurrences(of: "13.6GB", with: "33GB"),
                 ready.replacingOccurrences(of: "data-date-of-lookup-utc", with: "missing")] {
        #expect(throws: PortalError.unexpectedPage) { try Portal.parse(html) }
    }
}

@Test func validatesContractOriginAndDropsQueries() throws {
    let contract = try #require(Contract(url: URL(string: "https://myaccount.mobal.com/contracts/details/demo?test=1#card")!))
    #expect(contract.url.absoluteString == "https://myaccount.mobal.com/contracts/details/demo")
    for link in ["http://myaccount.mobal.com/contracts/details/demo",
                 "https://myaccount.mobal.com.invalid/contracts/details/demo",
                 "https://myaccount.mobal.com:8443/contracts/details/demo",
                 "https://myaccount.mobal.com/contracts/details/demo/edit",
                 "https://myaccount.mobal.com/contracts/details/..",
                 "https://myaccount.mobal.com/"] {
        #expect(Contract(url: URL(string: link)!) == nil)
    }
    #expect(Contract(id: "abc/../xyz") == nil)
}

@Test func waitsAndRetriesOnlyPendingPages() async throws {
    var pages = [waiting, ready]
    var pauses = 0
    let data = try await Portal.refresh(retries: 1, load: { pages.removeFirst() }, wait: { pauses += 1 })
    #expect(data.remainingGB == 13.6)
    #expect(pauses == 1)
    #expect(pages.isEmpty)
}

@Test func retriesAreBounded() async throws {
    var requests = 0
    do {
        _ = try await Portal.refresh(retries: 2, load: { requests += 1; return waiting }, wait: {})
        Issue.record("Expected pending timeout")
    } catch {
        #expect(error as? PortalError == .pending)
    }
    #expect(requests == 3)
}

@Test func keepsVerificationURLIntact() throws {
    let base = "https://myaccount.mobal.com/customers/verify-browser/"
    for suffix in ["demo", "demo/a%2Bb%2Fc%3D?choice=1#demo", "?example=demo"] {
        let address = base + suffix
        let link = try #require(EmailVerification.destination(for: " \n" + address + "\r\n"))
        #expect(link.absoluteString == address)
    }
}

@Test func rejectsForeignAndAmbiguousVerificationLinks() {
    let path = "/customers/verify-browser/demo"
    let host = "https://myaccount.mobal.com"
    for input in [
        "", "a message", host + "/", host + "/contracts/details/demo",
        host + "/customers/verify-browser/", host + "/customers/verify-browser-extra/demo",
        host + "/customers/verify-browser/%2e%2e/other",
        "http://myaccount.mobal.com" + path, "https://myaccount.mobal.com.invalid" + path,
        "https://myaccount.mobal.com@invalid.example" + path,
        "https://foo:bar@myaccount.mobal.com" + path, host + ":444" + path,
        host + path + "\nhttps://example.invalid", host + path + " extra",
        "file:///verify", "javascript:alert(1)"
    ] {
        #expect(EmailVerification.destination(for: input) == nil)
    }
}

@Test func verificationChallengeRequiresSignIn() {
    let screen = "<main><h2>Two Factor Authentication<br>Required</h2></main>"
    #expect(EmailVerification.isChallenge("TWO-FACTOR  AUTHENTICATION\n REQUIRED"))
    #expect(EmailVerification.isChallenge("Please check your email for a verification link."))
    #expect(!EmailVerification.isChallenge("Two factor authentication successful"))
    #expect(throws: PortalError.signIn) { try Portal.parse(screen) }
}
