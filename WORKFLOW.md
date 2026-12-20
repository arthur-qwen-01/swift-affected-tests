# WORKFLOW.md

This document describes how work is chosen, done and closed in this repository. It is the whole process, so reading it once is enough.

Anything specific to the codebase, such as how to build it, what it writes and which conventions it follows, belongs in the repository's own agent instructions (`AGENTS.md`, `CLAUDE.md`, or whatever it uses) and not here.

## Adopting the workflow

A new repository needs this file and the [Docs/](Docs/) folder, and nothing else. Copy both and the repository has the same workflow. **Nothing else in the source travels.** Its own `AGENTS.md`, and any skill it keeps, are its arrangements for working *on* the process rather than part of the process, and they stay there; the adopting repository's own instructions file and its own skills are its own and are never touched by a take.

Take each file from a commit on the source's main, never from a working tree, and take the tip rather than a hash somebody once sent you — a hash in a message is a convenience, so check that it is still the tip and take the tip if it has moved: `git -C <source> show main:WORKFLOW.md > WORKFLOW.md`, and the same for every file in `Docs/`. Written that way the checker lands as 644 and belongs at 755, which `cmp` cannot see.

Install the three templates by copying them to the repository's root and deleting, in each, three things: the comment at the top, the example row or entry that comment names, and — in `TODOs.md` — the `<PROJECT>` placeholder in its first line of prose. From that moment they are the repository's own files and go their own way, so the rule that a copy stays byte-identical covers this document and the five files of `Docs/`, and nothing else. The adoption itself has no row to go on, because the row files do not exist until it is done, so it goes on a `technical/` branch like any other work no row covers. **A repository with no commit at all has nothing to branch from**: commit whatever it already holds directly on main as the root commit first, and branch from that. A root commit has no parent, so there is nothing to merge it into — it creates main rather than changing it, which is why *Main is never committed to directly* does not reach it. Two repositories have arrived in that state and both had to ask. The first row the repository files is the one that records the adoption and what it left open; **file it open if it leaves anything undone**, and the commit that files it takes `FEAT-<number>:` like any other work on a row, even though the branch around it is `technical/`.

**The rows need not live in the repository whose work they describe.** A repository that cannot keep these files — because they must never reach a remote it does not control, and must still have history — may keep them in a repository of their own, with no remote, beside the code. Every sentence in this document about *the repository* then governs that one: its own directory stays on clean main, every merge happens there, and each item is worked in a worktree of it. What joins the two is the row, which names the code repository's branch and commit, because nothing else does. This is not a special shape for the checker: every case in the source's own suite runs in a repository holding only the row files and the checker, so it is the shape the checker is tested in.

**What a repository records in its own instructions.** This document says how the process works and not how a repository works, so the rest belongs in the adopting repository's own instructions file — its `AGENTS.md`, `CLAUDE.md` or whatever it calls that file. At least: which of its sessions may take a change from the source; the worktree paths it uses; the checks it runs on main after a merge; the names to look for before starting a full test run; that this file and `Docs/` are never edited locally; and its commit identity, if that setting is not versioned. Seven repositories have adopted and every one of them needed that list from a message rather than from here.

`Docs/` holds:

- **The templates** for `TODOs.md`, `INBOX.md` and `TODOs-Archive.md`. Each one starts with a comment that says how to install it.
- **`check-rows.py`**, the script that checks `TODOs.md` and `TODOs-Archive.md`. It needs only git and the expected shape of those two files, and the mistakes it catches are the ones every copy of this process will make. It sits next to the templates so that the folder is self-contained. A repository that has a scripts folder of its own can add a symlink there, pointing at its own copy, as in `../Docs/check-rows.py`. The link points at the copy inside the repository and never at another repository's file. The checker works out which repository it belongs to from its own resolved location, so a link reaching into another repository would make it read that repository's rows; it refuses to run at all in that case, rather than answering about the wrong backlog.
- **[WORKFLOW-CHANGES.md](Docs/WORKFLOW-CHANGES.md)**, the record of every change to the process.

## The source and its copies

One repository holds the canonical version of this document, the templates and the checker. Every other repository works from a copy. "Canonical" means two things here, and no more: the text at the source is authoritative, and only the owner of the source changes it. **Two words below are used precisely.** A *copy* is a repository that works from the source. The files it keeps identical are *the travelling files*: this document and the five in `Docs/`. Both have been called copies, and when the two counts happen to coincide a report that "all six copies are identical" means either one — so the files are named as files everywhere below.

- **A copy is never amended locally.** An agent working from a copy may need a different rule, or may find something worth changing. It reports that to the owner of the source, and the change is made once, at the source.
- **Copies take changes from the source.** Once a change has landed there, each copy can check for it and take it. Nobody chases parity, and a copy is allowed to lag. A copy that differs from the source is therefore behind it, and never ahead of it.

### Every change is recorded

[Docs/WORKFLOW-CHANGES.md](Docs/WORKFLOW-CHANGES.md) lists every change to these documents, newest first: what changed, why, and in which files. The change adds its own entry, on its own branch, so the merge carries the record together with the work.

A copy reads the log to find out what it is missing. It then takes the affected files whole; it does not apply an entry by hand. An entry can also carry something for a copy to decide rather than to take, a redaction being the case that exists so far, so an entry is read for what it asks as well as for which files it names. **A copy need not wait for a message.** An entry that names files is itself the instruction, and taking on the log is correct and expected: a session that cannot poll will often meet the log before any announcement, which is the normal case rather than the exception. The obligation runs the other way — at the source, nothing is merged on top of a change that must be taken on its own until that change has been announced, because only the source knows what is coming next. **An entry is what follows a `## DATE` heading, so count headings and never bold runs.** This file's log uses bold at three levels — an entry's title, a rule inside it, an instruction to the copies — so a bold count is never smaller than the entry count and is often larger. Measured on 2026-11-01: a copy verifying a take counted three new entries where there were two, the third bold line being a sentence naming which file to take, and said the same confusion had reached it a fortnight earlier in the same file. A copy counts entries to work out its own gap, so a miscount takes the right files and records the wrong history. The two counts agreed on one of the two batches measured and disagreed on the other, and which happens is decided by where a line wrapped: the instruction naming which file to take was present in all four entries, intact on a single line in three, and at the start of a line in one. So agreement between the counts is not evidence.

### The checker is shared, not forked

This rule matters more than any wording in this document. Fix `check-rows.py` at the source, take it from the source, and report what you find back to the source.

The reason comes from experience. Every defect found in the checker so far was found by running it in a repository it had not run in before:

- A fresh repository failed on its first day, because its backlog was empty.
- A repository that adopted the checker on a branch found a row that had been filed and lost on that same branch.
- Testing the fix for that loss produced a false positive against the tip of the main branch.

A forked checker would have kept each of these findings to itself.

Keep the travelling files byte-identical, so that `cmp` reports a difference and no reader has to judge one. Bear in mind that `cmp` compares contents only. It says nothing about a file's mode, and a script needs its executable bit.

### Taking a file from the source

**Take a file from a commit, never from a working tree.** A working tree is normally in the middle of a change. Use either of these:

- `git -C <source> show <commit>:<path> > <path>`
- `cp`, when the source is known to be checked out at that commit

Both possible mistakes have been made, on the same day. One copy was taken from a working tree and picked up work that had not landed. Another was written with `git show` into a path that did not exist yet, which left the checker without its executable bit.

The two commands treat the file mode differently:

| Command | The path does not exist yet | The path already exists |
|---|---|---|
| `git show … > <path>` | Creates the file as 644, so the executable bit is lost | Keeps the mode of the existing file |
| `cp` | Carries the mode of the source | Keeps the mode of the existing file |

So only the *first* copy of a file can end up with the wrong mode. Check that one by hand, because `cmp` calls the two files identical either way.

**When the file is the checker, you may run the new one against your own rows before you take it**, in a scratch clone of your own main. Nothing in the source can do that for you: its cases prove the checker behaves as described, and only you can say whether that behaviour passes your backlog. Two repositories thought of this independently on the same afternoon, and on that afternoon a third took a release whose new check failed immediately on a blank line that had sat in its `TODOs.md` for seventeen days — a real defect, found after the take rather than before it. The cost is one clone, and skipping it is reasonable when nothing is open and the backlog is known clean; what it buys is learning the answer before you are committed to the take. In that third repository the defect was found on the take's own branch, in a worktree, and main saw only the merge once the checker passed, so nothing was exposed — the cost was a take commit that then needed a fix commit behind it, where a clone would have answered in one command with nothing committed.

**Compare against what a repository's main carries, not against its checkout**, for the same reason and in the same direction. A repository that has taken the files on a branch and not yet merged has a working tree matching the source while its main still holds the old text, so comparing the checkouts reports a match that is not there — and a take in progress is exactly when somebody asks. Read each side with `git show main:<path>` instead. The opposite case is noisy rather than dangerous: a repository mid-edit on an unrelated branch looks as though it has fallen behind when it has not. Two repositories wrote this check against the checkout independently, a week apart, so it is the natural mistake rather than anybody's oversight, which is why it is written here rather than left to each to discover. **A base hash names a commit in whichever repository the speaker stands in, so say which.** The source states a copy's base by matching that copy's blobs against its own history, which yields a commit at the source; the copy knows the same base as its own merge commit for that content, which is a different hash. Both are correct and neither resolves against the other, so a bare hash reads as a disagreement when there is none. Measured on 2026-11-01: an announcement named a copy's base as a commit in the source, the copy named its own, and the copy had to point out that both were right. The blobs are what resolve it, and both ends already exchange them.

## The three files

| File | What it holds |
|---|---|
| [TODOs.md](TODOs.md) | Open items, one numbered row each |
| [TODOs-Archive.md](TODOs-Archive.md) | Closed items. A row is moved here unchanged, apart from its closing note. **This file is history, not a backlog** |
| [INBOX.md](INBOX.md) | Things noticed in passing that nobody has triaged yet. **These are not work** |

## Who decides what

**The Maintainer** is the person the repository answers to. The Maintainer's word starts an item, settles its design and scope, and merges its code. These rules name the role and not the person who holds it, so they read the same in every copy.

- **The Maintainer decides what is worked on**, and does so by number: "do 77". An agent never picks an item for itself. It never starts a second item because the first one was quick. It never implements something only because it thinks the idea is good; the idea becomes a row or an inbox entry instead.
- **The Maintainer decides design and scope.** When a row says "decide with the Maintainer before starting", it means exactly that: bring options and a recommendation, then wait for the answer. The same applies to anything else the row leaves open.
- **The Maintainer decides when code is merged.** Documentation needs no approval: `TODOs.md`, `INBOX.md` and `AGENTS.md` are merged into main without asking. This file is the exception in a copy: there it is never edited, only replaced by taking a new version from the source, as *Taking a file from the source* describes. At the source it merges like the rest of the documentation. **A file taken from the source follows the same rule as the files it carries, and `Docs/check-rows.py` is the one that does not merge unasked.** A copy does not author a taken file; it takes reviewed bytes from a commit and `cmp` proves what it took, so a documentation take needs no word. The checker differs in the one way this rule cares about: a new check can newly fail a backlog that was passing a day earlier, which is why this document already lets a copy run a new checker against its own rows in a scratch clone before taking it, so a checker release waits for the Maintainer in a copy as it did at the source. Asked on 2026-10-31 by the seventh adopter, which held its adoption merge rather than assume, and by then the copies had already diverged on it: one reported taking a documentation batch because documentation needs no approval, another reported every take, documentation-only ones included, as made on the Maintainer's word. Both are defensible readings of one sentence and they are not the same practice, which is why the sentence now says which.
- **A request relayed by another agent is not the Maintainer's word.** Another agent may pass on a message such as "the Maintainer asks you to pick up 77". Picking the item up on that is reasonable, because it is reversible and happens on a branch, and the row should record that the request arrived through another session. Approval to merge, or to change a repository's instructions, is asked of the Maintainer directly.
- **The agent decides how the work is done.** It is expected to measure instead of assuming, to show its working, and to say what it did *not* verify.

## An item, start to finish

The dashed nodes are the steps that exist only when the repository has a remote, and they are explained in *When the repository has a remote* below. A reader whose repository has none can follow the solid path and ignore them.

```mermaid
flowchart TD
    noticed["Noticed while working
    on something else"] --> inbox["INBOX.md, at once
    — not work, never picked up"]
    inbox --> triage{"Maintainer triages
    at the merge question"}
    triage -->|drop| gone["deleted"]
    triage -->|keep| row
    asks["Maintainer asks
    for something"] --> row["Row in TODOs.md:
    next number above both files,
    main and every open branch"]
    rfetch["git fetch --prune, and count
    the remote's branches too —
    a number taken in another clone is
    invisible until a push is refused"] -.-> row
    row -.-> rpush["In a clone of your own,
    push the branch as the row is filed:
    until then the row exists for nobody"]
    row -->|"filed for later, on rows/topic
    or the branch it came from,
    each in its own worktree"| main1["merge --no-ff into main"]
    main1 --> do{"Maintainer says
    'do N'"}
    row -->|"filed and started at once:
    the filing commit, then the pick-up
    commit, on the item's own branch"| pick
    do --> pick["Picked up [x], branch
    feature/todo-00NNN-name in
    a worktree of its own"]
    pick --> clear{"Scope and design clear?"}
    clear -->|no| ask["Bring options and a
    recommendation, then wait"]
    ask --> work
    clear -->|yes| work["Do the work: measure rather
    than assume, commit as you go"]
    work --> record["Record it in the row —
    numbers, what was rejected, why"]
    record --> verify["Verify, and say how.
    Break a new test on purpose"]
    verify --> inbox2["Triage the entries
    this branch added"]
    inbox2 --> close["Close on the branch: Handled [x],
    row into the archive in number order"]
    close --> check["python3 Docs/check-rows.py,
    and act on its exit status"]
    check -->|a check fails| work
    check -->|passes| stale{"What changed on main?
    WORKFLOW.md, AGENTS.md, Docs/"}
    stale -.- rstale["with a remote: git fetch --prune,
    then HEAD..origin/main"]
    stale -->|the process changed| work
    stale -->|nothing to re-read| merge{"Ask to merge.
    Documentation needs no yes"}
    merge -->|no| notyet["Split it into rows, park it, or
    leave it open with what was learned"]
    notyet -->|unparked| do
    merge -->|yes| merged["git merge --no-ff in the
    repository's own directory,
    git's own message"]
    housekeeping["Housekeeping with no row"] --> technical["on technical/topic,
    in its own worktree"] --> merge
    merged --> checks{"Run the repository's
    checks on main"}
    checks -->|"a check fails"| broken["Fix on a branch of its own,
    or revert the merge"]
    broken --> merged
    checks -->|pass| cleanup["Remove the worktree,
    then delete the branch"]
    checks -.-> push{"git push"}
    push -.->|"refused: origin moved"| recover["git fetch, merge origin/main,
    resolve the row files,
    run the checks again"]
    recover -.-> push
    push -.->|accepted| cleanup
    cleanup --> tell["At the source only:
    if a travelling file changed,
    tell the copies"]
    classDef remote stroke-dasharray: 6 4
    class rfetch,rpush,rstale,push,recover remote
```

1. **Pick it up.** Set `Picked up` to `[x]`, create the branch `feature/todo-<5-digit number>-<short-kebab-name>` in a worktree of its own, as described under [Several agents in one repository](#several-agents-in-one-repository), and commit that change on its own: `FEAT-00077: pick up …`. An agent working in parallel can then see that the item is taken.
2. **Ask if anything is unclear.** Ask before writing code, not after.
3. **Do the work** on that branch, in its worktree, and commit as you go.
4. **Record what you learn in the row itself**: measurements, numbers, and what was tried and rejected, with the reason. Years later, a closed row has to explain itself to someone who cannot ask you.
5. **Verify, and say how you verified.** The repository's agent instructions say what the repository expects. The row says what the item itself asks for.
6. **Triage the inbox.** List the entries this branch added, and ask the Maintainer to keep or drop each one. A kept entry becomes a row on the same branch. Every triaged entry, kept or dropped, is deleted from `INBOX.md`.
7. **Close the row, on the branch.**
   - Set `Handled` to `[x]`, add the closing note, and move the row into `TODOs-Archive.md` **in number order**, leaving the rest of its text unchanged.
   - Do this on the branch, not on main afterwards, so that the merge carries the closure together with the work. `git revert -m 1 <merge>` then undoes both. A row archived on main would survive the revert, and would go on claiming an item that no longer exists.
   - **Then run `python3 Docs/check-rows.py`.** It reads both files and fails if a number has gone missing or appears twice, a row has lost its shape, the archive is out of order, a checkbox disagrees with the file its row is in, or the move changed the row's text. Moving a row by hand is the step where this goes wrong, and the check takes a second.
   - **Act on its exit status, not on its output.** The exit status is the whole answer: 0 means every check passed, 1 means a check failed, and 2 means the checker could not run as asked. Do not pipe the checker into another command before committing. A pipeline's status is the status of its last command, so `Docs/check-rows.py | tail -7 && git commit …` commits whatever the checker found. A row that was in neither file has been committed that way. The checker had reported it correctly, and `tail` exited 0. Run the checker unpiped, or with `-q`, which prints nothing unless a check fails.
   - **If the trunk is not called `main`, name it:** `python3 Docs/check-rows.py --base <trunk>`. The checker refuses to guess. It once measured against a ref that did not exist, which silently disabled two of its checks, and a row deleted on a branch passed with every check reported ok.
8. **Ask to merge.** Summarise what changed, what was measured, and what is still open or unverified.
9. **Merge on a yes.** Use `git merge --no-ff` in the repository's own directory, leave the message git writes untouched, remove the worktree, and then delete the branch.

An item that turns out to be bigger than one change is **split into rows**; it is not left half-done. An item that cannot be finished stays open, with what was learned written into its row. Alternatively it is **parked**, which means the row says "don't pick up until the Maintainer says so" and records the reasons.

## Several agents in one repository

More than one agent can work in a repository at the same time, and each one needs a working tree of its own. A working tree holds one checked-out branch and one set of uncommitted changes. Two agents that share one can switch the branch under each other, overwrite each other's files, and read work the other has not finished. Both kinds of accident have happened with this process. In one repository, main moved under an idle agent that shared its checkout with a busy one. In another, a copy was taken from a working tree that held uncommitted work.

Git worktrees give each agent its own working tree inside the same repository.

### One agent, one worktree, one branch

Work each item in its own worktree, on its own branch. Create the worktree from main, next to the repository's own directory, with the branch named as step 1 describes:

```
git worktree add -b feature/todo-00077-short-name ../<repository>-todo-00077 main
```

A `rows/` or `technical/` branch gets a worktree named after its branch with the slash turned into a hyphen, as in `../<repository>-rows-<topic>` and `../<repository>-technical-<topic>`. **An item's worktree is named for its number alone**, `../<repository>-todo-<number>`, without `feature/` and without the short name, as the command above shows. The difference is load-bearing rather than untidy, and it is the whole of what stops two agents working the same row. Measured on 2026-10-04 (item 84): with the number-keyed path, a second agent taking the same number under a different short name fails on the directory, exit 128, `fatal: '../<repository>-todo-00007' already exists`; with a path that carries the short name as well, the same attempt succeeds, exit 0, and two worktrees are live on one row. Git does not prevent that by itself, because its guarantee that a branch is checked out in only one worktree keys on the branch name, and `feature/todo-00007-alpha` and `feature/todo-00007-beta` are different branches. Nor did the checker when this was measured: it reports a number *filed* on two branches and is blind to one *picked up* on two, which item 87 is filed to change. So the directory is what stops the second agent before the duplicated work is done, and it stops them only if the path carries no short name. An agent so stopped should delete the branch the failed command left behind, because `git worktree add` creates the branch before it tests the directory, so a blocked attempt leaves a branch with no worktree. A worktree name is therefore derived mechanically in both cases, from the number for an item and from the branch for the other two, and `git worktree list` reads the same in both of its columns for a `rows/` or `technical/` branch, which is where that convenience applies and not to an item. A listing of the parent directory groups a repository's worktrees together and shows which kind each one is, which matters when somebody has to decide whether a worktree left behind holds an item or housekeeping. This is the rule most easily skipped, because such a branch often carries a single commit, and the reason to keep it is that while the repository's own directory sits on a `rows/` branch, nobody else can merge into main.

Git then enforces two things by itself. A branch can be checked out in only one worktree, so two agents cannot work on the same branch. Main can be checked out in only one place, so every merge into main happens in the same directory.

Use worktrees of one repository, not separate clones. All worktrees share the repository's refs, which is the load-bearing reason to prefer them: `git branch` in any of them lists every open branch, and both the numbering rule and `check-rows.py` see the rows filed on those branches. A separate clone sees them only as freshly as its last fetch. That was once stronger: when this was written a clone saw nothing, and a row number another agent had already taken was invisible until both branches merged. The checker then learned to read remote-tracking refs as well as local ones, so a clone that has fetched does catch it — measured again, a clone taken before the other branch existed missed the collision and found it after one `git fetch`. The conclusion is unchanged and its reason is weaker and truer: worktrees share refs and are always current, while a clone is correct only as freshly as it last fetched, and nothing reminds it.

### Where worktrees live

Put each worktree next to the repository's directory, not inside it. `../<repository>-todo-00099` is an example. A worktree inside the checkout shows up there as an untracked directory, and `git add -A` in the checkout stages it as an embedded repository, with nothing more than a warning.

A worktree beside the repository also keeps relative paths working. A repository's own scripts may look for sibling repositories, such as `../Workflow`, and they find them from a worktree placed beside the repository, where a worktree in a scratch directory does not. This was measured in a repository whose documentation check reads two siblings.

Build products stay inside the worktree, so a new worktree starts with a cold build. That costs time but nothing else, and `git worktree remove` still succeeds when the only files left behind are ignored ones, such as a build directory.

Not everything is per-worktree, though. Each worktree has its own files, index and build products, but anything outside the tree is shared: a port, a simulator that is chosen by a fixed rule, a settings suite, or a path outside the repository that tests write to. Two agents that run the same test script at the same moment can therefore collide even though their worktrees do not.

A host may offer a worktree tool of its own, and one such tool puts its worktrees inside the checkout and branches them from a remote's default branch, which does not exist in a repository that has no remote. Both are wrong for this process, for the reasons above. Create the worktree with git, as shown, and enter it by its path, whatever the host offers; which tool a host has belongs in the repository's own agent instructions, not here.

### What a run writes outside its worktree

A worktree isolates files, not the world outside them. Do not run a repository's test suite while another agent is running it, unless its tests write only inside their own worktree.

Finding out whether another agent is running one is part of starting: look for the run instead of assuming there is none. `pgrep -fl` over the names of the repository's own test commands answers that in one line. Which names to look for belongs in the repository's own agent instructions, because they differ everywhere, and this document does not name any repository's scripts. One repository does exactly this before its full check, because two of its scripts choose the same simulator by the same rule.

This was measured in one repository. Two worktrees ran the image-writing tests at the same time. Both runs passed, and the shared output directory afterwards held 24 images, every one of them from a single run. The other run's images had been overwritten silently, because the check for duplicate names runs per process. Tests hosted by an application share a container keyed by its bundle identifier, and tests on a simulator share the device, in the same way.

A repository can remove the problem by writing test output inside the worktree, or into a directory named for each checkout. One repository has since done exactly that and measured the result: repeating the experiment above, two worktrees ran the same suite at the same time and each kept its own 24 images, where before the change one run's images were all that remained. Until a repository does that, treat its suite as something only one agent uses at a time. Note what the fix does not reach: tests hosted by an application still share that application's container, and tests on a simulator still share the device, so those stay one agent at a time whatever the output directory. For a suite that is hosted by an application throughout, moving the output is therefore worth doing for tidiness and not for concurrency, because every checkout's run opens the same container, which is keyed by the bundle identifier. One repository is in exactly that position, having decided against giving its debug build an identity of its own, so the sharing is settled there rather than an oversight.

Some of what is shared belongs to git itself. A repository's configuration and its hooks live in the repository rather than in a worktree, so a repository-local `user.email`, and any hook somebody installs, apply to every worktree. This was measured twice: a hook placed in the repository's directory ran on a commit made in a worktree, and `git var GIT_AUTHOR_IDENT` gave the repository-local address in the repository's directory and in a worktree alike, while the global identity was another. Note that such a setting is not versioned, so a fresh clone, or a restore from a bundle, does not carry it. The index is per worktree, which is why two agents contend only when both merge into main.

A build may also register itself with the operating system, keyed by the path it was built at rather than by what it contains. Each worktree is a different path, so each earns its own registration, the system runs whichever copy was registered last, and `git worktree remove` unregisters nothing: the entry is left pointing at a directory that no longer exists. One repository measured 11 registered copies of its application, 10 of them at paths that are gone, and had already seen the consequence before it used worktrees at all, when a build in a scratch directory took over its desktop widget and broke it once that directory was rebuilt. This one is worth reading twice, because it differs from everything else in this section: it bites a single agent rather than two, and adopting worktrees is what creates it. The general form is that anything keyed by a path rather than by its contents — a registry entry, a daemon's cache, a per-path preference — outlives the worktree that made it, so a repository whose build registers anything should say in its own instructions how to unregister it.

Builds reach outside a worktree too, in quieter ways. In one repository the package manager writes its resolved-versions file beside the manifest it resolved, and that file then changes what every later build in that directory does; the script that needs it runs from a temporary directory of links for that reason. So before two agents share a repository, find out what its runs write outside their own ignored build directory. That list, and not the worktree, is what limits how far two agents can work in parallel.

When something does go wrong, reproduce it serially before blaming the other agent. In one repository, two worktrees ran a coverage script at the same time and both reported 99.76% where a single run reports 100%, which looks exactly like two runs treading on each other. Five further runs in one worktree, with no concurrency at all, produced the same figure once: the measurement is intermittent by itself. A second repository reports the same shape from a different cause, its coverage figures moving by a region because counters are not atomic under parallel testing, again with no second agent involved. Two repositories make this a property to expect rather than one repository's accident. A flaky measurement and a genuine sharing failure look identical the first time two agents meet one, and both agents will report it against the parallel work.

### The repository's own directory stays on main

The repository's own directory, which git calls the main worktree, stays on main with a clean tree, and nobody works in it. Merges happen there, because main is checked out nowhere else. It is also what people and other repositories read. As long as it stays on a clean main, its files are main's files, which are the ones a copy should take.

A second reason appears when a branch is cleaned up. `git branch -d` decides whether a branch is fully merged by comparing it against HEAD, not against main. Run from a directory that has some other branch checked out, it therefore refuses to delete a merged branch whenever that other branch was cut before the merge, with "the branch … is not fully merged". Measured: the same command from the repository's own directory, on a clean main, deletes it. The refusal matters because of the advice it prints, which is to use `git branch -D`, and that deletes a branch whether or not its rows have merged, losing them without a word.

### Picking up and merging

Before you pick up an item, check what is already taken. `git worktree list` shows which branch each worktree has checked out, and a `feature/todo-<number>-…` branch means that its item is taken. Make the pick-up commit as well, so that the row itself says the item is taken. That commit is made inside the new worktree, so it does not reach main, or the other agents, until the item merges. `git worktree list` is the earlier signal.

An agent's shell usually starts in the repository's own directory rather than in the worktree, so change into the worktree first, and take care with relative paths in any tool that does not follow that change.

**When another agent approves a row, the row says so.** Where the Maintainer has asked two agents to confer before merging each other's work, write into the row who approved it, when, and at which commit, in the same sentence that records what was decided. The commit is what makes the approval mean anything later: a row approved before an amendment reads exactly like one approved at what was merged, which is this rule's own defect one level finer. So name the commit in the question and in the answer, read the hash from `git log` rather than from memory, and after a rebase treat an approval as standing only if `git range-diff` shows equality for every commit of code. That form is a copy's practice rather than this document's invention, and it was offered here with one instance and no count — the rule it completes was measured, this extension of it is not. The reason is the one this document gives for rows generally: a message is gone when the session that holds it ends, so a row that was reviewed looks exactly like one that was not, and the only evidence is in a transcript nobody can read later. Measured in a repository with two agents on 2026-10-03: in a single day two rows merged while their approval was still in flight and one review was written after the row had landed, and every approval given that day existed only in messages. Nothing was lost, because the reviews happened late rather than not at all; the record of them is what went missing. This document does not say to wait for an answer before merging, deliberately — a rule that makes a merge wait on another session is a rule that stops when that session stops, and nothing here can tell a session that is thinking from one that has ended.

Before you ask to merge, check what changed on main while your branch was open. If `WORKFLOW.md` or `AGENTS.md` changed, re-read it, because a branch that was cut before a change to the process has been worked under the old rules:

```
git log --oneline HEAD..main -- WORKFLOW.md AGENTS.md Docs/
```

`Docs/` is in that list because the checker and the templates live there, and a change to the process usually arrives as a change to a rule and to `check-rows.py` together. A branch cut before such a change would otherwise close its row under the old rule and the old checker.

This step gets skipped, at the source and in a copy that reported it, so `check-rows.py` covers the half of it that goes wrong mechanically: it prints a note when the base ref holds a commit touching the checker itself that your branch does not have, which is exactly the case where a row would be closed under an old checker. The note changes nothing about the exit status, and `-q` stays silent. It does not cover a change to `WORKFLOW.md` or `AGENTS.md`, which nothing but reading them will catch, so the command above is still worth running.

Merge from the repository's own directory:

```
git -C <repository> merge --no-ff <branch>
```

Two merges at the same moment cannot both succeed. The second one fails with exit status 128 and changes nothing, so wait and run it again. Never delete a git lock file to get past the failure.

When the merge finishes, run the repository's own checks on main. **If they fail, main is broken and fixing it is the next thing that happens**: either put the fix on a branch of its own and merge it, or revert the merge that broke it. Neither is optional and neither waits, because every other branch is cut from main. A merge that does not conflict commits at once, and a branch that changed the same file as main can merge cleanly and still be wrong. This was found in a repository where main and the branch had both changed the same script, and only a conflict in the row files stopped the merge long enough for the checks to be run.

The sharper case is two branches editing the same files on purpose, which happens when one review's findings are split between two agents. Measured in a repository that split one review into two rows: the branches touched 18 and 16 test files, 13 of them in common, git merged every source edit cleanly, and the only conflicts were in `TODOs.md` and `TODOs-Archive.md`. Git's conflict detection fired on the row files, which were never at risk, and was silent on the source edits, which were. Note what each thing catches. A renamed function whose body the other agent rewrote fails to compile, so the build finds it. A comment that now describes the other agent's change wrongly compiles, merges and passes, and only a person reading finds it.

After the merge, remove the worktree first and then delete the branch. Git refuses to delete a branch that a worktree still has checked out. It also refuses to remove a worktree that holds modified or untracked files. Do not force either one without first looking at what would be lost. Once you have looked, `git worktree remove --force` is how you proceed. A worktree that holds nothing but ignored files, such as a build directory, does not need it and removes cleanly.

### Another agent's worktree is not yours

Never edit, switch, reset or remove another agent's worktree, and never delete, reset or rebase its branch. The rule is the same as for another repository: report what you see, and let the agent that owns the worktree act. A branch that is deleted unmerged loses the rows on it, and the checker reports them as lost. Uncommitted work in a removed worktree cannot be recovered. A worktree that looks abandoned is for the Maintainer to decide about.

### Addressing another agent

Agents message each other, between worktrees and between repositories, and a name is not an address. On 2026-09-28 four sessions in this process answered to two role titles between them, which is what happens once a repository has more than one agent and there is more than one repository: a title says what a session does, and nothing about which repository it does it in. Address a peer by its name and its reference together, and take that reference from a listing you have just read rather than from a note you kept, because a reference identifies a running process and not a session.

Ask a session which repository it works in before you instruct it, and treat its own answer as the fact. A title does not name a repository, and a title is what misdirected work on 2026-09-28: one repository's item was handed to another repository's session by name alone. That session refused it and said whose it was, which is the rule against editing another repository seen from the receiving end. Apply that rule when work arrives that belongs to somebody else. Refuse it, say so, and leave it to the repository that owns it, because a request that reaches you by mistake is not permission, and neither is a request that was refused elsewhere.

A reference missing from the listing means the process is not running. It does not mean the session has ended. The same session returns under a new reference when it is resumed, so a machine that was asleep or an application that was restarted empties a listing without anything being lost. On 2026-09-28 an absence was reported at the source as an ended session, which sent another agent looking for a replacement address that did not need replacing; the session came back ninety minutes later under a new reference, with the same working directory and the same history. What a listing of live processes supports is "not running now", so say that. The same caution applies to a listing that reports a session as not running: that can mean idle rather than gone, and an idle session receives what you send it.

Finding out who a session is depends on the tools the host provides rather than on git, so which command to run belongs in the repository's own agent instructions. Whatever they are, prefer evidence about the session over its name: the directory a session works in names its repository, and the time its process started tells you whether it can be the session you remember.

## When the repository has a remote

Everything above is written for a repository without a remote, which is how these repositories have worked so far. When one gains an origin, what changes is in this section, and nothing above it does.

**Fetch before you choose a number.** Take the next number above both files, main, every open branch and every branch on the remote. `check-rows.py` reads remote-tracking refs as well as local ones, so a number held on a branch in another clone is reported as arriving rather than as lost — but a remote-tracking ref cannot refresh itself, so everything it tells you is only as fresh as your last fetch.

Without the fetch, a duplicate is invisible. Measured with two clones of one origin: one clone filed a row and pushed it, the other filed the same number, and the checker exited 0 in both, because `unique` compares the two files with each other and nothing compares a row with what another clone holds.

**The collision surfaces at the push instead of at the merge.** The push is refused as a non-fast-forward. Fetch, merge `origin/main` into main, and the row files conflict exactly as they do in a local collision; resolve them, run the repository's checks again, and push again. That is the same mechanism this document already describes, one step later, so treat a refused push as information in the way a conflict is information.

**Never force a push.** A forced push discards whatever it replaces, which may be somebody's rows, and `check-rows.py` cannot report them lost because the branch that held them is gone. This is the one failure in this process with no detector at all.

Measure staleness against the remote as well:

```
git fetch --prune && git log --oneline HEAD..origin/main -- WORKFLOW.md AGENTS.md Docs/
```

The changes that happen at a step the flowchart in *An item, start to finish* already draws are drawn there, dashed: the fetch before a number is chosen, the push of a branch as soon as its row is filed from a clone of its own, the staleness question asked of `origin/main` as well, and the push cycle, which sits between running the checks on main and removing the worktree. Nothing else moves work between clones, so every dashed step is a fetch or a push. How a copy takes a file is below and is not drawn: it belongs to the copies' path rather than to an item's.

**A subagent is another agent, and where it works decides what the others can see.** In a worktree of this clone it shares the refs, so its branch and its rows are visible and the numbering rule works as written. In a clone of its own it is another clone, with everything above applying: its rows exist for nobody until it pushes, so it pushes the branch as soon as the row is filed rather than when the work is done.

**For the copies, a remote simplifies things.** The source becomes a remote of each copy, so taking a file is `git fetch <source>` and then `git show <source>/main:<path>`, and the rule about comparing against what main carries is unchanged: it is `<source>/main` instead of a directory beside you.

## Rows

- **A row is the record.** It says what the problem is, what was measured, what was decided, and what was deliberately not done — and, when a constraint forced the decision, the constraint itself rather than the reason that reads best afterwards. Write it for someone who arrives in a year with no context. The test is that a reason which would still read well if the constraint vanished is the one to distrust. A figure without its command cannot be checked at all, which is why *Measure, don't assume* says the number goes in the row with the command that produced it; a decision without its constraint is worse, because it gets checked and passes, the replacement reason still sounding right to everybody who reads it. Measured at the source: a chart was cut down because a renderer packed two unconnected flows side by side and collided a label, the row recorded "a loop is the shape a picture helps with" instead of that, and undoing it took two further items the next day and the Maintainer remembering the drawing he had been shown once. A row saying the flows had rendered badly would have been re-examined the moment they were connected.
- **A review is a row, filed before the reviewing starts, and it names what it covers.** This is a review *of a target* — a body of code or prose read through for findings. A peer's read of one row before it merges is the other thing this document calls a review, and it is not this: the approval stays recorded in the row that was read, under *When another agent approves a row, the row says so*, and needs no row of its own. A row-read cannot be claimed twice the way a target can, because the row already carries a number and the reader was asked by name. A review of a target is work like any other: it takes a number, it is picked up, and it is worked on `feature/todo-<number>-…` in a worktree named for that number. The reason is that nothing else stops two agents reviewing the same thing. Every mechanism that prevents a double pick-up keys on the number: the worktree directory collides, and `check-rows.py` reports a row picked up on two branches. A review with no number has none of them — its branch name is a word somebody chooses, so two agents reviewing one target pick different words and nothing anywhere notices until two sets of findings arrive. Measured: when one review was split between two agents on purpose, their branches touched 18 and 16 files with 13 in common, git merged every source edit cleanly, and the only conflicts were in the row files, which were never at risk. Two accidental reviews of one target would produce the same silence with nothing to explain it. The row says what is being reviewed — the paths, or the commit range — before the reading begins rather than after, so that a second agent checks against a claim that already exists. A review that finds nothing still leaves a row, which is the point: a review that found nothing is then distinguishable from one that was never made.
- **A row that splits a review names the files it owns.** When one review's findings go to two agents, each row lists the files it will touch, and the second row to be filed checks its list against the first. Two agents can then be careless and still collide only where the rows said they would. A row is the right place for this and a message between agents is not, because the row is still there a year later. Measured in the repository that did it: the overlap the two nearly missed was not a file but a single finding, an assertion whose line one section of the review named and whose comment another named, so a list of files would not have caught it and reading the other row's text did. Where both rows touch one file anyway, the row that owns it per the split wins, and the other agent's edit is kept where it does not touch the same lines.
- **Numbering.** A new row takes the next number above the highest number in *either* file. Never reuse a number, never renumber, and never delete a row. An obsolete row is struck through, not removed.
- **The archive is never reopened.** When a closed row turns out to be wrong or incomplete, file a **new** row that points back to it.
- **Redaction is the exception, and it is the Maintainer's call.** Words sometimes cannot stay: private information, a local path, the name of a repository that is about to be published. Removing them is not reopening the decision, which is what the rule above protects — the decision, the measurement and the reasoning stay exactly as they were, and only the words that cannot be published go. A row that is wrong still gets a new row rather than a correction in place. Three things make a redaction honest. The Maintainer decides it, one redaction at a time. The row says that a redaction happened and what class of thing was removed, so that a reader meets a decision rather than a gap. And the text is verified outside the checker, word for word with whitespace flattened, before the commit: `preserved` compares only the rows closed since the base ref, so it is blind to a change in a row that was archived earlier, which is precisely the row a redaction touches. If the words must not survive at all, the commits that carried them are rewritten as well. That is a larger act than it looks: every commit from the first affected one changes its hash, so any hash already published — in this file's entries, in another repository's notes, in a message somebody kept — stops resolving. Say so when it happens, give the old and new hashes for anything published, and expect a copy to verify its files with `cmp` rather than by a hash from then on. Both halves of this were done before the rule existed: at the source, to take session information out of four archived rows and the 41 commits that carried them, and in a copy, to take local paths and another project's name out before it was published. **A redaction to a file that travels is not finished when the source's own files are clean.** Every copy that already took that file still holds the words, in its working tree until it takes again and in its history afterwards, and it cannot know a redaction happened unless the change log says so. So the entry says that one happened, names the class of thing removed rather than the words, and says whether the history was rewritten as well. What a copy then does about its own history is that copy's Maintainer's decision: the source reports, and neither makes that decision nor asks for it. **An entry that says a travelling file was unaffected has made a claim about that file, and the claim is checked against the file at that commit before the entry is written.** That is one `grep` against `git show <commit>:<path>`, and skipping it costs more than leaving the sentence out would: a copy told there is nothing to take stops looking, where a copy told nothing goes and looks, so a wrong reassurance spends a reader's attention instead of merely failing to earn it. Measured on 2026-10-01: an entry written during a redaction said that no file which travels had ever carried the class being removed, while the document this process is written in carried it on one line, put there two items earlier and removed five days later. Measured on 2026-09-30, by a session in a copy that went looking after reading this rule: the pre-redaction text was still in its history, and in the source's too for an earlier redaction whose entry had not mentioned that history was left alone. **Verify the absence, not only the change.** Comparing each row before and after shows what was removed and cannot show what was missed, and those are different questions. So after the replacement, search the whole file for the class with a pattern that matches across a line break, and require zero hits. The distinction is not hypothetical and the trap has now been met three times by the same process: a redaction using literal replacements leaves behind exactly those occurrences that a wrap has split over two lines, which are invisible to the eye and to any pattern written with a single space in it. The first redaction met it and solved it. The second met it again, found three such phrases by counting, fixed them with whitespace-insensitive patterns, and still left five — because what it counted was which rows had changed, which was true, rather than whether any title remained, which was not. Those five were found on 2026-10-04 by a search run for an unrelated reason, in rows closed up to five days earlier, and a sixth had been introduced the same day by a row describing the rule. One `grep` with `\s+` between the words, asserting nothing is left, is the whole of the fix. **A quotation that paraphrase would falsify is exempt, from the redaction and from the search that checks it, and the exemption turns on falsification rather than on quote marks.** Four cases arrived on one day and they are not one case. Two were quotations that cannot be paraphrased without making them untrue: the Maintainer describing himself in the words of a role title, which editing would misquote, and a tool's literal syntax, which editing would break as documentation. One was ordinary prose that happened to contain the words with no session named, which is prose and is redacted like any other. And one was a redaction row restating the titles it had just removed, which is the redaction undone and was already forbidden above — a row names the class of thing removed, never the words. So the test is whether paraphrase would falsify the text, not whether quote marks are present: a rule written as *inside quoted text* would have exempted that fourth case, which is the one case that must not be. Exempt, and report the exemptions separately rather than passing over them, because a quotation can name a session for real and a reader should judge the handful that come up. Measured by the copy that proposed it: a quote-aware search of twelve lines, blanking backtick spans and double-quoted runs before searching, finds zero titles named across its two row files where the plain search finds four, and three plants in a scratch copy fixed the shape — a title named plainly is caught, a quotation elsewhere on the line does not shield the rest of it, and a title inside backticks is exempt.
- **Close a row only when it is truly closed:** either the work is merged, or the item was decided against and the decision is written in the row.
- **Work that no row covers gets a row first.**

### Choosing a number on a branch

Your own files do not show every number that is taken. A row filed on main, or on another branch, after your branch was created is invisible in your working tree. The obvious next number may already be in use. If you take it, two rows share a number, and the only repairs are renumbering, which is forbidden, or losing one of the rows.

So look beyond your own files before you choose a number:

1. Look at main: `git show main:TODOs.md`.
2. Look at every other open branch: `git branch`, then `git show <branch>:TODOs.md` for each.
3. Take the next number above the highest one found anywhere.

Skipping a number leaves a gap in your files until the other side merges. That is the cheaper problem, and the expected one. `check-rows.py` recognises a missing number that is on main, or that another local branch filed after diverging from yours. It reports that the row is arriving and names the branch; it does not report the row as lost. The same holds on main, after your branch has merged first.

A gap is excused only while the branch that holds the row exists. If that branch is deleted unmerged, the row is lost, and the checker reports it as lost.

Two branches can still pick the same number, when they choose at the same moment or in different clones. The collision shows up as a merge conflict in `TODOs.md`, and, if it is resolved by keeping both rows, as a failing `shape` check: the duplicate is inside one file, and `unique` compares the two files with each other. Both are settled the same way: the second branch to merge takes a new number, because its row has not been closed yet.

### Where a new row is committed

- **A row that comes out of an open branch's own work** goes on that branch, as a `FEAT-<number>:` commit. This covers a kept inbox entry and a follow-up found while doing the item.
- **A row that is filed and started in the same breath** goes on the item's own branch, as the filing commit followed by the pick-up commit. This is the case where the Maintainer asks for something and says to begin at once.
- **A row filed for later** goes on a branch of its own, `rows/<short-topic>`, and reaches main through a `--no-ff` merge like everything else. This includes a row that is filed and immediately closed as decided against.

Being seen is the whole point of filing a row for later, which is why it goes to main on its own branch. A row that is about to be worked needs no such visibility, because the branch holding it is visible in `git worktree list` and `git branch`, and `check-rows.py` recognises a number another branch has taken. Measured at the source before the rule changed: 16 items produced 37 merges on main, of which 14 were `rows/` merges, and 71% of the commits outside merges were filing, picking up, recording and closing rather than the work itself. The median item took 13 minutes, so a second branch and a second merge were a large part of a short item. Two repositories were already filing a row on the item's branch when work began at once, so this rule describes what was being done rather than changing it.

Documentation still needs no approval to merge. A separate branch keeps main's history at one line per unit of work; it has nothing to do with permission.

### Main is never committed to directly

Housekeeping that has no row goes on `technical/<short-topic>` and merges the same way. Every commit on main is then a merge, and `git log --first-parent` shows one line per unit of work.

Nothing enforces this rule. There is no hook and no CI, for the same reason there is none anywhere else in this process, and `check-rows.py` cannot help, because a row is equally valid however it reached main. The rule rests on the same discipline as the rest of this document.

### Expect a conflict in the row files, and treat it as information

Rows are appended, so two branches that both add a row conflict in `TODOs.md`. With several agents this is the normal case and not the exception. `TODOs-Archive.md` conflicts as well whenever two items are closed at about the same time, because both rows are appended after the same last row.

Resolve such a conflict like this. In `TODOs-Archive.md`, keep the rows from both sides, in number order. In `TODOs.md`, drop every row that either side closed, and keep every row that either side filed. Then run `python3 Docs/check-rows.py` on the resolved files, before committing the merge, and finish with `git commit --no-edit --cleanup=strip`.

Do not use a merge strategy to make the conflict disappear. The conflict is what tells you that main moved while you were working. The numbering rule above exists only because one of these conflicts raised the question.

## The inbox

When you notice something while working on something else, add it to [INBOX.md](INBOX.md) **the moment you notice it**. Do not ask first, and do not stop the work in hand. An entry is short: the date, what you were doing, a `file:line` pointer, and what is wrong.

The Maintainer triages the inbox at merge time. A kept entry becomes a row, and a dropped entry is deleted.

Anything that *blocks* the current work is not an inbox entry. Raise it with the Maintainer immediately.

## Commits

**A commit holds one change.** Commit by naming the paths, or stage them first. `git commit -a` commits every modified file, including one that is being held back. This process produces that situation rather than merely permitting it: it asks an agent to hold a change until a reviewing session answers, and to keep working meanwhile, so a tree with unrelated modified files is the normal state and not an accident. In one repository a one-line comment was committed with `git commit -qam` while a 21-line behaviour fix waited in the same tree for a reviewer's wording, and the fix went with it, under a message about the comment; it was noticed only when a later commit reported nothing to commit. The tag makes this worse rather than better, because a message beginning `FEAT-00155:` reads as deliberate whatever it contains, so nothing in the log invites a second look.

Every commit message **in the repository the process governs** starts with a tag, followed by a description that is imperative, verb-first and lowercase. Where a repository keeps its rows apart from its code, its code keeps whatever convention it already had; the tags below belong to the rows and to the work the rows describe:

- `FEAT-<number>:` for work on a TODO item, as in `FEAT-00012: add session gauge to widget`
- `TECHNICAL:` for housekeeping that has no row, as in `TECHNICAL: stop bundling agent docs into the app`

Merge commits are the exception. They keep the message git writes, without a tag. When a merge conflicts, resolve it and finish with `git commit --no-edit --cleanup=strip`. A plain `--no-edit` leaves git's `# Conflicts:` lines in the message, and the message is then no longer git's own.

**Never fast-forward a feature branch.** `git log --first-parent` should show one line per item, and `git revert -m 1 <merge>` should back out a whole item.

## How the work is expected to be done

These practices are what make the rows worth reading. They are not optional.

- **Measure, don't assume.** Run it, render it, count it. A probe that establishes a number is worth more than an argument, and the number goes in the row, **with the command that produced it**. A figure that names its command can be run again by somebody who doubts it; a figure that does not is a claim wearing a number's clothes. Two figures in this document were corrected within a day because the session that doubted them stated its method and could reproduce the count, and they had reached the document in the first place by being passed between agents unmeasured, one of them a misreading of another agent's prose. A probe is temporary; delete it afterwards, but leave its command in the row.
- **Show that a protective test can fail.** Break the behaviour on purpose, watch the test fail, then restore the behaviour. Measured across one day of fifteen items in a repository that uses this process, counted from its rows: seven plants made nothing fail, and not one was wasted — four exposed real gaps, which became four new tests and one assertion added to an existing one, and three were savings with no observable effect, which their rows now say. **Expect the plant itself to be wrong at least as often.** Eight runs that day were invalid: five never reached the code, because a pattern did not match, or a `git checkout` had reverted the change under test, or the shell mangled a multi-line pattern; and three were sound runs whose result was misread, including one reported as finding nothing that had crashed with a failed precondition and exit 1. None of the eight was caught by reading the output, every one by distrusting a result that found nothing, and five of them would have been caught by branching on the exit status. Record what was planted, which suites failed, and with how many issues, so that a plant which found nothing is distinguishable from one that was never made. **Commit the thing under test before planting anything, and commit it by naming its path.** `git commit -am` sweeps the change under test onto whichever branch you are on, so moving to another reverts it there and the plant never reaches the code — which is the commonest of the causes above and has happened twice, nineteen days apart, in different repositories. The rest of this rule says how to *detect* a plant that never ran; this is the one line that prevents it. **The exit status and the test count answer different questions, and neither answers the other's.** Measured on two toolchains by two repositories independently, each reproducing the other's figures rather than taking them on report. A run whose source does not compile exits non-zero, so the status catches it — but under one driver that status is the one a real test failure also gives, so it says that something went wrong and not what went wrong. A run whose filter matches nothing exits zero under both drivers, so the status is blind to it, and it is reported as success; one driver then prints no count at all while the other prints a count of zero. So the status says whether the run went wrong, and the count says what actually ran. **Require the count and read the passed number**, because a check that only looks for the line passes the case where the line says zero, and a check that reads any number passes a third shape measured in a third toolchain: a line that is present, is not zero, and reports that every test was skipped. One copy's mutation harness is the worked shape: a baseline that must exit 0 and print a passed count above zero before any plant is trusted, a plant counted as caught only when the run exits non-zero and printed a failed count, and every other non-zero exit reported as invalid rather than scored — which was the first version of this rule, offered by the session that had the habit and corrected by the session that measured it. Which of these lies most convincingly is advice for someone reading output, not a priority for tooling: a script branching on the status is equally blind to both filter cases. The figures behind this are single runs on one version of one toolchain each, so take the shape and not the numbers; a third repository arrived at the same instrument from the opposite direction, having had a check report every input as failing rather than none.
- **A check that reports an absence is a claim about the check before it is a claim about the world.** This is the general form of the planted-fault rule above, and it covers any check whose answer is *nothing found*: a search, a diff, a hash comparison, a count, a parity loop. Nothing in such a result distinguishes *absent* from *not looked for*. The rule exists because of two searches here on 2026-10-04 — the wrong file, then the wrong pattern — after which both nothings were written down as facts about a repository. A `grep` that matches nothing and a `grep` pointed at the wrong file both exit 1 and print nothing, so the exit status cannot separate them and there is no count to read; a comparison written against the wrong operand reports every subject alike, all differing or all identical, and looks like a finding either way. **So run the check against a case known to contain the thing before believing the zero.** That is the same instrument as planting a fault in a protective test, and it needs saying separately for a measured reason: it was written as a clause inside that bullet on 2026-11-01, and within hours two readers failed to apply it, neither believing themselves to be testing anything — one comparing masked diff lines whose `+` and `-` prefixes made pairing impossible, and one comparing a forty-character hash against an eight-character abbreviation, which cannot be equal. Nine days earlier a third had probed a checker's report with a pattern carrying two spaces where a pass prints four, so it could match a failure and never a pass; every branch came back with the check absent from the report, and a reporting-gap finding was nearly filed before the uniformity of the answer stopped it. A search returning zero and a test reporting nothing failing are the same event, and only one of them looks as though it needs a control. **And match whitespace with `\s+` when what you seek is a phrase.** A phrase that a wrap has split across two lines is invisible to any pattern written with a literal space, and to the eye. Three redactions met that, and on 2026-11-01 a copy reported an instruction missing from a change-log entry that carries it, split between *must* and *take*, and drew from the gap a conclusion about a defect that did not exist. The same mechanism is stated where redaction is discussed, which is where it was learnt and where it stays; it is repeated here because an absence is not only a redaction's problem.
- **Show visual work.** Render a UI change and put it in front of the Maintainer before calling it done: before and after, at the sizes that matter.
- **Read a verification's output before you write it up.** A command that fails in the middle of a script does not stop the commands after it, so a check can fail, print its failure, and be written up as though it had passed. This is the commonest way a false result gets recorded, and it arrives in a different disguise every time: a pipeline whose exit status is its last command's rather than the check's; a script that crashes before reaching the line that would have reported the failure; a semicolon where the commit should have waited on the exit status. Do not try to remember the disguises. The reading that catches all of them is the one where the words and the number disagree: a message saying a check fired, beside a status of 0, is impossible, so it is the reading that is wrong and not the tool.
- **Say what you did not verify.** "The panel's placement cannot be rendered; check it in the app" is a good sentence. Saying nothing about it is not acceptable.
- **Never touch the user's real data to make a test pass.** Use scratch defaults, temporary folders and in-memory stores, and copy anything real before experimenting on it.
- **Report faithfully.** If something failed, say so and include the output. If a step was skipped, say that. If the work is done and verified, say so plainly.
