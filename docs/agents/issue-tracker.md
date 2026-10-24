# Issue tracker: Linear

Issues and specs for this repo live in Linear, in the **Stock Market** team (key `STO`, so identifiers look like `STO-42`). Use the Linear MCP tools (`mcp__linear__*`) for all operations; there is no CLI.

## Conventions

- **Create an issue**: `save_issue` with `team: "Stock Market"`, `title`, and a Markdown `description` (real newlines, no escape sequences). Omit `id` when creating.
- **Read an issue**: `get_issue` with the identifier (e.g. `STO-42`); `list_comments` for its comments.
- **List issues**: `list_issues` with `team: "Stock Market"` plus `label`, `state`, or `project` filters.
- **Group a feature**: one Linear **project** per feature or plan (`save_project` with `addTeams: ["Stock Market"]`); put each ticket in it via `save_issue`'s `project`.
- **Make an issue a sub-issue of a parent**: `save_issue` with `parentId: "STO-<parent>"`.
- **Blocking**: Linear's native relations. Pass `blockedBy: ["STO-<n>"]` on `save_issue` (append-only; `removeBlockedBy` to drop an edge). A ticket is unblocked when every blocker is in a completed state.
- **Comment on an issue**: `save_comment` with the issue identifier and a Markdown body.
- **Apply / remove labels**: `save_issue` with `addLabels` / `removeLabels` (never `labels`, which replaces the whole set).
- **Close**: `save_issue` with `state: "Done"` (or `"Canceled"`), after leaving a closing comment.

Type labels already in use: `Feature`, `Improvement`, `Bug`. Triage labels are listed in `docs/agents/triage-labels.md`.

## Pull requests as a triage surface

**PRs as a request surface: no.** _(Set to `yes` if this repo treats external GitHub PRs as feature requests; `/triage` reads this flag.)_

PRs stay on GitHub (`hanscanonico/stock_market`). Link one to its ticket by putting the `STO-<n>` identifier in the branch name or PR title, or with `save_issue`'s `links`.

## When a skill says "publish to the issue tracker"

Create a Linear issue in the Stock Market team.

## When a skill says "fetch the relevant ticket"

Read it as in **Read an issue** above.

## Wayfinding operations

Used by `/wayfinder`. The **map** is a single issue whose **child** issues are the tickets.

- **Map**: one issue labelled `wayfinder:map`, holding the Notes / Decisions-so-far / Fog body.
- **Child ticket**: an issue with `parentId` set to the map. Labels: `wayfinder:<type>` (`research`/`prototype`/`grilling`/`task`). Once claimed, the ticket is assigned to the driving dev.
- **Blocking**: native `blockedBy` relations, as above.
- **Frontier query**: list the map's open children, drop any with an open blocker or an assignee; first in map order wins.
- **Claim**: `save_issue` with `assignee: "me"`, the session's first write.
- **Resolve**: `save_comment` with the answer, then `save_issue` with `state: "Done"`, then append a context pointer (gist + link) to the map's Decisions-so-far.
