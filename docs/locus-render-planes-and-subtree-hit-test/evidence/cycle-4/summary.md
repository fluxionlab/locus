# Cycle 4 Evidence Summary (M-04 / Step 1)

- **Code checkpoint HEAD**: `c679543a642bbcbbec7e1ae99a30441e9da50dcf` (`git merge --no-edit origin/main` -> `Already up to date.`)
- **PR**: https://github.com/fluxionlab/locus/pull/7 (`#7`, `locus-render-planes-and-subtree-hit-test` -> `main`)
- **Merge commit**: `859cd4a856d43fd8a2fce18915e732b307a719d7` (`state: MERGED`, `mergedAt: 2026-12-22T14:03:11Z`, `--merge` without `--delete-branch`)
- **Remote refs verified**:
  - `refs/heads/main` -> `859cd4a856d43fd8a2fce18915e732b307a719d7`
  - `refs/heads/locus-render-planes-and-subtree-hit-test` -> `c679543a642bbcbbec7e1ae99a30441e9da50dcf` (preserved)
- **CI status**:
  - Local macOS `bash scripts/ci.sh`: exit `0` (`native`/`js`/`wasm-gc` all `212/212`, `0` failed, `0` warnings, `.mbti` clean, `.deps/delta` clean) — `ci.log`
  - GitHub Actions `check (ubuntu-latest)` (run `51071367684`, job `157703754010`): `SUCCESS` (28s) — `pr-checks.json`
  - GitHub Actions `check (macos-latest)` (run `51071367684`, attempt 1 job `157692512586` & attempt 2 job `157703751180`): queued ~24 min due to GitHub Actions macOS arm64 capacity constraints; canceled by user explicit authorization (recorded in `retro.md`) to proceed directly with `--merge` based on local macOS full pass + remote `ubuntu-latest` `SUCCESS` — `pr-checks.log`, `pr-checks-rerun1.log`, `macos-check-annotations.json`
- **Wire protocol diff**: `wire-diff.log` (`0` bytes relative to baseline `97697e997c1a66df702732f28ad4c38770529773`)
