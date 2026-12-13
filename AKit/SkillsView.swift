import AKitFoundation
import AKitModel
import AKitSkills
import AppKit
import SwiftUI

/// Skills screen: the skills in `.agents` (the home's and the projects' `.agents/skills`, where
/// the harnesses read them) with Model invocation (Auto / Manual), and the skills.sh tab to find
/// and install a public skill. Everything else is done through `akit` (agent-first.md, AF11).
struct SkillsView: View {
    enum Page: String, CaseIterable {
        case skills, skillsSh
        var title: String { self == .skills ? "Skills" : "skills.sh" }
    }

    @Environment(AppModel.self) private var model
    /// Snapshots: `--tab skillsSh`.
    @State private var page = DebugSnapshot.options?.tab.flatMap(Page.init(rawValue:)) ?? .skills

    var body: some View {
        Group {
            switch page {
            case .skills: SkillListView()
            case .skillsSh: SkillsShView()
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                Picker("Show", selection: $page) {
                    ForEach(Page.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
        }
        // Show in Skills (skills.sh, Insights) opens the list on that skill.
        .onChange(of: model.revealSkill) {
            if model.revealSkill != nil { page = .skills }
        }
    }
}

/// The skills in `.agents`, grouped by where they live, with the selected one's details.
private struct SkillListView: View {
    @Environment(AppModel.self) private var model
    @State private var selection: Skill.ID?
    @State private var query = ""
    /// Snapshots: `--tab invocation` opens the model invocation sheet once.
    @State private var snapshotInvocation = true

    var body: some View {
        HSplitView {
            list
                .frame(minWidth: 260, idealWidth: 320, maxWidth: 480)
            Group {
                if let skill = listed.first(where: { $0.id == selection }) {
                    SkillDetailView(skill: skill)
                } else {
                    ContentUnavailableView("Select a skill", systemImage: "book.closed")
                }
            }
            .frame(minWidth: 380, maxWidth: .infinity, maxHeight: .infinity)
        }
        .navigationTitle("Skills")
        .navigationSubtitle(subtitle)
        .searchable(text: $query, placement: .toolbar, prompt: "Name or description")
        .toolbar {
            ToolbarItem {
                Button("Refresh", systemImage: "arrow.clockwise") { Task { await model.refresh() } }
                    .disabled(model.isScanning)
                    .help("Rescan skills (⌘R)")
            }
        }
        .onAppear {
            if !reveal() { selection = selection ?? filtered.first?.id }
        }
        .onChange(of: model.revealSkill) { reveal() }
        .task(id: model.lastScan) {
            // Snapshots: `--tab invocation` opens Make Manual… / Make Auto… for the skill `--select <folder name>`.
            guard let options = DebugSnapshot.options, options.tab == "invocation", snapshotInvocation, model.lastScan != nil,
                  let skill = listed.sorted(by: { $0.scope.sortRank < $1.scope.sortRank }).first(where: { $0.folder.lastPathComponent == options.select })
            else { return }
            snapshotInvocation = false
            selection = skill.id
            model.requestSkillInvocation(skill, manual: !skill.disablesModelInvocation)
        }
        .onChange(of: model.skills) {
            if selection.flatMap({ id in listed.first { $0.id == id } }) == nil { selection = filtered.first?.id }
        }
    }

    private var list: some View {
        List(selection: $selection) {
            ForEach(groups, id: \.scope) { group in
                Section {
                    ForEach(group.skills) { skill in
                        SkillRow(skill: skill)
                            .tag(skill.id)
                            .contextMenu { menu(for: skill) }
                    }
                } header: {
                    Text(group.scope.title)
                        .help(projectPath(group.scope) ?? "")
                }
            }
        }
        .overlay {
            if !query.isEmpty && filtered.isEmpty {
                ContentUnavailableView.search(text: query)
            } else if listed.isEmpty && !model.isScanning {
                ContentUnavailableView("No skills found", systemImage: "book.closed")
            }
        }
    }

    @ViewBuilder
    private func menu(for skill: Skill) -> some View {
        if ExternalEditor.appURL != nil {
            Button("Open in \(ExternalEditor.name)") { ExternalEditor.open(skill.folder) }
        }
        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([skill.file]) }
        Divider()
        SkillInvocationMenu(skill: skill)
        Divider()
        AskAKitMenuItem(title: "Skill \(skill.name)", facts: askFacts(skill))
    }

    /// What the row shows, for Ask AKit About This.
    private func askFacts(_ skill: Skill) -> [String] {
        [
            "Where: \(skill.scope.title)",
            "Seen by: \(skill.visibleTo.map(\.displayName).joined(separator: ", "))",
            skill.warnings.isEmpty ? "" : "Warnings: \(skill.warnings.joined(separator: "; "))",
            skill.isReadOnly ? "Read-only" : "",
            "Description: \(skill.description.prefix(300))",
        ]
    }

    /// Selects the skill another screen asked to show. Returns whether there was one.
    @discardableResult
    private func reveal() -> Bool {
        guard let id = model.revealSkill else { return false }
        model.revealSkill = nil
        query = ""
        selection = id
        return true
    }

    private var subtitle: String {
        let base = "\(listed.count) skills"
        return filtered.count == listed.count ? base : "\(filtered.count) found · " + base
    }

    /// The skills the screen lists: those whose real folder is in a `.agents/skills` folder.
    private var listed: [Skill] {
        model.skills.filter(\.isInAgentsFolder)
    }

    private var filtered: [Skill] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return listed }
        return listed.filter {
            $0.name.localizedCaseInsensitiveContains(q) || $0.description.localizedCaseInsensitiveContains(q)
        }
    }

    private var groups: [(scope: SkillScope, skills: [Skill])] {
        Dictionary(grouping: filtered, by: \.scope)
            .map { (scope: $0.key, skills: $0.value.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }) }
            .sorted { ($0.scope.sortRank, $0.scope.title) < ($1.scope.sortRank, $1.scope.title) }
    }

    private func projectPath(_ scope: SkillScope) -> String? {
        if case .project(let url) = scope { return url.tildePath }
        return nil
    }
}

private struct SkillRow: View {
    let skill: Skill

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                // One line: the marks and badges must not squeeze the name into letters.
                Text(skill.name).fontWeight(.medium).lineLimit(1).truncationMode(.middle).layoutPriority(1)
                if !skill.warnings.isEmpty {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .font(.caption)
                }
                Spacer()
                ForEach(skill.visibleTo, id: \.self) { HarnessBadge(harness: $0).fixedSize() }
            }
            if !skill.description.isEmpty {
                Text(skill.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 2)
    }
}

private struct SkillDetailView: View {
    @Environment(AppModel.self) private var model
    let skill: Skill
    @State private var files: [String] = []
    @State private var text: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                info
                if !skill.warnings.isEmpty { warnings }
                if files.count > 1 { fileList }
                content
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // Reload on selection change and after every rescan (⌘R).
        .task(id: "\(skill.id)|\(model.lastScan?.timeIntervalSince1970 ?? 0)") {
            let skill = skill
            let loaded = await Task.detached { (SkillFiles.list(skill), SkillFiles.text(of: skill)) }.value
            // The detached load is not cancelled with the view task: drop results for an old selection.
            guard !Task.isCancelled else { return }
            files = loaded.0
            text = loaded.1
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(skill.name).font(.title2.bold()).textSelection(.enabled)
                if skill.isReadOnly {
                    Label("Read-only", systemImage: "lock.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .askAKit("Read-only badge of skill \(skill.name)", facts: ["Where: \(skill.scope.title)", "Location: \(skill.file.tildePath)"])
                }
                Spacer()
                if ExternalEditor.appURL != nil {
                    Button("Open in \(ExternalEditor.name)", systemImage: "square.and.pencil") {
                        ExternalEditor.open(skill.folder)
                    }
                }
                Button("Show in Finder", systemImage: "folder") {
                    NSWorkspace.shared.activateFileViewerSelecting([skill.file])
                }
                .labelStyle(.iconOnly)
                .help("Show in Finder")
            }
            if !skill.description.isEmpty {
                Text(skill.description).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }
    }

    private var info: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 12, verticalSpacing: 6) {
            GridRow {
                label("Location")
                Text(skill.file.tildePath).monospaced()
            }
            if skill.realFile.path != skill.file.path {
                GridRow {
                    label("Real path")
                    Text(skill.realFile.tildePath).monospaced()
                }
            }
            GridRow {
                label("Visible to")
                HStack(spacing: 4) {
                    if skill.visibleTo.isEmpty {
                        Text("No harness").foregroundStyle(.secondary)
                    }
                    ForEach(skill.visibleTo, id: \.self) { harness in
                        HarnessBadge(harness: harness)
                            .askAKit("\(harness.displayName) badge of skill \(skill.name)", facts: detailFacts)
                    }
                }
            }
            SkillInvocationControl(skill: skill)
            if let origin = skill.origin {
                GridRow {
                    label("Source")
                    Text(origin)
                }
            }
        }
        .font(.callout)
        .textSelection(.enabled)
    }

    /// A field's name: not selectable, so a right-click on it gets Ask AKit About This.
    private func label(_ text: String) -> some View {
        Text(text).foregroundStyle(.secondary).gridColumnAlignment(.trailing)
            .textSelection(.disabled)
            .askAKit("Skill \(skill.name): \(text)", facts: detailFacts)
    }

    /// A source as Ask AKit may send it: a URL as host and path only (no user, password,
    /// query or fragment, where a token could be), `git@host:path` without its user.
    static func safeSource(_ origin: String) -> String {
        if origin.contains("://") {
            guard let url = URLComponents(string: origin), let host = url.host else { return "a URL" }
            return host + url.path
        }
        if let at = origin.firstIndex(of: "@"), origin[origin.index(after: at)...].contains(":") {
            return String(origin[origin.index(after: at)...])
        }
        return origin
    }

    /// The fields the pane shows, for Ask AKit About This.
    private var detailFacts: [String] {
        [
            "Location: \(skill.file.tildePath)", skill.realFile.path != skill.file.path ? "Real path: \(skill.realFile.tildePath)" : "",
            "Visible to: \(skill.visibleTo.isEmpty ? "No harness" : skill.visibleTo.map(\.displayName).joined(separator: ", "))",
            skill.origin.map { "Source: \(Self.safeSource($0))" } ?? "", skill.isReadOnly ? "Read-only" : "",
            skill.warnings.isEmpty ? "" : "Warnings: \(skill.warnings.joined(separator: "; "))",
        ]
    }

    private var warnings: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(skill.warnings, id: \.self) { warning in
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.callout)
                    .askAKit("Warning on skill \(skill.name)", facts: [warning, "Location: \(skill.file.tildePath)"])
            }
        }
    }

    private var fileList: some View {
        GroupBox("Files (\(files.count))") {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(files, id: \.self) { file in
                    Text(file).font(.system(.callout, design: .monospaced))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(4)
            .textSelection(.enabled)
        }
    }

    private var content: some View {
        GroupBox(skill.file.lastPathComponent) {
            Text(text ?? "")
                .font(.system(.callout, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(4)
                .textSelection(.enabled)
        }
    }
}
