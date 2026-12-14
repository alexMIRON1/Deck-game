# Deck Game

A collectible card game where every card is a character, and battles are simplified
turn-based DnD-style fights: 1v1, each player fields 4 characters on a grid.
Solo pet project by Oleksandr, built together with Claude, about 1 hour a day.

- Phase one plan: https://claude.ai/artifact/V1sYjdQusY8XYWT6wCkSk5
- Full project context: "Game DnD-style card battles 4v4 — project context" (PDF in the Claude project files)

## How to talk to Oleksandr

- Plain, simple language. No jargon; if a technical word is needed, explain it in a few words.
- He is not a programmer by default: always say exactly what to click and what he should see.
- After each step, give a short test list (3–5 checks) he can do in Godot.
- Keep replies short. Lead with the result.

## Tech

- Engine: **Godot 4.7.2**, language: **GDScript** (typed: `var x: int`, `-> void`).
- Renderer: GL Compatibility (works on PC, Android, iPhone).
- Code, file names, commits and in-game text in **English**. In-game text goes through
  Godot localization later (`tr()`), so keep UI strings easy to find.
- Controls must work with a mouse and a finger: big tap targets, no hover-only actions,
  no right-click-only actions.
- Characters, classes and abilities are **data** (Godot `Resource` files in `data/`),
  so new ones are added without code changes.

## Folders

- `scenes/` — game screens (`battle.tscn` is the main scene)
- `scripts/` — GDScript code
- `data/` — character and class resources (from step 5)
- `.godot/` — made by Godot automatically, never commit it

## Game decisions so far (14 Dec 2026)

- Board 10×10 cells (one cell = 5 ft). Units can step diagonally, like DnD.
- Each player acts with the **whole team** on their turn (no one-by-one turns).
- Each character: one move + one action per turn.
- **One energy bar** (no separate mana).
- Phase one classes: fighter (melee), archer (ranged), cleric (healer).
- First-turn rules to test: teams start out of reach, weaker damage in round 1,
  one-turn shield for the second player. Each rule must be switchable on/off.
- No turn timer in phase one.

## Phase one steps

1. Setup — done
2. Board and moving — done
3. Turns and simple attack (End turn, 10 HP, 3 damage, Victory screen)
4. Dice (d20 to hit, rolled damage, natural 20 = critical)
5. Characters as data, three classes, 4 per team
6. First-turn rules
7. Energy and one super ability per class
8. Make it readable (info panel, turn banner, combat log)
9. Play, tune, decide if it is fun

## How we work

- Code reaches Oleksandr through this GitHub repo. Claude commits and pushes to `main`;
  Oleksandr clicks **Fetch origin → Pull origin** in GitHub Desktop, then opens Godot.
  Folder on his PC: `D:\Deck game`.
- Keep each change small enough to test in one session.
- Before handing code over, run it in headless Godot 4.7.2 and fix every error:
  ```
  curl -sSL -o /tmp/godot.zip https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip
  unzip -o -q /tmp/godot.zip -d /tmp/godot
  /tmp/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --import
  /tmp/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --quit-after 30
  ```
  For logic, a small `extends SceneTree` script run with `-s` can call functions directly.
  Do not commit throwaway test scripts unless they are real tests.
- Commit messages: short summary of what changed in the game, e.g. "Step 3: turns and attack".
- After each session, update the phase one plan doc and the project context
  (what we did, what we decided, what is next).

## GodotPrompter skills

The GodotPrompter plugin (`godot-prompter@skillsmith`, set up in `.claude/settings.json`)
gives Godot-specific skills. **Before building a new Godot system, load the matching skill**
with the Skill tool (names look like `godot-prompter:<skill>`). Useful ones for this game:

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
| Moves, tweens on the board | `godot-prompter:tween-animation` |
| Tests | `godot-prompter:godot-testing` |
| Something broken | `godot-prompter:godot-debugging` |
| Review before handing over | `godot-prompter:godot-code-review` |

If the plugin is not loaded in a session, say so in one line and carry on with normal
Godot 4 best practices.
