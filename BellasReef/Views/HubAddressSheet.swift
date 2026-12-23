// Bella's Reef iOS — closed source.

import BellasReefKit
import SwiftUI

/// Point a paired app at the hub's new address (System > Hub > Address).
///
/// Exists because Bonjour is the only way the app follows a hub on its own,
/// and Bonjour does not cross a subnet, a VLAN or a VPN. Found 2026-12-22 when
/// coco moved to another subnet: the app sat on "Hub unreachable" and the one
/// route to an address field was signing out, which throws the pairing away.
///
/// Nothing is saved until the new address has proven it is the same hub
/// (`AppModel.changeAddress`); a failure leaves the app exactly where it was.
struct HubAddressSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    let current: URL
    @State private var address: String
    @State private var connecting = false
    @State private var problem: String?

    init(current: URL) {
        self.current = current
        _address = State(initialValue: current.absoluteString)
    }

    private var typed: Hub? { Hub.manual(address) }
    private var canConnect: Bool {
        guard let typed else { return false }
        return !connecting && typed.baseURL != current
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("your-hub.local or 192.168.1.20", text: $address)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .onSubmit(connect)
                    if let problem {
                        Label(problem, systemImage: "exclamationmark.triangle.fill")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.attention)
                    }
                } footer: {
                    Text("Use this when the hub has moved and the app cannot find it. "
                         + "This device stays paired; only the address changes, and "
                         + "only once the hub at the new one has answered.")
                }
            }
            .scrollContentBackground(.hidden)
            .reefBackground()
            .navigationTitle("Hub address")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if connecting {
                        ProgressView()
                    } else {
                        Button("Connect", action: connect).disabled(!canConnect)
                    }
                }
            }
            .interactiveDismissDisabled(connecting)
        }
    }

    private func connect() {
        guard canConnect else { return }
        connecting = true
        problem = nil
        Task {
            problem = await model.changeAddress(to: address)
            connecting = false
            if problem == nil { dismiss() }
        }
    }
}

/// `URL` is not `Identifiable`, and `.sheet(item:)` wants one.
struct AddressEdit: Identifiable {
    let url: URL
    var id: URL { url }
}
