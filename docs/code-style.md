# Code style

Rules for all GDScript in this project. Claude loads this file automatically through `CLAUDE.md`.

- Follow the official GDScript style guide: tabs, `snake_case` functions/variables,
  `PascalCase` classes/nodes, `UPPER_SNAKE` constants, `_private` prefix.
- Static typing everywhere: `var speed: float = 220.0`, typed params and return types,
  `:=` where the type is obvious.
- Prefer `@export` for tunables so they are editable in the inspector. Use `@onready` for
  node refs, `class_name` for reusable types.
- Signals up, calls down: children emit signals, parents call methods. Avoid long
  `get_node("../..")` paths; use `%UniqueName` or exported `NodePath`/node refs.
- Composition over inheritance: small scenes with a single responsibility
  (for example Unit, Health, Board), instanced where needed.
- Autoloads only for true globals: `Rng` (`scripts/autoload/rng.gd`),
  `InputSetup` (`scripts/autoload/input_setup.gd`), later `MatchState` and `EventBus`.
  `MatchState` may hold only match-level data: seed, whose turn it is, round number,
  first-turn rule switches. Per-unit state (health, position, energy, cooldowns) belongs on
  the unit's own node, never in an autoload, and autoloads never hold node references.
- All randomness (dice, first player) goes through the `Rng` autoload with a seed, so a
  match can be replayed. All player input goes through `InputSetup` actions, never raw
  key codes or mouse buttons scattered in game code.
- Keep scripts small and readable; comment the why, not the what.
- Known debt (fix in step 3): `scripts/battle/battle.gd` reads mouse clicks directly and
  draws everything in one script. Move clicks to `InputSetup` actions and split out Unit
  and Board scenes when turns are added.
