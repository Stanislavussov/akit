@testable import AKitReview
import Foundation
import Testing

/// The npm packages a change imports or upgrades go into the context pack at the lockfile's
/// versions, from bun's cache or the checkout's node_modules.
struct PackagesTests {
    @Test func importsComeFromChangedLinesOnly() {
        let patch = """
        @@ -1,3 +1,3 @@
        -import { A } from "@corp/client/models/A";
        +import { A, B } from "@corp/client";
        +const x = require("lodash/get");
        +const y = await import("zod");
         import { C } from "react";
        +import "./local.css";
        +import fs from "node:fs";
        """
        #expect(ReviewPackages.imported(in: patch) == ["@corp/client", "lodash", "zod"])
    }

    @Test func lockfilesGiveHoistedVersions() {
        let bun = """
        {
          "packages": {
            "@corp/client": ["@corp/client@2.0.3", "", { "dependencies": { "@corp/common": "2.0.2" } }, "sha512-x"],
            "common-legacy": ["@corp/common@1.0.21", "", {}, "sha512-y"],
            "@corp/client/@corp/common": ["@corp/common@2.0.1", "", {}, "sha512-z"],
            "app": ["app@workspace:app"],
          }
        }
        """
        let locked = ReviewPackages.locked(bun, file: "bun.lock")
        #expect(locked["@corp/client"] == .init(package: "@corp/client", version: "2.0.3"))
        #expect(locked["common-legacy"] == .init(package: "@corp/common", version: "1.0.21"))
        #expect(locked["app"] == nil && locked.count == 2, "\(locked)")
        let npm = #"{"packages":{"":{"name":"app"},"node_modules/zod":{"version":"3.23.8"},"node_modules/a/node_modules/zod":{"version":"3.0.0"},"node_modules/lib":{"link":true,"version":"1.0.0"}}}"#
        #expect(ReviewPackages.locked(npm, file: "package-lock.json") == ["zod": .init(package: "zod", version: "3.23.8")])
    }

    @Test func upgradedPackagesComeFirst() {
        let base: [String: ReviewPackages.Locked] = ["a": .init(package: "a", version: "1.0.0"), "b": .init(package: "b", version: "1.0.0"),
                                                     "c": .init(package: "c", version: "1.0.0")]
        var head = base
        head["c"] = .init(package: "c", version: "2.0.0")
        let plan = ReviewPackages.plan(imported: ["b", "unknown"], base: base, head: head)
        #expect(plan.map(\.name) == ["c", "b"])
        #expect(plan.first?.upgraded == true && plan.last?.upgraded == false)
    }

    @Test func copiesFromBunsCacheAndListsWhatIsMissing() async throws {
        let home = TempHome()
        home.write("cache/@corp/client@2.0.3@@registry@@@1/package.json", #"{"name":"@corp/client","version":"2.0.3","exports":{".":"./dist/index.js"}}"#)
        home.write("cache/@corp/client@2.0.3@@registry@@@1/dist/index.d.ts", "export * from './apis';\n")
        home.write("cache/@corp/client@2.0.3@@registry@@@1/dist/index.js.map", "{}")
        home.write("cache/@corp/client@2.0.3@@registry@@@1/node_modules/x/index.js", "nested")
        home.write("cache/@corp/client@2.0.3@@registry@@@1/.npmrc", "//registry/:_authToken=secret")
        home.write("repo/bun.lock", #"""
        {
          "packages": {
            "@corp/client": ["@corp/client@2.0.3", "", {}, "sha512-x"],
            "zod": ["zod@3.23.8", "", {}, "sha512-y"],
          }
        }
        """#)
        let context = home.url.appending(path: "context")
        var env = home.env
        env.variables["BUN_INSTALL_CACHE_DIR"] = home.url.appending(path: "cache").path
        let patch = "+import { A } from \"@corp/client\";\n+import { z } from \"zod\";\n"
        let result = await ReviewPackages.gather(worktree: home.url.appending(path: "repo"), base: "", patch: patch, context: context,
                                                 checkout: nil, scrub: .init(), env: env)
        let folder = context.appending(path: "packages/@corp/client@2.0.3")
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: "package.json").path))
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: "dist/index.d.ts").path))
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "dist/index.js.map").path))
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "node_modules").path))
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: ".npmrc").path))
        #expect(result.missing == ["zod@3.23.8"])
        let text = try #require(result.text)
        #expect(text.contains("| `@corp/client` | 2.0.3 | 2.0.3: `context/packages/@corp/client@2.0.3/` |"), "\(text)")
        #expect(text.contains("| `zod` | 3.23.8 | 3.23.8 (not on this Mac) |"), "\(text)")
    }
}
