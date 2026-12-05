# Release Versioning (`release-please`)

`release-please` manages all application versioning and changelogs in this repository.

- **Do not manually edit** `version:` in `pubspec.yaml`, `CHANGELOG.md`, or `.release-please-manifest.json`.
- **Use Conventional Commits** (`feat:`, `fix:`, `chore:`, `docs:`, `refactor:`, `test:`, `style:`) so `release-please` automatically computes the appropriate semantic version bump and release notes.
- Do not hardcode upcoming release version numbers in code or commit messages; let `release-please` handle version increments on release PRs.
