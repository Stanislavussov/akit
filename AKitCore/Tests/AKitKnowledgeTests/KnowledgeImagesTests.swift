import Foundation
import Testing
import AKitBrain
import AKitFoundation
@testable import AKitKnowledge

/// Images of a note (K47) in a temporary fake home: a proposal brings them into
/// `inbox/<id>.assets/`, Accept copies them into the note's `assets/` in the note's commit, Reject
/// takes them to the Trash, and the read view finds only images inside `areas/`.
final class KnowledgeImagesTests {
    deinit { try? FileManager.default.removeItem(at: home) }

    let home: URL
    let fm = FileManager.default
    /// 2026-10-25 12:00 UTC.
    let now = Date(timeIntervalSince1970: 1_792_929_600)
    let first = KnowledgeInbox.Image(name: "flow-1.png", data: Data("first picture".utf8))
    let second = KnowledgeInbox.Image(name: "flow-2.jpg", data: Data("second picture".utf8))

    init() throws {
        home = try FakeHome.make("akit-kb-images")
    }

    var env: HarnessEnvironment { FakeHome.env(home) }

    func git(_ args: String..., in folder: URL) async throws -> String {
        try await FakeHome.git(args, in: folder, env: env)
    }

    func fakeTrash(_ url: URL) throws -> URL? {
        let trash = home.appending(path: "Trash-\(UUID().uuidString)")
        try fm.createDirectory(at: trash, withIntermediateDirectories: true)
        let place = trash.appending(path: url.lastPathComponent)
        try fm.moveItem(at: url, to: place)
        return place
    }

    /// A base with payments/billing.
    func makeBase() async throws -> KnowledgeBase {
        let base = try await TemplateBase.base(home: home)
        try await base.newNote(area: "payments", name: "billing", kind: "service", env: env)
        return base
    }

    func draft(_ note: String, body: String, images: [KnowledgeInbox.Image]) -> KnowledgeInbox.Draft {
        .init(.note(note, body: body, set: []), reason: "the design document's pictures", author: "claude", images: images)
    }

    func refusal(_ base: KnowledgeBase, _ draft: KnowledgeInbox.Draft) -> String? {
        do { _ = try base.propose(draft, now: now); return nil } catch { return error.message }
    }

    @Test func aProposalsImagesWaitBesideItUntracked() async throws {
        let base = try await makeBase()
        let body = "# Design\n\n![Flow one](assets/flow-1.png)\n\nText.\n\n![Flow two](<assets/flow-2.jpg> \"the second\")\n"
        let (proposal, checks) = try base.propose(draft("payments/design/overview", body: body, images: [second, first]), now: now)
        let images = try #require(checks.first { $0.name == "images" })
        #expect(images.status == .passed && images.message == "2 images for areas/payments/design/assets/, written on Accept.")
        let folder = base.root.appending(path: "inbox/\(proposal.id).assets")
        #expect(try Data(contentsOf: folder.appending(path: "flow-1.png")) == first.data)
        #expect(try Data(contentsOf: folder.appending(path: "flow-2.jpg")) == second.data)
        #expect(try await git("status", "--porcelain", "-uall", in: base.root)
            == "?? inbox/\(proposal.id).assets/flow-1.png\n?? inbox/\(proposal.id).assets/flow-2.jpg\n?? inbox/\(proposal.id).md")
        #expect(base.proposals().map(\.images) == [["flow-1.png", "flow-2.jpg"]])
        #expect(base.proposalIDs() == [proposal.id])
        let plan = try base.planAccept(proposal)
        #expect(plan.images.map(\.path) == ["areas/payments/design/assets/flow-1.png", "areas/payments/design/assets/flow-2.jpg"])
        #expect(plan.images.allSatisfy { $0.new })
    }

    @Test func acceptCommitsTheImagesWithTheNoteAndEmptiesTheInbox() async throws {
        let base = try await makeBase()
        let body = "## Flow\n\n![Flow one](assets/flow-1.png)\n"
        let (proposal, _) = try base.propose(draft("payments/billing", body: body, images: [first]), now: now)
        let accepted = try await base.accept(try base.planAccept(proposal), env: env)

        #expect(accepted.paths == ["areas/payments/billing.md", "areas/payments/assets/flow-1.png"])
        #expect(try Data(contentsOf: base.root.appending(path: "areas/payments/assets/flow-1.png")) == first.data)
        #expect(try await git("show", "--name-only", "--format=%s", "HEAD", in: base.root)
            == "Edit payments/billing (accept proposal \(proposal.id))\n\nareas/payments/assets/flow-1.png\nareas/payments/billing.md")
        #expect(try await git("status", "--porcelain", "-uall", in: base.root).isEmpty)
        #expect(!fm.fileExists(atPath: base.root.appending(path: "inbox/\(proposal.id).assets").path))
        // The images' folder is no group of the area, and the read view finds the image.
        #expect(base.groups(area: "payments").isEmpty)
        #expect(base.image("assets/flow-1.png", note: "payments/billing")?.lastPathComponent == "flow-1.png")
        // The same image again is no clash: it is linked, not written twice.
        let (again, _) = try base.propose(draft("payments/billing", body: "## More\n\n![Again](assets/flow-1.png)\n", images: [first]), now: now)
        #expect(try base.planAccept(again).images.map(\.new) == [false])
        #expect(try await base.accept(try base.planAccept(again), env: env).paths == ["areas/payments/billing.md"])
    }

    @Test func theImagesCheckRefusesWhatTheNoteCantShow() async throws {
        let base = try await makeBase()
        let link = "## Flow\n\n![Flow one](assets/flow-1.png)\n"
        let refused: [(KnowledgeInbox.Draft, String)] = [
            (draft("payments/billing", body: "## Flow\n\n![x](assets/flow 1.png)\n", images: [.init(name: "flow 1.png", data: first.data)]),
             "Rename flow 1.png"),
            (draft("payments/billing", body: "## Flow\n\n![x](assets/notes.txt)\n", images: [.init(name: "notes.txt", data: first.data)]),
             "Rename notes.txt"),
            (draft("payments/billing", body: "## Flow\n\nNo picture here.\n", images: [first]), "No ![caption](assets/NAME) link shows flow-1.png"),
            (draft("payments/billing", body: link, images: []), "assets/flow-1.png is neither brought"),
            (draft("payments/billing", body: link, images: [.init(name: "flow-1.png", data: Data())]), "an image has 1 byte"),
            (draft("payments/billing", body: link, images: [first, .init(name: "flow-1.png", data: second.data)]), "brought more than once"),
            (.init(.arrow("billing -> billing", map: nil), images: [first]), "Only a note proposal brings images"),
        ]
        for (draft, reason) in refused {
            let message = refusal(base, draft)
            #expect(message?.contains(reason) == true, "\(reason): \(message ?? "proposed")")
        }
        // A name the note's assets/ has with other bytes.
        try fm.createDirectory(at: base.root.appending(path: "areas/payments/assets"), withIntermediateDirectories: true)
        try Data("another picture".utf8).write(to: base.root.appending(path: "areas/payments/assets/flow-1.png"))
        #expect(refusal(base, draft("payments/billing", body: link, images: [first]))?.contains("give the image another name") == true)
        // Linking an image the note's assets/ has already needs no --attach.
        #expect(refusal(base, draft("payments/billing", body: link, images: [])) == nil)
        #expect(!fm.fileExists(atPath: base.inboxFolder.appending(path: "2026-10-25-payments-billing.assets").path))
        // A note never goes into an assets/ folder.
        #expect(refusal(base, draft("payments/assets/flow", body: "# flow\n", images: []))?.contains("assets/ folder") == true)
    }

    @Test func acceptRefusesAnImageThatChangedSinceThePlan() async throws {
        let base = try await makeBase()
        let (proposal, _) = try base.propose(draft("payments/billing", body: "## Flow\n\n![Flow](assets/flow-1.png)\n", images: [first]), now: now)
        let plan = try base.planAccept(proposal)
        try Data("changed".utf8).write(to: base.root.appending(path: "inbox/\(proposal.id).assets/flow-1.png"))
        await #expect(throws: KnowledgeBase.Failure.self) { try await base.accept(plan, env: env) }
        #expect(!fm.fileExists(atPath: base.root.appending(path: "areas/payments/assets").path))
        #expect(fm.fileExists(atPath: base.root.appending(path: proposal.path).path))
    }

    @Test func rejectTakesTheImagesToTheTrash() async throws {
        let base = try await makeBase()
        let (proposal, _) = try base.propose(draft("payments/billing", body: "## Flow\n\n![Flow](assets/flow-1.png)\n", images: [first]), now: now)
        _ = try await base.reject(proposal, env: env, trash: fakeTrash)
        #expect(!fm.fileExists(atPath: base.root.appending(path: "inbox/\(proposal.id).assets").path))
        #expect(try await git("status", "--porcelain", "-uall", in: base.root).isEmpty)
        // The id is free again, the images' folder too.
        #expect(try base.propose(draft("payments/billing", body: "## Flow\n\n![Flow](assets/flow-1.png)\n", images: [first]), now: now).proposal.id
            == proposal.id)
    }

    @Test func theReadViewFindsOnlyImagesInsideAreas() async throws {
        let base = try await makeBase()
        let assets = base.root.appending(path: "areas/payments/assets")
        try fm.createDirectory(at: assets, withIntermediateDirectories: true)
        try first.data.write(to: assets.appending(path: "flow-1.png"))
        try Data("text".utf8).write(to: assets.appending(path: "notes.txt"))
        let outside = home.appending(path: "secret.png")
        try first.data.write(to: outside)
        try fm.createSymbolicLink(at: assets.appending(path: "out.png"), withDestinationURL: outside)
        #expect(base.image("assets/flow-1.png", note: "payments/billing") != nil)
        // A link in a proposal's images that leads out of its folder is no image of it.
        let waiting = base.root.appending(path: "inbox/2026-10-25-payments-billing.assets")
        try fm.createDirectory(at: waiting, withIntermediateDirectories: true)
        try first.data.write(to: waiting.appending(path: "flow-1.png"))
        try fm.createSymbolicLink(at: waiting.appending(path: "key.png"), withDestinationURL: outside)
        #expect(base.images(ofProposal: "2026-10-25-payments-billing").map(\.name) == ["flow-1.png"])
        for link in ["../../secret.png", "/etc/hosts.png", "https://example.com/a.png", "assets/notes.txt", "assets/out.png", "assets/none.png"] {
            #expect(base.image(link, note: "payments/billing") == nil, "\(link)")
        }
    }

    @Test func imageLinksAreReadOutsideCodeOnly() {
        let text = "![One](assets/a.png)\n```\n![Code](assets/b.png)\n```\nText ![Two](<assets/c.png> \"title\") and [a link](x.md).\n"
        #expect(KnowledgeImages.links(in: text) == ["assets/a.png", "assets/c.png"])
        #expect(KnowledgeImages.line("  ![Flow one](assets/a.png)  ")?.caption == "Flow one")
        #expect(KnowledgeImages.line("See ![Flow](assets/a.png)") == nil)
        #expect(KnowledgeImages.assetName("assets/a.png") == "a.png" && KnowledgeImages.assetName("img/a.png") == nil)
        #expect(KnowledgeImages.validName("image10.jpeg") && !KnowledgeImages.validName(".hidden.png") && !KnowledgeImages.validName("a.exe"))
    }
}
