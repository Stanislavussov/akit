import Foundation

/// The Claude Code plugin that records session starts for `akit stats` and, after a compaction,
/// saves the summary and tells the agent where the full session log is (`CompactLink`). Its
/// `/akit:decide` command (K46) asks the agent to save the session's decisions in the knowledge
/// base. It lives in the brain (`plugins/`, a local marketplace), so a new brain gets it and
/// `CaptureInstaller` installs it.
public enum CapturePlugin {
    /// Version of the plugin files this akit writes; `insights status` compares it with the
    /// brain's and the installed one.
    public static let version = "1.2.0"
    public static let marketplace = "akit-brain"
    /// First line of every file AKit owns here; a file without it is someone else's.
    public static let marker = "akit-record: written by AKit"

    /// What the decisions button sends the agent: `/akit:decide` in Claude Code, `/decide` and ⌥K
    /// in Pi (K46). One text, so both harnesses save the same way.
    public static let decidePrompt = """
        Save the decisions of this session in the AKit knowledge base. The user asked for it with \
        the decisions button: save them at once, without asking first.

        1. Find the folder of the feature this session works on. Take the work item ID from the \
        branch name (`git branch --show-current`, like COL-321325-…) or from this session and run \
        `akit kb decisions --ado ID --json`: it gives the folder and the decisions saved there. When \
        this session already worked with the feature's folder, `akit kb decisions FOLDER --json` \
        reads that one. When no folder is found, ask the user which one (`akit kb areas` and \
        `akit kb notes AREA` help you suggest one) and stop.
        2. Pick the decisions made in this session: the user's decisions and choices, and your own \
        (what you would list under "Agent decisions"). Leave out steps done, facts found, questions \
        still open, and what the folder already holds unchanged.
        3. Write each as a `## Topic` block: a short topic as the heading, then the decision and why \
        in one to three sentences, and who decided ("Decided by: user" or "Decided by: agent"). A \
        decision that changes a saved one keeps its heading exactly, so it replaces it; a saved one \
        that no longer holds goes with `--drop "TOPIC"`. Write in the language of the folder's \
        other notes. Never write secrets, tokens or personal data.
        4. Save: `akit kb decide FOLDER --stdin --json` with the blocks on stdin (a heredoc). Then \
        tell the user in a few lines what was saved and the note's path. When nothing new was \
        decided, say so and save nothing.
        """

    /// The plugin, by path inside the brain; `true` = executable.
    public static let files: [(path: String, text: String, executable: Bool)] = [
        ("plugins/.claude-plugin/marketplace.json", """
            {
              "name": "\(marketplace)",
              "owner": { "name": "AKit" },
              "description": "AKit's own Claude Code plugins, from the brain repo.",
              "plugins": [
                {
                  "name": "akit",
                  "source": "./akit",
                  "description": "Records session starts for akit stats in a local spool on this Mac; after a compaction, saves the summary and points the agent to the full session log; /akit:decide saves the session's decisions in the knowledge base.",
                  "version": "\(version)"
                }
              ]
            }

            """, false),
        ("plugins/akit/.claude-plugin/plugin.json", """
            {
              "name": "akit",
              "version": "\(version)",
              "description": "Records session starts for akit stats in a local spool on this Mac; after a compaction, saves the summary and points the agent to the full session log; /akit:decide saves the session's decisions in the knowledge base.",
              "author": { "name": "AKit" }
            }

            """, false),
        ("plugins/akit/hooks/hooks.json", """
            {
              "description": "akit: one spool line per session start (akit record-session), no output; after a compaction, the summary saved (akit compact-save) and a note to the agent naming the session log (akit compact-note)",
              "hooks": {
                "SessionStart": [
                  {
                    "hooks": [
                      { "type": "command", "command": "\\"${CLAUDE_PLUGIN_ROOT}/hooks/record-session.sh\\"", "timeout": 10 }
                    ]
                  },
                  {
                    "matcher": "compact",
                    "hooks": [
                      { "type": "command", "command": "\\"${CLAUDE_PLUGIN_ROOT}/hooks/compact-note.sh\\"", "timeout": 10 }
                    ]
                  }
                ],
                "PreCompact": [
                  {
                    "hooks": [
                      { "type": "command", "command": "\\"${CLAUDE_PLUGIN_ROOT}/hooks/compact-instructions.sh\\"", "timeout": 10 }
                    ]
                  }
                ],
                "PostCompact": [
                  {
                    "hooks": [
                      { "type": "command", "command": "\\"${CLAUDE_PLUGIN_ROOT}/hooks/compact-save.sh\\"", "timeout": 30 }
                    ]
                  }
                ]
              }
            }

            """, false),
        ("plugins/akit/hooks/record-session.sh", """
            #!/bin/sh
            # \(marker) (akit insights install). Claude Code SessionStart hook: hands the
            # hook input to `akit record-session`, which appends one line to ~/.akit/index/spool.
            # Prints nothing (hook output would reach the agent) and never fails the session.
            if command -v akit >/dev/null 2>&1; then
              AKIT=akit
            elif [ -x "$HOME/.local/bin/akit" ]; then
              AKIT="$HOME/.local/bin/akit"
            else
              exit 0
            fi
            "$AKIT" record-session --harness claude >/dev/null 2>&1
            exit 0

            """, true),
        ("plugins/akit/hooks/compact-instructions.sh", """
            #!/bin/sh
            # \(marker) (akit insights install). Claude Code PreCompact hook: what it prints is
            # added to the instructions the compaction summary is written with.
            echo "Also list the checks and tests that were run, each with its command and outcome."
            exit 0

            """, true),
        ("plugins/akit/hooks/compact-save.sh", """
            #!/bin/sh
            # \(marker) (akit insights install). Claude Code PostCompact hook: `akit compact-save`
            # keeps the summary in COMPACT.md with the session's artifacts, with where the session log
            # is. Its note is dropped: the SessionStart hook gives the agent the same note. When it
            # can't save, its reason goes to Claude Code (exit 1), which shows it to the person.
            if command -v akit >/dev/null 2>&1; then
              AKIT=akit
            elif [ -x "$HOME/.local/bin/akit" ]; then
              AKIT="$HOME/.local/bin/akit"
            else
              exit 0
            fi
            "$AKIT" compact-save --harness claude >/dev/null || exit 1
            exit 0

            """, true),
        ("plugins/akit/hooks/compact-note.sh", """
            #!/bin/sh
            # \(marker) (akit insights install). Claude Code SessionStart hook for source `compact`:
            # prints `akit compact-note`, which names the session log, its summarized part and the
            # saved summary; SessionStart output reaches the agent. Prints nothing and exits 0 when
            # akit is missing or fails: the session goes on.
            if command -v akit >/dev/null 2>&1; then
              AKIT=akit
            elif [ -x "$HOME/.local/bin/akit" ]; then
              AKIT="$HOME/.local/bin/akit"
            else
              exit 0
            fi
            "$AKIT" compact-note --harness claude 2>/dev/null
            exit 0

            """, true),
        ("plugins/akit/commands/decide.md", """
            ---
            description: Save this session's decisions in the AKit knowledge base, in the folder of the feature's notes
            disable-model-invocation: true
            ---
            <!-- \(marker) (akit insights install): the decisions button, the same text as /decide in Pi. -->

            \(decidePrompt)

            """, false),
    ]
}
