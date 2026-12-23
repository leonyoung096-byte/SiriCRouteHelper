# Build trigger

- 2026-12-23 09:30 +08 retry after run #19 failed to acquire a macOS arm64 hosted runner (capacity, no build step ran, no artifact).
- 2026-12-23 09:45 +08 retry after run #20 same capacity failure (15m queued, cancelled, no artifact). If this also fails, switch runs-on from macos-15 to macos-15-intel in .github/workflows/build.yml (manual edit; GitHub App has no workflows permission).
