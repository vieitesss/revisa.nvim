# Outdated comments show as a count and in the edit picker

An outdated comment has no current lines: its anchor text is gone, so any
line is a guess. The plugin draws no sign, extmark or virtual line for it
in the buffer. While a file has outdated comments, a right-aligned virtual
text on line 1 reads `revisa: 2 outdated` in `RevisaOutdated` (link
`DiagnosticWarn`), so they stay findable. `:Revisa edit` lists every
outdated comment, labelled by its condition and first body line. The CLI
keeps its `was:` output for agents. When the anchor text comes back, the
next refresh returns the comment to its line.

Unknown remains a CLI condition for agents passing `--branch`: the branch
no longer exists, so the CLI cannot tell whether its comments are outdated.
The plugin lists only the worktree's checked-out branch, which git cannot
delete while it is checked out. The plugin therefore cannot receive
unknown comments and does not render them.

## Considered Options

- **A sign on the stored line.** Rejected: the line is a guess.
- **A floating window.** Rejected: it is not part of the buffer.
