# AIUser changelog

## Unreleased

- The installer records the launcher and Bash completion checksums. Updates refuse to overwrite a replaced launcher, and removal keeps changed commands and completions. Original 0.4.0 and 0.5.0 launchers can upgrade directly.
- Both `doctor` and `doctor --preinstall` now return 2 for a missing core dependency and 3 for inconclusive checks when no higher-priority error occurs.
- Added the Apache License 2.0, bilingual account setup, operator and security guides, and a screenshot of the command help.

## 0.5.0

AIUser now publishes a tested source archive and SHA-256 checksum for each release. The existing installation commands and configuration format are unchanged.

- GitHub Actions checks the launcher with ShellCheck and runs the test suite before packaging.
- The release build verifies both command names, executable permissions and Bash completion. It tests installation, updates, rollback and removal from the unpacked archive.
- Builds use only the tagged files and must reproduce the same archive twice. Release notes come from this changelog.

### Installation

Download both assets into a trusted directory in your home. With the dedicated account and workspace ready, run

```bash
sha256sum --check aiuser-0.5.0.tar.gz.sha256 &&
tar -xzf aiuser-0.5.0.tar.gz &&
cd aiuser-0.5.0 &&
./ai doctor --preinstall &&
./ai install
```

### Upgrade from 0.4.0

Verify and extract the archive as above. From the extracted directory, run `aiuser stop`, `aiuser update --from "$PWD"` and `aiuser doctor`. The update keeps the installed configuration.

## 0.4.0

- Introduced the `aiuser` launcher and lowercase `ai` symlink with Bash completion.
- Preserve conflicting commands and unrelated links during installation and removal.
- Moved settings to `~/.config/aiuser/aiuser.conf`, appearance files to `/etc/aiuser-launcher` and the Weston service to `aiuser-weston.service`.
- Added bilingual quick starts, release checks and a versioned archive with a SHA-256 checksum.

## 0.3.0

Imported the former v4 launcher with pre-installation checks, migration metadata, no-new-privileges by default, resource limits, update and rollback.

## 0.2.0

Imported the former v3 portable configuration, Weston and Foot assets, completion and uninstaller.

## 0.1.0

Imported the earliest available launcher (former v2) with separate accounts and a nested Weston desktop.

The first three tags are historical snapshots. They retain the original `ai` command. Account references were standardized to `aiuser`, the early machine-specific host name was replaced with `hostuser`, and the version command in 0.3.0 follows the new numbering. Install the current release for everyday use.
