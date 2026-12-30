// SPDX-License-Identifier: GPL-3.0-only
//
//  HeliumToolView.swift
//  Facet · Helium
//
//  Facet entry point for the merged Helium widget engine: HUD on/off, widget
//  sets and widget preferences, all inside Facet's own navigation.
//

import SwiftUI

struct HeliumToolView: View {
    @ObservedObject private var terminus = TerminusController.shared

    @State private var hudEnabled = false
    @State private var busy = false
    @State private var feedback: String?

    @State private var terminusHUDActive = false
    @State private var terminusBusy = false
    @State private var terminusAutoRefresh = true

    private let terminusTimer = Timer.publish(every: 3, on: .main, in: .common).autoconnect()

    private var readyForTerminusHUD: Bool {
        terminus.phase == .ready && FacetRemoteCallAvailable()
    }

    private var terminusStatusLine: String {
        switch terminus.phase {
        case .ready:
            return readyForTerminusHUD
                ? L("Terminus ready (socket carrier connected)")
                : L("Terminus is active but RemoteCall socket carrier is unavailable on this session.")
        case .idle:
            return L("Terminus not initialized yet")
        case .initializing:
            return L("Initializing Terminus kernel read/write…")
        case .probing:
            return L("Verifying Terminus kernel read/write…")
        case .shuttingDown:
            return L("Parking Terminus session…")
        case .unsupported, .failed:
            return terminus.lastError.isEmpty ? L("Terminus unsupported or failed") : terminus.lastError
        }
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 10) {
                    Circle()
                        .fill(readyForTerminusHUD ? Color.green : Color.orange)
                        .frame(width: 10, height: 10)
                    Text(terminusStatusLine)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if terminus.canInitialize {
                    Button {
                        terminus.initialize()
                    } label: {
                        Label(L("Initialize Terminus"), systemImage: "bolt.circle")
                    }
                }

                Button {
                    startTerminusHUD()
                } label: {
                    HStack {
                        Label(terminusHUDActive ? L("Update Terminus HUD") : L("Start Terminus HUD"),
                              systemImage: "sparkles.rectangle.stack")
                        if terminusBusy {
                            Spacer()
                            ProgressView()
                        }
                    }
                }
                .disabled(terminusBusy || !readyForTerminusHUD)

                Button(role: .destructive) {
                    stopTerminusHUD()
                } label: {
                    Text(L("Stop Terminus HUD"))
                }
                .disabled(terminusBusy)

                Toggle(L("Auto-refresh while Facet is open"), isOn: $terminusAutoRefresh)
            } header: {
                Text(L("HUD via Terminus (Recommended)"))
            } footer: {
                Text(L("Uses Terminus RemoteCall to draw Helium widgets directly inside SpringBoard, so it works without TrollStore HUD entitlements and never blocks status bar touches. It refreshes automatically while Facet stays open; when Facet enters background, Terminus safely parks its kernel session and the last widgets stay on screen."))
            }

            Section {
                HStack(spacing: 14) {
                    Image(systemName: hudEnabled ? "waveform.path.ecg" : "waveform.path.ecg.rectangle")
                        .font(.system(size: 15, weight: .medium))
                        .frame(width: 34, height: 34)
                        .facetGlassSurface(cornerRadius: 10)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(hudEnabled ? L("HUD running") : L("HUD stopped"))
                        Text(hudEnabled ? L("The overlay stays on screen while Facet is closed.")
                                        : L("Start the overlay to show the widgets.")
                             )
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if busy {
                        ProgressView()
                    }
                }

                Button(hudEnabled ? L("Stop HUD") : L("Start HUD")) {
                    toggleHUD(!hudEnabled)
                }
                .disabled(busy)
            } header: {
                Text(L("Standalone HUD Process"))
            } footer: {
                Text(L("The standalone overlay is a separate process started by Facet. It needs the TrollStore (tipa) build so the overlay can host a status-bar-level window; use the Terminus HUD above if you are not on TrollStore."))
            }

            Section {
                NavigationLink {
                    WidgetCustomizationView()
                } label: {
                    Text(L("Widget Sets"))
                }
                NavigationLink {
                    HeliumSettingsView()
                } label: {
                    Text(L("Widget Settings"))
                }
            } header: {
                Text(L("Configuration"))
            } footer: {
                Text(L("A widget set is a group of widgets pinned to the left, center or right of the status bar area. Each set has its own offsets, font, size, colour and refresh interval."))
            }

            Section {
                Text(L("Pick the widgets you need: date, time, network speed, battery temperature, charging power, battery percentage, charging symbol, a free text label, or QWeather-based weather."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } header: {
                Text(L("Available Widgets"))
            }
        }
        .navigationTitle(L("Status Bar Widgets"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: refreshState)
        .onReceive(terminusTimer) { _ in
            guard terminusAutoRefresh, terminusHUDActive, !terminusBusy,
                  readyForTerminusHUD else { return }
            refreshTerminusHUD()
        }
        .alert(L("Widget Overlay"),
               isPresented: Binding(get: { feedback != nil }, set: { if !$0 { feedback = nil } })) {
            Button("OK", role: .cancel) { feedback = nil }
        } message: {
            Text(feedback ?? "")
        }
    }

    private func startTerminusHUD() {
        terminusBusy = true
        Haptic.shared.play(.medium)
        DispatchQueue.main.async {
            let result = HeliumTerminusHUD.makeSlots()
            let paramsNote = result.usedFallback ? L(" (showing a default clock preview until you create an enabled widget set)") : ""
            HeliumTerminusHUD.install(slots: result.slots) { ok, message in
                terminusBusy = false
                if ok {
                    terminusHUDActive = true
                }
                feedback = ok ? (message + paramsNote) : message
            }
        }
    }

    private func refreshTerminusHUD() {
        terminusBusy = true
        let slots = HeliumTerminusHUD.makeSlots().slots
        HeliumTerminusHUD.update(slots: slots) { ok, message in
            terminusBusy = false
            if ok {
                terminusHUDActive = true
            } else {
                feedback = message
            }
        }
    }

    private func stopTerminusHUD() {
        terminusBusy = true
        HeliumTerminusHUD.dismiss { ok, message in
            terminusBusy = false
            if ok {
                terminusHUDActive = false
                terminusAutoRefresh = false
            }
            feedback = message
        }
    }

    private func refreshState() {
        HeliumFonts.bootstrapIfNeeded()
        // `-check` spawns a short-lived child and waits on it; keep that off the
        // main thread so the tool page never stalls on a slow spawn.
        DispatchQueue.global(qos: .userInitiated).async {
            let enabled = HeliumHUD.isEnabled
            DispatchQueue.main.async { hudEnabled = enabled }
        }
    }

    private func toggleHUD(_ enabled: Bool) {
        busy = true
        Haptic.shared.play(.medium)
        // Give the UI one run loop turn so the spinner shows before the spawn.
        DispatchQueue.main.async {
            HeliumHUD.setEnabled(enabled) {
                // Re-probe off the main thread: `-check` spawns a child and waits.
                DispatchQueue.global(qos: .userInitiated).async {
                    let running = HeliumHUD.isEnabled
                    DispatchQueue.main.async {
                        busy = false
                        hudEnabled = running
                        if enabled && !running {
                            feedback = L("The overlay did not report back. Make sure this is the TrollStore build and that Facet may run background processes.")
                        }
                    }
                }
            }
        }
    }
}
