# CLAUDE.md

## Read PROJECT.md first, every session

`PROJECT.md` in this folder is the source of truth for what this game is, what
is in the MVP, and what waits until later. Read it before planning, before
answering questions about the game, and before writing any code.

How it marks decisions:

- **Decided** — the owner chose it. Do not change it without asking.
- **Proposed** — a suggested default. Use it, but flag it when building that part.
- Every number is Proposed unless it says otherwise.

## Follow its working rules

Section 13 of `PROJECT.md` lists the working rules for AI coding tools, and they
govern this repo. Read that section itself rather than relying on a summary, but
in short: one build step at a time, show a short plan before writing code, ask
before touching anything Decided or anything out of scope (section 5), keep the
files here matched to the scripts in Studio, playtest after each change and
report what was tested and what was not, never publish or delete existing work
without asking, and update the status table in section 3 when a step is done.

Section 9 lists the tests every feature must pass.

## This repo

The `.luau` files here mirror scripts in the Studio place `catcafe.rbxl` (place
name "Place1", unpublished). The file-to-Studio mapping is in `PROJECT.md`
section 3. Edit both sides together — they must not drift.

## Playtesting note

Studio sometimes starts a playtest from the pre-edit version of a script after
changes are made through the MCP tools. If a playtest contradicts the code you
just wrote, stop the session, wait a few seconds, confirm the new source is in
place, and start it again before debugging the logic.
