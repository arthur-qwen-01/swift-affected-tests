# TODOs

<!--
TEMPLATE. Copy to the repository root as TODOs.md and delete this comment and
the example row, and replace <PROJECT> below with the repository's name. These
rules summarise the process in WORKFLOW.md, so copy that file as well.
Links in this file are relative to the repository root, which is where it belongs once copied.
-->

Open items, issues and features for <PROJECT>. The Maintainer decides what is picked up.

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
| 1 | [ ] | [ ] | **One sentence in bold that says what this is, who asked for it and when.** Then the detail: what is wrong or wanted, what has already been measured (with the numbers), which files it touches (`path/to/file:42`), what has to be decided with the Maintainer before starting, and what "done" looks like. Write it for someone who arrives in a year with no context. |
