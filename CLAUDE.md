# Deck Game

A collectible card game where every card is a character, and battles are simplified
turn-based DnD-style fights: 1v1, each player fields 4 characters on a grid.
Solo pet project by Oleksandr, built together with Claude, about 1 hour a day.

- Phase one plan: https://claude.ai/artifact/V1sYjdQusY8XYWT6wCkSk5
- Full project context: "Game DnD-style card battles 4v4 — project context" (PDF in the Claude project files)

## How to talk to Oleksandr

- Plain, simple language. No jargon; if a technical word is needed, explain it in a few words.
- Always say exactly what to click and what he should see.
- Keep replies short. Lead with the result.

## Tech

- Engine: **Godot 4.7.2**, language: **GDScript**. Renderer: GL Compatibility (PC, Android, iPhone).
- Code, file names, commits and in-game text in **English**. In-game text goes through
  Godot localization later (`tr()`), so keep UI strings easy to find.
- Controls must work with a mouse and a finger: big tap targets, no hover-only or
  right-click-only actions.
- Characters, classes and abilities are **data** (Godot `Resource` files in `data/`),
  so new ones are added without code changes.

## Code style

All code rules (GDScript style, typing, signals, autoloads, randomness and input) are in
@docs/code-style.md

## Project layout

- `scenes/` (`.tscn`, one folder per feature, e.g. `scenes/battle/`), `scripts/` (mirrors
  `scenes/`; `scripts/autoload/` for globals), `data/`, `assets/placeholder/`, `tests/`
  (automatic headless tests, run by `tools/check_rules.sh`).
- Placeholders first (Polygon2D, ColorRect, `_draw()`). No final art until phase one is
  done and combat is fun.
- Commit the `.uid` files Godot makes next to scripts, and the `.import` files next to
  imported assets. Never commit `.godot/`.
- `export_presets.cfg` is gitignored. Never commit keystores, passwords or API keys.

## Game decisions so far (14 Dec 2026)

- Board 10×10 cells (one cell = 5 ft). Units can step diagonally, like DnD.
- Each player acts with the **whole team** on their turn (no one-by-one turns).
- Each character: one move + one action per turn.
- **One energy bar** (no separate mana).
- Phase one classes: fighter (melee), archer (ranged), cleric (healer).
- First-turn rules to test: teams start out of reach, weaker damage in round 1,
  one-turn shield for the second player. Each rule must be switchable on/off.
- No turn timer in phase one.
- Armor (decided 23 Dec 2026): an attack hits when d20 + attack bonus is equal to or above
  the target's armor. Every unit has its own armor, 10 for now, and per class from step 5.
- Damage (decided 29 Dec 2026): one d8 + 2 (the attack also keeps its +3 to hit); a natural
  20 doubles the damage. Both dice are
  drawn on screen as simple shapes; nicer dice come later.

## Phase one steps

1. Setup — done
2. Board and moving — done
3. Turns and simple attack (End turn, 10 HP, 3 damage, Victory screen) — done
4. Dice (d20 to hit, rolled damage, natural 20 = critical)
5. Characters as data, three classes, 4 per team
6. First-turn rules
7. Energy and one super ability per class
8. Make it readable (info panel, turn banner, combat log)
9. Play, tune, decide if it is fun

## Feedback loop

- If a `godot` binary is on PATH where Claude runs, use it. In Claude's cloud sessions
  it usually is not, but Godot can be downloaded there (github.com is reachable):
  ```
  curl -sSL -o /tmp/godot.zip https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip
  unzip -o -q /tmp/godot.zip -d /tmp/godot && export GODOT=/tmp/godot/Godot_v4.7.2-stable_linux.x86_64
  ```
  Then run `GODOT=... tools/check_rules.sh` (imports the project headless, checks every
  script, and checks the hard rules). On Windows, point `GODOT` at the `_console.exe` build.
  If Godot cannot run, say so; the developer runs it.
- After each change, state exactly: what to run (F5, or F6 on which scene), what to look
  for (3–5 checks), and what to report back (Output panel text, how it feels).
- Prefer small, testable steps. When a change fails, ask for the Output/Debugger text
  before guessing.
- Scenes: prefer giving the developer editor steps for building scene trees (add node,
  attach script, set property), and Claude writes the scripts. Hand-written `.tscn` files
  only for tiny scenes: `uid=` and `ExtResource` ids are a common source of breakage.
  Godot rewrites `.tscn` and `project.godot` on save, so re-read the saved file before
  editing it again.

## Code review

- When the developer asks to review a PR or diff, use the `godot-prompter:godot-code-review`
  skill if installed. If it is not, say so and review against this file's rules instead.
- Before asking to push (once per branch, not per small change), spawn a separate review
  agent (a fresh subagent, not the one that wrote the code) to review the branch diff.
  Also do this after any change that touches the hard technical rules (RNG through `Rng`,
  input through `InputSetup`, no per-unit state in autoloads). Tell it to use the
  `godot-code-review` skill (or the `godot-code-reviewer` agent) if installed, otherwise to
  check the diff against the rules in this file.
- A committed hook (`.claude/settings.json` -> `.claude/hooks/pr-review-reminder.sh`)
  reminds Claude to run this review right after it opens a PR. It only fires in Claude Code
  sessions, not for PRs opened on github.com.
- The reviewer may not be able to run Godot, so `tools/check_rules.sh` and any tests are
  the stronger safety net. Run them first, and give the reviewer the Godot path if you have one.
- Fix real findings, then report: what was reviewed, what was found, what was changed,
  what is left open. Never skip findings that touch randomness, input or autoload state.

## Git

- Branch per task; commit messages in imperative mood ("Add turn order").
- Open every PR with the `create-pr` skill (`.claude/skills/create-pr/`): it has the
  description template and the steps to record a test video of the game.
- Ask the developer before pushing or opening a PR. He merges the PR on GitHub, then clicks
  **Fetch origin → Pull origin** in GitHub Desktop and opens Godot.
  His local folder: `D:\Deck game`.
- Do not commit design briefs (`*.docx` is gitignored).
- After each session, update the phase one plan doc and the project context
  (what we did, what we decided, what is next).

## GodotPrompter skills

The GodotPrompter plugin (`godot-prompter@skillsmith`, turned on in `.claude/settings.json`)
gives Godot-specific skills. **Before building a new Godot system, load the matching skill**
with the Skill tool. Useful ones for this game:

| Working on | Skill |
|---|---|
| Unsure design, open questions | `godot-prompter:godot-grill` |
| Turns, unit states (idle / moved / acted) | `godot-prompter:state-machine` |
| Characters and classes as data (step 5) | `godot-prompter:resource-pattern` |
| Super abilities and energy (step 7) | `godot-prompter:ability-system` |
| Clicks and taps | `godot-prompter:input-handling` |
| Buttons, panels, health bars, combat log | `godot-prompter:godot-ui`, `godot-prompter:hud-system` |
| Phone-friendly layout | `godot-prompter:responsive-ui`, `godot-prompter:mobile-development` |
| Signals between board, units and UI | `godot-prompter:event-bus` |
| Scene and folder layout | `godot-prompter:scene-organization` |
| Moves and tweens on the board | `godot-prompter:tween-animation` |
| Tests | `godot-prompter:godot-testing` |
| Something broken | `godot-prompter:godot-debugging` |
| Review before handing over | `godot-prompter:godot-code-review` |

If the plugin is not loaded in a session, say so in one line and carry on with normal
Godot 4 best practices.
