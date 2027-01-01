# Claude Review — PR #17 "Use core's shared pieces: migration reader and components"

**Merge commit:** 9d5a20d
**Author:** mdon (core-components; folds in the closed #16)
**Reviewed against:** `phoenix_kit` 3.15.0 (Hex)
**Files:** `lib/phoenix_kit_og/migrations.ex`,
`lib/phoenix_kit_og/web/assignments_live.ex`, `mix.exs`, `mix.lock`, four test
files, `priv/gettext/*`

## Summary of the change

- The chain's version reader goes through core's
  `PhoenixKit.Migrations.ModuleChain`; the module's own reader, which turned a
  failed read into `0`, is gone.
- The assignment dialog, its empty state and four selects are core components.
- Core floor `>= 3.14.1` → `>= 3.15.0 and < 4.0.0`.

## Verified

- `ModuleChain` with `marker_prefix: "pkog_schema:"` and the default
  `unmarked_version: 0` reads every marker form as the old reader did. Its
  `prefix!/1` applies the same `Helpers.validate_prefix!/1`, and
  `version_comment/3` builds the same statement text, so the frozen-statement
  tests hold unchanged.
- `up/1` and `down/1` still re-read the version inside the migration.
- The media picker opens over the dialog: it is a `PkDialog` too, and the later
  `showModal()` is on top.
- The rest of the 3.14.1 and 3.15.0 changelogs needs nothing here: no
  database migration, and no API this module calls was removed or changed.

## Findings

### BUG - MEDIUM — a refused Save showed its reason behind the dialog (fixed)

`<.modal>` opens with `showModal()`, in the browser's top layer. The page's
flash is a `z-[1000]` toast: above the old `modal-open` dialog (`z-index: 999`),
but below anything in the top layer, whatever its z-index. So "Pick a
publishing group.", "Pick a template first.", "This scope already has an assignment…"
and "Could not save the assignment." appeared under the backdrop and Save looked
like it did nothing. The tests passed because the flash was in the HTML.

Fixed: an error that leaves the dialog open goes to `@save_error`, a
`role="alert"` line beside Save; a change to the form clears it. Errors that
close the dialog stay a flash. The tests look inside the dialog.

### IMPROVEMENT - MEDIUM — the close guard missed changes made by the server (fixed)

The dialog now closes on Escape or a backdrop click, and core's `:confirm`
guard refuses the first attempt once something was typed. It hears only the
person's input events. A media file picked in the other dialog arrives from the
server, so Escape dropped it without asking.

Fixed: `unsaved` is set while `edit_state` differs from the state the dialog
opened with.

### IMPROVEMENT - MEDIUM — Cancel and Save scrolled away with the form (fixed)

They sat in the modal's scrolling body, below the preview image. They are in the
`:actions` slot now, which stays in view.

### NITPICK — floor references and indentation (fixed)

README, AGENTS.md and the `Migrations` moduledoc still said 3.14.1, and the pin
test's moduledoc explained the trap with the old version. The markup kept the
indentation of the removed wrapper.

### NITPICK — nothing pinned that an unreadable catalog raises (fixed)

It is the reason for the reader change. `migrations_version_test.exs` now reads
inside an aborted transaction and expects `ModuleChain.UnreadableError`.

## Not changed

- Changing only the preview group or post also arms the close guard, because
  those forms carry `phx-submit` (see AGENTS.md, Forms). The cost is one extra
  Escape.
- Core notes that Chromium can send one Escape to two stacked dialogs. The
  picker is a sibling of this dialog, not a child, so core's relay does not
  apply. If it happens, the guard above still keeps unsaved changes.

## Not verified

The dialog was not driven in a real browser (Chromium does not start on the
review machine: `libatk` is missing). The layering and guard findings come from
reading core's `PkDialog` hook, `modal.ex` and `flash.ex`; the LiveView tests pin
the markup the hook reads.

## Result

Fixed in 2e7a66e. `mix precommit` clean; `mix test`: 321 tests, 0 failures
(3 excluded, `:requires_superuser`).
