# Development

Keep `main` releasable. Branch from it as `feature/<topic>` or `fix/<topic>`. Include regression coverage and update both quick starts for user-facing changes. Describe the affected account, permissions and rollback behavior in the pull request.

## Checks

On Debian or Ubuntu install Bash, Git, Python 3, ACL tools, util-linux and ShellCheck. Use a regular account. Tests use temporary directories, substitute privileged operations and never install to the system.

```bash
bash scripts/test.sh
shellcheck --severity=error aiuser install.sh uninstall.sh scripts/*.sh tests/*.sh
git diff --check
```

The test suite covers command parsing, metadata and ACL scanning, symlink conflicts, a failed update and removal. For changes to privilege handling or graphics, also exercise real sudo, cgroup limits, terminal job control, Weston and Foot in a disposable Linux environment.

## Release

1. Choose a semantic version. Update the version command, its test and CHANGELOG.md. The configuration schema is versioned independently.
2. Run the checks and review the diff. Merge into main.
3. Tag the reviewed commit with an annotated `vX.Y.Z` tag. Never move a published tag.
4. Run `bash scripts/package.sh`. Verify with `(cd dist && sha256sum -c *.sha256)`. Extract into a clean directory and compare both version commands.
5. The GitHub workflow runs on pull requests, main and version tags. Tag builds upload an archive and checksum as CI artifacts. Publishing a public release is a separate maintainer action.
