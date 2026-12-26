# AI Launcher v4

A small Bash launcher for running development tools under a separate Linux account. It preserves the v2 command interface and nested Weston workflow while separating machine-specific settings from executable code.

**This is user-level isolation, not a complete sandbox.** Weston and its shell helpers run as the primary user. Applications launched by `ai` run as the configured agent account. Use a separate VM or a stronger isolation design for deliberately untrusted code. Do not run agent-modifiable projects, build scripts, IDE tasks or Git hooks as the primary user.

## Package contents

| File | Purpose |
|---|---|
| `ai` | Launcher, shared validation functions, diagnostics and built-in Bash completion generator. |
| `migration.py` | Optional Python 3 metadata audit run by `ai doctor`. |
| `ai.conf` | Plain-text environment configuration. |
| `install.sh` | Installs independent files; renders the tmpfiles template and generates completion. |
| `uninstall.sh` | Previews and removes a matching installation, preserving agent data and backups. |
| `weston.ini` | Ready-to-copy Weston settings; panel and XWayland disabled. |
| `foot.ini` | Ready-to-copy settings for the nested terminal (maximized by default). |
| `wallpaper.png` | Replaceable neutral wallpaper placeholder. Copied unchanged. |
| `ai-desktop.conf.in` | Template for the two dedicated runtime directories. |
| `README.md` | This guide. |

There is no embedded copy of the launcher in the installer. The installer imports shared functions from the trusted `ai` source to avoid duplicating configuration validation. After installation, `ai` does not depend on the installer or the source checkout.

## Requirements

The target is a systemd-based Debian/Ubuntu/Linux Mint installation with Bash 4.4+ and a standard `/run` directory. One primary user and one agent account per computer are supported. The primary user's home must be a physical, owner-controlled directory with mode `0700` or `0750`. For `0750` the agent must have no read, write or traversal access, including via groups and ACLs. The launcher checks effective permissions as the agent. Keep package directories under a shared home owner-controlled and free of group or other write access. Both runtime directories still require `0700` (the dedicated socket directory has its own ACL). The agent must have a separate non-root UID, a separate physical home and no sudo permissions or listed sensitive group memberships. Both accounts and the workspace must already exist.

For a headless installation:

```bash
sudo apt install acl util-linux
```

Bash, sudo, systemd-tmpfiles and standard utilities from coreutils/libc-bin are assumed to be installed. The launcher and installer do not install packages themselves. A functioning systemd **user** manager is not necessary for installation or `ai run`.

Install the following only if you want the nested desktop:

```bash
sudo apt install weston wayland-utils
```

Optional components:

```bash
sudo apt install foot              # ai desktop --terminal
sudo apt install dbus-daemon       # --dbus
sudo apt install python3           # migration checks and export
sudo apt install x11-utils         # doctor: X11 probe
sudo apt install bash-completion   # automatic completion loading
```

Codex is not required. Install and authorize it separately under the agent account if needed. Other executable applications are supported without modifying the launcher. The launcher expects the system binaries at the usual Debian-family paths (`/bin`, `/usr/bin`).

## Configure for your machine

Edit `ai.conf` in the trusted source checkout **before** installation. The defaults are:

```ini
AGENT_USER=aiuser
WORKSPACE=workspace
CODEX_PATH=.local/bin/codex
DESKTOP_WIDTH=1600
DESKTOP_HEIGHT=900
RUNTIME_DIR=/run/aiuser-runtime
SOCKET_DIR=/run/ai-desktop
SOCKET_NAME=wayland-aiuser
WESTON_UNIT=ai-weston.service
CONFIG_VERSION=4
NO_NEW_PRIVS=yes
RESOURCE_LIMITS=no
MEMORY_MAX=8G
MEMORY_HIGH=6G
CPU_QUOTA=400%
TASKS_MAX=512
```

| Key | Meaning |
|---|---|
| `AGENT_USER` | Existing agent account. |
| `WORKSPACE` | Path relative to the agent's home. It must resolve to a physical directory, not a symlink. |
| `CODEX_PATH` | Executable path relative to the agent's home. Used for direct `codex` invocations. |
| `DESKTOP_WIDTH`, `DESKTOP_HEIGHT` | Initial Weston dimensions, 1–8192 pixels. |
| `RUNTIME_DIR` | Private runtime directory owned by the agent, mode `0700`. |
| `SOCKET_DIR` | Host-owned directory containing the nested display socket. |
| `SOCKET_NAME` | Name of the nested Wayland socket. |
| `WESTON_UNIT` | Name of the transient user service. |

The primary account, both home directories, UIDs and primary GIDs are derived from the running user and the system account database. There is no machine-specific username, UID or home path to replace in the scripts.

The configuration is data, **not a shell script**. Use one unquoted `KEY=VALUE` per line; whole-line comments and blank lines are accepted. No spaces inside values, shell substitutions, quotes, unknown keys or duplicate keys. The nine original keys in the table are required. The v4 options starting with `CONFIG_VERSION` are optional and default to the values above. Explicit versions other than 4 are rejected. An existing v3 configuration automatically receives the new NNP default. Relative paths cannot contain `.` or `..` components. The two runtime paths must be distinct single-level directories directly below `/run`, with names starting `ai-` or `aiuser-`. The socket name must start `wayland-`; the unit must match `ai-*.service`. These restrictions prevent configuration mistakes from turning the installer into a general-purpose root filesystem permission tool.

The system tmpfiles file is generated with numeric IDs obtained on the destination machine. Do not copy the generated system file to a different machine: run the installer there instead. If accounts are deleted/re-created with different IDs, inspect and replace the previous installation explicitly.

## Installation and upgrades

All commands below are run as the primary user. Do not run the installer itself using sudo. Keep the source checkout in your private home, **never** in the agent's workspace or a directory writable by the agent. Inspect all package files before running them.

1. Stop the previous managed Weston using the old launcher, if running:

   ```bash
   ai stop
   ```

   Close any earlier manually launched Weston instance. Exit active agent applications if possible. The installer refuses existing/stale nested sockets and unexpected runtime directory permissions; it does not silently delete or repair them.

2. Extract the new package and enter its directory. For example, if the archive is in Downloads:

   ```bash
   cd ~/Downloads
   unzip ai-v4.zip
   cd ai-v4
   ```

3. Review settings and source files:

   ```bash
   nano ai.conf
   less ai
   less install.sh
   less uninstall.sh
   less weston.ini
   less foot.ini
   less ai-desktop.conf.in
   ```

   For an existing installation with `~/.config/ai/ai.conf`, run `./ai update --from "$PWD"` in the new checkout to preserve that file. A fresh `./ai install` copies the source configuration. Review local Weston and Foot customizations before either operation.

4. Install and check:

   ```bash
   ./ai doctor --preinstall
   ./ai install
   ~/.local/bin/ai doctor
   ```

   The installer asks sudo to install, back up and apply the system tmpfiles rule and to copy the two shared appearance files. It creates the two dedicated runtime directories and, if absent, `/etc/ai-launcher/`. It validates the rendered template against the expected directives and verifies the resulting ACL and runtime mode. No changes are made to sudoers, account groups, host runtime ACL, Codex data or workspace permissions.

If `ai` is not found, ensure `~/.local/bin` is on `PATH`, for example:

```bash
export PATH="$HOME/.local/bin:$PATH"
```

The launcher refuses to load machine-specific configuration from an unprotected host home. If the old configuration granted the agent access to the primary user's `/run/user/UID`, inspect it and explicitly revoke that access before upgrading. Do not apply recursive `chmod` or ACL resets. In the usual case where the old agent ACL entry is the only extra entry, removing that entry is sufficient:

```bash
getfacl "/run/user/$(id -u)"
# Only if this ACL entry was previously granted deliberately and should be removed:
setfacl -x u:aiuser "/run/user/$(id -u)"
getfacl "/run/user/$(id -u)"
```

Use the actual configured agent account instead of `aiuser` when different. Verify that the runtime directory is private (`0700`) afterward; do not blindly reset the entire ACL.

### Installed files

```text
~/.local/bin/ai
~/.config/ai/ai.conf
~/.config/ai/weston.ini
/etc/ai-launcher/foot.ini             # root-owned, mode 0644
/etc/ai-launcher/wallpaper.png        # root-owned, mode 0644
~/.local/share/bash-completion/completions/ai
~/.local/state/ai/desktop.lock        # created when managing Weston
/etc/tmpfiles.d/ai-desktop.conf       # generated, root-owned
/run/ai-desktop/                      # default socket directory
/run/aiuser-runtime/                 # default private agent runtime
```

Existing launcher/configuration/completion files, shared appearance files and the system rule are backed up using `.backup-YYYYMMDD-HHMMSS-PID`. The installer recognizes the standard v2 tmpfiles rules. Unexpected existing rules cause a safe refusal rather than being overwritten.

The installed files are not a transaction: a failed installation can leave some files updated. Read the error and inspect the backup filenames before retrying. If changing the runtime directory names, unit name or agent identity, stop the old desktop first. Existing directories must already match the new expected ownership/ACL or the installer refuses them. Old, unused runtime objects are not automatically removed; once the old rules are no longer present they disappear after a reboot.

## Appearance (ordinary files, no templates)

The installer copies `weston.ini`, `foot.ini` and `wallpaper.png` byte-for-byte. Only the tmpfiles rule and Bash completion are generated. The fixed `/etc/ai-launcher/` directory lets both users read the appearance assets without exposing the primary user's home or substituting machine-specific paths. It is owned by root (0755); the two installed assets are owned by root (0644). Do not use a private or confidential image: the wallpaper is readable by local users.

- **Wallpaper:** replace `wallpaper.png` in the trusted package before installation. The bundled PNG is a small neutral solid-color placeholder. `weston.ini` uses `background-image=/etc/ai-launcher/wallpaper.png` and `background-type=scale-crop`. To use only a solid background, comment out the `background-image` line and set `background-color`.
- **Terminal:** edit the supplied `foot.ini`. It sets `initial-window-mode=maximized` in `[main]`. Use `windowed` or `fullscreen` if preferred. `ai desktop --terminal` explicitly passes the installed configuration to Foot. The agent's own `~/.config/foot/foot.ini` is neither modified nor loaded as the default for this launcher mode; other Foot launches can still use it.
- **Panel and launcher:** intentionally disabled. No icon, bridge, helper service, Xterm or host-user terminal is added. Start a terminal using `ai desktop --terminal` or `ai desktop --terminal codex`.

To apply a changed source file, stop Weston (`ai stop`) and rerun `bash install.sh` from the trusted package. Existing installed files are backed up. Alternatively, edit the installed host-owned `~/.config/ai/weston.ini`, or use `sudoedit /etc/ai-launcher/foot.ini` to change the shared terminal configuration; keep the corresponding source files in sync before reinstalling. Restart Weston for its configuration/image changes; restart the terminal for Foot configuration changes. Do not add launchers that execute agent-controlled programs as the primary user. Installing a different appearance does not change sudoers, ACLs or the compositor's `NoNewPrivileges` property.

## Commands

| Command | Action |
|---|---|
| `ai run` | Start an interactive Bash as the agent, in the current terminal. |
| `ai run codex` | Start Codex in the current terminal, without passing a graphical display. |
| `ai desktop` | Start/reuse the nested Weston desktop, then return to the current shell. |
| `ai desktop codex` | Start/reuse Weston and run Codex in the current terminal; applications can use the nested display. |
| `ai desktop --terminal` | Open a foot terminal running Bash inside Weston. |
| `ai desktop --terminal codex` | Open Codex in a foot terminal inside Weston. |
| `ai desktop godot` | Launch Godot as the agent with access to the nested display. |
| `ai stop` | Stop the managed Weston only. |
| `ai status` | Display service, socket and runtime status. |
| `ai logs [-f]` | Read/follow the Weston journal. |
| `ai doctor` | Check dependencies and isolation without starting applications or repairing settings. |
| `ai completion bash` | Print the static completion registration. |
| `ai help` | Display usage (no account or graphical dependency checks). |

Launcher options must appear before the application name. Use `--` to end launcher option parsing. All following arguments go to the application unchanged, except for direct Codex invocations, which receive `--no-daemon` unless it is already the first Codex argument.

```bash
ai run codex resume --all
ai desktop --terminal codex resume --all
ai desktop godot --display-driver wayland --editor --path .
ai run python3 script.py 'argument with spaces'
ai run --no-nnp codex
ai desktop --dbus godot
```

By default `NO_NEW_PRIVS=yes` enables `setpriv --no-new-privs` for the application and its children. Use `--no-nnp` for a tool requiring privilege transitions, or `--nnp` to override a disabled default. An inherited flag cannot be cleared. A missing required helper stops the launch. `--dbus` creates a separate D-Bus session for the invocation; it never passes the primary user's session bus address. `ai run` is not a strict prohibition on graphics: a process with the agent UID can still discover and connect to an already-authorized nested socket.

If the physical current directory is inside the configured workspace, it is preserved, including when reached through a symlink. Otherwise the launcher uses the workspace root. The primary user's launcher leaves the current directory before launching external agent commands; only the switched UID enters the workspace to execute the application. The agent can read/write its own workspace but must not be given access to the primary user's private home.

### Resource limits

```bash
ai run --limits codex
ai run --memory=4G --cpu=200% --tasks=256 codex
ai desktop --terminal --memory=12G --memory-high=9G bash
```

`RESOURCE_LIMITS=no` leaves the usual sudo launch unchanged. Setting it to `yes`, using `--limits`, or passing any limit enables all four configured properties. Use positive integers with K, M or G for memory, a positive percentage for CPU (100% equals one CPU), and a positive task count. An explicit `--memory` resets the soft threshold to `infinity` unless `--memory-high` is supplied too.

Each invocation gets its own transient system scope. Applications in separate launches can exceed these limits in aggregate. The scope includes the launched terminal, optional session bus and child processes. Weston runs separately. The limited path requires sudo access to `systemd-run --scope` and cgroup v2 with cpu, memory and pids controllers. A fixed `setpriv` command switches to the agent UID, GID and supplementary groups before application code runs. No unlimited retry is attempted on failure.

### Lifecycle and dependency checks

`ai run` checks the core dependencies and isolation only. `ai desktop` additionally checks the graphical stack, and `--terminal` requires foot. `--dbus` and `--nnp` check their own helpers only when selected. The requested executable is checked under the agent UID, without running it, before the compositor is started. `ai doctor` inventories all launcher dependency groups, including optional completion support and Codex availability. Missing graphical or optional tools do not make the console-only installation insecure.

Weston is a transient systemd user service, not an automatically restarted background daemon. A lock protects normal concurrent desktop start/stop operations. The launcher reuses an active, validated nested display. A newly created socket is granted the precise agent ACL; existing directory and socket ACLs are checked rather than silently repaired. An unmanaged/stale socket is not removed automatically. Closing the Weston window is a normal way to stop the desktop. Foot and its child process may report `Broken pipe` or `SIGHUP` when the compositor is closed. `ai stop` does not kill all agent processes or stop a console Codex session.

## Bash completion

The installer generates the file from the trusted launcher. No modification of `.bashrc` is made. With active `bash-completion` and its standard user data directory, Bash loads it automatically. To enable it immediately in the current Bash shell (or refresh it after upgrading):

```bash
source "$HOME/.local/share/bash-completion/completions/ai"
```

Examples: `ai doc<Tab>` completes to `ai doctor`; `ai d<Tab><Tab>` offers `desktop` and `doctor`; `ai desktop --t<Tab>` offers `--terminal`. The static completion covers launcher commands/options and selected Codex commands/options; it does not try to discover all commands in the agent's environment. Completion runs as the primary user, so it must not execute or import anything from the agent workspace. It does not launch sudo, Codex or Weston.

## Checking a laptop migration

On the old machine run the v4 launcher from a trusted checkout with the old settings or use an installed v4 launcher.

```bash
./ai doctor --export "$HOME/migration.json"
```

Copy the report privately to the new computer. Create the agent account and restore its data separately. Review the new checkout’s `ai.conf` and run the checks before installation.

```bash
./ai doctor --migration "$HOME/migration.json"
./ai doctor --preinstall
```

Use `./ai doctor --migration` without a report for local checks only. The checkout uses its adjacent config for these modes. Installed export and migration commands use the installed config. The JSON file is created exclusively under umask 077. It contains account IDs, the agent name, ownership, modes and numeric ACLs for fixed locations, and a Codex availability flag. It excludes project names, credentials and file contents.

The audit checks home, workspace, `.local`, `.codex` and `.codex/auth.json`. A host-owned workspace is supported if the agent has effective rwx access. A changed UID/GID triggers a warning and a scan of the agent home for old ownership or named ACL entries, including default ACLs. Review possible ID reuse before changing ownership. The scan runs as the agent and can take time on large trees. It counts inaccessible subtrees and broken links. No files are repaired. Missing required paths, stale identifiers, incomplete scans and policy failures return nonzero. Warnings require manual review.

## Diagnostics and troubleshooting

```bash
ai doctor
ai status
ai logs
```

The diagnostic reports dependency availability, private directory modes, account group membership, sudo policy, access to workspace and host paths, graphical probes and a preliminary readiness summary. Codex is checked for executability, not executed. Active X11/Wayland probes run fixed system programs under the agent UID. They may require sudo authentication. Negative graphical probes are not proof that all possible access paths are blocked. Run `./ai doctor --preinstall` from the package to check dependencies, account access and existing runtime objects before installation. It skips missing objects the installer creates. Missing or unsafe configuration blocks account checks. A successful preflight cannot guarantee installation or a working graphical session.

Statuses: `OK`, `FAIL`, `WARN`, `MISSING`, `SKIP`, `READY`, `UNAVAILABLE`. A missing non-core dependency is not itself a security failure. Readiness is conservative and is not a live integration test. For a completed diagnostic, exit codes are 0 (no critical failure), 1 (security failure), 2 (missing core dependency), or 3 (inconclusive critical checks), in that priority order. Initialization errors return 1.

### False sudo failure in v2

Some sudo releases return exit status zero when `sudo -l -U USER` explicitly reports that the user is not allowed to run sudo. The new version examines the C-locale policy output for the configured user instead of treating a successful exit code as proof of permissions. Unrecognized output is treated as inconclusive; application launches fail closed. Check the actual policy rather than changing sudoers just to make the check pass:

```bash
sudo -l -U aiuser
```

### Interactive process suspended (`Stopped`)

The launcher keeps a waiting parent shell instead of replacing it with sudo, and sends diagnostic/probe stdin to `/dev/null`. It preserves the foreground terminal for the final application. The `use_pty` policy is not disabled and there are no `setsid` or forced backgrounding workarounds. This is a compatibility adjustment, **not a verified fix on every sudo implementation or terminal**.

If the problem remains:

```bash
jobs -l
ps -u aiuser -o pid,ppid,pgid,tpgid,sid,tty,stat,args
sudo --version | head -n 5
readlink -f /usr/bin/sudo
ai run bash
```

Compare with a plain `sudo -iu aiuser` session. Do not remove `use_pty`, loosen permissions, or add sudo rights for the agent. Resolve or terminate old stopped jobs deliberately before retrying. Terminal emulators can process control sequences from their children; a PTY alone does not eliminate clipboard/terminal risks.

### Desktop or Foot unavailable

Install the missing dependency named by the launcher. If Weston starts but fails to become ready, inspect `ai logs`. Do not broaden the ACL of the primary user's runtime directory or use `xhost +`. Foot warnings about optional Wayland extensions are generally not fatal. Closing Weston disconnects its clients; it is expected for the nested terminal and its child to close. Native Wayland support and GPU access depend on the application/driver stack. XWayland and host audio sockets are deliberately not provided.

## Updating settings, rollback and removal

For a local update, stop Weston, review the new package and run `ai update --from ~/Downloads/ai-v4`. This preserves installed `ai.conf` byte for byte and refreshes the other managed files. No downloads occur. Check the launcher with `ai version`. On an installation error the installer attempts to restore replaced files in reverse order and remove newly written files. Backups and created directories remain. This cannot recover from power loss, forced termination or expired sudo credentials in all cases.

For configuration changes, stop Weston, edit the source `ai.conf`, and re-run the installer. Keep the source files under the private primary-user account. Do not change the agent UID, runtime paths or service name in only one of the installed components. A coordinated reinstall updates the data file and tmpfiles rule together. Reopen Bash or source the generated completion after upgrading.

To roll back, stop the current managed Weston and close agent applications. Inspect backups:

```bash
find ~/.local/bin ~/.config/ai ~/.local/share/bash-completion/completions \
    /etc/tmpfiles.d /etc/ai-launcher -maxdepth 1 -name '*backup-*' -ls
```

Restore the matching set of backup files from the same installation stamp, including the system tmpfiles rule (requires sudo). When rolling back to an earlier release without appearance assets, remove only the two verified `/etc/ai-launcher/foot.ini` and `/etc/ai-launcher/wallpaper.png` files if they did not exist before; leave backups intact. When rolling back to v2, remove the v3 `ai.conf` and generated completion if they did not exist before. Inspect the restored rule and runtime directories before applying it; reboot with the restored rule when necessary. Never apply an unrelated backup or silently change user permissions to make a rollback succeed.

### Uninstall (recommended)

Use `ai uninstall --dry-run` followed by `ai uninstall`. For recovery use `uninstall.sh` from the trusted v4 package, kept under the primary user's private home. It imports the validation functions from the adjacent `ai` source file; keep the two files together. Do not run it with sudo. The installed `~/.config/ai/ai.conf`, not the source checkout's configuration, determines the account, service and runtime paths.

Close other `ai` launcher/installer commands before uninstalling; do not start them concurrently. Save any work in GUI applications. The following commands are executed from the extracted package directory:

```bash
bash uninstall.sh --dry-run
bash uninstall.sh
```

The dry run lists the exact operations and does not stop a service, acquire/create a lock or change files. With a 0750 home it uses sudo to verify agent exclusion. The actual uninstall asks for confirmation (default: no), authenticates via sudo only if the fixed system rule or shared appearance files need deletion, and stops the configured transient Weston service if active and identifiable as this launcher's service. An existing desktop lock is acquired non-blockingly to avoid overlapping an in-progress start or stop.

It removes only these installed files, if present:

```text
~/.local/bin/ai
~/.config/ai/weston.ini
~/.config/ai/uninstall.sh
~/.config/ai/migration.py
~/.local/share/bash-completion/completions/ai
/etc/ai-launcher/foot.ini
/etc/ai-launcher/wallpaper.png
/etc/tmpfiles.d/ai-desktop.conf
~/.config/ai/ai.conf                 # removed last
```

The system rule must be a regular, root-owned, non-group/world-writable file whose directives match the installed configuration, including the numeric account IDs. Local directories and files are checked for ownership, writable permission bits and symlinks. The uninstaller refuses an unexpected rule, unsafe path, unrelated active user service or unmanaged/stale socket rather than guessing or removing it. Local files are identified by their known installation paths and ownership, not by a cryptographic installation manifest; review the removal plan if you have repurposed those paths.

No recursive deletion or `systemd-tmpfiles --remove` is performed. Runtime directories and the existing `desktop.lock` are deliberately retained: removing a live runtime directory or replacing a lock inode can interfere with running applications or another process. Empty parent directories (including `/etc/ai-launcher/`) and backups are also preserved. The agent's normal Foot configuration and any older host-local appearance images are not touched. The account, Codex credentials and history, workspace, home ACLs, packages, sudoers, groups and network settings are not changed. `ai stop`/uninstallation can disconnect GUI applications, but neither terminates all agent processes. After exiting other agent applications, reboot if you want the old temporary runtime objects to disappear.

The installed config is removed last, so a partially completed removal can normally be retried using the same command. If every managed file is already absent, a repeated invocation succeeds without changes. If the installed config is missing while other managed files remain, or the configured account has been deleted/re-created, restore the matching configuration/identity or use the manual recovery below; the script does not infer settings from the source checkout.

The current interactive Bash may retain an already loaded completion function. Clear it after removal or open a new terminal:

```bash
complete -r ai 2>/dev/null || true
```

### Manual recovery / legacy versions

If automatic removal refuses an unexpected installation, inspect it before doing anything manually. Read the installed `ai.conf`, the system tmpfiles rule and the user service; use the actual configured unit and paths, not the example defaults:

```bash
cat ~/.config/ai/ai.conf
cat /etc/tmpfiles.d/ai-desktop.conf
systemctl --user show ai-weston.service -p ActiveState -p Transient -p ExecStart
```

Stop the launcher-managed Weston using `ai stop` or `systemctl --user stop ai-weston.service` **only after verifying its identity** (substitute the configured unit if different). Close manually started Weston windows. If a socket remains, inspect it or reboot after closing clients; do not blindly remove sockets or recursive runtime directories. After verifying that the files belong to this installation, remove the fixed paths as the primary user, with the configuration last:

```bash
sudo rm -f -- /etc/ai-launcher/foot.ini /etc/ai-launcher/wallpaper.png
sudo rm -f -- /etc/tmpfiles.d/ai-desktop.conf
rm -f -- ~/.local/bin/ai ~/.config/ai/weston.ini
rm -f -- ~/.config/ai/uninstall.sh ~/.config/ai/migration.py
rm -f -- ~/.local/share/bash-completion/completions/ai
rm -f -- ~/.config/ai/ai.conf
complete -r ai 2>/dev/null || true
```

For old pre-v3 tools, inspect the legacy files `~/.local/bin/ai-run`, `~/.local/bin/ai-desktop` and `~/.local/bin/ai-desktop-stop` and remove only those confirmed to belong to the old launcher. They are not removed automatically. Inspect backup files separately; keep or remove them as desired. Any earlier manual ACL grants outside the dedicated runtime directories must be reviewed separately.

## Security boundaries and limitations

- Only the primary user controls the installed scripts and configuration. The launcher does not elevate the agent to root. The default environment is an explicit allowlist (`env -i`); no primary display, user D-Bus, SSH agent or personal runtime is passed to the agent.
- Weston remains a host-user process receiving untrusted client messages. The disabled panel and XWayland reduce the exposed interface but do not provide a security boundary equivalent to a VM. Native GPU and kernel attack surfaces are shared.
- Network access, local services, clipboard protocols, terminal controls, agent-held tokens and the harness's internal sandbox are not comprehensively audited or restricted. Existing processes, credentials and historical data under the agent UID remain accessible to that UID. The launcher cannot guarantee that a shared project is safe to execute under the host account.
- No automatic user creation, group changes, ACL repair on existing directories, package installation, process killing across all agent sessions, Codex migration or firewall management is implemented.
- The fixed sudo policy parser is intentionally conservative. A different sudo implementation/local policy may require inspection before it can be supported. Do not bypass isolation checks to force a launch.

## Testing v4

Run `bash tests/check.sh` and `bash tests/lifecycle.sh` as a regular user with Python 3 and ACL tools. These cover argument handling, configuration, migration metadata, installation, simulated update failure, rollback and removal. The lifecycle test uses a temporary filesystem tree and simulated privileged commands. Verify real sudo, cgroups, interactive terminal handling and Weston separately on the target machine.

## Historical validation of v3

Bash syntax, static completion, configuration parsing, portable account/path discovery, headless installation and upgrades, actual tmpfiles-created directory ACLs, cross-UID launch, argument handling, physical workspace selection, refusal of a sudo-enabled agent, and a foreground PTY probe were exercised in a Debian test environment. The Codex executable was a test stub. The environment had libacl but no `getfacl` package, so an ACL-reading test adapter was used. Weston/Foot, GPU rendering, actual Codex interaction and the previously observed `Stopped` behavior on the target laptop require real-machine testing. The package contains no machine-specific personal account names or project paths.

The added uninstaller was tested in the Debian environment with temporary real Linux accounts, a matching root-owned tmpfiles rule and restricted sudo permission for deleting that rule. Tests covered custom installed settings, read-only preview, cancellation, partial removal, repeat invocation, rejection of a mismatched rule, symlink and busy lock, and preservation of backups and workspace data. Active-service detection, refusal of a foreign unit and stopping a matching unit were exercised with a simulated systemd user manager, not a real Weston session.

The appearance update is deliberately limited to copying static files and passing the explicit Foot configuration path. Bash syntax, the configuration/asset consistency, argument forwarding and appearance copy/removal paths were checked separately. Live Weston/Foot rendering, the visual result and full install/uninstall on the target machine remain to be verified.

Reference documentation: local `man sudo`, `man sudoers`, `man systemd-run`, `man tmpfiles.d`, `man getfacl`, `man setfacl`, `man bash`, `man weston`, `man foot`. See also the [systemd-run manual](https://www.freedesktop.org/software/systemd/man/latest/systemd-run.html) and [sudo project documentation](https://www.sudo.ws/docs/).
