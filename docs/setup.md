# Account setup

[Русский](setup_RU.md) · [Quick start](../README.md) · [Operator guide](guide.md)

Use separate accounts for the host and agent. The host needs to reach the workspace. The agent must have no access to the host home, including through groups or ACLs. The host home must be a physical directory with mode `0700` or `0750`. Keep the agent out of sudoers and sensitive groups.

## Prepare the agent

From your regular account, install the ACL tools and check whether the account exists.

```bash
sudo apt install acl util-linux
getent passwd aiuser
```

Only for a **new** account with a new home at `/home/aiuser`, run the following commands.

```bash
sudo adduser --disabled-password --gecos "" aiuser
sudo -u aiuser -H -- mkdir -m 700 /home/aiuser/workspace
sudo setfacl -m "u:$(id -un):--x" /home/aiuser
sudo setfacl -m "u:$(id -un):r-x" /home/aiuser/workspace
```

These entries let the host traverse the agent home and list the workspace root. Access below it depends on each directory's permissions. Do not execute agent-controlled builds or Git hooks as the host.

For an existing account, preserve its permissions and inspect them first. To use a different name, set `AGENT_USER` in the package's `aiuser.conf` and substitute it in the checks below. `WORKSPACE` and `CODEX_PATH` are relative to the agent home.

```bash
id aiuser
getfacl /home/aiuser /home/aiuser/workspace
./aiuser doctor --preinstall
```

If you use Codex, install and authorize it as the agent. Set `CODEX_PATH` before installation if it differs from `.local/bin/codex`. After installation, check `~/.local/bin/aiuser run id`.

## Older launchers

Check `type -a ai` before calling anything by that name. If it belongs to a different project, leave it in place and use `aiuser`. For an older installation of this project, save the configuration, check the target account and stop Weston using the old launcher.

- **0.1.0 (v2)** has no `version` command or uninstaller. Follow the [original removal instructions](https://github.com/kosatchev/aiuser/blob/v0.1.0/README.md#9-обновление-откат-и-удаление) and verify each path.
- **0.2.0 (v3)** has no `version` command. Run `bash uninstall.sh --dry-run` from the matching old package, review the plan, then run `bash uninstall.sh` there.
- **0.3.0 (v4)** supports `ai version`, `ai uninstall --dry-run` and `ai uninstall`.
- **0.4.0 and later** use `aiuser`. Follow the [update instructions](../README.md#updates-and-older-launchers) and keep the installed settings.

For a migration from 0.1.0–0.3.0, compare the old settings with the new `aiuser.conf`. Use the new package's launcher for preflight and installation. Check `type -a ai` again before using the shortcut.
