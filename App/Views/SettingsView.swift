import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @StateObject private var cloud = CloudSync.shared
    @AppStorage("appearance") private var appearance = Appearance.light
    @AppStorage("ai.model") private var model = ""
    @AppStorage("ai.provider") private var providerRaw = AssistProvider.anthropic.rawValue
    @AppStorage("ai.baseURL") private var customBase = ""

    @State private var apiKey = ""
    @State private var hasStoredKey = false
    @State private var replacingKey = false
    @State private var models: [String] = []
    @State private var checking = false
    @State private var status: String?
    @State private var statusIsGood = false
    @State private var misfiled: AssistProvider?

    private var provider: AssistProvider {
        AssistProvider(rawValue: providerRaw) ?? .anthropic
    }

    var body: some View {
        NavigationStack {
            Form {
                syncSection

                Section("Appearance") {
                    Picker("Theme", selection: $appearance) {
                        ForEach(Appearance.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }

                Section {
                    Picker("Provider", selection: $providerRaw) {
                        ForEach(AssistProvider.allCases) { Text($0.label).tag($0.rawValue) }
                    }
                    .onChange(of: providerRaw) { _, _ in switchedProvider() }

                    if provider == .compatible {
                        TextField("Server", text: $customBase,
                                  prompt: Text("http://localhost:11434/v1"))
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.URL)
                            #endif
                    }

                    if hasStoredKey && !replacingKey {
                        HStack {
                            Label("Key saved", systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Spacer()
                            Button("Replace") {
                                apiKey = ""
                                replacingKey = true
                            }
                            .font(.callout)
                        }
                    } else {
                        // Never prefilled with a mask: a masked field that looks
                        // editable is how you end up saving bullets as your key.
                        SecureField("", text: $apiKey, prompt: Text(provider.keyPrompt))
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            #endif

                        // A key pasted under the wrong provider fails with a
                        // flat 401 and no clue why, so say it before saving.
                        if let misfiled, misfiled != provider {
                            Label("That looks like a \(misfiled.label) key.",
                                  systemImage: "exclamationmark.triangle.fill")
                                .font(.caption)
                                .foregroundStyle(.orange)
                            Button("Switch to \(misfiled.label)") {
                                providerRaw = misfiled.rawValue
                            }
                            .font(.caption)
                        }

                        HStack {
                            Button("Save key") {
                                let clean = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
                                Keychain.set(clean, for: provider.keychainAccount)
                                hasStoredKey = true
                                replacingKey = false
                                apiKey = ""
                                misfiled = nil
                                status = nil
                                Task { await loadModels() }
                            }
                            .disabled(apiKey.trimmingCharacters(in: .whitespaces).count < 3)

                            if replacingKey {
                                Spacer()
                                Button("Cancel") { replacingKey = false; apiKey = ""; misfiled = nil }
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .onChange(of: apiKey) { _, new in
                            misfiled = AssistProvider.detect(fromKey: new)
                        }
                    }

                    // Free text as well as a list: a self-hosted server may not
                    // publish one, and a brand-new model id often beats it out.
                    Picker("Model", selection: $model) {
                        ForEach(models, id: \.self) { Text($0).tag($0) }
                        if !models.contains(model) && !model.isEmpty {
                            Text(model).tag(model)
                        }
                    }
                    TextField("Model id", text: $model, prompt: Text(provider.defaultModel))
                        .autocorrectionDisabled()
                        #if os(iOS)
                        .textInputAutocapitalization(.never)
                        #endif
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack {
                        Button(checking ? "Checking…" : "Test connection") {
                            checking = true
                            status = nil
                            Task {
                                let result = await AssistModels.check(model: model)
                                status = result
                                statusIsGood = result.hasPrefix("Working")
                                checking = false
                                if statusIsGood { await loadModels() }
                            }
                        }
                        .disabled(checking || !hasStoredKey || model.isEmpty)
                        Spacer()
                        if checking { ProgressView().controlSize(.small) }
                    }

                    if let status {
                        Label(status, systemImage: statusIsGood
                              ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(statusIsGood ? Color.green : Color.orange)
                    }
                } header: {
                    Text("Assist")
                } footer: {
                    Text("Get a key at \(provider.whereToGetOne). Each provider keeps its own "
                         + "key, so switching back doesn't mean pasting again. Keys live in the "
                         + "Keychain, never in the task database, and are only ever sent to the "
                         + "provider you picked.")
                }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .task { await refresh() }
        }
        .popoverSized(width: 460, detents: [.large])
        // A sheet is presented in its own context and does NOT inherit the
        // scheme applied to the window behind it, so Settings stayed white
        // while the rest of the app went dark - and Settings is where the
        // switch lives, which made it look like the switch did nothing.
        .preferredColorScheme(appearance.colorScheme)
    }

    // MARK: iCloud

    @ViewBuilder
    private var syncSection: some View {
        Section {
            if !cloud.mirroring {
                Label("This device is not syncing", systemImage: "icloud.slash")
                    .foregroundStyle(.orange)
            } else {
                LabeledContent("Last received", value: Self.ago(cloud.lastImport))
                LabeledContent("Last sent", value: Self.ago(cloud.lastExport))

                let waiting = cloud.pendingUploads(container: context.container)
                if let waiting, waiting > 0 {
                    LabeledContent("Waiting to upload", value: "\(waiting)")
                        .foregroundStyle(.orange)
                } else if waiting == nil {
                    LabeledContent("Upload queue", value: "Unavailable")
                }
            }

            if let trouble = cloud.trouble {
                VStack(alignment: .leading, spacing: 4) {
                    Label("iCloud is refusing changes", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.orange)
                    Text(trouble)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }

            // The safe one first, and the one to reach for when records are
            // stuck: it touches nothing a person wrote.
            HStack {
                Button(cloud.pushing ? "Checking\u{2026}" : "Retry queued changes") {
                    Task { await cloud.retry(context: context) }
                }
                .disabled(cloud.pushing || !cloud.mirroring)
                Spacer()
                if cloud.pushing { ProgressView().controlSize(.small) }
            }

            if cloud.neverReceived && cloud.mirroring {
                Label("This device has never received anything from iCloud, so its "
                      + "copy may be behind. Re-sending from here would make it the "
                      + "newest version everywhere.",
                      systemImage: "exclamationmark.circle")
                    .font(.caption2)
                    .foregroundStyle(.orange)
            }

            Button(cloud.pushing ? "Sending\u{2026}" : "Re-send everything from this device") {
                Task { await cloud.pushEverything(context: context) }
            }
            .disabled(cloud.pushing || !cloud.mirroring)

            if let note = cloud.note {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        } header: {
            Text("iCloud")
        } footer: {
            Text("Retry re-offers whatever is queued and changes nothing you "
                 + "wrote. Re-send makes this device's copy of every task the "
                 + "newest one everywhere, so run it on the device whose copy is "
                 + "right - neither ever deletes a task. There is no button for "
                 + "receiving: nothing on this device can make iCloud hand "
                 + "records over sooner.")
        }
    }

    /// Plain words for a timestamp, because "never" is the answer that matters.
    private static func ago(_ date: Date?) -> String {
        guard let date else { return "Never" }
        let seconds = Date.now.timeIntervalSince(date)
        if seconds < 60 { return "Just now" }
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return f.localizedString(for: date, relativeTo: .now)
    }

    private func switchedProvider() {
        replacingKey = false
        apiKey = ""
        misfiled = nil
        status = nil
        models = provider.fallbackModels
        if !models.contains(model) { model = provider.defaultModel }
        Task { await refresh() }
    }

    private func refresh() async {
        hasStoredKey = AssistSettings.hasKey
        if models.isEmpty { models = provider.fallbackModels }
        if model.isEmpty { model = provider.defaultModel }
        if hasStoredKey { await loadModels() }
    }

    /// Keeps the picker honest against whatever the key can actually reach.
    private func loadModels() async {
        guard let live = try? await AssistModels.list(), !live.isEmpty else { return }
        models = live
        if !live.contains(model) {
            model = live.first(where: { $0.contains("sonnet") }) ?? live[0]
        }
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case light, dark, system
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
    var colorScheme: ColorScheme? {
        switch self { case .light: .light; case .dark: .dark; case .system: nil }
    }
}
