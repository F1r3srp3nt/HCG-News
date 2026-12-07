# Home redesign: qualification evidence

This folder records how the iOS Home redesign was qualified. The change was merged into `main` as [PR #6](https://github.com/F1r3srp3nt/HCG-News/pull/6), with merge commit `ac254855ccccc9ec8168b9b648f29504830edef5`.

GitHub deletes CI artifacts after 14–30 days, so the key screenshots and reports from that run are kept here.

## Qualified commit

The qualified commit is `c2a98bbf5fc15c6fa9f9df0c1892a8e47a85b358`. The merge commit on `main` has an identical tree.

[Run 47477868064](https://github.com/F1r3srp3nt/HCG-News/actions/runs/47477868064) passed all six jobs:

| Job | Device / toolchain | Result |
|---|---|---|
| Build and test (iphone) | iPhone 17 Pro Max · iOS Simulator 26.5 | 21 passed, 0 failed, 1 skipped |
| Build and test (iphone-small) | iPhone 16e · iOS Simulator 26.2 | 21 passed, 0 failed, 1 skipped |
| Build and test (ipad) | iPad Pro 13-inch (M5) · iOS Simulator 26.5 | 21 passed, 0 failed, 1 skipped |
| Package tests | macOS, Xcode 26 | 188 tests, 0 failures |
| Release archive and audit | Xcode 26.6 (17F113), iphoneos26.5, 1.0.0 (3) | Archive succeeded; all audit checks passed (`reports/release-audit.md`) |
| Release build for Simulator | Xcode 26.6 | Build succeeded |

The skipped test is `AppStoreScreenshotTests`. It runs only when IDs of articles cleared for screenshots are set.

The test lists for each device are in `reports/tests-*.tsv`. Apple's accessibility audit reports are in `reports/*-accessibility-audit-*.txt`; each lists its failing findings (none) and its reported, non-gating findings with reasons.

## Screenshots

These come from CI simulators running the labelled development fixtures, not live articles. The fixture images don't load in CI, so the featured cards show the HCG News placeholder.

- `before-after-iphone17promax-future.jpg` and `before-after-iphone17promax-classic.jpg` compare `main` before the redesign (run 46088709721, commit `b47636e`) with after, in all four edition and appearance combinations.
- `before-after-ipad13.jpg` shows the same comparison on iPad Pro 13-inch, in Future Dark and Classic Light.
- `after-iphone-small-*` shows the iPhone 16e: the top of Home and the end of the feed clearing the tab bar.
- `after-iphone-02b-home-end-future-dark.png` shows the end of the feed on iPhone 17 Pro Max.
- `after-iphone-09-dynamic-type-xxxl-home-future.png` shows Home at the largest accessibility text size.

## Bug found during qualification

On iPhone, reaching the end of Home sent the reader back to the top. `main` behaved this way before the redesign too. A CI comparison of Home containers on iPhone 17 Pro Max and iPhone 16e (run 47473539579) identified the cause as the single-column `LazyVGrid`.

The fix makes each iPhone card a row of the feed's lazy stack. iPad keeps its adaptive grid.

A single lazy stack for the whole of Home was rejected: it stalled the main thread while scrolling, always on iPad and intermittently on iPhone.
