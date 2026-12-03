# Vault Workflow & Reference

Concise reference for folder structure, daily workflow, automation, step-by-step examples, and keybindings across **Neovim (`obsidian.nvim` + `xournal.lua`)**, **Hyprland**, and the **Obsidian app**.

> **Core Conventions:**
> - **Date format:** strictly `YYYY-MM-DD` (e.g. `2026-12-02`) in filenames, headings, and templates.
> - **Renaming:** always rename notes via `:Obsidian rename` (Neovim) or inside the Obsidian app so all incoming links are updated automatically.
> - **Short wikilinks:** always use `[[note-name]]` instead of `[[10_projects/note-name]]` so moving notes to `90_archive/` never breaks links.

---

## 1. Folder Structure

```text
vault/
├── README.md                # This reference
├── todo.md                  # Central task board (Inbox / Now / Next / Someday)
├── ideas.md                 # Long-term ideas & open questions -> links into 20_notes/
├── 00_inbox/
│   └── dailies/             # YYYY-MM-DD.md (daily quick capture)
├── 10_projects/             # Active projects (1 note per project)
├── 20_notes/                # Permanent docs, knowledge & fleshed-out ideas
├── 30_meetings/             # 1 note per recurring meeting/board (e.g. KHP.md with ## YYYY-MM-DD)
├── 90_archive/              # Completed projects & archived years
├── assets/
│   ├── templates/           # Templates: daily.md, project.md, meeting.md, meeting-entry.md
│   └── sketches/            # Xournal++ sketches (.xopp + auto-exported .png)
└── .obsidian/
    └── snippets/            # embed-full-height.css (full-height ![[...]] embeds in Obsidian)
```

> **Bootstrapping a new vault:** run `obsidian-init-vault ~/path/to/new/vault` to create all folders, templates, `todo.md`, `ideas.md`, `README.md`, and the CSS snippet automatically (existing files are never overwritten).

---

## 2. Daily Workflow (Funnel Principle)

**Golden rule:** `todo.md` is the single source of truth for open tasks — no duplicate tracking.

1. **Start of day (Autostart / `SUPER + O`):**
   - At system startup (`autostart.lua`), the Obsidian scratchpad opens automatically after a short 3s delay, runs **automatic task migration**, and displays `todo.md` (left) and today's daily note (right) side-by-side in a split (`Ctrl+h`/`Ctrl+l` to switch panes, `SUPER + O` to hide anytime).
   - On a new day without rebooting, `SUPER + O` automatically opens/creates today's daily note (`00_inbox/dailies/YYYY-MM-DD.md`) and runs task migration; during the rest of the day, `SUPER + O` restores your last open note.
2. **Capture during the day (`00_inbox/dailies/YYYY-MM-DD.md`):**
   - Dump quick notes, phone calls, tasks, ideas, and questions into today's daily without overthinking.
   - Anything finished on the same day is checked off right in the daily (`<CR>` → `- [x]`).
3. **Automatic two-way task sync (`todo.md` ⇄ Dailies & Meetings):**
   - **Forward (to `todo.md`):** All open `- [ ]`, `- [!]`, and `- [-]` tasks from **past dailies** (`< today`) and **past meeting sections** (`## YYYY-MM-DD` older than today) are automatically migrated to `todo.md`:
     - `- [!]` → under `## Now`
     - `- [ ]` → under `## Inbox`
     - `- [-]` → under `## Someday`
   - Each migrated task receives a backlink to its origin (`([[2026-12-01]])` or `([[KHP#2026-12-01]])`) and is marked `- [>]` (forwarded) in the source file.
   - Empty template lines (`- [ ] `) are ignored.
   - **Reverse (completion sync & `## Done`):** Whenever you mark a task as done (`- [x]`) in `todo.md` and save (`:w`):
     - It is automatically moved to the top of `## Done` with a completion date (`✅ YYYY-MM-DD`).
     - If it has a backlink to a daily or meeting section, the original `- [>]` line in the source file is automatically updated to `- [x]` (using exact matching first, with a typo-tolerant similarity fallback in case you slightly edited the text in `todo.md`).
     - This also runs during daily start / `<leader>om` (catching tasks checked off on mobile/BOOX).
   - **Immediate sync:** press `<leader>om` (or `:ObsidianMigrateTasks`) to migrate open tasks from *today* right away and sync completed items back.
4. **Triage `todo.md` & `ideas.md`:**
   - `todo.md`: move new items from `## Inbox` into `## Now` (urgent), `## Next` (soon), or `## Someday` (backlog).
   - `ideas.md`: keep short questions/ideas inline; move larger concepts into `20_notes/` and link them from `ideas.md`. Once an idea becomes an active project, move the file to `10_projects/`.

---

## 3. Smart Action (`<CR>`) & Checkboxes

In any Markdown buffer inside the vault, `<CR>` (`Enter`) triggers `obsidian.nvim`'s **`smart_action`** — usually the fastest way to interact with notes:
- On a **wikilink or Markdown link** (`[[note]]`, `[[KHP#2026-12-01]]`): follows the link (or creates the note if it doesn't exist yet).
- On a **checkbox line** (`- [ ] Task`): cycles the checkbox state (same as `<leader>oc`).
- On a **folded heading**: toggles folding.

### Checkbox States (`<CR>` or `<leader>oc`)

| Syntax | Meaning | Migration Target |
| :--- | :--- | :--- |
| `- [ ]` | Open | Migrates to `## Inbox` in `todo.md` |
| `- [x]` | Done | In `todo.md`: moves to `## Done` with `✅ YYYY-MM-DD` & syncs `- [>]` → `- [x]` back to source |
| `- [-]` | Someday / Later | Migrates directly to `## Someday` in `todo.md` |
| `- [>]` | Forwarded | Set automatically on source line after migration |
| `- [!]` | Urgent / Important | Migrates directly to `## Now` in `todo.md` |

> Note: Always add text after the checkbox (e.g. `- [ ] Task`) so Tree-sitter and `render-markdown.nvim` render the icon properly.

---

## 4. Keybindings

### Hyprland (Global)

| Shortcut | Action |
| :--- | :--- |
| `SUPER + O` | Toggle Obsidian scratchpad (85% centered, auto-resized per monitor; opens daily + migrates tasks on a new day) |
| `SUPER + SHIFT + O` | Open a second regular tiling Neovim window directly in `:Obsidian quick_switch` |
| `SUPER + R` | Reload Hyprland & Waybar |

### Neovim — Obsidian & Workflow

| Shortcut | Action |
| :--- | :--- |
| `<CR>` | **Smart action:** follow link/external file under cursor or cycle checkbox |
| `<leader>oo` | Quick switch to any note (`:Obsidian quick_switch`) |
| `<leader>os` | Full-text search across the vault (`:Obsidian search`) |
| `<leader>on` | Create a new note (`:Obsidian new`) |
| `<leader>of` | Insert file/image from parent workspace (`![[path\|filename]]` / `[[path\|filename]]`) |
| `<leader>ot` | Open `todo.md` directly |
| `<leader>oi` | Open `ideas.md` directly |
| `<leader>od` | Open today's daily note (+ auto-migrate past tasks) |
| `<leader>oy` | Open yesterday's daily note (`:Obsidian yesterday`) |
| `<leader>oT` | Insert a template at cursor (`:Obsidian template`) |
| `<leader>om` | Migrate all open tasks (including today) to `todo.md` immediately |
| `<leader>oc` | Toggle/cycle checkbox state (in Markdown) |
| `<leader>ob` | Show backlinks to current note (with relative path, line & preview) |
| `<leader>ol` | Show outgoing links in current note |
| `<leader>o#` | Search tags (`:Obsidian tags`) |
| `gf` | Open Xournal++ sketch under cursor, or follow Obsidian/file link |
| `gx` | Open external file/PDF (`file://...` or `../...`) or URL in default app (e.g. Zathura) |

### Neovim — Xournal++ & Navigation

| Shortcut | Action |
| :--- | :--- |
| `<leader>ox` | Create a new Xournal++ sketch & insert PNG link at cursor |
| `<leader>oe` / `<leader>es` | Edit Xournal++ sketch under cursor |
| `<leader>bq` | Close current buffer |
| `<Tab>` | Toggle Neo-tree file explorer (`a` new file, `x` cut, `p` paste, `m` move) |
| `<S-Left>` / `<S-Right>` | Previous / next buffer |
| `zz` | Show spelling suggestions for word under cursor |

---

## 5. Step-by-Step Examples

### Example 1: Morning Start & Daily Triage
1. Press `SUPER + O` → Scratchpad opens today's daily (`2026-12-02.md`) and automatically migrates unfinished tasks from yesterday into `todo.md` (notification shows how many tasks were moved).
2. Press `<leader>ot` → opens `todo.md` directly.
3. Review `## Inbox`: move urgent items under `## Now`, medium-term items under `## Next`, or cycle checkboxes with `<CR>`.
4. Press `<leader>od` to jump back to today's daily and jot down your focus for the day.

### Example 2: Recurring Meeting (`30_meetings/KHP.md`)
**First time (create the meeting note):**
1. Open Neo-tree (`<Tab>`), navigate to `30_meetings/`, press `a` and create `KHP.md` (or `:e 30_meetings/KHP.md`).
2. Press `<leader>oT` → select `meeting` → fills in `## Info & Next Agenda` plus today's `## 2026-12-02` section.

**Next meeting session (add a new dated entry at the top):**
1. Press `<leader>oo`, type `KHP`, hit `<CR>`.
2. Place the cursor directly below the `---` divider (above the previous date).
3. Press `<leader>oT` → select `meeting-entry` → inserts `## 2026-12-03` with sections for participants, notes, decisions, and tasks.
4. Capture tasks directly in the meeting notes:
   ```markdown
   - [!] Send approval email
   - [ ] Archive meeting minutes
   - [-] Evaluate new room booking tool
   ```
   *(Tip: press `<CR>` on a `- [ ]` line to quickly cycle to `- [-]` or `- [!]`).*
5. **Either** let them migrate automatically the next morning, **or** press `<leader>om` right after the meeting:
   - In `30_meetings/KHP.md`, all three lines become `- [>] ...`.
   - In `todo.md`, they automatically appear under their respective headings:
     ```markdown
     ## Inbox
     - [ ] Archive meeting minutes ([[KHP#2026-12-03]])

     ## Now
     - [!] Send approval email ([[KHP#2026-12-03]])

     ## Someday
     - [-] Evaluate new room booking tool ([[KHP#2026-12-03]])
     ```
6. Later, from `todo.md`:
   - Place your cursor on `[[KHP#2026-12-03]]` and press `<CR>` to jump straight to that exact meeting section.
   - Once a task is done, press `<CR>` on its checkbox in `todo.md` (`- [x]`) and save (`:w`) → the original `- [>]` line in `30_meetings/KHP.md` is automatically marked `- [x]` as well.

### Example 3: Long-Term Ideas & Promoting to a Project
1. Press `<leader>oo`, type `ideas`, hit `<CR>`.
2. Add a quick question or link a new concept note:
   ```markdown
   ## Open Questions
   - Clarify archiving rules starting 2027 #question

   ## Ideas & Concepts
   - [[onboarding-checklist]] – guide for new colleagues
   ```
3. Place the cursor on `[[onboarding-checklist]]` and press `<CR>` (`smart_action`) → creates/opens the note in `00_inbox/`.
4. Move it to `20_notes/` (or later to `10_projects/` when it becomes active) via Neo-tree: press `<Tab>`, put cursor on the file → `x` (cut) → navigate to `20_notes/` → `p` (paste). All short wikilinks stay valid.
5. Find all open questions across the entire vault anytime via `<leader>ot` (Tags → `#question`) or `<leader>os` (full-text search).

### Example 4: Hand-Drawn Sketch with Xournal++
1. Place the cursor where the diagram should appear and press `<leader>ox`.
2. Enter a name (e.g. `2026-12-02-network-layout`) → Xournal++ launches.
3. Draw your sketch, save (`Ctrl+S`), and close Xournal++.
4. Neovim automatically exports a transparent 300-DPI PNG, trims whitespace, saves it to `assets/sketches/`, and inserts `![[assets/sketches/2026-12-02-network-layout.png|2026-12-02-network-layout]]` (rendered inline in Kitty).
5. To edit the sketch later, put the cursor on the image link and press `gf` (or `<leader>oe`) → reopens the `.xopp` source and updates the PNG on close.

### Example 5: Linking External Files, PDFs & Images (Parent Workspace)
1. Press `<leader>of` inside a Markdown note to fuzzy-search the parent workspace folder (e.g. `work/`).
2. Select a file and hit `<CR>` → Neovim inserts a portable, OS-independent wikilink with the filename as alias:
   ```markdown
   ![[lehre/es/folien/v8_motoren/img/motor.png|motor.png]]
   [[lehre/uc/folien/v6_rs232_spi/v6_rs232_spi.pdf|v6_rs232_spi.pdf]]
   ```
3. **In Neovim:** images render inline in Kitty (`snacks.image`), and pressing `<CR>` or `gx` on a PDF/file opens it directly in the default app (e.g. Zathura).
4. **In Obsidian (Desktop & Android):** works identically without `../../` paths or absolute paths, and links stay valid when moving notes across vault folders.

---

## 6. Obsidian App Settings (One-Time Setup)

To keep Neovim and the Obsidian desktop/mobile app 100% aligned:
1. **Daily Notes:** Folder `00_inbox/dailies`, Date format `YYYY-MM-DD`, Template `assets/templates/daily`
2. **Templates:** Folder `assets/templates`, Date format `YYYY-MM-DD`, Time format `HH:mm`
3. **Files & Links:** New link format → *Shortest path when possible* (`[[note-name]]`)
4. **Appearance → CSS snippets:** enable `embed-full-height` (shows `![[...]]` embeds at full height without scrollbars)
