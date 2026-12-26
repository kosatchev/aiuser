# AIUser changelog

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
