# Issue #140 summary — Library scroll performance

## Baseline (600 videos, mock sidecar, 1440×900, widget harness)
Eager SingleChildScrollView+Wrap built everything up front: 38,113 elements, 600 VideoCards/Images always built; stills decoded at native 640px (~528MB RGBA at 600, over the 100MB image cache); placeholder index via per-card indexOf O(n²). Pump+8 wall 1470ms, fling-30 median frame 21ms (build-cost proxies, not GPU raster).

## Fixes
- Lazy slivers: CustomScrollView + SliverList of precomputed rows (folder alone at content width; videos packed tileMin-wide) — only viewport rows build (8 cards at 1440×900), each row behind a RepaintBoundary.
- Bounded decode: stills decode at draw size × DPR (304 tiles/238 chips @DPR1) instead of native 640px.
- Placeholder index via one path→index pass.
- Deep-folder back-restore: bounded re-jump (≤4 jumps) to land exact offset despite sliver extent estimation.
- Heading glass regression (first verify FAIL): heading in its own transformed sliver item clipped BackdropFilter sampling (0.59% golden diff, darkened strip). Fixed by painting hero+heading in ONE box/layer (Wrap runSpacing −24): golden diff now 0.00% (5px bottom-edge specks), layout positions identical.

## Commits
c8d7012 decode bound · 05597b8 lazy slivers · 621d4c7 restore fix · dc42a6a heading layer fix

## Verification
Analyze clean; full suite 735 passed (orchestrator-executed after verify agent lost shell permission mid-round; static layering trace + golden visual inspection by verifier PASS). Before/after: elements 38,113→1,463; pump+8 1470→432ms; fling median 21→1ms (build-cost proxy). On-device profile confirmation still recommended (raster/GPU not measurable in widget harness).

## Residuals
- Lazy-list tradeoff: off-viewport cards have no focus/semantics nodes until scrolled near (standard builder behavior).
- Restore exactness with heterogeneous row heights may land within a few px (bounded retry).
- Pre-existing overflows at tiny widths (#135 scope) unchanged: control-bar 640px, selection-bar 800px panel-open.
