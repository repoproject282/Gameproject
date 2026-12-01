# Repository migration record

## Source and destination

- Source archive: `BACKUP RECOVERY .zip`
- Destination: https://github.com/repoproject282/Gameproject
- Repository visibility: public
- Default/stable branch: `main`
- Working branch: `development`
- Engine baseline: Godot 4.7.2 Stable
- Primary export: Android ARM64
- Package ID: `com.originalstudio.superherogame`

## Recovery findings

- The archive contains 121 entries: 102 files and directory entries.
- ZIP integrity test passed during extraction.
- The project root is `Invincible--development/`.
- The archive contains the Godot project, source assets, scenes, QA scripts, documentation, and both original GitHub Actions workflows.
- The archive does not contain a `.git` directory or a Git bundle. The previous Git commit graph and branch history therefore cannot be reconstructed from this archive alone.
- Historical commit SHAs, CI run IDs and test results in the documentation are preserved as historical records. They must not be treated as validation of a new repository commit.

## Preserved development workflow

The migration retains the original workflow design rather than replacing it with a minimal build pipeline:

1. Godot import, script parsing, runtime smoke test, in-game self-tests and boot preview.
2. Automatic traversal capture and video-content checks on ordinary development pushes.
3. Expanded gameplay capture suites on manual dispatch or explicit `[capture]` pushes.
4. World/regional QA and capture evidence.
5. Recovery source archive, checksum and extraction verification.
6. Android ARM64 debug APK export, package/architecture/signature verification and emulator smoke test.

The full definitions remain in `.github/workflows/ci.yml` and `.github/workflows/android-apk.yml`.

## Repository rules after migration

- Keep `main` stable.
- Perform all active development on `development`.
- Do not force-push, rewrite shared history or delete the original recovery ZIP without explicit approval.
- Verify the first CI run against the exact imported `development` HEAD.
- Re-establish the current CI/APK baseline before treating historical results as current.
- Keep `export_presets.cfg` tracked; the recovered file contains the project's Android export configuration and only the standard Android debug keystore defaults, with no release keystore credentials.
- Preserve the `gl_compatibility` renderer baseline until compatibility evidence supports a change.

## Recovery status

The source archive has been extracted and passed ZIP integrity validation. This migration record documents the recovery findings; it does not claim that the files have already been committed to GitHub, that Godot has imported the project in this environment, or that either GitHub Actions workflow has passed on the new repository.
