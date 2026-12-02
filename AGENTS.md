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

## Mandatory all-topic upgrade procedure
1. Verify remote, branch, HEAD, parent, main protection and same-HEAD CI.
2. Read ROADMAP.md, CURRENT_STATE.md, BACKLOG.md, CHANGELOG.md and AGENT_MEMORY.md.
3. Audit all nine domains every cycle: flight/movement/camera; combat/powers/enemies; characters/models/rigs/animation/shaders; world/city/travel/map/streaming; campaign/missions/cutscenes/bosses; UI/cosmetics/progression; Android/device/performance; save/load/controller/haptics; build/recovery/QA.
4. Select the largest meaningful coordinated upgrade set across those domains. Combine dependent source changes; do not default to one narrow task or micro-diff.
5. Run independent topic tests/captures in parallel where safe, with fail-fast disabled. Inspect every result and report skipped/failed evidence.
6. Keep the project importable/buildable and protect user data. Noncritical polish defects may be logged for the next pass; parser/import errors, runtime crashes, data loss, save corruption and broken exports are stop-ship.
7. Update AGENT_MEMORY.md and canonical roadmap/state/backlog/changelog with exact SHAs and evidence.
8. Commit and push to development using compare-and-swap; verify post-commit HEAD and exact-HEAD CI.

## Performance
- Keep the project's GL Compatibility renderer locked until comparative physical Fold 8/Adreno evidence supports changing it.
- Profile before tuning. Do not claim sustained FPS, thermals, memory or battery results without physical-device measurements.
- Keep touch controls and keyboard testing paths.
