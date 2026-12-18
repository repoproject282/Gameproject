# Agent Instructions — Invincible

## Scope
- Existing Godot 4.8 project; Android ARM64; Godot Mobile renderer.
- Work in small, task-scoped changes. Do not restart, replace, or restructure the project without a demonstrated need.
- Original IP only. Verify third-party asset licences before redistribution.
- Use GDScript and native Godot features by default. Keep Android phone-only authoring/build paths viable; no mandatory paid services, desktop-only dependencies, C#/.NET, or unverified native extensions.

## Workflow
1. Read the relevant source, scene, asset and QA evidence before editing.
2. Work only on the `development` branch. Verify its live HEAD immediately before every write.
3. Implement one backlog task at a time. Keep each commit focused (normally no more than three production files plus `AGENT_MEMORY.md`).
4. Run the narrowest relevant validation, then broader project/Android checks when practical.
5. Distinguish source validation, import validation, runtime testing, visual review, APK export, installation and physical-device testing. Never claim a later gate from an earlier one.
6. Update `AGENT_MEMORY.md` with only verified current facts, evidence, blockers and the exact next backlog task. Preserve useful existing history; do not wholesale replace it.
7. Report changed paths, tests, evidence, limitations and exact commit SHA.

## Repository safety
- Repository: https://github.com/repoproject282/Gameproject
- Working branch: `development` only. `main` is stable and must never be written, merged into, or modified without explicit permission.
- Never force-push, rewrite history, delete branches, or bypass protections.
- Before a write, fetch the live `development` ref and use its exact SHA as the expected parent/compare-and-swap value. If it changed, stop and inspect; do not overwrite.
- Keep commits small and reviewable. Never claim a commit or build exists unless GitHub confirms it.
- Protected paths: `.github/workflows/**`, `export_presets.cfg`, `.gitignore`, and Markdown documentation other than `AGENT_MEMORY.md`. Do not edit protected paths unless the user explicitly authorises that specific change. If asked to propose a protected change without permission to apply it, provide an exact patch for the user.
- Preserve existing working functionality and source assets. Avoid broad file replacements; make targeted edits.

## Quality gates
- A GLB importing is not proof of valid rigging, skin weights, animation or visual quality.
- A scene parsing is not proof of playable runtime behaviour.
- CI rendering is not physical Fold 8 Vulkan evidence.
- An Android export is not proof of installation or device operation.
- 60 FPS is a target until sustained physical-device measurements demonstrate it.
- Label placeholders, unverified candidates, failures and blockers honestly.

## Task control
- `TASK_BACKLOG.md` is the sole ordered scope for the first playable vertical slice.
- Do not start a task until the user approves it. Do not expand scope beyond the five deliverables in that backlog.
