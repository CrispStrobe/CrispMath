# CrispMath — Plan

Living worklist. `[ ]` pending · `[~]` in-progress · `[x]` done.
Completed items with details are in `HISTORY.md`.

## Lector desktop OCR — 26 December 2026

- [~] Six explicit Latin-print page aliases follow [CrispEmbed #356](https://github.com/CrispStrobe/CrispEmbed/pull/356).
  The shipped 0.17.15 binding and native dependency remain unchanged.
- [ ] After upstream CI and merge, qualify the matching packaged desktop
  libraries and binding before updating the dependency lock. For each alias
  compare the [fixture digest and expected reading](https://github.com/CrispStrobe/CrispEmbed/tree/2f4c51547666c8d9bae65bc89963a1f27f373c1b/tests/results/lector)
  through the actual provider offline. Check rejection of missing gates,
  incorrect model digests and unsupported runtimes. Record only passing library
  SHA-256 and alias pairs in the runtime table. Keep math defaults unchanged.

## Connected worksheet work — 10 November 2026

[PR 22](https://github.com/CrispStrobe/CrispMath/pull/22) follows the merged
Notepad/Graph work in PR21 with incremental remote checkpoints. It is a draft
feature branch from `c7f84eb`; release metadata and dependency pins are unchanged.
The current application checkpoint is
[`63fbffa`](https://github.com/CrispStrobe/CrispMath/commit/63fbffad6e9e292da0c1fa17e5fe2b78c9e92b22),
tree `bcba66e3408e0830a19da5e782f3101774ef2613`.
The test-only follow-up
[`da8c6e9`](https://github.com/CrispStrobe/CrispMath/commit/da8c6e92a459a5267e2baf1ca1d3fa4884f76ed6),
tree `d6fab0fde51ee60f465b57ad9c81abbf5829e28a`, changes only
`test/notepad_screen_test.dart`; the browser-verified application is unchanged.

- [x] Connect [Notepad plots and Graph](docs/connected-notepad.md) through shared
  function/parameter/range resolution, source navigation, and Graph-to-worksheet
  creation. Current-source release and debug browser checks pass on desktop and phone in
  [acceptance 42829214370](https://github.com/CrispStrobe/CrispMath/actions/runs/42829214370/job/129874506249).
- [x] Complete [stable result references](docs/stable-result-references.md).
  The same acceptance run passes the complete reference workflow in both modes and layouts,
  with zero page errors. **Use result**, picker
  insertion, keyboard continuation, source navigation, deletion/Undo, document
  duplication and reload are verified. Preserve raw editable tokens,
  same-document ownership, positional `lineN`, and static-export semantics.
  Row-scoped tooltip suppression fixes the reproduced phone Undo layout
  assertion; worksheet-row icons lose floating hover captions but keep explicit
  accessible labels. Row/editor identities, controllers and dependency pins
  remain unchanged. Analysis, all six platform builds, Docs freshness and
  format preview pass at `63fbffa`. The test-only `da8c6e9` follow-up passes
  [strict analysis and all 63 affected widget tests](https://github.com/CrispStrobe/CrispMath/actions/runs/42832203169/job/129884887253),
  including phone hover/Delete/Undo. The original full run's 6,045 passes,
  eight failures and eight skips, and original focused 55 passes/eight failures,
  remain recorded: all eight failures used obsolete tooltip-based selectors,
  corrected in that test-only follow-up. These are separate runs; no combined
  full-suite pass is claimed. Automatic full-suite reruns are separate and are
  not included as a passing result. PR22 remains a draft, not merged or released.
  Preserve exact results and initial failures in the
  [evidence receipt](docs/evidence/notepad-stable-references-20261110.json).
- [ ] Build derived calculation groups and worksheet parameter controls on the
  verified source-identity foundation.

## Next release planning — 7 November 2026

[The 0.17.15 consumer release plan](docs/release-plan-runtime-01715.md) binds the merged source, existing consumer evidence, outstanding exact-candidate gates and read-only store inspection. No new version, upload or review submission has been authorized by this plan.

## Historical app status — 31 October 2026

App Store Connect reports 1.2.0 (25) VALID and assigned to Internal Testers
for source 5d50e367207cc890fa4be048d16057a52a0bf891; see the
[signed upload and verification](https://github.com/CrispStrobe/CrispMath/actions/runs/41192688325).
This is not physical-device testing or App Review approval. iOS upload dispatches
must supply a matching successful Feature validation run ID; tag pushes cannot
provide it, so dispatch against the tag rather than relying on a tag push.

## Model-license consent — 31 October 2026

The CrispEmbed license audit ([CrispStrobe/CrispEmbed#92](https://github.com/CrispStrobe/CrispEmbed/pull/92),
[registry-qwen-audit.json](https://github.com/CrispStrobe/CrispEmbed/blob/feat/teleocr/tests/results/licenses/registry-qwen-audit.json))
found Qwen2.5-VL-3B-derived weights (`qwen2vl-3b`, `nanonets-ocr-s`,
`uni-mumer-qwen2.5-vl-3b`, `teleocr-*`) under the non-commercial Qwen Research
License, `got-ocr2` under Tongyi Qianwen Research (non-commercial, no improving
other LLMs) and `transcoda` under CC-BY-NC-4.0. Of these, CrispMath ships only
the two Qwen2.5-VL-3B catalog entries (`qwen2vl-3b-q4k`, `qwen2vl-3b-q8`).

- [x] Relabel both entries `qwen-research`; they need explicit, persisted
  per-license consent (name, non-commercial, link) before download, and
  previously downloaded copies stay unregistered until accepted. Consent can be
  withdrawn in OCR settings. They were never auto-selected; startup now only
  auto-selects permissive families. Qwen3-VL-2B (Apache-2.0) stays preferred.
- [x] After consent, set `CRISPEMBED_ACCEPT_QWEN_RESEARCH_LICENSE=1` in-process
  (FFI `setenv`) before model load. The pinned 0.17.12 runtime ignores it.
- [ ] Windows: a statically linked CrispEmbed CRT keeps its own environment copy
  taken at load time; verify on hosted Windows CI with a gate-checking runtime
  that the gate is seen without a restart (consent before first load works).
- [ ] Any future GOT-OCR2, Uni-MuMER-Qwen2.5, Nanonets-OCR-s or Transcoda entry
  must carry `ModelLicenseTerms` (GOT: `tongyiQianwenResearch`); prefer the
  Apache/MIT alternatives (`uni-mumer-qwen3-vl-2b`, `firered-ocr`,
  `qwen3vl-2b`, `paddleocr-vl`; music `smt-grandstaff`/`smt-fp`, `tromr`,
  `flova`) once a released runtime the app pins supports them.
- [ ] MinerU2.5-Pro and TeleOCR are not in a released runtime; do not add them
  as providers until one is pinned (TeleOCR is also `qwen-research`).
- [ ] Existing CC BY-NC-SA handwriting models still use a per-download dialog
  and an in-session handwriting prompt; consider moving them to the persisted
  consent store.

## Prior handoff — 5 October 2026

Application main 4f45017 has green post-merge CI, including Feature validation,
all platforms and Pages. Approved external TestFlight remains 1.2.0 (23),
source637b07e. Pages currently reports4f45017; Vercel reports637b07e. The intervening
application change is confined to the DEBUG-only Mac capture-window size.
No production cloud project exists; cloud stays off by default.

Use the [canonical task descriptions](https://github.com/CrispStrobe/CrispMath/blob/main/docs/current-state-and-next-steps.md) rather than old session prompts.
Each lane specifies first actions, public entry points, dependencies and done checks.

Vendor-only follow-ups are scoped in the [current vendor handoff](https://github.com/CrispStrobe/CrispEmbed/blob/main/docs/next-agent-handoff.md)
and [PLAN](https://github.com/CrispStrobe/CrispEmbed/blob/main/PLAN.md).
Completed proofs and initial failures belong to [vendor HISTORY](https://github.com/CrispStrobe/CrispEmbed/blob/main/HISTORY.md),
with measured numerical/quality/resource limits in [PERFORMANCE](https://github.com/CrispStrobe/CrispEmbed/blob/main/PERFORMANCE.md).
The published OvisOCR2 F16 model/alias/consumer are verified; all four tested
quantized alternatives are rejected. This documentation mirror changes no
runtime artifact, model default, application code or immutable0.17.12 pin.

## Pending vendor follow-ups

- [ ] **Cache adoption:** the bounded256MiB converted-weight experiment is
  complete and remains default-off. Its0.797% median warm gain and increased RSS
  do not justify adoption. Freeze a representative same-host latency/RSS protocol
  before another budget/default proposal; preserve original/diff and all eleven
  first-F16 IDs/text/stops/confidences.
- [ ] **Future precision selection:** completed first-FFN attribution40231922668
  finds exact independent dequantization and original Python reproduces the
  rejected Q4 layer error. Preserve all four rejected recipes and held-out
  screens. New selection requires separately declared development/evaluation
  inputs, with earliest-stage magnitudes and complete decoded-quality gates.
- [ ] **Larger-page numerical attribution:** the owned1024/1200 cases pass14/14;
  2048 passes8/14 with six composed decoder norm failures. F32/F16 max errors
  are0.003945589/0.004386902 despite exact nine IDs/text/EOS; replay with original
  prepared embeddings passes. Trace the native vision-output/last-block/final-
  norm boundary with source-fed projection/reduction probes and raw arrays.
  This is not proof of an RMS defect. Keep default1024 and the unqualified
  four-gate2048 alternative; require all numerical/decoded/recovery/resource
  gates and final-source14/eleven-case regressions before promotion.
- [ ] **OvisOCR3 source quality:** original/native14, paired eleven-case F16 and
  all29 six-interface diagnostic checks are independently reviewed. The source
  two-column case caps1024 without EOS, so model/alias/publication qualification
  remains false. Other task modes/new weights need a separately declared
  original-first protocol and independent evaluation; do not change the known
  prompt/cap/gold/scorer to pass. Interface success does not qualify a model.
- [ ] **MI-GAN product follow-up:** the fixed256 CPU/F32 original/native
  experiment is independently positive in vendor PR85; integration checks remain
  separate. Production C ABI/orchestrator/CLI/server/bindings, registry/upload,
  licensed real subtitle/scene quality and video need their own complete scopes.
  White means fill and known pixels remain exact. Other resolutions, precision,
  batching, text-derived masks and temporal propagation need frozen contracts.
  LaMa remains held on checkpoint terms and FFT semantics. The permissive OCR
  queue retains checkpoint/base-license and original-blueprint gates.
- [ ] **Remote artifact preservation:** November Ovis3 payloads are preserved
  by40287253703; renew copy12635202371 before24 January2027. Retain original
  source/ZIP/member identities. Preserve UltraBERT's older copy before21 January
  and other Ovis originals/quality/quantized arrays before their recorded January
  expiries. New operator/MI-GAN artifacts also have recorded90-day lifetimes;
  verify each source and every member on remote renewal, with no recapture.
- [ ] **Consumer delivery:** vendor source/model support requires compatible,
  qualified immutable successor native/WASM assets and real consumer checks.
  The app stays pinned0.17.12; do not expose newer engines as working options
  against that older library. Catalog/provider work remains conditional.

LFM official F16 CPU/CUDA numerical and paired session timing audits pass;
wider hardware/precision/throughput/task quality remain. PosFormer source/default
restoration and Linux released/default50-case IDs/text/EOS pass; recognition7/50.
Successor assets/consumers remain separate. SAM stays with its existing owner.
[Executable vendor handoff](https://github.com/CrispStrobe/CrispEmbed/blob/main/docs/next-agent-handoff.md).

No held-out calibration, runtime/default/weight promotion or app change; the
immutable app pin stays0.17.12. Use the vendor plan for current run states.

| Lane | Next task | Readiness |
| --- | --- | --- |
| V1 | Review qualified immutable successor and compatible consumer catalogs | After actual artifact/hash/consumer gates; app remains0.17.12 |
| M1 | Freeze and exercise fifty new math problems, fix systemic causes | Ready; retain all 789 previous cases |
| U1 | Cover accessibility, localization and remaining narrow layouts | Ready; fix observed defects with real UI controls |
| O1 | Extend handwriting diagnosis to complete decoded reference parity | Paused until after the 4.3(a) review; recognition is 7/50 and no longer advertised |
| O2 | Evaluate licensed recognition weights/training | Paused with O1; requires provenance/access and authorized remote resources |
| P1 | Physical Apple device matrix | Deferred device session |
| A1 | Final store presentation and 4.3(a) response | 1.2.0 (25) submitted for App Review on 31 Oct 2026 with the updated notes via [app-review.yml](https://github.com/CrispStrobe/CrispMath/actions/runs/41214182578); waiting for review. Physical device checks still pending |
| R1 | Next production release | After a validated production change; no new binary for docs/capture sizing |
| C1 | Optional deployed cloud/two-device check | Requires explicit backend choice; default remains off |
| B1 | Optional math-stack capability/performance investigation | Start with a bounded measured need |
| F1 | Multi-user collaboration prototype | Requires separate product/backend decision |

The sections below retain completed work and older backlog context. Their historical
counts/sources are not the current status; the handoff links exact current evidence.


---

## Approved release follow-up

- [x] Review all 33 native captures and select worksheet → traced graph →
  checkpoint history → export preview; prepare connected-workflow presentation.
- [x] Compare native handwriting with an independent implementation using
  public exported weights; measure actual preprocessing/encoder/decoder stages
  and isolated normalization/ceil-pooling repairs on the unchanged fifty samples.
- [x] Clarify default-off cloud behavior and validate local-only startup, guards,
  checkpoint/backup workflows and zero backend requests on hosted CI.
- [x] Merge PR #1 after complete validation (23f1470); physical/App Review remain deferred.
- [x] Resume feature expansion with a guided connected worksheet and fifty
  fresh independently referenced mathematical problems, preserving unit/live
  CI, Pages and Vercel checks. PR #2 merged as 637b07e; final public deployment
  and build-23 TestFlight verification are tracked below.
- [x] Promote the proven handwriting runtime corrections only with matching
  platform binaries, checksums and regression evidence. Recognition quality and
  original training-checkpoint parity remain unresolved; the candidate model is
  unshipped. Published runtime 0.17.12 passes native/WASM/reference and app checks.
- [x] Upload signed build 23 and verify VALID, APPROVED and Public Beta
  IN_BETA_TESTING (37230996262 / 37231506974).
- [x] Verify final main Pages/Vercel deployments (37230602299 / 37230684265),
  including 789 runtime questions, 52 real UI questions and guided/cloud-off flows.
- [x] Verify the complete final-main Feature validation workflow (37230602280),
  including release/debug browser assertions and the populated web gallery.
  Physical iPhone/iPad checks and App Review remain deferred.

## Build-23 App Review preparation

- [x] Refresh review notes, release evidence and guided-workflow demonstration
  for build 23; record a pending physical iPhone/iPad checklist.
- [x] Replace unsupported 2560×1800 internal macOS capture size with real
  2560×1600 native renders; reject unsupported dimensions in the verifier.
  CI 37239843806 passes all 33 captures and 16 tool controls; four new Mac views
  are visually reviewed. All PR platform/unit checks and focused CI pass.
- [ ] Perform the deferred device checks and review/upload store screenshots
  before a future App Review submission.
- [~] Worksheet-first positioning for 4.3(a): the first-run tour opens on the
  live worksheet with a button that starts the guided a=3 example; Constraints,
  Sudoku and the 3D scene composer move into a collapsed Analysis "Labs"
  section (CrispSudoku is a separate app of the same account); STORE_LISTING.md
  leads with the worksheet loop and no longer advertises handwriting OCR. About
  gains "Our apps" (store/TestFlight links, mirrored from Brickwright). Needs
  hosted CI, refreshed store screenshots and the device session before any
  resubmission.
- [~] Sudoku is a solver explainer, not a game: `SudokuExplainer` records
  naked singles, hidden singles, guesses, contradictions and backtracks
  with the pencil marks after each step; the screen replays them with
  reasons, unit highlighting and solve statistics. The win check,
  celebration overlay and clear-to-start are removed. Before guessing it
  applies cage-sum combinations (Killer now explains too), locked
  candidates (pointing/box-line) and naked/hidden pairs and triples; removed
  candidates are crossed out and the cells reasoned from are outlined. A
  search tree draws every guess (dead ends red, solution path green) and
  jumps to the step on tap. Tests re-derive every step type independently,
  including brute-force cage checks and a forged-elimination control.
  12×12 and both Killer presets are now logic-only; AI Escargot still needs
  29 guesses (it requires techniques beyond triples).
- [~] Constraint replays say what the solve took: the propagation visualizer
  ends with decision/prune/dead-end/backtrack totals, "solved by propagation
  alone" when no decision was needed, and the three constraints that removed
  the most values (`CspTraceSummary`). The Magic square tab gains Visualize
  for 3×3 and 4×4; a 4×4 trace takes 280 steps, while a 5×5 one runs to the
  20,000-event cap and comes back truncated (the true total is not observable),
  so it would replay only a prefix. A Generate that returns no square now
  shows the solver error (or "No solutions.") and re-enables the button
  instead of silently doing nothing; a throwing solve is caught the same way.
  Hard-coded English icon semantics in the visualizer were removed in favour
  of the localized tooltips and captions.
- [~] The native screenshot gallery adds `sudoku-solver-explained-step` (AI
  Escargot at its first locked-candidates elimination, opened through
  Analysis > Labs); the verifier requires the scene and its caption. Run the
  gallery workflow before choosing store screenshots; uploading stays a
  separate authorized step.
- [x] Handwriting recognition work (O1/O2) is paused until after review: the
  listing no longer advertises it and 7/50 does not justify more vendor time
  now. The input stays available as an editable draft surface.

## Cloud feedback and handwriting diagnostics

- [x] Add accessible inline cloud feedback, narrow-screen scrolling/wrapping,
  safe errors and Close during requests; separate network progress from review.
- [x] Pass nine real-SDK widget groups and actual desktop/phone cloud GUI on a
  disposable Auth/PostgREST/PostgreSQL backend, with verified cleanup.
- [x] Pass all nine release-source workflows, 5,744 unit/widget tests (eight
  skips), 500 focused tests, 125 tooling controls and clean analysis.
- [x] Refresh 737-case Linux/WASM/Mac audits, both deployments and 33 native
  captures; visually review four populated graph/notepad views.
- [x] Upload signed 1.2.0 (22); verify VALID, APPROVED and Public Beta
  IN_BETA_TESTING without an App Review submission.
- [x] Measure expanded handwriting vocabulary and controlled decoder input
  normalization repair without changing production models or bridge.
- [ ] Establish full encoder/decoder reference parity and suitable trained,
  licensed weights: recognition remains 7/50 original and 0/50 candidate.
- [ ] Physical iPhone/iPad checks and resolution of Apple's App Review 4.3(a)
  finding remain pending. There is no Supabase project; cloud is optional and
  stays off by default. A configured two-device check applies only if chosen.

## Tenth independent mathematical audit

- [x] Freeze fifty fresh independent references at dfc778b before app outputs.
- [x] Preserve initial WASM 735/737, Mac 736/737 and incomplete native
  712/712 evidence with the overdetermined-system crash and missing report.
- [x] Repair exact linear-system routing/native shape safety and logarithmic
  endpoint divergence, retaining bounded positive/negative controls.
- [x] Pass hosted unit, runtime and actual UI/deployed checks.
- [x] Verify green GitHub CI checks on the actual final PR revision.
- [x] Refresh Apple evidence and external beta if production changes.

See [round-ten evidence](docs/round10-math-audit-50.md).

## Ninth independent mathematical audit

- [x] Freeze fifty fresh independent references at 3bc82de before app outputs.
- [x] Preserve initial native/WASM/Mac 684/687 and all prior 637 passes.
- [x] Repair electrical dimensions, standalone unit powers, grouped polynomial
  objectives and computed calculus badges with positive/negative controls.
- [x] Pass 687 runtime questions on Linux/WASM/packaged Mac, 5,714 units (eight
  skips), 470 focused tests, clean analysis and 92 final tooling controls.
- [x] Pass actual/deployed checks on both Pages/Vercel: 350 worksheet entries,
  26 incremental edit states, 14 statistics checks and two constraint checks.
- [x] Refresh 33 populated native Apple views; visually review four final
  graph/notepad captures and preserve bounded native-launch evidence.
- [x] Upload signed build 20 after all gates; verify VALID processing, APPROVED
  beta review and Public Beta IN_BETA_TESTING without App Review submission.

See [round-nine evidence](docs/round9-math-audit-50.md).

## Eighth independent mathematical audit

- [x] Freeze fifty fresh references at 26c751e before app outputs.
- [x] Preserve initial native/WASM/Mac 47/50 results and unchanged prior 587
  passes; trace four distinct failed questions.
- [x] Fix factorial expressions, normal accuracy/tails, compound unit grammar
  and complex-coefficient quadratic solving with positive/negative controls.
- [x] Pass 637 accumulated runtime questions, 5,677 units/eight skips, 433 focused
  regressions and 77 tooling controls; actual Pages/Vercel checks pass 284 entries,
  26 edit states and ten statistics checks.
- [x] Refresh 33 native Apple views; visually review four populated captures.
- [x] Upload signed build 19; verify Apple VALID, beta APPROVED and Public Beta
  IN_BETA_TESTING after all gates, without an App Review submission.

See [round-eight evidence](docs/round8-math-audit-50.md).

## Seventh independent mathematical audit

- [x] Freeze fifty fresh references before app outputs; preserve initial Linux
  34/50, packaged macOS 33/50 and WASM 31/50 findings unchanged.
- [x] Repair complex branches/conjugation, original equation holes, logarithmic
  endpoint integration, irrational poles and polynomial absolute-value calculus.
- [x] Preserve exact scientific constants/matrix cells, readable singular errors,
  stable statistical tails and shared erg/atm dimensions with negative controls.
- [x] Repair scientific worksheet badges/dependencies/substitution/function
  templates and recognize builtin conjugation.
- [x] Pass 5,648 unit/widget tests (eight skips), clean analysis, 404 focused
  regressions, release/debug browser, four performance gates and twelve web views.
- [x] Pass all 587 runtime checks on Linux, WASM and packaged macOS at b299ab1.
- [x] Pass immutable-bundle production parity, all 64 tooling controls and
  corrected actual desktop/phone worksheets/statistics (54 new entries/four
  edits/eight statistics checks).
- [x] Pass cumulative Pages/Vercel checks: 587 runtime cases, 214 worksheet
  entries, 22 binding edits and eight statistics checks on each deployment.
- [x] Capture 33 final-source populated iPhone/iPad/native macOS views; visually
  review four selected graph/worksheet images.
- [x] Upload signed build 18 after live gates; verify Apple VALID, external beta
  APPROVED and Public Beta IN_BETA_TESTING without App Review submission.

See [round-seven evidence](docs/round7-math-audit-50.md).

## Sixth independent mathematical audit

- [x] Freeze fifty fresh hand-derived references and preserve initial native/macOS
  39/50 and WASM 40/50 findings without changing expected answers.
- [x] Repair exact rounding, finite extreme statistics, degree aliases and bounded
  nonlinear objectives, with shared numeric/constraint regression controls.
- [x] Add multivariate cancellation with source domains, convergent endpoint
  integration, squeeze proofs and shared point/Taylor cusp guards.
- [x] Repair worksheet series routing, canonical Taylor output and shared
  polynomial variable preservation; prove coefficient-only Taylor expansions.
- [x] Validate all 537 accumulated runtime cases on native Linux, WASM and
  packaged macOS; actual browser paths pass 160 entries, eighteen binding-edit
  states and four statistics-screen checks.
- [x] Pass 5,599 unit/widget tests (eight skips), 52 tooling checks, clean analysis,
  355 focused regressions, release/debug browser checks, four performance gates,
  twelve web-gallery scenes and deployed Pages/Vercel checks.
- [x] Capture 33 populated native iPhone/iPad/macOS screenshots at the final source;
  visually review four selected graph/notepad images.
- [x] Upload signed validated build 17; confirm VALID processing, APPROVED beta
  review and Public Beta IN_BETA_TESTING without an App Review submission.

See [round-six evidence](docs/round6-math-audit-50.md).

## Fifth independent mathematical audit and build 16

- [x] Freeze 50 fresh hand-derived references and preserve identical 49/50
  initial findings on Linux, WASM and packaged macOS.
- [x] Add bar pressure conversion with prefixes/compound dimensions, eleven
  focused controls and a live unit/global-name collision check.
- [x] Correct only the misleading English TestFlight beta description after
  52 hosted tooling tests; preserve custom notes/other locales and build-15 beta.
- [x] Preserve the live global-x solve failure from an immutable green build;
  protect solve/differentiation/indefinite-integral formal variables, with twelve
  unit controls and six additional runtime fixtures, including badge-only
  refresh after incremental binding edits without extra CAS calls.
- [x] Validate all 469 accumulated runtime cases, 5,536 unit/widget tests
  (eight skips), 124 actual desktop/phone entries and fourteen binding edit
  states, release/debug browser, galleries, Pages and production Vercel.
- [x] Upload signed build 16: release CI `37105698802` passes privacy/version
  and identical-source validation, upload, Apple VALID and Internal Testers
  assignment. External CI `37106359044` confirms APPROVED and Public Beta
  IN_BETA_TESTING for source `1afa020`.

See [round-five evidence](docs/round5-math-audit-50.md). Physical checks remain
in a separate session; the earlier App Review finding remains unresolved.

## Fourth independent mathematical audit and build 15

- [x] Draft 50 fresh references before runtime output; preserve identical
  46/50 initial findings on Linux, WASM and packaged macOS.
- [x] Implement exact perfect-square rational roots, centered/scaled linear
  regression and dimension-aware compound unit targets; add 22 focused controls.
- [x] Fix worksheet unit/limit lexical scope and immediate graph-bounds application;
  add scope/parser/widget regressions and three further runtime controls.
- [x] Validate all 413 runtime cases, 5,511 unit/widget tests (eight skips),
  82 actual desktop/phone worksheet entries, release/debug browser, performance
  and galleries on hosted CI, macOS, Pages and Vercel.
- [x] Upload signed build 15 after validation: Apple VALID, Internal Testers
  assigned, external beta APPROVED and Public Beta IN_BETA_TESTING. Release /
  external CI: `37099298115` / `37099901727`.

See [round-four evidence](docs/round4-math-audit-50.md). Physical checks remain
in a separate session, and beta approval does not resolve App Review 4.3(a).

## Third independent mathematical audit and build 14

- [x] Draft 50 fresh algebra/calculus and numeric/statistics/units/constraint
  problems before inspecting previous fixtures; preserve the initial 46/50 findings.
- [x] Fix removable-hole integration, undefined constant-response regression R²,
  microlitre prefixes and bounded integer-polynomial constraint routing.
- [x] Pass 360 accumulated runtime checks on Linux, WASM, packaged macOS,
  Pages and Vercel; pass 5,478 unit/widget tests with eight documented skips.
- [x] Pass 64 actual desktop/phone worksheet entries, release/debug browser,
  real mobile touch tracing, performance gates and the populated web gallery.
- [x] Upload signed build 14 with the latest calculation fixes; Apple processing
  is VALID, internal assignment is confirmed, and external beta review is APPROVED
  with Public Beta IN_BETA_TESTING. Release/submission CI: `37094979914` / `37095571010`.

See [round-three evidence](docs/round3-math-audit-50.md). Physical iPhone/iPad
checks and the earlier 4.3(a) App Review finding remain open.

## Second independent mathematical audit and native screenshots

- [x] Draft another 100 independent references using two agents, plus four crash, three provenance
  and three integral-binding controls; retain initial 93/100 WASM findings and both native crash reports.
- [x] Fix exact remainders/powers, singleton sample deviation, derived/compound
  units and safe substitution/FTC/logarithm evaluation with honest provenance.
- [x] Preserve uncertainty through worksheet dependencies and keep definite
  integral variables local, with exact reactive rational bounds.
- [x] Pass 310 accumulated checks on Linux CLI, WASM and packaged macOS, and
  5,446 unit/widget tests; fifteen further real UI controls pass desktop/phone.
- [x] Complete focused analysis, release/debug browser, performance and Pages/Vercel checks.
- [x] Capture and verify 11 populated native scenes each for iPhone, iPad and macOS.

See [round-two evidence](docs/round2-math-audit-100.md). Physical checks are
still deferred; these changes are included in externally approved TestFlight build 14.

## Additional mathematical audit

- [x] Independently draft and exercise 100 further problems; preserve references,
  initial failures and an explicit unsupported reactive-reassignment request.
- [x] Fix precision, rational solving, limits, signed units, repeated CSP factors,
  power precedence, domain/provenance and exact-fallback coefficient bounds.
- [x] Validate 200 runtime checks each on Linux CLI, WASM and packaged macOS;
  pass full analysis and 5,367 unit/widget tests. Eleven actual worksheet problems
  pass desktop/phone entry and reload checks, retaining eight screenshots.
- [x] Pages/Vercel pass all 200 runtime checks, desktop/phone worksheet controls,
  handwriting, import/export, recovery/history and galleries.
- [x] Pass broader release/debug browser/performance/gallery checks after correcting capture
  geometry, host-specific dialog selectors and fixture-server readiness.

See [the complete audit and limitations](docs/new-math-audit-100.md).
These changes are included in externally approved TestFlight build 14; physical
Apple checks remain deferred.

## October follow-up release and workspace improvements

Execute in the requested order, with unit and live CI validation at every stage.
Deploy previews to GitHub Pages and Vercel and test both with Playwright.
Physical iPhone/iPad testing is deferred to a separate session.

0. [~] Apple: build 13 replaces rejected build 12 (ITMS-90683), with
   photo/camera purpose strings and a signed-bundle privacy gate. Release CI
   `37028331142` passed: uploaded, Apple VALID, assigned to Internal Testers.
   External beta review submitted at 16:17 UTC; CI `37032322549` confirms
   initially WAITING_FOR_REVIEW with Public Beta assignment. Read-only CI
   `37092308470` on October 3 confirms beta review APPROVED and both internal/
   external IN_BETA_TESTING. Build 14 now includes the newer math fixes: release CI
   `37094979914` passes signing, privacy/version and production-source validation;
   submission CI `37095571010` confirms external APPROVED and Public Beta
   IN_BETA_TESTING. Build 15 includes the fourth audit and scope/graph fixes:
   release CI `37099298115` and external CI `37099901727` confirm VALID,
   APPROVED and Public Beta IN_BETA_TESTING. Build 16 includes the fifth audit
   and formal-scope/badge fixes: release CI `37105698802`, external CI
   `37106359044`, VALID, APPROVED and Public Beta IN_BETA_TESTING for source
   `1afa020`. Public beta is available.
   Address 4.3(a) with truthful review evidence;
   final App Review follows the improvements and separate device tests.
1. [x] Result provenance: identify exact/approximate results and computation
   methods, explain unsupported or unchanged transformations, retain AI review.
2. [x] Large documents: incremental recalculation, cancellable batches and
   clear progress; 500/2,000-row comparisons, release/debug CI and deployed
   Pages/Vercel Playwright passed for `911f035`.
3. [x] Apple workflows: iPad keyboard/navigation and multitasking layouts,
   Files document integration and Shortcuts.
4. [x] Shared worksheets: export calculations, graphs and value tables with
   consistent layouts and an export preview.
5. [~] Document history: checkpoints, comparisons, restore and portable
   backups pass unit and desktop/phone live checks. Runtime cloud setup,
   revision conflict checks and database owner isolation are implemented/tested;
   hosted disposable Auth/PostgREST checks now pass five real SDK scenarios,
   including competing sessions and sign-out. The same hosted workflow adds
   actual two-context GUI coverage, wrong-password recovery, accessible inline
   feedback and both Close actions. Nine real-SDK widget groups verify error,
   signup, cancellation and pending-request behavior; see `docs/workspace-backups.md`.
   No Supabase project exists. Cloud stays off by default; real-project and
   physical two-device verification are optional future work if cloud is chosen.
6. [~] Handwriting: visible ink/dots, provider selection, consent and editable
   review pass unit/live checks. The real 50-human-sample benchmark gives only
   7/50 exact PosFormer transcriptions, 0/50 for BTTR/HMER.
   Actual pinned vocabulary cannot emit 27/50 frozen reference strings;
   paired encoders retain the same seven matches with 22 differing outputs.
   An expanded-vocabulary candidate can represent 49/50 references but scores
   0/50. A controlled native decoder input-normalization repair passes numerical
   controls while recognition stays 7/50 and 0/50 respectively. Neither candidate
   nor diagnostic bridge is promoted. See `docs/handwriting-quality-findings.md`.
   Full encoder/decoder reference parity, matching checkpoints and better trained
   weights/GPU work remain pending; reliable recognition is not established.
7. [x] Fresh independent 50-problem audit: close exact-integer, matrix,
   rational-domain, Student-t, CSP/web and older-Apple linear-system gaps.
   Both original and fresh corpora pass 50/50 on Linux, packaged macOS and
   deployed WASM on Pages/Vercel for `34bb88f`. See
   `docs/fresh-workflow-audit-50.md`.

Additional validation: all four 50-task audit gaps are closed. Native Linux and
browser WASM each pass 50/50 with zero failures or unsupported cases in
[run 36995303162](https://github.com/CrispStrobe/CrispMath/actions/runs/36995303162).
The packaged macOS release app also passes 50/50 with its sandbox enabled.
The pinned Linux bridge provides real factoring, rational cancellation and
series; older Apple libraries compute exact Taylor coefficients through native
symbolic differentiation. Worksheets support inline functions with dependency-aware calls and
linked graphs. Pages and Vercel also enforce this strict audit after deployment.
See `docs/workflow-task-audit.md`. The later independent fresh corpus and
ordered feature work are tracked above. Physical iPhone/iPad, actual Siri/Files
provider checks, a real sync backend and Apple's 4.3(a) decision remain open.

## October release and workflow improvements

Execute in this order, with unit and live validation at each stage:

1. [x] Release candidate: review PR, pin dependencies, validate clean installation,
   legacy-data upgrade and saved-document restoration; produce candidate artifacts.
2. [x] Measure startup, calculation, graph interaction and large-notepad edits
   across representative browser profiles, retaining reproducible reports.
3. [x] Score a real configured AI model and broaden OCR image/font/fraction tests.
4. [x] Improve mobile entry, linked-variable editing, loading/error recovery,
   and accessibility through the complete enter → graph → inspect → save flow.
5. [x] Extract focused components from large state/screens, enforce translation
   coverage and retain packaged-runtime regression checks.

## Product follow-ups after the September 2026 performance work

Implemented in the requested order on `feat/graph-workspace-ux`; unit tests
and individual live browser checks have passed for all five features. Provider
contract tests use an explicit fixture. Real-model scoring is recorded above and
in `tool/inference_baseline.json`: the tested small AI model and printed OCR
model do not establish reliable automatic answers or handwriting recognition.

- [x] **Graph tracing and a value table.** Tap or drag along a curve to inspect
  coordinates; generate values over a chosen interval and copy/export them.
  Reuse compiled numeric expressions and sampled geometry. Undefined points
  and discontinuities must remain explicit. Validate on touch and keyboard.
- [x] **Linked notepad and graph workspace.** Turn a notepad result or function
  into a graph, keeping its variables and parameter changes connected.
  Make the source expression and scope visible. Reuse existing documents,
  function slots and adaptive navigation instead of adding another
  independent storage format.
- [x] **Searchable actions.** A command palette for plotting, solving,
  differentiating, unit conversion and opening modules. Build on the existing
  localized function reference and module navigation; support keyboard
  shortcuts and a discoverable mobile entry point.
- [x] **Graph navigation UX.** Fit-to-data, editable axis bounds, clearer
  function validation and empty-range explanations. Retain plot state when
  opening analysis and provide reversible graph edits.
- [x] **Finish optional AI inference before expanding its UI.**
  Native and web now send input-dependent requests to the configured provider,
  with cancellation, timeout, retry and an editable CAS-expression preview.
  The canned ONNX responses and unused runtime dependencies are removed.
  Configuration and successful response states are distinct. The real-provider
  corpus and its measured limitations are recorded in `tool/inference_baseline.json`.

Measure task completion (enter → calculate → inspect/plot → save/share),
misleading-result reports and time spent finding a function before expanding
into more unrelated modules. Feature implementation should be scoped separately
from the completed performance changes.

---

## Strategic context (June 2026)

**Five paradigms** in the 2026 calculator category: (1) OS-bundled
calculator+notes, (2) notepad/natural-language, (3) AI math
solvers, (4) graphing, (5) scientific/power-user.

**CrispMath's position**: competitive-to-ahead on scientific/power-user
with unique CAS+CSP+stats+units+cross-platform breadth. Behind on
input paradigm (notepad shipped June 2026) and AI (CrispAssist shipped).

**The bet**: notepad mode + CrispAssist reposition CrispMath from
"strongest engine nobody knows about" to "only CAS-grade calculator
with a 2026 input surface."

---

## CAS depth roadmap (July 2026)

Goal: close the gap between CrispMath's symbolic core and what users
of professional CAS software expect. The breadth story (units, dates,
stats, number theory, linear algebra, plotting, notepad) is already
competitive; the depth gaps are simplification, integration, series,
ODEs, systems, and inequalities. Ordered stages C1–C4 (numbering kept
separate from the app-worklist tiers below).

**Ground truth (verified 2026-07-04).** `simplify` and `factor` are
*real* since bridge `59ba08c` / math-stack `9b4b3c0c`: simplify =
SymEngine `simplify()` + univariate rational cancellation; factor =
FLINT `fmpz_poly_factor` (univariate ℤ) + `fmpz_mpoly_factor`
(multivariate, native only — aborts under wasm32, gated). `integrate`
never touches SymEngine (no C-API binding; the engine-side
implementation is the pure-Dart StepEngine rule walker + Simpson
fallback). No series/taylor binding, no ODE solver, no symbolic
system solver, no inequality solver.

### C1 — Truthfulness + verified regression corpus

- [x] **Stale-claim sweep.** Code comments describing simplify/factor
  as expand-aliases updated to the real wrapper behavior (2026-07-04).
- [x] **CAS regression corpus.** 58 expression → operation → expected
  cases, every expected value certified by an independent open-source
  CAS (`tool/cas_corpus_verify.py`, SymPy). Two runners: pure-Dart
  subset in `flutter test`, full corpus against native SymEngine via
  `integration_test/cas_corpus_native_test.dart -d macos`. Found and
  fixed two real bugs on day one (near-integer truncation in 7 result
  formatters; SymbolicLimit blind to complex-formatted evaluate
  output). Known gaps are enforced expected-failures (`knownGap`).
  Details in HISTORY.md 2026-07-04.
- [x] **Honest capability signaling.** Result evidence identifies numerical
  integration/fallbacks, unknown precision, unsupported operations and unchanged
  transformations; unit and actual browser controls assert those distinctions.
  Independent audits preserve original-domain exclusions and exact requests.
  English beta metadata now distinguishes core local calculations from optional
  connected services; metadata-only CI `37100740297` verifies the correction.

### C2 — Bind what SymEngine already has (needs xcframework rebuild)

- [x] **`series` / `taylor`.** Landed 2026-07-04: wrapper
  `flutter_symengine_series` (math-stack feat/series-linsolve), bridge
  1.4.0 `series()` + `hasSeries`, engine + calculator dispatch
  (`taylor(f,x,x0,n)` / `series(f,x,n)`), function reference (4
  locales), 5 SymPy-certified corpus cases. Web parity landed later
  the same day (WASM exports + export-probing bridge 1.5.0).
- [x] **`linsolve`.** Landed 2026-07-04 alongside series:
  `linsolve(eq1; eq2, x, y)` (alias `solvesys`), exact symbolic
  solutions in symbol order, 3 corpus cases. Web parity same day.
- [x] **Binary-function FFI table — closed as unnecessary.** The
  SymEngine parser already handles atan2/log(x, b)/etc. through the
  `evaluate` path, so dedicated FFI entry points add nothing. The
  empty table stays as-is.
- [ ] **Re-enable disabled backends** in math-stack: WITH_LLVM (fast
  repeated numeric eval for plotting), WITH_ARB (rigorous ball
  arithmetic). WITH_ECM/PRIMESIEVE only if the ~90-bit factorint cap
  starts to bite.

### C3 — Grow the pure-Dart mathematics (no native rebuild)

- [~] **Rational-function integration.** Landed 2026-07-04
  (`lib/engine/rational_integrator.dart`): polynomial part + Yun
  squarefree decomposition + Bézout power reduction (Hermite) + exact
  log/atan/log-quotient terms over linear and quadratic ℚ-irreducible
  factors (FLINT factoring natively, RRT fallback headless/web). Exact
  ℚ arithmetic throughout. Rothstein–Trager (rational-root case) added
  2026-07-04: ∫D'/D = log D and c·log terms over irreducible
  denominators of ANY degree (∫(3x²+1)/(x³+x+1) = log(x³+x+1)), via
  res_x(A−t·D', D) + rational roots. 10 SymPy-certified corpus cases.
  Non-goal (documented): the fully-algebraic RootSum tail.
- [~] **ODE solving, education subset.** Constant-coefficient core
  landed 2026-07-04 (`lib/engine/ode_solver.dart`): `dsolve(a*y'' +
  b*y' + c*y = q)` — characteristic roots (distinct/double/complex,
  exact surds), undetermined coefficients for polynomial/exp/trig
  right-hand sides incl. exp+poly resonance; `y' = f(x)` delegates to
  integrate. 8 SymPy-certified corpus cases (residual substitution
  check), 14 unit tests, function reference EN/DE/FR/ES. Separable /
  variable-coefficient first order landed same day: y' = f(x)·g(y)
  with rational g via the rational integrator (explicit for g = y —
  incl. power-law C1·x^k — g = y², g = 1/y; implicit otherwise, e.g.
  logistic). Linear first-order integrating-factor also landed:
  y' + p(x)·y = q(x) → μ = exp(∫p), y = (∫μq + C1)/μ, tractable
  education case p = k/x (μ = x^k). Bernoulli
  y' + p·y = q·y^n (n≥2) also landed: v = y^(1-n) reduction to the
  linear/constant path via a recursive solve(), giving explicit forms
  (y' + y = y^2 → y = 1/(C1*exp(x) + 1); n=3 → 1/sqrt(…)). Exact ODEs also
  landed: M(x,y) + N(x,y)·y' = 0 with ∂M/∂y = ∂N/∂x → the implicit
  potential F(x,y) = C1 (bivariate term-map arithmetic). Still open:
  non-elementary integrating factors (p polynomial), trig resonance,
  step-by-step traces.
- [x] **Polynomial inequality solving.** Landed 2026-07-04:
  `solve(x^2-4>0)` → `x < -2 ∨ x > 2` (also bare input, unicode ≤/≥,
  exact surd endpoints, ≠/point/ℝ/∅ cases). Exact roots via native
  solve or SymbolicWeb + sign sampling — works on every platform.
  `lib/engine/inequality_solver.dart`, 8 SymPy-certified corpus cases.
- [~] **Identity simplification pass.** Core trig identities now
  handled NATIVELY (bridge 1.4.2 ships the C++ rewrite engine:
  Pythagorean, double angle, power reduction, secant form — it had
  been committed 2026-05-31 but never compiled; fixed + shipped
  2026-07-04). Still open: angle sums/half angles, log/exp rules,
  radical denesting (Dart layer), and web parity.

### C4 — Platform + surface parity

- [x] **Arbitrary precision on web.** Verified live 2026-07-04: the
  full-capability WASM (GMP/MPFR/MPC/FLINT, shipped 2026-05-31) already
  serves `evalf`/`cevalf`, isprime/factorint/modpow/…, and Bessel in
  the browser — the June loader race had been masking it. Banner +
  readme claims corrected. Remaining web gap: multivariate factor.
- [~] **User-defined functions V2.** Landed 2026-07-04: multi-letter
  names + multiple parameters — `dist(a, b) = sqrt(a^2 + b^2)`, typed
  directly or via the dialog, inlined by the preprocessor with
  simultaneous positional substitution + arity checks. Legacy
  single-param definitions load unchanged (`paramVar` compat getter,
  legacy `v` JSON key). Piecewise bodies landed 2026-07-04:
  `f(x) = piecewise(x<0, -x, x)`, folded at call time
  (`tryFoldPiecewise`) — the N-branch generalization of the existing
  `if(...)` fold.
- [~] **Plot types.** Parametric (x(t), y(t)), polar r(θ), and
  implicit F(x,y)=0 (marching squares) 2D modes landed 2026-07-04
  (`lib/engine/plot_types.dart` + graphing-screen mode selector).
  Still open: contour lines / hidden-surface in the 3D surface view.

**Non-goals** (documented so nobody starts them casually): a complete
decision-procedure integrator (Risch), Gröbner-basis general
polynomial-system solving, a full assumptions facility, and the
algebraic-RootSum tail of rational integration (irreducible deg≥3
denominators with non-rational log coefficients). These are
multi-year CAS-team projects; for queries beyond the local engine,
CrispAssist remains the escape hatch (as verifier/frontend).

### C5 — Remaining worklist (ordered, agreed 2026-07-04)

The user's chosen order for finishing the roadmap. Do them in sequence;
each ships as its own arc (feature branch → SymPy-certified corpus /
tests → full suite → merge → CI green) from `PRIVATE_OPERATOR_ARCHIVE`.

1. [x] **Exact ODEs.** Landed 2026-07-04. `M + N·y' = 0` with
   ∂M/∂y = ∂N/∂x → implicit potential `F(x,y) = C1`, all on a bivariate
   term map (exact ℚ arithmetic, no engine round-trips). Corpus verifier
   generalized to a total-derivative check for implicit solutions.
2. [x] **Plot types.** Landed 2026-07-04. Parametric / polar / implicit
   modes via a segmented selector; pure-Dart samplers in
   `plot_types.dart` (implicit = marching squares), drawn in the same
   transform as the cartesian functions. Verified in-app (web).
3. [x] **LRT — clean subset.** Rothstein–Trager rational-root case
   landed 2026-07-04: ∫D'/D = log D and rational c·log terms over
   irreducible denominators of any degree. The algebraic RootSum tail
   is reclassified a NON-GOAL (unverifiable, education-inappropriate;
   numeric definite integration covers the practical need).
4. [x] **Piecewise UDF bodies.** Landed 2026-07-04. `piecewise(cond1,
   val1, …[, else])` folded at call time by `tryFoldPiecewise` (the
   N-branch generalization of the existing `if(...)` fold): after UDF
   inlining, conditions evaluate through the engine and the first true
   branch is selected. The design risk (evaluation-time conditionals)
   was resolved by reusing the if-fold machinery rather than a new
   piecewise lowering.

### C6 — Reachability + pedagogy (post-C5)

- [x] **Discoverability.** Worked-examples gallery + function-reference
  examples for the new features; stale dsolve locales fixed (2026-07-04).
- [~] **Step-by-step traces.** `dsolve` constant-coefficient trace
  landed 2026-07-04 (`ode_steps.dart`): characteristic equation → roots
  (distinct/double/complex classification) → homogeneous solution →
  (particular) → general solution, surfaced via the history-row steps
  affordance (StepsDialog), final line taken verbatim from OdeSolver so
  it can't disagree. Still open: rational-integrator steps
  (quadratic/atan + Rothstein–Trager), and first-order-form traces
  (separable / integrating-factor / Bernoulli / exact).

---

## Constraint (CSP) module roadmap (July 2026)

The Analysis-hub "Constraints" module wraps `dart_csp` (pub.dev ^2.2.0)
behind a line-based mini-DSL, a FlatZinc tab, a MUS "Explain" panel, and
an AC-3/GAC propagation step-visualizer. Round 108 (2026-07) widened the
DSL to most of `dart_csp`'s global-constraint surface. What's left is
mostly *new problem classes* that each want their own result
visualization — the reason they're staged rather than shipped.

### C7 — DSL breadth (mostly done, Round 108)

- [x] **Logic combinators** — `atLeast/atMost/exactly(k, name=value, …)`
  and `implies(a=1, b=2)` over reified conditions. Unlocks logic-grid /
  Einstein-zebra deduction riddles. Worked example `logicGrid`.
- [x] **Global cardinality** — `gcc(vars; v=count, …)`, `among(vars;
  values=…; count=c)`, `nvalue(vars; count=c)`. Rostering + chromatic
  number. Worked examples `nurseRostering`, `chromaticNumber`.
- [x] **Regular shift-rule** — `atMostInARow(vars; value=v; max=k)`,
  compiled to a small DFA via `addRegular`.
- [x] **Symmetry breaking** — `valuePrecedence(vars; order=…)`.
- [x] **Relational** — `table(vars; (…), (…))` (allowed tuples /
  compatibility matrices) and `element(idx; list=…; value=v)` (0-based
  indexed lookup, composes with minimize/maximize). Worked example
  `menuPairing`.
- [x] **Discoverability** — all 11 operators surfaced as help-mode
  Function-Reference chips with de/fr/es descriptions + example hints;
  6 worked examples across the puzzle classes.

### C8 — New problem classes (staged; each needs a visualization)

Ordered by value-for-effort. The gating cost is the **result rendering**,
not the solve — each returns a shape the current "wall of `x = 3`" text
display can't do justice.

- [x] **Soft constraints / MaxCSP** — `declareSoft` /
  `maximizeSatisfaction` for over-constrained problems ("satisfy as many
  preferences as possible"). *Done (round 110, C8):* `soft(weight): x =
  5` DSL keyword reifies a comparison (`x OP c` for `= != < <= > >=`, or
  `x = y`) to a 0/1 indicator, calls `declareSoft`, and routes the whole
  program through a new MaxCSP branch in `solveDiophantine` that runs
  `maximizeSatisfaction` instead of enumerating. Rejected in combination
  with `minimize`/`maximize` (two objectives). New result metadata
  (`softResults` + `satisfiedWeight`/`totalWeight`). *Viz:*
  `_SoftConstraintPanel` — a satisfaction-score header with a progress
  bar over the preference list, satisfied ones green with a check /
  violated ones struck through. Ships with a `shiftPrefs` gallery
  example, a `soft` Function Reference entry + help chip, de/fr/es i18n
  (incl. a parametric `constraintsSoftScore`), and engine tests.
- [x] **Set variables** — `addSetVariable` / `addSubset` /
  `addSetCardinality` / `addSetDisjoint`; team / committee selection.
  Returns `Set` values, a genuinely new result type. *Done (round 111,
  C8):* `set S from lo..hi` declares an integer-universe set variable;
  `card(S) = k` / `<= k` / `in a..b`, `subset(A,B)`, `disjoint(A,B)`,
  `setEquals(A,B)`, `S contains e`, `S excludes e` shape it. A new
  `setVariables` param on `solveDiophantine` re-materialises the 0/1
  indicators into `Set` values and threads `setVarNames` +
  `setSolutions` (aligned with `solutions`) to the result; rejected in
  combination with `minimize`/`maximize`/`soft`. *Viz:* `_SetSolutionView`
  chip clusters — one labelled cluster per set var per solution, `∅` for
  the empty set, capped at 8 rows. Ships with a `committee` gallery
  example, a consolidated `set_var` Function Reference entry (four help
  chips point to it), de/fr/es i18n, and engine tests.
- [x] **`circuit` / `subcircuit` (TSP / routing)** — a single Hamiltonian
  tour over successor variables. Graph-theory curriculum. *Done (round
  109, C8):* `circuit(next0, next1, …; labels=…)` / `subcircuit(…)` DSL
  keywords → `addCircuit` / `addSubcircuit`; successor vars + optional
  node labels + the sub flag threaded to `DiophantineResult.circuit*`.
  *Viz:* `_TourChart` / `_TourPainter` — nodes on a circular layout,
  directed arrow edges `i → next[i]`, subcircuit self-loops drawn
  dimmed. This is the **reusable node-graph widget** the C9
  constraint-network view builds on. Ships with a `deliveryRoute`
  gallery example, a `circuit` Function Reference entry + help chip,
  de/fr/es i18n, and engine tests.
- [x] **`diffN` (2D packing / tiling)** — non-overlapping rectangles.
  *Done (round 108, C8):* `diffN((x,y,w,h), …)` DSL keyword →
  `addDiffN`; container size inferred from coordinate domains and
  threaded to `DiophantineResult.packing*`. *Viz:* `_PackingChart` /
  `_PackingPainter`, the planar sibling of `_GanttChart`, draws each
  placed rectangle to scale (origin bottom-left) with a per-item
  colour and a `w×h` caption. Ships with a `packing` gallery example,
  a `diff_n` Function Reference entry + help chip, de/fr/es i18n, and
  engine tests.
- [x] **Min-conflicts local search** — `solveWithMinConflicts` for large
  / loosely-constrained instances (big N-queens, timetabling). *Done
  (round 113, C8):* min-conflicts is added as the final row of the
  search-strategy comparison table — a different solver *family* measured
  in `iterations` (the backtracking counters read `·`), fixed-seed for
  stable re-runs. This delivers the "local search vs backtracking"
  contrast in one table. `SearchStrategyStat` gained `iterations` +
  `isLocalSearch`; the fewest-decisions star only competes among
  backtracking rows. de/fr/es (Iterations column) + engine tests. *Note:*
  the animated per-iteration conflict chart isn't feasible — dart_csp's
  `solveWithMinConflicts` exposes no per-step callback, only the final
  iteration count.
- [x] **Search-strategy selector** — expose `getSolutionWithRestarts`
  (Luby), `…WithDomWdeg`, `…WithActivity` (VSIDS), `…WithImpact`.
  *Done (round 112, C8):* a "Compare strategies" button on the DSL tab
  re-solves via `solveDsl(…, compareStrategies: true)`, which runs the
  program under all five heuristics on a freshly-built problem (the
  build was extracted into `_buildCspProblem`, shared with
  `solveDiophantine`), reading each run's `SolverStats` via
  `problem.lastStats`. *Viz:* `_StrategyStatsTable` — a per-heuristic
  table of decisions / backtracks / propagations / wall-clock, starring
  the fewest-decisions winner (decision counts are the stable signal;
  wall-clock is shown but JIT-noisy). Skipped for set / soft / objective
  programs (different solve modes). de/fr/es i18n + engine tests.
- [~] **LNS** — `lnsMinimize` / `lnsMaximize` for near-optimal large
  optimization. **Evaluated round 117, not surfaced.** A working
  integration was prototyped (an LNS-vs-exact contrast behind the
  "Compare strategies" button on optimization programs), but on the
  problem shape this DSL produces — a linear objective bound to a single
  `__obj__` aggregator variable — dart_csp's LNS never improves on its
  initial feasible solution: its destroy/repair sub-solve is
  feasibility-based, so for a `maximize` it even reports the *worst*
  objective as "final" (verified across 4 seeds × improving /
  late-acceptance / 0.2–0.6 destroy fractions). Shipping that would read
  as a bug, not a lesson. LNS shines on large models where the objective
  couples locally to the destroyed variables — not the small,
  aggregator-objective instances here — so the integration was reverted.
  Revisit if the DSL grows genuinely large optimization problems.

### C9 — Cross-cutting visualizations & infra

- [x] **Constraint-network graph** — a structural view of any DSL
  program: variables as nodes, constraints as (hyper)edges, drawn before
  solving. *Done (round 113, C9):* `CspSolver.analyzeDslStructure` does a
  two-pass parse (collect declared `vars:`/`set` names, then attribute
  each line to the declared names it mentions), returning a `DslStructure`
  (variables + set-var flags + per-constraint variable lists). *Viz:*
  `_ConstraintGraph` / `_ConstraintGraphPainter` — a factor graph on the
  `_TourChart` circular-layout foundation: variable nodes (set vars as
  rounded squares), binary constraints as direct edges, n-ary as a small
  factor node wired to each variable, unary as a dot on the node. A "Show
  structure" button on the DSL tab renders it (synchronous, no solve).
  de/fr/es i18n + engine tests. *Future:* highlight the edge being revised
  during the propagation step-trace.
- [x] **Graph-colouring render** — for `nvalue`/`!=` colouring problems,
  draw the graph with each node filled by its solved colour. *Done (round
  114, C9):* `solveDsl` collects binary `!=` edges among declared
  variables (explicit lines + `allDifferent` expansion, de-duplicated)
  into `DiophantineResult.colorEdges`. *Viz:* `_ColorGraph` /
  `_ColorGraphPainter` draw the network on the circular layout with each
  node filled by a qualitative palette colour indexed by its solved
  value; header reports node + colour counts. Suppressed when the bespoke
  Australia/Germany schematic maps already handle the solution. de/fr/es
  i18n + engine tests.
- [x] **Propagation trace for the Diophantine + Cryptarithm tabs** — the
  step-visualizer was wired only for the DSL and Sudoku tabs. *Done
  (round 115, C9):* both tabs now have a "Visualize" button. The
  Diophantine tab converts its form into an equivalent DSL program (one
  `vars:` line per variable so per-variable ranges survive) and reuses
  `traceDsl`; the Cryptarithm tab gets a new `traceCryptarithm` that
  builds the labelled letter/allDifferent/leading-zero/digit-place model
  and runs it through a shared `_traceBuiltProblem` tail (extracted from
  `traceDsl`). Both feed the existing `PropagationVisualizer`. Engine
  tests + reused widget tests.
- [x] **Off-thread DSL solve + cancel** — the generic DSL solve ran
  in-process and froze the UI on a heavy program. *Done (round 118, C9):*
  `CspSolver.solveDslInBackground` runs the **whole** parse-and-solve on
  a spawned worker isolate (Sudoku's advanced-hint pattern) — which
  sidesteps the anticipated overlay-spec refactor entirely: the only
  payload crossing the port is the program *string* (in) and the
  `DiophantineResult` (out — plain data incl. materialised set `List`s),
  never the unsendable overlay closures, since those are built and
  consumed inside the worker. Returns `(result, cancel)`; `cancel` kills
  the worker (dart_csp's search isn't interruptible mid-run). The DSL tab
  routes both Solve and Compare-strategies through it and shows a Cancel
  button while a solve is in flight; a cancelled solve leaves the prior
  result intact. Web has no isolates, so it degrades to an in-process
  solve with a no-op cancel. de/fr/es Cancel string + engine tests
  (sendable result incl. set variables, cancel→null, stats cross the
  port).
- [x] **Deeper MUS** — surface the deletion-based
  `findMinimalUnsatisfiableSubset` alongside QuickXplain. *Done (round
  116, C9):* `_runQuickXplain` now also runs the deletion-based MUS and,
  when it pins the unsatisfiability on a *different* constraint set (by
  `ConstraintRef.id`), surfaces it as `CspMusResult.altEntries`. The
  Explain panel renders it under an "Another minimal conflict" header —
  teaching that unsat can have several minimal cores (e.g. two disjoint
  triangles each explain the conflict independently). Best-effort: a
  failure in the secondary pass never sinks the primary result. de/fr/es
  i18n + engine tests (disjoint-triangles differ, single-core agrees,
  satisfiable reports neither).

### C10 — Dev-environment note

- [x] **CoreSimulator device set moved off the failing USB drive**
  (2026-07-19). `PRIVATE_OPERATOR_ARCHIVE` was a symlink into
  `PRIVATE_OPERATOR_ARCHIVE` (99% full, intermittent I/O), which broke `simctl
  create` every session; repointed to local disk. See
  `project_repo_location_drive_failure` memory.

---

## Open work items (priority order)

### Tier 1 — Ship blockers

- [~] **Distribution pipeline.** Apple enrollment, signed CI delivery and
  internal/external TestFlight are verified; the beta is available. App Store
  review still awaits the deferred device checks and resolution of 4.3(a).
  macOS notarization and Android Play publication remain release work.
- [x] **Bundle CrispEmbed native lib per platform.** PR merged. CI
  builds all 8 targets (Linux/macOS/Windows/iOS/Android×3 + Flutter
  bundle). All green.
- [x] **iOS smoke test.** CI build passes (deployment target bumped
  to 15.0 for CrispEmbed). All 7 CI workflows green.

### Tier 2 — High-value features

- [x] **CrispAssist (verifier-frontend, never solver).** Complete:
  streaming SSE, Anthropic + OpenAI support, provider preset chips,
  Explain/Narrate/Translate UI. 29 unit + 8 mock + 4 live tests.
  Live-tested: Scaleway ✅ Mistral ✅ (correct engine syntax).
- [~] **Inline LaTeX input.** Feature-complete: controller (105 lines),
  live-preview widget (127 lines), 12-stage LaTeX→engine converter
  (331 lines), 59+ unit tests. Wired into Calculator, Graphing,
  Curve Analysis screens. Needs device testing.
- [~] **Handwritten math OCR (cross-platform).** Three-tier approach:
  1. **Cloud LLM** (done): CloudLlmOcrProvider sends images to
     Claude/GPT-4V for handwritten + printed recognition. Cross-
     platform, auto-registered as Tier 3 provider.
  2. **On-device HMER** (DenseNet+GRU, 13 MB Q4_K): registered.
  3. **On-device BTTR** (DenseNet+Transformer, 4–25 MB): registered.
  All on-device models use CrispEmbedOcr (same FFI, model-type
  auto-detected from GGUF). CROHME benchmarked (all 986 test images):

  | Model | Raw match | Parsed match | Size (Q8_0) |
  |-------|-----------|--------------|-------------|
  | BTTR | 49.2% | **49.8%** | 13 MB |
  | HMER | 36.1% | **36.3%** | 7 MB |
  | pix2tex | 28.8% | **34.3%** | 31 MB |

  "Parsed match" = after `latexToEngineSyntax` normalizes both sides.
  10-round iterative failure analysis gained **87 new matches** (+29
  BTTR, +25 HMER, +33 pix2tex) via brace-balanced `\frac`/`\sqrt`,
  space-tolerant subscripts, Greek differentials, bare-arg functions,
  non-greedy captures, `\ldots`, trig powers, BPE normalization.
  Historical results were retained as benchmark reports; private archive locations
  are kept outside the public repository.
  **Future providers**: Poe, Langdock, Requesty (keys available).
- [x] **ggml graph decoder.** Merged to CrispEmbed main. 27x speedup
  via single-thread optimization. Cosine >0.99 on all test images,
  all argmax tokens identical. Validated with Q4_K on 5 math images.
- [x] **MiniZinc solver (dart_csp_fzn).** CLI binary + FlatZinc parser
  + solver all implemented in dart_csp. Notepad `fzn:` prefix works
  (18 tests pass). CLI tested with boolean + N-queens problems.

### Tier 3 — Polish + completeness

- [x] **Function Reference i18n.** DE/FR/ES complete (562 tests pass).
- [x] **Accessibility V2.** Keyboard nav (Ctrl+1-6) + ~225 icon
  semanticLabels across 24 files. Calculator keypad has full keyboard
  input + semantic labels. Notepad has Ctrl+Z/Y + Ctrl+F.
- [x] **Accessibility V3.** High-contrast theme (thick card borders,
  ColorScheme.highContrastDark/Light). Configurable text scale
  (80%–150%) via MediaQuery.textScaler. Both in Settings, persisted.
- [x] **PDF export.** Multi-page A4 via `package:pdf` + `printing`.
- [x] **CSV history export.** JSON/CSV format toggle in export dialog.
- [x] **Statistics clipboard paste.** Paste buttons on Descriptive
  and Regression data TextFields for quick CSV/clipboard import.
- [x] **Matrix eigenvalues/eigenvectors.** Pure-Dart QR algorithm
  with Hessenberg reduction, closed-form 2x2, complex eigenvalue
  support. Buttons in matrix editor (eigenvalues + eigenvectors).
  11 tests.
- [x] **Crash reporting (opt-in).** Ring buffer + email/GitHub issue.
- [x] **Perf instrumentation.** PerfOverlay (Ctrl+Shift+P toggle).
- [x] **Symbolic limit.** Tiers 1-4 complete. Gruntz-style growth-rate
  analysis handles exp/log/poly dominance at infinity (~300 lines).

### CrispEmbed integration — June 2026 batch

Four features from CrispEmbed to integrate into CrispMath, in order:

- [x] **1. MixTex model catalog.** Added MixTex (Swin-Tiny + RoBERTa,
  Chinese+English LaTeX OCR) to `ocr_model_catalog.dart`. Quantized
  F16→Q8_0 (89 MB) + Q4_K (57 MB). Published to HuggingFace
  `cstr/mixtex-zhen-gguf`. Registered in native + web provider init.
  Same `crispembed_math_ocr_init` API — auto-detected from GGUF arch.

- [x] **2. Rebuild CrispEmbed dep.** Merged feat/posformer-port→main
  (78 commits). Pinned pubspec ref to d0631bc. Rebuilt WASM binary
  (1.2 MB, includes MixTex). Picks up GGML graph optimizations,
  Q8_0 layout, BLAS-accelerated decoder matmuls.

- [x] **3. General OCR pipeline.** Wired `CrispOcrPipeline` (DBNet +
  TrOCR) into CrispMath. Added `_GeneralOcrProvider` in
  `ocr_providers_init.dart` with temp-file PPM bridge. Added DBNet
  (7/12 MB) and TrOCR-small-printed (42/63 MB) to model catalog.
  Published to HuggingFace `cstr/dbnet-ic15-gguf` + `cstr/trocr-small-printed-gguf`.

- [x] **4. Surya text detector.** Created `CrispTextDetect` Dart FFI
  wrapper in CrispEmbed worktree (feat/surya-dart → main, 125c804).
  Added Surya-det models (41/23 MB) to catalog. Wired as preferred
  text detection backend (falls back to DBNet if Surya not downloaded).
  Published to `cstr/surya-det-gguf`.

### CrispMath UI + wiring — June 2026

- [x] **5. Provider selector UI.** Rewrote OcrSettingsDialog with
  runtime provider switcher (radio-style ListTiles). Shows all 9
  catalog sections (PP-FormulaNet, Texo, MixTex, pix2tex,
  handwritten, Surya, DBNet, TrOCR, layout). No deprecated APIs.

- [x] **6. Layout-aware OCR pipeline.** Added `_LayoutOcrProvider`
  that chains RT-DETRv2 layout detection → math OCR for formula
  regions. Crops formula bounding boxes and dispatches to the
  active math provider. Non-formula regions annotated with type.
  Registered when layout model is downloaded.

- [x] **7. Tests.** 54 tests in `ocr_integration_test.dart`:
  catalog integrity (MixTex, DBNet, Surya, TrOCR, layout),
  provider registry (register, switch, available filter),
  OcrModelVariant helpers (sizeLabel, license gates),
  latexToEngineSyntax, provider switching, layout detection
  in camera flow, mock provider behavior.

- [x] **8. Provider name in handwriting dialog.** Shows active
  model name below the drawing canvas before recognition.

- [x] **9. Web OCR settings dialog.** Replaced stub with functional
  dialog: IndexedDB model browser, download/delete, provider
  selector, license gates. Works without dart:io.

- [x] **10. Document page OCR in camera flow.** Added "Document page"
  option to source picker in calculator + notepad screens.
  Auto-switches to layout provider for full-page analysis.

- [x] **11. Qwen2.5-VL catalog + dep update.** Added vision-language
  model (3B params, Q4_K=2.6 GB, Q8_0=3.9 GB) to catalog and
  settings dialog. Desktop-only. Updated CrispEmbed dep to 9811275
  (Qwen2.5-VL engine + WASM pthread fix + perf). Rebuilt WASM.
  8 new tests for VL catalog integrity.

- [x] **12. Qwen3-VL-2B + DeepSeek-OCR2 + CrispEmbed perf update.**
  Bumped CrispEmbed dep to d020054 (latest). New models:
  - **Qwen3-VL-2B** (Q4_K=1.5 GB, Q8_0=2.2 GB): smaller and faster
    than Qwen2.5-VL with DeepStack vision fusion, fused flash
    attention, backend KV cache. Registered as preferred VLM.
  - **DeepSeek-OCR2** (F16=6.4 GB): SAM-ViT + Qwen2 + DeepSeek-V2
    MoE decoder. Apache-2.0. Quantized variants pending.
  Automatic perf gains from dep bump: madvise prefetch on model load,
  fused `flash_attn_ext` in all VLM paths, per-row embedding dequant
  (saves ~655 MB in DeepSeek-OCR2), backend KV cache (no CPU-GPU
  transfer per token). Settings dialog updated with 3 new sections.
  14 new tests for Qwen3-VL + DeepSeek-OCR2 catalog integrity.
  All GGUF files uploaded to HuggingFace: `cstr/qwen3-vl-2b-crispembed-GGUF`
  (Q4_K, Q8_0) and `cstr/deepseek-ocr2-crispembed-GGUF` (Q4_K, Q8_0, F16).
  DeepSeek-OCR2 quantized via Kaggle P100 (VPS OOM at 7.6 GB RAM).

### Performance — June 2026 batch

- [x] **P1. OCR pipeline optimization.** VLM providers now receive
  color images via `recognizeRaw` (was losing info from grayscale).
  WASM bulk copy via `setRange` (was per-pixel loop, 36K–590K
  iterations). Parallel `Future.wait` for model path resolution.
  Adaptive thread count from `Platform.numberOfProcessors`. Download
  resume via `Range` header. Temp dir reuse per provider instance.
  12 RegExp patterns hoisted to top-level. Dead WASM init code removed.
  Canvas `toRgbaBytes` for VLM-ready input.

- [x] **P2. Notepad keystroke path.** Deferred JSON persistence to
  debounce timer (was serializing entire doc map + `notifyListeners`
  on every character typed). Cached `_docScopeNames`. Passed line
  index from `itemBuilder` (eliminated two O(N) `indexOf` scans).
  Cached RegExp patterns for scope substitution. Cached syntax
  highlighting TextStyle objects. Scope keys cache invalidation.

- [x] **P3. Startup + web loading.** `registerNativeLicenses` and
  `initOcrProviders` fired as `unawaited` background tasks (no longer
  block first frame). WASM preloaded with `<link rel="preload">`.
  JS loaders deferred. Fixed WASM init race condition.

- [x] **P4. Calculator + graphing + app-wide.** Calculator: single
  `setState` per keystroke (was double). Graphing: hoisted hot-loop
  RegExp (20K→1 compilations per frame), moved implicit-mul outside
  sample loop, `shouldRepaint` uses `listEquals`/`mapEquals` (was
  `.toString()`). 3D scene: debounced `_persistScene3D` (was 60 Hz
  disk writes). History: microtask-deferred serialization. OCR image
  decode: header-only `ImageDescriptor` (was full JPEG decode for
  width/height).

- [x] **P5. CrispEmbed Flutter bindings.** Fixed truncated
  `CrispembedTbsrnSrProcessDart` typedef, duplicate TBSRN/Punct
  typedefs, mangled SwinIR/SCUNet interleaved classes, SCUNet
  process signature, duplicate `TbsrnSrResult` class. Resolved
  all 4 pre-existing test failures (3621 → 3621+0).

### Test coverage — June 2026 batch

- [x] **T1. OCR utils tests.** 81 tests for `postProcessOcrText`
  and `latexToEngineSyntax` (Unicode superscripts, operators, Greek,
  sqrt, BPE markers, LaTeX commands, fractions, binomial, arrows,
  set notation, environments, real-world OCR outputs).

- [x] **T2. Analysis engine tests.** 27 new tests: input validation,
  result structure, error propagation, edge cases, polynomial
  analysis via pure-Dart fallback, AnalysisResult data class.

- [x] **T3. Numerical limits tests.** 9 new tests: `oneSidedLimit`
  for infinite/oscillatory/regular points, `limitAtInfinity` for
  oscillatory/decay/divergent/exponential functions.

- [x] **T4. Step engine tests.** 20 new tests: `partialFractions`
  steps, quadratic solve structural tests, linear solve edge cases
  (degenerate coefficient=0, no-variable, identity).

- [x] **T5. AppState persistence tests.** 51 tests (new file):
  `setTextScale` (7), `setHighContrast` (5), `exportToJson`/
  `importFromJson` round-trips (4), `persistNotepadNow` safety (2),
  plus onboarding flag tests. Fixed bug: `_textScale`/`_highContrast`
  not reset on `force: true` reload.

- [x] **T6. OCR model catalog completeness.** 14 new tests: pix2tex
  (3 variants, MIT), Texo (2, AGPL), PP-FormulaNet-L (3, Apache),
  handwritten math (7+, NC gates), sizeLabel GB boundary.

### Tier 4 — Future / speculative

- [x] **Pen / handwriting input.** DrawingCanvas (CustomPainter) +
  HandwritingInputDialog. Works on all platforms (mouse/touch/stylus).
  Exports grayscale bitmap → OCR pipeline. Wired into Calculator +
  Notepad toolbars.
- [x] **Shareable state links.** URL-encode expressions as shareable
  links (`?expr=...&tab=N`). Auto-load from URL on web. Share button
  in calculator history menu.
- [ ] **Collaborative editing.** Server infra (Firebase). V3+ scope.

### OCR — Math equation recognition

**Architecture**: DeiT encoder (12L ViT) + TrOCR decoder (6L,
post-LayerNorm). Runs on-device via CrispEmbed C++/ggml FFI.

**Status (June 2026)**: end-to-end working (printed math). All
quantizations verified. CI builds all 5 platforms.

| Tier | Status | Description |
|---|---|---|
| 1. Scaffolding | ✅ | OcrProvider abstraction, postProcessOcrText, latexToEngineSyntax |
| 2. ML Kit | planned | google_mlkit_text_recognition (Android/iOS), Apache 2.0 |
| 3. Cloud LLM | ✅ | CloudLlmOcrProvider, user-supplied API key, shares CrispAssist infra |
| 3b. General OCR | ✅ | DBNet/Surya text det + TrOCR recognition (7–63 MB) |
| 4a. Printed math | ✅ | PP-FormulaNet-L (181M), Texo-Distill, pix2tex, MixTex (CJK) |
| 4b. Handwritten math | ✅ | PosFormer (57%), BTTR (49%), HMER (36%), auto-detected from GGUF |
| 5a. Vision-language | ✅ | Qwen3-VL-2B (preferred, Apache-2.0), Qwen2.5-VL-3B (optional, non-commercial `qwen-research`, consent-gated), desktop-only |
| 5b. MoE document OCR | ✅ | DeepSeek-OCR2 (3B MoE, Apache-2.0), desktop-only, Q4K/Q8/F16 |

**Models on HuggingFace**: `cstr/pix2tex-mfr-gguf` (F32/F16/Q8_0/Q4_K)

**Remaining**:
- [x] ggml graph decoder — merged, 27x speedup, 0.99+ cosine parity.
- [x] Bundle CrispEmbed native lib per platform — PR merged, CI fixed.
- [x] Register CrispEmbed OCR provider at startup.
- [~] Handwritten math: Cloud LLM provider done. On-device CROHME
  fine-tune pending (needs GPU for training).

### Code quality — June 2026

- [x] **Q1. Zero `flutter analyze` issues.** Migrated deprecated
  `onReorder` → `onReorderItem` in notepad_screen.dart and
  scene_3d_screen.dart. Removed old-style newIndex adjustment in
  `withReorderedObjects`. Replaced `print` with `stdout.writeln`
  in tool/parse_latex.dart. Result: 0 errors, 0 warnings, 0 infos.

### Code quality — July 2026

- [x] **Ans full-precision chaining.** `8/3` → `Ans*3` returned
  `8.00000000001` because `Ans` substituted the rounded display
  string. Now: `CalculationEntry.rawResult` keeps the unrounded
  engine string (Ans + memory-store use it), fallback emits 15
  significant digits (parity with native SymEngine), Auto display
  rounds to 12. Details in HISTORY.md 2026-07-03.
- [x] **DST-safe date arithmetic.** DateTimeEvaluator dates are UTC
  midnights; `days between` across spring-forward no longer loses a
  day.
- [x] **Local Flutter 3.38.5 → 3.44.4.** Required by the
  `onReorderItem` migration (Q1 above). Post-upgrade: `flutter clean`
  before `flutter test` (stale shader artifacts fail widget tests).

### Completed (moved to HISTORY.md)

- CBJ-aware "explain failure" (Round E.2)
- Notepad V1 (8 phases) + V2 (14 features)
- Math OCR end-to-end (4 quantizations, 3.3-5.5s)
- Step engine V5 (repeated roots + trig sub)
- P6/P7 help system + logic function reference
- CrispAssist AI service + settings + UI integration
- Function Reference i18n (DE/FR/ES, 11 logic entries)
- PDF export + crash reporting + perf instrumentation
- Web build fix (conditional imports for dart:ffi/dart:io)
- App icon (∫Σ on indigo)
- CSV history export + statistics clipboard paste
- High-contrast theme + configurable text scale
- Matrix eigenvalues/eigenvectors (pure-Dart QR)
- Unit catalog + derived unit tests (20 tests)
- Eigenvalues/eigenvectors in function reference (4 locales)
- polydiv(p, q) polynomial long division + step-by-step trace
- Partial fractions standalone step-by-step
- Statistics presets tests (11) + step diagnostics tests (12)
- Intersection edge case tests (14) + notepad cycle tests (14)
- iOS deployment target 13→15 (CrispEmbed requires 15.0+)
- CI Flutter 3.38→3.44 (formatter parity with local dev)
- CI green: all 7 workflows pass (3513+ tests, format + analyze)

---

## Architecture notes (for future agents)

### Three-repo chain
```
math-stack-ios-builder → symbolic_math_bridge → CrispMath
```
- **math-stack**: builds SymEngine + GMP/MPFR/FLINT into
  xcframeworks (iOS/macOS) or shared libs (Android/Windows/Linux/WASM)
- **symbolic_math_bridge**: Flutter FFI plugin wrapping the C API
- **CrispMath**: the app, pins bridge via git ref in pubspec

### CrispEmbed integration (OCR)
```
CrispEmbed (C++/ggml) → Flutter plugin (flutter/crispembed/) → CrispMath
```
- `math_ocr.h/cpp`: DeiT encoder (ggml graph) + TrOCR decoder (scalar)
- `qwen2vl_ocr.h/cpp`: Qwen2.5-VL + Qwen3-VL (auto-detected from GGUF arch)
- `deepseek_ocr2.h/cpp`: DeepSeek-OCR2 (SAM-ViT + Qwen2 + MoE decoder)
- `convert-pix2tex-to-gguf.py`: ONNX → GGUF with weight transpose
- Platform dirs: linux/ windows/ macos/ ios/ android/ with CI bundling

### Notepad evaluator pipeline
```
User input → classifyNotepadLine → preprocessNotepadLine →
  [DateTimeEvaluator | CurrencyEvaluator | UnitEvaluator |
   PrecisionCall | CAS dispatch | EngineService.evaluateAsync] →
  cachedResult → formatLineResult (per-line format override) → UI
```

### Key conventions
- SymEngine bridge: `DynamicLibrary.process()` on iOS/macOS (static
  link), `.open()` on Android/Linux/Windows
- WASM web bridge: `dart:js_interop` impl behind conditional import
- `preprocessNativeExpression()` runs before every engine call
  (percentage → implicit mul → factorial → mod → special functions)
- Decoder post-LN (TrOCR/BART), encoder pre-LN (DeiT/ViT)
- GGUF weight convention: transpose 2D matrices in converter so
  ggml_mul_mat produces correct results
- Feature branches for CrispEmbed/CrispASR, never commit to main
- Run builds and large workloads on hosted CI; use the appropriate project build
  tooling there. Keep machine storage conventions in private operator notes.
