import SwiftUI

/// 並びを直す。夜のうちは触らないが、昼に見直せるように。
struct FlowEditorView: View {
    @EnvironmentObject private var store: RescueStore
    @EnvironmentObject private var pro: ProStore

    @State private var newTitle = ""
    @State private var message: String?
    @State private var showPaywall = false
    @FocusState private var isTyping: Bool

    var body: some View {
        List {
            if !pro.isPro {
                Section {
                    HStack(spacing: 12) {
                        Text("並びの変更と項目の追加はProで使えます。")
                            .font(Theme.text(13))
                            .foregroundStyle(Theme.textSecondary)
                        Spacer(minLength: 8)
                        Button("見る") { showPaywall = true }
                            .buttonStyle(ChipStyle(selected: false))
                    }
                    .listRowBackground(Theme.surface)
                }
            }

            Section {
                ForEach(store.steps) { step in
                    HStack(spacing: 12) {
                        Text(step.title)
                            .font(Theme.text(15))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        if step.isCustom {
                            Button {
                                remove(step)
                            } label: {
                                Image(systemName: "minus.circle")
                                    .font(.system(size: 17))
                                    .foregroundStyle(Theme.textTertiary)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Text("既定")
                                .font(Theme.text(10))
                                .foregroundStyle(Theme.textTertiary)
                        }
                    }
                    .frame(minHeight: 44)
                    .listRowBackground(Theme.surface)
                }
                .onMove { offsets, destination in
                    move(offsets, destination)
                }
            } header: {
                Text("ならび")
            } footer: {
                Text("右端をにぎって動かします。既定の項目は消せません。")
            }

            Section {
                HStack(spacing: 10) {
                    TextField("項目を追加", text: $newTitle)
                        .font(Theme.text(15))
                        .foregroundStyle(Theme.textPrimary)
                        .focused($isTyping)
                        .submitLabel(.done)
                        .onSubmit { add() }
                    Button("追加") { add() }
                        .font(Theme.text(14, weight: .semibold))
                        .foregroundStyle(FlowRules.isValidTitle(newTitle) ? Theme.amber : Theme.textTertiary)
                        .disabled(!FlowRules.isValidTitle(newTitle))
                }
                .listRowBackground(Theme.surface)
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(store.customStepCount) / \(FlowRules.maxCustomSteps) ・ \(FlowRules.maxTitleLength)文字まで")
                    if let message {
                        Text(message).foregroundStyle(Theme.clay)
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Theme.background)
        .environment(\.editMode, Binding.constant(EditMode.active))
        .navigationTitle("並びと項目")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Theme.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .sheet(isPresented: $showPaywall) { PaywallSheet() }
    }

    private func add() {
        let result = store.addCustomStep(newTitle, isPro: pro.isPro)
        switch result {
        case .done:
            newTitle = ""
            message = nil
            Haptics.select()
        case .needsPro:
            showPaywall = true
        case .limitReached:
            message = "追加できるのは\(FlowRules.maxCustomSteps)つまでです。"
        case .invalidTitle:
            message = "名前を入れてください。"
        case .notAllowed:
            break
        }
    }

    private func remove(_ step: CheckStep) {
        let result = store.removeStep(id: step.id, isPro: pro.isPro)
        switch result {
        case .done:
            message = nil
            Haptics.select()
        case .needsPro:
            showPaywall = true
        case .notAllowed:
            message = "既定の項目は消せません。"
        default:
            break
        }
    }

    private func move(_ offsets: IndexSet, _ destination: Int) {
        let result = store.moveSteps(from: offsets, to: destination, isPro: pro.isPro)
        if result == .needsPro {
            showPaywall = true
        }
    }
}
