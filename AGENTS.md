# AGENTS.md — Invincible

## Identity and safety
- Original superhero game, separate from NightDrive in every respect.
- Repository: https://github.com/repoproject282/Gameproject
- Godot baseline: 4.7.2 Stable. Reassess engine upgrades with compatibility evidence.
- Primary target: Android / Snapdragon 8 Elite Gen 5 / Adreno.
- Repository visibility: public. Work on `development`; never push feature work directly to `main`.
- Never import NightDrive code, assets, project files, branches or backups.
- Never copy protected characters, designs, dialogue, music, logos or storylines.
- Verify asset licences and redistribution rights before adding external assets.

## Honesty and Git
- Report only evidence directly inspected in the current run.
- Never invent repository, CI, screenshot, build, backup or device results.
- Never force push, hard reset, rewrite shared history, amend published commits, or delete branches without explicit approval.
- Preserve a runnable project. Make one coherent task, test, document, commit once and push once.
- If required evidence is unavailable, report BLOCKED with the exact missing evidence.

## Turn procedure
1. Verify remote, branch, HEAD, working tree and same-HEAD CI.
2. Read ROADMAP.md, CURRENT_STATE.md, BACKLOG.md and CHANGELOG.md.
3. Inspect relevant source and artifacts.
4. Continue the first incomplete milestone.
5. Run applicable tests and inspect logs/artifacts.
6. Update documentation and guardrail ledger.
7. Commit and push to development; verify the new CI run.

## Performance
- Mobile renderer is the initial Android-oriented baseline; verify Vulkan on actual target drivers.
- Profile before tuning. Do not claim sustained FPS, thermals, memory or battery results without physical-device measurements.
- Keep touch controls and keyboard testing paths.
