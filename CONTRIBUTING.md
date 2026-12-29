# Development

Keep `main` releasable. Branch from it as `feature/<topic>` or `fix/<topic>`. Include regression coverage and update both quick starts for user-facing changes. Describe the affected account, permissions and rollback behavior in the pull request.

## Checks

On Debian or Ubuntu install Bash, Git, Python 3, ACL tools, util-linux and ShellCheck. Use a regular account. Tests use temporary directories, substitute privileged operations and never install to the system.

```bash
bash scripts/test.sh
shellcheck --severity=warning aiuser install.sh uninstall.sh scripts/*.sh tests/*.sh
git diff --check
```

The test suite covers command parsing, metadata and ACL scanning, symlink conflicts, a failed update and removal. For changes to privilege handling or graphics, also exercise real sudo, cgroup limits, terminal job control, Weston and Foot in a disposable Linux environment.

Keep local plans and audits in `local/`. Leave machine-specific edits to `aiuser.conf`, generated files, credentials and migration reports out of commits. Keep `README.md`, `README_RU.md` and the paired guides in sync.

## Release

1. Set the version in the launcher and its test, update both quick starts and run the checks above. The configuration schema is versioned independently.
2. Move the relevant unreleased changes into one `## X.Y.Z` section in CHANGELOG.md. Its body becomes the release notes. Merge into main.
3. Tag the reviewed commit with an annotated tag. Never move a published tag.
4. Build and verify the tag locally. The package check reproduces the build, compares bytes and exercises the extracted installer in a temporary fixture.

```bash
tag=v$(./aiuser version | cut -d' ' -f2)
git tag -a "$tag" -m "AIUser $tag"
bash scripts/package.sh "$tag"
bash tests/release.sh "$tag"
git push origin main
git push origin "refs/tags/$tag"
```

GitHub Actions runs ShellCheck and tests on pull requests and main. A version tag also builds a gzip archive from the tagged commit, checks the SHA-256 digest and tests installation from the unpacked files. The publish job runs on version tag pushes to `kosatchev/aiuser` and manual retries from main. It downloads the tested artifact, verifies it again and publishes the archive and checksum with the release notes. Check the workflow result and compare the published archive digest with the local build.

If a tag build fails before publication, fix CI on main. Run `gh workflow run checks.yml --ref main -f tag=vX.Y.Z` to recheck the original tagged files. The retry for v0.5.0 uses Ubuntu 24.04 and its ShellCheck package. ShellCheck 0.11 reports SC2218 for the duplicate error handler in the original uninstaller. A separate runtime check exercises that handler. Later versions use distinct handler names.
