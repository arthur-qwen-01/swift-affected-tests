# TODOs

Open items, issues and features for swift-affected-tests. The Maintainer decides what is picked up.

Closed items are in [TODOs-Archive.md](TODOs-Archive.md). A number that is mentioned here but is missing from the table belongs to a closed item. Look it up in the archive to find out why something was decided.

**Before picking anything up, read [WORKFLOW.md](WORKFLOW.md).** In short:

1. Before starting, mark **Picked up** (`[x]`) and create the branch `feature/todo-<5-digit number>-<short-kebab-name>`.
2. **If the scope or the intent is unclear, ask before starting.** Do not guess.
3. Record what you measure and decide **in the row**. The row is the record; the commit message is not.
4. Mark **Handled** (`[x]`) only when the work is done and about to be merged, or when the Maintainer has decided against the item. Then move the row into the archive, in number order and **on the branch**, so that the merge carries the closure. Afterwards run `python3 Docs/check-rows.py` and act on its exit status, because moving a row by hand is the step where mistakes happen.
5. A new item takes the next number above the highest in **either** file, and also above the highest on main and on every other open branch. Never renumber and never delete a row.
6. Things noticed in passing go to [INBOX.md](INBOX.md), not here.

| # | Picked up | Handled | Description |
|---|-----------|---------|-------------|
| 1 | [ ] | [ ] | **Adopt the workflow in this repository: WORKFLOW.md, Docs/, the three row files and AGENTS.md; asked for by the Maintainer on 2026-12-20.** The Maintainer uploaded WORKFLOW.md and Docs/ as a zip and asked for them to be committed, for the temporary list `TODOs-Temp.md` (added in PR #1) to be moved into TODOs.md, and for a pull request. **Source.** The canonical files live in the Workflow repository on the Maintainer's machine, which a cloud session cannot reach. The Maintainer decided on 2026-12-20 that for this repository the upload is the source: the travelling files are compared with the upload by `cmp`, the upload itself is not committed, a newer WORKFLOW.md arrives only from the Maintainer, the entries in `Docs/WORKFLOW-CHANGES.md` are not acted on, AGENTS.md overrides WORKFLOW.md where this repository differs, and a problem found with WORKFLOW.md is reported to the Maintainer rather than fixed here. **Done looks like:** the six travelling files byte-identical to the upload, with `Docs/check-rows.py` at 755; TODOs.md, TODOs-Archive.md and INBOX.md installed from the templates; AGENTS.md recording what WORKFLOW.md asks a repository to record (*What a repository records in its own instructions*); one row for each item of `TODOs-Temp.md`, which is then deleted; `python3 Docs/check-rows.py` exiting 0. The item "WORKFLOW rules" of `TODOs-Temp.md` is this row. |
