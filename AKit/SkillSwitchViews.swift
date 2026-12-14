import AKitFoundation
import AKitModel
import AKitSkills
import SwiftUI

/// A skill switch change waiting in its sheet.
struct SkillSwitchRequest: Identifiable {
    let id = UUID()
    let plan: SkillSwitches.Plan
}

/// Insights → Skills context menu: a submenu per harness with its states.
struct SkillSwitchMenu: View {
    @Environment(AppModel.self) private var model
    let skill: Skill

    var body: some View {
        ForEach(SkillSwitches.harnesses, id: \.self) { harness in
            if let options = SkillSwitches.options(for: skill, harness: harness, in: .current) {
                if options.unavailable != nil {
                    Button("\(harness.displayName): No Switch") {}.disabled(true)
                } else if model.skillStates[skill.id]?[harness]?.state == nil {
                    Button("\(harness.displayName): Unknown") {}.disabled(true)
                } else {
                    let current = model.skillStates[skill.id]?[harness]?.state ?? .on
                    Menu("\(harness.displayName): \(current.title)") {
                        ForEach(options.states, id: \.self) { state in
                            Button {
                                model.requestSkillSwitch(skill, harness: harness, to: state)
                            } label: {
                                if state == current { Label(state.title, systemImage: "checkmark") } else { Text(state.title) }
                            }
                            .disabled(state == current)
                        }
                    }
                    .help(SkillSwitchText.help(options, home: HarnessEnvironment.current.homeDirectory))
                }
            }
        }
    }
}

enum SkillSwitchText {
    /// What a state does, in one sentence.
    static func meaning(_ state: SkillSwitchState) -> String {
        switch state {
        case .on: "Listed to the model with its description; /name runs it."
        case .nameOnly: "Listed to the model by name only, without the description; /name runs it."
        case .manual: "Hidden from the model; only /name runs it."
        case .off: "Hidden from the model and from the / menu."
        }
    }

    static func help(_ options: SkillSwitches.Options, home: URL) -> String {
        "Writes \(options.key) in \(FileWalk.tilde(options.file, home: home)) (backup first, only that entry). " + (options.note ?? "")
    }
}

/// The change as a diff, with Apply and Cancel.
struct SkillSwitchSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let request: SkillSwitchRequest
    @State private var busy = false
    @State private var error: String?

    private var plan: SkillSwitches.Plan { request.plan }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Set \(plan.skill) to \(plan.to.title) in \(plan.harness.displayName)").font(.title2.bold())
            Text("\(SkillSwitchText.meaning(plan.to)) Now: \(plan.from.title). The skill's files stay as they are; this changes \(plan.file.tildePath).")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    DiffPreview(diff: plan.diff)
                }
                .font(.callout.monospaced())
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }
            .frame(height: 220)
            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 6))
            ForEach(plan.notes, id: \.self) { note in
                Text(note).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if let error {
                Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red).font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Apply", action: apply)
                    .keyboardShortcut(.defaultAction)
                    .disabled(busy)
                    .help("Back up \(plan.file.tildePath), then write the change. Refused if the file changed since this preview.")
            }
        }
        .padding(20)
        .frame(width: 600)
    }

    private func apply() {
        busy = true
        error = nil
        Task {
            do {
                _ = try await model.applySkillSwitch(plan)
                dismiss()
            } catch {
                self.error = error.localizedDescription
            }
            busy = false
        }
    }
}

extension View {
    /// The switch sheet and its error alert, for a screen with switch controls.
    func skillSwitchSheet(_ model: AppModel) -> some View {
        @Bindable var model = model
        return self
            .sheet(item: $model.skillSwitchRequest) { SkillSwitchSheet(request: $0) }
            .alert("Can't change the switch", isPresented: Binding(get: { model.skillSwitchError != nil },
                                                                   set: { if !$0 { model.skillSwitchError = nil } })) {
                Button("OK") {}
            } message: {
                Text(model.skillSwitchError ?? "")
            }
    }
}
