# CLAUDE.md — Shadow AI

Authoritative root of the specification. This file holds only what is true in every session. The
detail lives in `docs/` and is read when you work in that area — see the file map in §7. When an
instruction here conflicts with a habit, a framework default or a "best practice" you would
otherwise apply, **this document wins**. When something is genuinely not covered anywhere, ask
rather than invent.

Code and documentation live in one repository, strictly apart. `src/`, `public/`, `tools/` and
`tests/` hold code and what the game loads at run time. `docs/` holds everything we know about the
game. Knowledge goes into `docs/`, never into code comments or TODOs. A TODO is not a spec.

---

## 1. What this is

**Shadow AI** is a browser game with pixel-art 2D graphics in the tradition of early top-down
adventures (The Legend of Zelda, Ocean's Heart). The player is the head of IT of a mid-sized
company. All over the building people use AI tools nobody approved — because the tools fill gaps
nobody else fills. Where data leaves the house unseen, a shadow remains that at first only the
player can see. The weapon is a lamp. Creatures are captured and understood, never killed.

Two purposes, in this order: a **game people play at home**, two to three hours, distributed as
a public URL — and a **conversation opener** for customers and trade fairs afterwards, where the
first act is a fifteen-minute teaser. German first, English second.

The message everything is checked against: **the enemy is not the colleague who uses a tool. The
enemy is the shadow — the absence of safe, approved ways. You win by making the shadow
unnecessary, not by forbidding.** `docs/spec/vision.md` holds the story, the pillars and the tone.

Technically: TypeScript (strict), Canvas 2D, Vite, Vitest, no game framework (ADR-0001). A static
site served by nginx from a container. Every merge to `main` is deployed to Cloud Run
(`docs/spec/ops.md` §5); the same container runs locally.

---

## 2. Hard invariants

Violating one is a defect even if the feature works. Each names the test that enforces it; a
change that weakens the test has violated the invariant.

- **INV-1 — Game logic is plain data and pure functions.** `GameState` is a plain object that
  survives a JSON round trip unchanged: no classes with behaviour, no functions in state, no
  hidden state in modules. `src/game/` updates state and does nothing else. *Test:* a round-trip
  equality test on a populated state, plus INV-2. *Why:* save states (M8) become a feature, not a
  rewrite, and every rule in the game can be tested without a browser.
- **INV-2 — `src/game/` touches no browser and no renderer.** No import from `src/render/`, no
  `window`, `document`, `HTMLCanvasElement`, `Image`, `fetch` or any other DOM name inside
  `src/game/`. Rendering reads state and never changes it. *Test:* `tests/arch/` walks the import
  graph and the source text for forbidden names.
- **INV-3 — Fixed logic step at 60 Hz.** The game advances in steps of exactly 1/60 s. Rendering
  happens once per browser frame. After a stall at most five steps are caught up; the rest is
  dropped. *Test:* unit tests on the loop with a fake clock.
- **INV-4 — Every visible string goes through a key.** No literal text a player can read exists
  in `src/`. Text comes from the language table — `de` first, `en` second — from the first line
  of text in the game. *Test:* the text renderer accepts only a `TextKey`, a branded type that only
  the language table produces, so a literal does not compile; a unit test checks that every key
  in `de` exists in `en`.
- **INV-5 — The game talks only to its own origin.** No analytics, no cookies, no accounts, no
  third-party script, font or asset. nginx sends `Content-Security-Policy: default-src 'self'`,
  so the browser enforces it. *Test:* the build output contains no `http://` or `https://` URL;
  the smoke test asserts the CSP header.
- **INV-6 — Every pixel is a palette pixel.** Every PNG under `public/` uses only Endesga 32. One
  colour of it is reserved for the shadow and appears nowhere else. Every tileset has dimensions
  in multiples of 16. *Test:* `tests/unit/assets`.
- **INV-7 — Map truth lives in the map data.** Whether a tile is solid, and which part of it, is a
  property of the tile in the tileset — not a separate collision layer, not code. Layer names are
  fixed: `ground`, `detail`, `above`, `objects`. Shadow densities live in the world data, and no
  region requires an upgrade that cannot be earned before it. *Test:* the map loader rejects unknown layers; a
  world-data test checks the gating order.

### Prohibitions that follow

- No game framework, no physics engine, no scene library. A focused library for one bounded
  concern — audio, for example — needs an ADR first.
- No `any`, no `@ts-ignore`, no disabled lint rule without a comment that says why.
- No fractional scaling, no `imageSmoothingEnabled = true`, no sub-pixel camera position.
- No real product, company or person names in the game, in content or in tests — with two
  exceptions, and only these two: **LMIS**, which presents the game, and **Harmonic**, the
  product LMIS sells as a partner (`docs/spec/vision.md` §10). Both appear as a name in the
  game's own font, never as a logo. Everything else is fictional, and a fictional name is
  checked against real trademarks before it is fixed.
- No praise for a product. A figure may say what Harmonic would have shown, in hindsight or as a
  wish (`docs/spec/vision.md` §10). No figure says it is good, tells the player to get it, says
  what it costs or where to get it.
- No feature, however small, without an approved spec (§3).

---

## 3. The feature workflow

A feature is the smallest change that can be tested by hand in a few minutes. Nothing is built
that was not approved. The steps in full, and which model does which, are
`docs/spec/workflow.md`; the walk's protocol is `docs/spec/testing.md` §5.

1. **Draft.** `docs/features/NNNN-<name>.md` from `docs/features/0000-template.md`, with
   `Status: draft`, numbers instead of adjectives, testable acceptance criteria, a test plan and
   an acceptance plan for the walk. A spec without an acceptance plan is not approved.
2. **Approval.** Only the author approves, in conversation. The agent then sets
   `Status: approved` with the date and commits that change. An agent never approves a spec.
3. **Implementation.** Only for `approved`, on the branch `feature/NNNN-<name>`, on the
   implementation model. What is not in the spec is not built; it becomes a new draft. Complete
   means: all tests green, typecheck and Biome clean, build and container run, `docs/spec/`
   updated. Complete starts the walk, not the pull request.
4. **Acceptance walk.** The agent plays the acceptance plan in a browser by simulated key
   presses (`tests/walk/`), compares every expected step with the state and a saved picture,
   and puts the feel questions to the author. A failed step ends the walk; it restarts at step 1
   after the fix. **No pull request is opened before the walk has passed.**
5. **Pull request and merge.** `main` merged in (§4) and the checks rerun — the walk too, if
   the merge changed code —, `Status: implemented` with the date in the spec and in
   `docs/features/README.md`, then the pull request with the walk's result; CI green. The
   author merges.

Harness changes approved in conversation may go directly to `main`.

---

## 4. How to work

- **Tests first for logic.** Write the failing test, make it pass, then clean up. Movement,
  collision, camera, map loading, gating — all of it is testable without a browser, so all of it
  is tested that way.
- **Nothing is "done" that has not run.** Run the tests, run the build, start the game and look
  at it in a browser before saying a visual change works. Report failures as failures.
- **Small commits with a why.** Imperative subject; the body explains the reason. A decision is
  recorded by changing the spec text, and the reason travels in the commit message. There is no
  decision log — `git log` is the history. Architectural decisions get an ADR in `docs/adr/`.
- **Stay in scope.** If a task seems to need something the spec does not cover, stop and ask.
- **The model fits the step.** Specs and plans on the strongest model, implementation on Opus
  (`docs/spec/workflow.md` §2).
- **The commands.** `npm run check` (typecheck, Biome, build, unit tests) before every commit;
  `npm run test:e2e` for the smoke test; `npm run walk -- NNNN` for a walk.
- **Start from the latest `main`.** When implementation starts, and again after the walk and
  before the pull request is opened, `main` is merged into the feature branch and the checks
  are rerun. A pull request is opened only when it merges cleanly; a conflict is resolved on
  the branch, never on `main`.
- **Respect the content budget** in `docs/plan.md` §3. More content means changing the number
  first, then the content.

---

## 5. How to answer

- Conversation in the language the other side uses — with the author, German. Code, comments,
  documentation, commit messages and asset names: English.
- Lead with the result. Expand when asked, or when a decision turns on a trade-off.
- Plain English in documents: short sentences, common words; precise technical terms are welcome.
- When something is genuinely not covered, ask rather than invent.

---

## 6. Non-goals

Considered and deliberately cut. Do not implement, do not scaffold, do not leave TODOs. If a
requirement seems to demand one of these, stop and ask.

No quiz · no compliance training, no certificate · no real product or company names beyond LMIS
and Harmonic (§2) · no multiplayer · no mobile or touch version · no money, no shop · no
character editor · no analytics, no accounts · no branching case outcomes or morality system in
the first draft (deferred, `docs/plan.md` §5) · no speaking hero · no game framework.

---

## 7. File map and precedence

Read the file that covers what you are working on. Do not guess at a rule that lives in one of
these.

| File | Covers |
|---|---|
| `docs/spec/vision.md` | purpose, message, the story in three acts, the vendor, design pillars, tone sheet, language, non-goals, title and licence, LMIS as presenter and Harmonic |
| `docs/spec/world.md` | the floor and its regions, shadow densities, the cases, order and gating, the cast, creature rules, the naming rule |
| `docs/spec/gameplay.md` | the lamp, the three layers, overview, progression, resolving a case, the journal |
| `docs/spec/visual.md` | 320x180, integer scaling, tiles and figures, Endesga 32 and the signature colour, the asset pipeline, frame rate |
| `docs/spec/architecture.md` | directory structure, the state model, the loop, input, the renderer interface, maps and the Tiled pipeline, text plumbing, tooling, dependency policy |
| `docs/spec/ops.md` | build, the container, nginx and headers, running locally, CI, the deployment to Cloud Run |
| `docs/spec/testing.md` | the four test layers, the test behind each invariant, test-first, what is not tested, the acceptance walk |
| `docs/spec/workflow.md` | the feature workflow in full, which model does which step |
| `docs/plan.md` | roadmap M1–M8, content budget, open milestones, deferred ideas — **not** a source of product rules |
| `docs/features/` | one spec per feature with its status, and the template |
| `docs/plans/` | one implementation plan per approved feature — a working document for the agent, not specification; its last two tasks are always the walk (§3.4) and the pull request (§3.5) |
| `docs/adr/` | architecture decision records; ADR-0001 is the engine decision |
| `.claude/` | the agent's harness, not specification: permissions and hooks in `settings.json` (Biome after every edit, typecheck and Biome before a turn ends), the dev server in `launch.json` |

**Precedence.** `CLAUDE.md` and `docs/spec/` are the specification. `docs/plan.md` controls scope
and sequence and may not contradict them. `docs/features/` are work orders: a feature spec may
refine the specification, never contradict it — where it would, the spec is changed first, in the
open.
