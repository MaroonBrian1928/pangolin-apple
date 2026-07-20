import SwiftUI

struct PreferencesContentView: View {
    @ObservedObject var configManager: ConfigManager
    @ObservedObject var tunnelManager: TunnelManager
    @State private var showPrimaryDNSModal = false
    @State private var showSecondaryDNSModal = false
    @State private var showMTUModal = false
    @State private var editingPrimaryDNS = ""
    @State private var editingSecondaryDNS = ""
    @State private var editingMTU = ""
    @State private var showEnableDNSOverrideAlert = false
    @State private var newSSID = ""

    private var onDemandEnabled: Bool { configManager.getOnDemandEnabled() }
    private var trustWiredEthernet: Bool { configManager.getTrustWiredEthernet() }
    private var trustedSSIDs: [String] { configManager.getTrustedSSIDs() }

    private var trimmedNewSSID: String {
        newSSID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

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
    
    private var displayPrimaryDNS: String {
        primaryDNSServer.isEmpty ? "System DNS" : primaryDNSServer
    }

    private var displaySecondaryDNS: String {
        secondaryDNSServer.isEmpty ? "System DNS" : secondaryDNSServer
    }

    private var tunnelMTUDisplay: String {
        String(configManager.getTunnelMTU())
    }

    private static let docsConfigureClientURL = URL(string: "https://docs.pangolin.net/manage/clients/configure-client")!
    
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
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
                        .foregroundColor(.accentColor)
                    }

                    Section(header: Text("DNS Settings")) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Enable Aliases (DNS Override)")
                                    .font(.system(size: 13))
                                Text("When enabled, the client uses custom DNS servers to resolve internal resources and aliases. This overrides your system's default DNS settings. Queries that cannot be resolved as a Pangolin resource will be forwarded to your configured Upstream DNS Server.")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { dnsOverrideEnabled },
                                set: { newValue in
                                    if !configManager.setDNSOverrideEnabled(newValue) {
                                        showEnableDNSOverrideAlert = true
                                    }
                                }
                            ))
                            .toggleStyle(.switch)
                            .labelsHidden()
                        }

                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("DNS Over Tunnel")
                                    .font(.system(size: 13))
                                Text("When enabled, DNS queries are routed through the tunnel for remote resolution. To ensure queries are tunneled correctly, you must define the DNS server as a Pangolin resource and enter its address as an Upstream DNS Server.")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { dnsTunnelEnabled },
                                set: { newValue in
                                    _ = configManager.setDNSTunnelEnabled(newValue)
                                }
                            ))
                            .toggleStyle(.switch)
                            .labelsHidden()
                            .disabled(!dnsOverrideEnabled)
                        }
                        
                        if dnsOverrideEnabled {
                            HStack {
                                Text("Primary Upstream DNS Server")
                                    .font(.system(size: 13))
                                Spacer()
                                Text(displayPrimaryDNS)
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                                Button("Set...") {
                                    editingPrimaryDNS = primaryDNSServer
                                    showPrimaryDNSModal = true
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                            
                            HStack {
                                Text("Secondary Upstream DNS Server")
                                    .font(.system(size: 13))
                                Spacer()
                                Text(displaySecondaryDNS)
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                                Button("Set...") {
                                    editingSecondaryDNS = secondaryDNSServer
                                    showSecondaryDNSModal = true
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        }
                    }

                    Section(header: Text("Trusted Networks")) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Auto Connect by Network")
                                    .font(.system(size: 13))
                                Text("Automatically connect on any network that is not trusted (including cellular), and stay disconnected on trusted Wi-Fi networks. Takes effect after your first manual connect. Disconnecting manually pauses auto connect until you connect again.")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { onDemandEnabled },
                                set: { newValue in
                                    _ = configManager.setOnDemandEnabled(newValue)
                                    applyOnDemand()
                                }
                            ))
                            .toggleStyle(.switch)
                            .labelsHidden()
                        }

                        if onDemandEnabled {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Trust Wired Ethernet")
                                        .font(.system(size: 13))
                                    Text("Stay disconnected when connected via wired ethernet.")
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                }
                                Spacer()
                                Toggle("", isOn: Binding(
                                    get: { trustWiredEthernet },
                                    set: { newValue in
                                        _ = configManager.setTrustWiredEthernet(newValue)
                                        applyOnDemand()
                                    }
                                ))
                                .toggleStyle(.switch)
                                .labelsHidden()
                            }

                            ForEach(trustedSSIDs, id: \.self) { ssid in
                                HStack {
                                    Text(ssid)
                                        .font(.system(size: 13))
                                    Spacer()
                                    Button("Remove") {
                                        _ = configManager.removeTrustedSSID(ssid)
                                        applyOnDemand()
                                    }
                                    .buttonStyle(.bordered)
                                    .controlSize(.small)
                                }
                            }

                            HStack {
                                TextField("Wi-Fi network name (SSID)", text: $newSSID)
                                    .textFieldStyle(.roundedBorder)
                                Button("Add") {
                                    if configManager.addTrustedSSID(newSSID) {
                                        applyOnDemand()
                                    }
                                    newSSID = ""
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(trimmedNewSSID.isEmpty)
                            }

                            Text("Enter the exact Wi-Fi network name. Matching is case-sensitive.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }

                    Section(header: Text("Advanced")) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text("MTU")
                                    .font(.system(size: 13))
                                Spacer()
                                Text(tunnelMTUDisplay)
                                    .font(.system(size: 13))
                                    .foregroundColor(.secondary)
                                Button("Set...") {
                                    editingMTU = tunnelMTUDisplay
                                    showMTUModal = true
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }

                            Text("Your sites must be configured to use the same MTU value.")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .formStyle(.grouped)
                .scrollContentBackground(.hidden)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(isPresented: $showPrimaryDNSModal) {
            DNSServerModalView(
                title: "Primary Upstream DNS Server:",
                dnsServer: $editingPrimaryDNS,
                isPresented: $showPrimaryDNSModal,
                onSave: { newValue in
                    _ = configManager.setPrimaryDNSServer(newValue)
                }
            )
        }
        .sheet(isPresented: $showSecondaryDNSModal) {
            DNSServerModalView(
                title: "Secondary Upstream DNS Server:",
                dnsServer: $editingSecondaryDNS,
                isPresented: $showSecondaryDNSModal,
                onSave: { newValue in
                    _ = configManager.setSecondaryDNSServer(newValue)
                }
            )
        }
        .sheet(isPresented: $showMTUModal) {
            MTUModalView(
                title: "MTU:",
                mtuValue: $editingMTU,
                isPresented: $showMTUModal,
                onSave: { newValue in
                    _ = configManager.setTunnelMTUFromString(newValue)
                }
            )
        }
        .alert("Upstream DNS Server Required", isPresented: $showEnableDNSOverrideAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Set a Primary or Secondary Upstream DNS Server before enabling Aliases (DNS Override).")
        }
    }
}

