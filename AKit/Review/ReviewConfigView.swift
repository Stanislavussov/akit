import AKitFoundation
import AKitLab
import AKitReview
import SwiftUI

/// Review → Roles and Scenarios: every role or scenario a level sees, with its source (built-in,
/// global, project), what it links and its text. Only for looking: an agent changes them in the
/// file or with `akit review role|scenario …` (`docs/design/review.md`, R9–R10; agent-first.md,
/// rule 7 and AF12).
struct ReviewConfigView: View {
    @Environment(ReviewModel.self) private var model
    @Environment(AppModel.self) private var app
    let kind: ReviewConfigEditor.Kind
    @State private var catalog: ReviewCatalog?
    /// nil = global; else a project profile's slug.
    @State private var project: String? = DebugSnapshot.options?.project
    @State private var selection: String? = DebugSnapshot.options?.select

    struct Item: Identifiable, Hashable {
        let id: String
        let title: String
        let detail: String
        let source: ReviewSource
        let text: String
        /// Where it is read from; nil for a built-in one.
        let file: URL?
        let skills: [String]
    }

    private var profile: ReviewProfile? { project.flatMap { slug in catalog?.profiles.first { $0.slug == slug } } }

    private var items: [Item] {
        guard let catalog else { return [] }
        switch kind {
        case .role:
            return catalog.roles(for: profile).map {
                Item(id: $0.id, title: $0.id, detail: $0.description, source: $0.source, text: $0.text, file: $0.file, skills: $0.skills)
            }
        case .scenario, .defaults:
            var list = catalog.scenarios(for: profile).map {
                Item(id: $0.id, title: $0.title, detail: "Roles: " + ($0.required + $0.optional.map { "\($0)?" }).joined(separator: ", "),
                     source: $0.source, text: $0.text, file: $0.file, skills: $0.skills)
            }
            if project == nil {
                let file = ReviewPaths(home: model.home).defaults
                let text = try? String(contentsOf: file, encoding: .utf8)
                list.append(Item(id: "review.yaml", title: "Defaults (review.yaml)", detail: "Models, thresholds, the inline cap, the credit cap",
                                 source: text == nil ? .builtIn : .global, text: text ?? ReviewBuiltIns.defaultsYAML + "\n",
                                 file: text == nil ? nil : file, skills: []))
            }
            return list
        case .profile:
            return []
        }
    }

    private var selected: Item? { items.first { $0.id == selection } }

    var body: some View {
        HSplitView {
            VStack(spacing: 0) {
                Picker("Level", selection: $project) {
                    Text("Global").tag(String?.none)
                    ForEach(catalog?.profiles ?? [], id: \.slug) { Text("Project: \($0.project)").tag(Optional($0.slug)) }
                }
                .padding(8)
                .help("Global: the \(kind == .role ? "roles" : "scenarios") of every project. A project: what that project sees, its own copies on top")
                List(items, selection: $selection) { item in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(item.title).fontWeight(.medium)
                            Spacer()
                            ReviewSourceBadge(source: item.source)
                        }
                        Text(item.detail).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                    .tag(item.id)
                }
            }
            .frame(minWidth: 260, idealWidth: 300, maxWidth: 400)
            detail
                .frame(minWidth: 480, maxWidth: .infinity, maxHeight: .infinity)
        }
        .task { reload() }
        // A config changed outside (agent-first.md, step 2).
        .onChange(of: app.lastScan) { reload() }
        .onChange(of: project) { reload() }
    }

    @ViewBuilder private var detail: some View {
        if let item = selected {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(item.title).font(.title3.weight(.semibold))
                    ReviewSourceBadge(source: item.source)
                    Spacer()
                    if let file = item.file {
                        if ExternalEditor.appURL != nil {
                            Button("Open in \(ExternalEditor.name)", systemImage: "square.and.pencil") { ExternalEditor.open(file) }
                        }
                        Button("Show in Finder", systemImage: "folder") { NSWorkspace.shared.activateFileViewerSelecting([file]) }
                            .labelStyle(.iconOnly)
                            .help("Show in Finder")
                    }
                }
                Text(sourceText(item)).font(.caption).foregroundStyle(.secondary)
                if item.id != "review.yaml" { skillsRow(item.skills) }
                if kind == .scenario, item.id != "review.yaml", let scenario = catalog?.scenarios(for: profile).first(where: { $0.id == item.id }) {
                    scenarioRolesRow(scenario)
                }
                if kind == .role { roleScenariosRow(item) }
                ScrollView {
                    Text(item.text)
                        .font(.body.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                }
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(.separator))
                if let message = catalog?.problems.first {
                    Text(message).font(.caption).foregroundStyle(.orange).textSelection(.enabled)
                }
            }
            .padding(16)
        } else {
            ContentUnavailableView("Pick a \(kind == .role ? "role" : "scenario")", systemImage: kind == .role ? "person.2" : "list.bullet.rectangle",
                                   description: Text(kind == .role
                                                     ? "A role is a SKILL.md with an akit-review: block: its checklist, what not to comment on, how many findings, from which severity."
                                                     : "A scenario names the roles a review runs and what it checks. The defaults set models, thresholds and the caps."))
        }
    }

    /// The skills the item links (`skills:`).
    private func skillsRow(_ linked: [String]) -> some View {
        HStack(spacing: 6) {
            Text("Skills:").font(.callout).foregroundStyle(.secondary)
            if linked.isEmpty { Text("none").font(.callout).foregroundStyle(.tertiary) }
            ForEach(linked, id: \.self) { name in
                let known = catalog?.skills.contains { $0.name == name } ?? false
                tag(name, warning: !known)
                    .help(known ? "Every pass of a run with this \(kind.rawValue) loads \(name)" : "No skill \(name) on this Mac: a run here goes without it")
            }
            Spacer()
        }
    }

    /// The scenario's roles in run order; an optional one ends in `?`.
    private func scenarioRolesRow(_ scenario: ReviewScenario) -> some View {
        let known = Set((catalog?.roles(for: profile) ?? []).map(\.id))
        return HStack(spacing: 6) {
            Text("Roles, in run order:").font(.callout).foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(scenario.roleIDs, id: \.self) { id in
                        let required = scenario.required.contains(id)
                        tag(id + (required ? "" : "?"), warning: !known.contains(id))
                            .help(!known.contains(id) ? "There is no role \(id) at this level: a run stops on it"
                                  : required ? "Required: runs every time" : "Optional: off by default, a switch in New Review…")
                    }
                }
            }
        }
    }

    /// The scenarios that run this role.
    private func roleScenariosRow(_ item: Item) -> some View {
        let uses = ReviewScenarioRoles.uses(of: item.id, in: catalog?.scenarios(for: profile) ?? [])
        return HStack(spacing: 6) {
            Text("Scenarios:").font(.callout).foregroundStyle(.secondary)
            if uses.isEmpty {
                Label("none: no review runs it", systemImage: "exclamationmark.triangle.fill")
                    .font(.callout).foregroundStyle(.orange)
                    .help("Add it to a scenario, or turn it on for one run in New Review…")
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(uses, id: \.scenario.id) { use in
                        tag(use.scenario.id + (use.required ? "" : "?"), warning: false)
                            .help(use.required ? "Required in \(use.scenario.title): runs every time" : "Optional in \(use.scenario.title): a switch in New Review…")
                    }
                }
            }
            Spacer()
        }
    }

    private func tag(_ text: String, warning: Bool) -> some View {
        HStack(spacing: 3) {
            Text(text).font(.caption.weight(.medium)).lineLimit(1)
            if warning { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).font(.caption2) }
        }
        .padding(.horizontal, 6).padding(.vertical, 2)
        .background(.quaternary.opacity(0.5), in: Capsule())
        .fixedSize()
    }

    private func sourceText(_ item: Item) -> String {
        switch item.source {
        case .builtIn: "Built into AKit."
        case .global: "Global: every project on this Mac uses it."
        case .project: "This project's own copy, only on this Mac."
        case .run: "Set for one run."
        }
    }

    private func reload() {
        catalog = model.catalog()
        if selection == nil { selection = items.first?.id }
    }
}

struct ReviewSourceBadge: View {
    let source: ReviewSource

    var body: some View {
        let color: Color = switch source {
        case .builtIn: .secondary
        case .global: .purple
        case .project: .blue
        case .run: .orange
        }
        Text(source.rawValue)
            .font(.caption2.weight(.medium))
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
    }
}

/// The diff of a save, before it is written (Review Settings…).
struct ReviewSaveSheet: View {
    let save: ReviewConfigEditor.Save
    let done: (Bool) -> Void
    @State private var problem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Save \(save.kind.rawValue) \(save.id.isEmpty ? "review.yaml" : save.id) in \(save.level.title)?").font(.title3.weight(.semibold))
            Text(save.file.path).font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
            ForEach(save.notes, id: \.self) { note in
                Label(note, systemImage: "exclamationmark.triangle").foregroundStyle(.orange).font(.callout)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(save.diff.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.caption.monospaced())
                            .foregroundStyle(line.hasPrefix("+") ? .green : line.hasPrefix("-") ? .red : .secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
            .frame(minHeight: 200, maxHeight: 360)
            .padding(6)
            .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 6))
            if let problem { Text(problem).foregroundStyle(.red).font(.callout) }
            HStack {
                Spacer()
                Button("Cancel") { done(false) }
                Button("Save") {
                    do {
                        try ReviewConfigEditor.apply(save)
                        done(true)
                    } catch {
                        problem = error.localizedDescription
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 640)
    }
}

/// Review → Quality: precision from your verdicts at approval (R16).
struct ReviewQualityView: View {
    @Environment(AppModel.self) private var app
    @Environment(ReviewModel.self) private var model
    @State private var entries: [ReviewQuality.Entry] = []
    @State private var outcomes: [ReviewOutcome] = []
    @State private var evalSet: [ReviewEvalCase] = []
    @State private var evalProblem: String?

    var body: some View {
        let precision = ReviewQuality.precision(entries)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Precision = approved / (approved + rejected), from your verdicts on the Review screen. A finding you moved inline counts as approved: the filter, not the reviewer, was wrong.")
                    .foregroundStyle(.secondary)
                outcomesSection
                evalSection
                if entries.isEmpty {
                    ContentUnavailableView("No verdicts yet", systemImage: "chart.bar",
                                           description: Text("Approve or reject findings on a run; the numbers appear here."))
                } else {
                    table("By role", precision.roles)
                    table("By scenario", precision.scenarios)
                    table("By model", precision.models)
                    let reasons = Dictionary(grouping: entries.compactMap(\.reason), by: { $0 }).mapValues(\.count)
                    if !reasons.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Why findings were rejected").font(.headline)
                            ForEach(reasons.sorted { $0.value > $1.value }, id: \.key) { reason, count in
                                Text("\(reason.title): \(count)")
                            }
                        }
                    }
                    let missed = entries.filter { $0.label == .missed }
                    if !missed.isEmpty {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Missed (added by you): \(missed.count)").font(.headline)
                            ForEach(missed.prefix(20), id: \.self) { Text("\($0.run): \($0.title)").font(.callout).lineLimit(2) }
                        }
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task(id: app.lastScan) {
            entries = ReviewQuality.entries(home: model.home)
            outcomes = ReviewOutcomes.all(home: model.home)
            evalSet = ReviewEvalSet.load(home: model.home)
        }
    }

    /// R32: the merge requests kept to check reviews against.
    @ViewBuilder private var evalSection: some View {
        Group {
            DisclosureGroup("Eval set (\(evalSet.count))") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Merge requests pinned at a commit, with the findings a good review must report, or clean. Add them with Add to Eval Set on a review. Running the set through Lab comes later.")
                        .font(.caption).foregroundStyle(.secondary)
                    if let evalProblem {
                        Label(evalProblem, systemImage: "exclamationmark.triangle").font(.caption).foregroundStyle(.orange)
                    }
                    ForEach(evalSet) { item in
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(item.mergeRequest).font(.callout).textSelection(.enabled)
                                Text("\(item.headSHA.prefix(10)) · \(item.scenario) · " + (item.clean ? "clean" : item.expected.map(\.title).joined(separator: "; ")))
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(2)
                            }
                            Spacer()
                            Button("Remove") {
                                do {
                                    try ReviewEvalSet.remove(item.id, home: model.home)
                                    evalProblem = nil
                                } catch {
                                    evalProblem = error.localizedDescription
                                }
                                evalSet = ReviewEvalSet.load(home: model.home)
                            }
                        }
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    /// R31: what became of the published comments in GitLab.
    @ViewBuilder private var outcomesSection: some View {
        if !outcomes.isEmpty {
            let rates = ReviewOutcomes.rates(outcomes)
            VStack(alignment: .leading, spacing: 8) {
                Text("Outcomes in GitLab").font(.headline)
                Text("Accepted = fixed / (fixed + dismissed + ignored), from the 🤖 threads each rerun or Sync Outcomes reads. Below about 40% the comments are noise; 50–65% is good.")
                    .font(.caption).foregroundStyle(.secondary)
                outcomeTable("By role", rates.roles)
                outcomeTable("By model", rates.models)
                let replies = outcomes.filter { !$0.replies.isEmpty }
                if !replies.isEmpty {
                    DisclosureGroup("Authors' replies (\(replies.count))") {
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(replies, id: \.discussionID) { outcome in
                                Text("\(outcome.kind.rawValue) · \(outcome.role ?? "?") · \(outcome.file ?? "") — " + outcome.replies.joined(separator: " / "))
                                    .font(.callout).lineLimit(3).textSelection(.enabled)
                            }
                        }
                    }
                }
            }
        }
    }

    private func outcomeTable(_ title: String, _ rows: [ReviewOutcomes.Rate]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.semibold))
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 4) {
                ForEach(rows, id: \.key) { row in
                    GridRow {
                        Text(row.key)
                        Text(row.accepted.map { String(format: "%.0f%%", $0 * 100) } ?? "–").monospacedDigit().fontWeight(.medium)
                        Text("\(row.fixed) fixed, \(row.dismissed) dismissed, \(row.ignored) ignored, \(row.open) open").foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private func table(_ title: String, _ rows: [ReviewQuality.Precision]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 4) {
                ForEach(rows, id: \.key) { row in
                    GridRow {
                        Text(row.key)
                        Text(row.value.map { String(format: "%.0f%%", $0 * 100) } ?? "–").monospacedDigit().fontWeight(.medium)
                        Text("\(row.approved) approved, \(row.rejected) rejected").foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
