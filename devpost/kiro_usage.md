# How Kiro built Hex & Herb

_Ready text for the Devpost description._

Hex & Herb was built with Kiro from the first line of code. Every feature
went in as a **spec**: requirements, then a design that names the files and
rules, then a task list worked through and ticked. There are 23
specs in `.kiro/specs/`, from the title screen to the last scene, every
task ticked. When the author changed her mind after a
playthrough, the spec changed first and the code followed.

The author's rules live in seven **steering** files: the recipe rules (no
medical promises), the limits of a 2014 laptop, the layout on every screen
shape, speech bubbles, how code-drawn objects are lit, and the rule that the
author's texts are copied word for word.

Four **hooks** guard those rules while we work: `analyze-on-save` keeps the
analyzer clean, `asset-budget-check` keeps every picture within its size
budget, `author-text-guard` warns when a player-facing text in a data file
changes, and `no-secrets-no-russian` scans for keys and for Cyrillic text.
That last hook taught us something: on macOS it had silently found nothing
(no `grep -P`), so Kiro rewrote it to use `perl`, and on its first real run it
found Cyrillic in five spec files, now fixed.

The demo is one run. After the last scene the title offers "My treasures"
and "Replay the demo" with the Academy shop closed (spec `demo-end`).

The author asked what happens if the power goes out in the middle of a scene.
The answer is in the specs `pause-save-revisits` (a mark that says the game is
open, so the title offers to continue from the last finished step) and
`finale-vodyanoy` (the save repairs its own satchel and reopens the finished
book), both with tests.

Kiro also wrote the **tests**: 169 test files, 63 of them property-based
(171 properties) that run each rule with many random inputs. They guard what
breaks easily: the points rule "one action, one number", bubbles that never
overlap or cover a face, one voice at a time, the translator falling back to
English, scenes mapped onto every screen shape.

We split the work: Kiro did the specs, the systems and the tests; Claude, an
AI assistant, made small hand fixes after playthroughs and the synthesised
sounds; the author designed the game, wrote every text and directed the art.

## Proof to open
- A spec: [`.kiro/specs/points-balance/`](../.kiro/specs/points-balance/) (requirements, design, tasks)
- A hook: [`.kiro/hooks/author-text-guard.json`](../.kiro/hooks/author-text-guard.json) and its script [`tool/hooks/`](../tool/hooks/)
- A steering file: [`.kiro/steering/scene-layout.md`](../.kiro/steering/scene-layout.md)
- A property-based test: [`test/game/points_balance_test.dart`](../test/game/points_balance_test.dart) (and the helper [`test/helpers/prop_test.dart`](../test/helpers/prop_test.dart))
