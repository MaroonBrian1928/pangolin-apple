import SwiftUI

struct PreferencesView: View {
    @ObservedObject var configManager: ConfigManager
    @ObservedObject var tunnelManager: TunnelManager
    @State private var showPrimaryDNSModal = false
    @State private var showSecondaryDNSModal = false
    @State private var showMTUModal = false
    @State private var editingPrimaryDNS = ""
    @State private var editingSecondaryDNS = ""
    @State private var editingMTU = ""
    @State private var showAddSSIDAlert = false
    @State private var newSSID = ""

    private var onDemandEnabled: Bool { configManager.getOnDemandEnabled() }
    private var trustedSSIDs: [String] { configManager.getTrustedSSIDs() }

    private func applyOnDemand() {
        Task { await tunnelManager.applyOnDemandPreferences() }
    }

    private var dnsOverrideEnabled: Bool {
        configManager.getDNSOverrideEnabled()
    }
    
    private var dnsTunnelEnabled: Bool {
        configManager.getDNSTunnelEnabled()
    }
    
    private var primaryDNSServer: String {
        configManager.getPrimaryDNSServer()
    }
    
    private var secondaryDNSServer: String {
        configManager.getSecondaryDNSServer()
    }
    
    private var displaySecondaryDNS: String {
        secondaryDNSServer.isEmpty ? "Not set" : secondaryDNSServer
    }

    private var tunnelMTUDisplay: String {
        String(configManager.getTunnelMTU())
    }
    
    private static let docsConfigureClientURL = URL(string: "https://docs.pangolin.net/manage/clients/configure-client")!

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Help")) {
                    Link(destination: Self.docsConfigureClientURL) {
                        HStack {
                            Text("See docs for more info on these settings")
                            Spacer()
                            Image(systemName: "arrow.up.forward")
                                .foregroundColor(.secondary)
                                .font(.caption)
                        }
                    }
                }

                Section(header: Text("DNS Settings")) {
                Toggle(isOn: Binding(
                    get: { dnsOverrideEnabled },
                    set: { newValue in
                        _ = configManager.setDNSOverrideEnabled(newValue)
                    }
                )) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Enable Aliases (DNS Override)")
                            .font(.body)
                        Text("When enabled, the client uses custom DNS servers to resolve internal resources and aliases. This overrides your system's default DNS settings. Queries that cannot be resolved as a Pangolin resource will be forwarded to your configured Upstream DNS Server.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .tint(.accentColor)
                
                Toggle(isOn: Binding(
                    get: { dnsTunnelEnabled },
                    set: { newValue in
                        _ = configManager.setDNSTunnelEnabled(newValue)
                    }
                )) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("DNS Over Tunnel")
                            .font(.body)
                        Text("When enabled, DNS queries are routed through the tunnel for remote resolution. To ensure queries are tunneled correctly, you must define the DNS server as a Pangolin resource and enter its address as an Upstream DNS Server.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .tint(.accentColor)
                .disabled(!dnsOverrideEnabled)
                
                if dnsOverrideEnabled {
                    Button(action: {
                        editingPrimaryDNS = primaryDNSServer
                        showPrimaryDNSModal = true
                    }) {
                        HStack {
                            Text("Primary Upstream DNS Server")
                            Spacer()
                            Text(primaryDNSServer)
                                .foregroundColor(.secondary)
                            Image(systemName: "chevron.right")
                                .foregroundColor(.secondary)
                                .font(.caption)
                        }
                    }
                    .buttonStyle(.plain)
                    
                    Button(action: {
                        editingSecondaryDNS = secondaryDNSServer
                        showSecondaryDNSModal = true
                    }) {
                        HStack {
                            Text("Secondary Upstream DNS Server")
                            Spacer()
                            Text(displaySecondaryDNS)
                                .foregroundColor(.secondary)
                            Image(systemName: "chevron.right")
                                .foregroundColor(.secondary)
                                .font(.caption)
                        }
                    }
                    .buttonStyle(.plain)
                }
                }

                Section(header: Text("Trusted Networks")) {
                    Toggle(isOn: Binding(
                        get: { onDemandEnabled },
                        set: { newValue in
                            _ = configManager.setOnDemandEnabled(newValue)
                            applyOnDemand()
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Auto Connect by Network")
                                .font(.body)
                            Text("Automatically connect on any network that is not trusted (including cellular), and stay disconnected on trusted Wi-Fi networks. Takes effect after your first manual connect. Disconnecting manually pauses auto connect until you connect again.")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    .tint(.accentColor)

                    if onDemandEnabled {
                        ForEach(trustedSSIDs, id: \.self) { ssid in
                            Text(ssid)
                        }
                        .onDelete { indexSet in
                            let ssidsToRemove = indexSet.map { trustedSSIDs[$0] }
                            _ = configManager.removeTrustedSSIDs(ssidsToRemove)
                            applyOnDemand()
                        }

                        Button(action: {
                            newSSID = ""
                            showAddSSIDAlert = true
                        }) {
                            Label("Add Trusted Wi-Fi Network", systemImage: "plus")
                        }
                    }
                }

                Section(header: Text("Advanced")) {
                    Button(action: {
                        editingMTU = tunnelMTUDisplay
                        showMTUModal = true
                    }) {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("MTU")
                                    .font(.body)
                                Text("Your sites must be configured to use the same MTU value.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Text(tunnelMTUDisplay)
                                .foregroundColor(.secondary)
                            Image(systemName: "chevron.right")
                                .foregroundColor(.secondary)
                                .font(.caption)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .navigationTitle("Preferences")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showPrimaryDNSModal) {
                DNSServerModalView(
                    title: "Primary Upstream DNS Server",
                    dnsServer: $editingPrimaryDNS,
                    isPresented: $showPrimaryDNSModal,
                    onSave: { newValue in
                        _ = configManager.setPrimaryDNSServer(newValue)
                    }
                )
            }
            .sheet(isPresented: $showSecondaryDNSModal) {
                DNSServerModalView(
                    title: "Secondary Upstream DNS Server",
                    dnsServer: $editingSecondaryDNS,
                    isPresented: $showSecondaryDNSModal,
                    onSave: { newValue in
                        _ = configManager.setSecondaryDNSServer(newValue)
                    }
                )
            }
            .sheet(isPresented: $showMTUModal) {
                MTUModalView(
                    title: "MTU",
                    mtuValue: $editingMTU,
                    isPresented: $showMTUModal,
                    onSave: { newValue in
                        _ = configManager.setTunnelMTUFromString(newValue)
                    }
                )
            }
            .alert("Add Trusted Network", isPresented: $showAddSSIDAlert) {
                TextField("Wi-Fi network name (SSID)", text: $newSSID)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                Button("Add") {
                    _ = configManager.addTrustedSSID(newSSID)
                    applyOnDemand()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Enter the exact Wi-Fi network name. Matching is case-sensitive.")
            }
        }
    }
}
