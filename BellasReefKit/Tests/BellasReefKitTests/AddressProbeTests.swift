// Bella's Reef iOS — closed source.

import Foundation
import Testing

@testable import BellasReefKit

private final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var raised = false
    func raise() { lock.withLock { raised = true } }
    var isRaised: Bool { lock.withLock { raised } }
}

private let candidate = Hub(
    name: "Bella's Reef", baseURL: URL(string: "http://moved.invalid:8000")!, discovered: false
)

private func json(_ text: String) -> Data { Data(text.utf8) }

private let infoBody = json(
    #"{"name":"Bella's Reef","api_version":"v1","contracts_version":"5.0.0","#
        + #""paired_client_count":2,"pairing_open":false,"approvers_available":true,"#
        + #""setup_mode":false}"#
)

/// Found on 2026-12-22: coco moved to another subnet, where Bonjour cannot
/// follow it, and the only way to give a paired app the new address was to
/// sign out. The probe is what makes a typed address safe to try: it asks the
/// address whether it is our hub *without* the consequences a real client
/// attaches to a refusal.
@Suite("Probing a typed hub address")
struct AddressProbeTests {

    @Test("a hub that mints a token for this device is accepted")
    func accepted() async {
        let transport = StubTransport { operation, _, _ in
            operation == "info"
                ? (200, infoBody)
                : (200, json(#"{"access_token":"jwt","expires_in":900}"#))
        }
        let client = HubClient(
            hub: candidate, tokens: MemoryCredentials(token: "live"), transport: transport
        )
        #expect(await client.probeAddress() == .accepted)
    }

    @Test("a hub that refuses the credential leaves the pairing alone")
    func refusedKeepsThePairing() async throws {
        // The whole point. `accessTokenNow()` meeting this 401 clears the
        // Keychain and fires the rejection handler — correct for the hub we
        // are paired with, and a wiped pairing if the operator merely typed
        // the address of some other hub.
        let transport = StubTransport { operation, _, _ in
            operation == "info" ? (200, infoBody) : (401, nil)
        }
        let tokens = MemoryCredentials(token: "live")
        let client = HubClient(hub: candidate, tokens: tokens, transport: transport)
        let flag = Flag()
        await client.notifyCredentialRejected { flag.raise() }

        #expect(await client.probeAddress() == .refused)
        #expect(try tokens.load() == "live", "a probe must never clear the credential")
        #expect(!flag.isRaised, "a probe must never report a rejection to the app")
    }

    @Test("an address nothing answers at is unreachable")
    func unreachable() async {
        let transport = StubTransport { _, _, _ in throw URLError(.cannotConnectToHost) }
        let client = HubClient(
            hub: candidate, tokens: MemoryCredentials(token: "live"), transport: transport
        )
        #expect(await client.probeAddress() == .unreachable)
    }

    @Test("something that answers but is not a hub never sees the credential")
    func notAHub() async {
        let log = CallLog()
        let transport = StubTransport { operation, _, _ in
            await log.record(operation)
            return (404, nil)
        }
        let client = HubClient(
            hub: candidate, tokens: MemoryCredentials(token: "live"), transport: transport
        )
        #expect(await client.probeAddress() == .notAHub)
        #expect(await log.count(of: "mintToken") == 0, "the refresh token went to a stranger")
    }

    @Test("each failure names the address that was tried; success says nothing")
    func sentences() {
        let tried = "192.168.36.168"
        #expect(HubClient.AddressProbe.accepted.problem(at: tried) == nil)
        #expect(
            HubClient.AddressProbe.unreachable.problem(at: tried)
                == "Nothing answered at 192.168.36.168."
        )
        #expect(
            HubClient.AddressProbe.refused.problem(at: tried)
                == "The hub at 192.168.36.168 does not know this device."
        )
        #expect(
            HubClient.AddressProbe.notAHub.problem(at: tried)
                == "Something answered at 192.168.36.168, but it is not a Bella's Reef hub."
        )
    }
}

@Suite("The address as a person would type it")
struct EditableAddressTests {
    private func hub(_ url: String) -> Hub {
        Hub(name: "hub", baseURL: URL(string: url)!, discovered: false)
    }

    @Test("the defaults are dropped, anything else is kept", arguments: [
        ("http://192.168.36.168:8000", "192.168.36.168"),
        ("http://bellasreef-coco.local:8000", "bellasreef-coco.local"),
        ("http://192.168.36.168:9000", "192.168.36.168:9000"),
        ("https://reef.example:8000", "https://reef.example"),
        ("https://reef.example:8443", "https://reef.example:8443"),
        ("http://[fe80::1]:8000", "[fe80::1]"),
    ])
    func shortForm(url: String, typed: String) {
        #expect(hub(url).editableAddress == typed)
    }

    @Test("what the field shows parses back to the same address", arguments: [
        "http://192.168.36.168:8000", "http://192.168.36.168:9000",
        "https://reef.example:8443", "http://bellasreef-coco.local:8000",
    ])
    func roundTrips(url: String) {
        let original = hub(url)
        #expect(Hub.manual(original.editableAddress)?.baseURL == original.baseURL)
    }
}

@Suite("The strip as the way in")
struct StripAddressEntryTests {
    @Test("only an unreachable hub offers the address change")
    func onlyUnreachable() {
        #expect(StatusStripState.unreachable(since: nil).offersAddressChange)
        #expect(StatusStripState.unreachable(since: Date()).offersAddressChange)
        #expect(!StatusStripState.live(reading: 25).offersAddressChange)
        #expect(!StatusStripState.stale(everReported: true).offersAddressChange)
        #expect(!StatusStripState.stale(everReported: false).offersAddressChange)
        #expect(!StatusStripState.hidden.offersAddressChange)
    }
}
