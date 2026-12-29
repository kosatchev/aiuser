# AIUser operator guide

[Русский](guide_RU.md) · [Account setup](setup.md) · [Quick start](../README.md)

## Requirements

The target is a systemd-based Debian/Ubuntu/Linux Mint installation with Bash 4.4+ and a standard `/run` directory. One primary user and one agent account per computer are supported. The primary user's home must be a physical, owner-controlled directory with mode `0700` or `0750`. For `0750` the agent must have no read, write or traversal access, including via groups and ACLs. The launcher checks effective permissions as the agent. Keep package directories under a shared home owner-controlled and free of group or other write access. Both runtime directories still require `0700` (the dedicated socket directory has its own ACL). The agent must have a separate non-root UID, a separate physical home and no sudo permissions or listed sensitive group memberships. Both accounts and the workspace must already exist.

For a console installation, install the ACL tools and util-linux.

```bash
sudo apt install acl util-linux
```

Bash, sudo, systemd-tmpfiles and standard utilities from coreutils/libc-bin are assumed to be installed. The launcher and installer do not install packages themselves. A functioning systemd **user** manager is not necessary for installation or `aiuser run`.

The nested desktop also needs Weston and Wayland utilities.

```bash
sudo apt install weston wayland-utils
```

Choose optional components for the features you use.

```bash
sudo apt install foot              # aiuser desktop --terminal
sudo apt install dbus-daemon       # --dbus
sudo apt install python3           # migration checks and export
sudo apt install x11-utils         # doctor: X11 probe
sudo apt install bash-completion   # automatic completion loading
```

Codex is not required. Install and authorize it separately under the agent account if needed. Other executable applications are supported without modifying the launcher. The launcher expects the system binaries at the usual Debian-family paths (`/bin`, `/usr/bin`).

## Configure for your machine

Edit `aiuser.conf` in the trusted source checkout **before** installation. The package uses these defaults.

```ini
AGENT_USER=aiuser
WORKSPACE=workspace
CODEX_PATH=.local/bin/codex
DESKTOP_WIDTH=1600
DESKTOP_HEIGHT=900
RUNTIME_DIR=/run/aiuser-runtime
SOCKET_DIR=/run/aiuser-desktop
SOCKET_NAME=wayland-aiuser
WESTON_UNIT=aiuser-weston.service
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

The configuration is data, **not a shell script**. Use one unquoted `KEY=VALUE` per line; whole-line comments and blank lines are accepted. No spaces inside values, shell substitutions, quotes, unknown keys or duplicate keys. The nine original keys in the table are required. The schema 4 options starting with `CONFIG_VERSION` are optional and default to the values above. Explicit versions other than 4 are rejected. NNP defaults to enabled. Relative paths cannot contain `.` or `..` components. The two runtime paths must be distinct single-level directories directly below `/run`, with names starting `aiuser-`. The socket name must start `wayland-`; the unit must match `aiuser-*.service`. These restrictions prevent configuration mistakes from turning the installer into a general-purpose root filesystem permission tool.

The system tmpfiles file is generated with numeric IDs obtained on the destination machine. Do not copy the generated system file to a different machine: run the installer there instead. If accounts are deleted/re-created with different IDs, inspect and replace the previous installation explicitly.

## Installed files

```text
~/.local/bin/aiuser
~/.local/bin/ai                      # optional relative symlink
~/.config/aiuser/uninstall.sh
~/.config/aiuser/migration.py
~/.config/aiuser/aiuser.conf
~/.config/aiuser/commands.sha256          # private installation record
~/.config/aiuser/weston.ini
/etc/aiuser-launcher/foot.ini             # root-owned, mode 0644
/etc/aiuser-launcher/wallpaper.png        # root-owned, mode 0644
~/.local/share/bash-completion/completions/aiuser
~/.local/share/bash-completion/completions/ai  # optional symlink
~/.local/state/aiuser/desktop.lock        # created when managing Weston
/etc/tmpfiles.d/aiuser-desktop.conf       # generated, root-owned
/run/aiuser-desktop/                      # default socket directory
/run/aiuser-runtime/                 # default private agent runtime
```

Before replacing a managed file, the installer creates a backup ending in `.backup-YYYYMMDD-HHMMSS-PID`. It refuses to overwrite an unexpected system rule or an unrecognized launcher. An unrelated or edited Bash completion is left in place.

The private `commands.sha256` file records the launcher and completion digests and which relative links AIUser manages. Original 0.4.0 and 0.5.0 launchers are recognized by their published file contents. For other installations, keep the record with its matching launcher. If a custom launcher blocks an update, inspect it and move it to a safe location before retrying. Do not copy the record from another installation.

The installed files are not a transaction: a failed installation can leave some files updated. Read the error and inspect the backup filenames before retrying. If changing the runtime directory names, unit name or agent identity, stop the old desktop first. Existing directories must already match the new expected ownership/ACL or the installer refuses them. Old, unused runtime objects are not automatically removed; once the old rules are no longer present they disappear after a reboot.

## Appearance (ordinary files, no templates)

The installer copies `weston.ini`, `foot.ini` and `wallpaper.png` byte-for-byte. It generates the tmpfiles rule, Bash completion and command record. The fixed `/etc/aiuser-launcher/` directory lets both users read the appearance assets without exposing the primary user's home or substituting machine-specific paths. Root owns the directory (`0755`) and the two installed assets (`0644`). Choose a public image because local users can read the wallpaper.

- **Wallpaper:** replace `wallpaper.png` in the trusted package before installation. The bundled PNG is a small neutral solid-color placeholder. `weston.ini` uses `background-image=/etc/aiuser-launcher/wallpaper.png` and `background-type=scale-crop`. To use only a solid background, comment out the `background-image` line and set `background-color`.
- **Terminal:** edit the supplied `foot.ini`. It sets `initial-window-mode=maximized` in `[main]`. Use `windowed` or `fullscreen` if preferred. `aiuser desktop --terminal` explicitly passes the installed configuration to Foot. The agent's own `~/.config/foot/foot.ini` is neither modified nor loaded as the default for this launcher mode; other Foot launches can still use it.
- **Panel and launcher:** intentionally disabled. No icon, bridge, helper service, Xterm or host-user terminal is added. Start a terminal using `aiuser desktop --terminal` or `aiuser desktop --terminal codex`.

To apply a changed source file, stop Weston (`aiuser stop`) and rerun `bash install.sh` from the trusted package. Existing installed files are backed up. Alternatively, edit the installed host-owned `~/.config/aiuser/weston.ini`, or use `sudoedit /etc/aiuser-launcher/foot.ini` to change the shared terminal configuration; keep the corresponding source files in sync before reinstalling. Restart Weston for its configuration/image changes; restart the terminal for Foot configuration changes. Do not add launchers that execute agent-controlled programs as the primary user. Installing a different appearance does not change sudoers, ACLs or the compositor's `NoNewPrivileges` property.

## Commands

| Command | Action |
|---|---|
| `aiuser run` | Start an interactive Bash as the agent, in the current terminal. |
| `aiuser run codex` | Start Codex in the current terminal, without passing a graphical display. |
| `aiuser desktop` | Start/reuse the nested Weston desktop, then return to the current shell. |
| `aiuser desktop codex` | Start/reuse Weston and run Codex in the current terminal; applications can use the nested display. |
| `aiuser desktop --terminal` | Open a foot terminal running Bash inside Weston. |
| `aiuser desktop --terminal codex` | Open Codex in a foot terminal inside Weston. |
| `aiuser desktop godot` | Launch Godot as the agent with access to the nested display. |
| `aiuser stop` | Stop the managed Weston only. |
| `aiuser status` | Display service, socket and runtime status. |
| `aiuser logs [-f]` | Read/follow the Weston journal. |
| `aiuser doctor` | Check dependencies and isolation without starting applications or repairing settings. |
| `aiuser completion bash` | Print the static completion registration. |
| `aiuser help` | Display usage (no account or graphical dependency checks). |

Launcher options must appear before the application name. Use `--` to end launcher option parsing. All following arguments go to the application unchanged, except for direct Codex invocations, which receive `--no-daemon` unless it is already the first Codex argument.

```bash
aiuser run codex resume --all
aiuser desktop --terminal codex resume --all
aiuser desktop godot --display-driver wayland --editor --path .
aiuser run python3 script.py 'argument with spaces'
aiuser run --no-nnp codex
aiuser desktop --dbus godot
```

By default `NO_NEW_PRIVS=yes` enables `setpriv --no-new-privs` for the application and its children. Use `--no-nnp` for a tool requiring privilege transitions, or `--nnp` to override a disabled default. An inherited flag cannot be cleared. A missing required helper stops the launch. `--dbus` creates a separate D-Bus session for the invocation; it never passes the primary user's session bus address. `aiuser run` is not a strict prohibition on graphics: a process with the agent UID can still discover and connect to an already-authorized nested socket.

If the physical current directory is inside the configured workspace, it is preserved, including when reached through a symlink. Otherwise the launcher uses the workspace root. The primary user's launcher leaves the current directory before launching external agent commands; only the switched UID enters the workspace to execute the application. The agent can read/write its own workspace but must not be given access to the primary user's private home.

### Resource limits

```bash
aiuser run --limits codex
aiuser run --memory=4G --cpu=200% --tasks=256 codex
aiuser desktop --terminal --memory=12G --memory-high=9G bash
```

`RESOURCE_LIMITS=no` leaves the usual sudo launch unchanged. Setting it to `yes`, using `--limits`, or passing any limit enables all four configured properties. Use positive integers with K, M or G for memory, a positive percentage for CPU (100% equals one CPU), and a positive task count. An explicit `--memory` resets the soft threshold to `infinity` unless `--memory-high` is supplied too.

Each invocation gets its own transient system scope. Applications in separate launches can exceed these limits in aggregate. The scope includes the launched terminal, optional session bus and child processes. Weston runs separately. The limited path requires sudo access to `systemd-run --scope` and cgroup v2 with cpu, memory and pids controllers. A fixed `setpriv` command switches to the agent UID, GID and supplementary groups before application code runs. No unlimited retry is attempted on failure.

### Lifecycle and dependency checks

`aiuser run` checks the core dependencies and isolation only. `aiuser desktop` additionally checks the graphical stack, and `--terminal` requires foot. `--dbus` and `--nnp` check their own helpers only when selected. The requested executable is checked under the agent UID, without running it, before the compositor is started. `aiuser doctor` inventories all launcher dependency groups, including optional completion support and Codex availability. Missing graphical or optional tools do not make the console-only installation insecure.

Weston is a transient systemd user service, not an automatically restarted background daemon. A lock protects normal concurrent desktop start/stop operations. The launcher reuses an active, validated nested display. A newly created socket is granted the precise agent ACL; existing directory and socket ACLs are checked rather than silently repaired. An unmanaged/stale socket is not removed automatically. Closing the Weston window is a normal way to stop the desktop. Foot and its child process may report `Broken pipe` or `SIGHUP` when the compositor is closed. `aiuser stop` does not kill all agent processes or stop a console Codex session.

## Bash completion

The installer generates the file from the trusted launcher and leaves `.bashrc` alone. With active `bash-completion` and its standard user data directory, Bash loads it automatically. If the installer kept a pre-existing completion, inspect it before use. To enable the generated completion immediately or refresh it after upgrading, run the following command.

```bash
source "$HOME/.local/share/bash-completion/completions/aiuser"
```

Examples: `aiuser doc<Tab>` completes to `aiuser doctor`; `aiuser d<Tab><Tab>` offers `desktop` and `doctor`; `aiuser desktop --t<Tab>` offers `--terminal`. The static completion covers launcher commands/options and selected Codex commands/options; it does not try to discover all commands in the agent's environment. Completion runs as the primary user, so it must not execute or import anything from the agent workspace. It does not launch sudo, Codex or Weston.

## Checking a laptop migration

On the old machine run the AIUser launcher from a trusted checkout with the old settings or use an installed AIUser launcher.

```bash
./aiuser doctor --export "$HOME/migration.json"
```

Copy the report privately to the new computer. Create the agent account and restore its data separately. Review the new checkout’s `aiuser.conf` and run the checks before installation.

```bash
./aiuser doctor --migration "$HOME/migration.json"
./aiuser doctor --preinstall
```

Use `./aiuser doctor --migration` without a report for local checks only. The checkout uses its adjacent config for these modes. Installed export and migration commands use the installed config. The JSON file is created exclusively under umask 077. It contains account IDs, the agent name, ownership, modes and numeric ACLs for fixed locations, and a Codex availability flag. It excludes project names, credentials and file contents.

The audit checks home, workspace, `.local`, `.codex` and `.codex/auth.json`. A host-owned workspace is supported if the agent has effective rwx access. A changed UID/GID triggers a warning and a scan of the agent home for old ownership or named ACL entries, including default ACLs. Review possible ID reuse before changing ownership. The scan runs as the agent and can take time on large trees. It counts inaccessible subtrees and broken links. No files are repaired. Missing required paths, stale identifiers, incomplete scans and policy failures return nonzero. Warnings require manual review.

## Diagnostics and troubleshooting

```bash
aiuser doctor
aiuser status
aiuser logs
```

The diagnostic reports dependency availability, private directory modes, account group membership, sudo policy, access to workspace and host paths, graphical probes and a preliminary readiness summary. Codex is checked for executability, not executed. Active X11/Wayland probes run fixed system programs under the agent UID. They may require sudo authentication. Negative graphical probes are not proof that all possible access paths are blocked. Run `./aiuser doctor --preinstall` from the package to check dependencies, account access and existing runtime objects before installation. It skips missing objects the installer creates. Missing or unsafe configuration blocks account checks. A successful preflight cannot guarantee installation or a working graphical session.

The report uses `OK`, `FAIL`, `WARN`, `MISSING`, `SKIP`, `READY` and `UNAVAILABLE`. Missing optional tools affect only the relevant modes. Both `doctor` and `doctor --preinstall` return 0 when all critical checks pass. Otherwise, a security or initialization failure returns 1, a missing core dependency returns 2, and an inconclusive critical check returns 3, in that priority order.

### Interpreting sudo policy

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
aiuser run bash
```

Compare with a plain `sudo -iu aiuser` session. Do not remove `use_pty`, loosen permissions, or add sudo rights for the agent. Resolve or terminate old stopped jobs deliberately before retrying. Terminal emulators can process control sequences from their children; a PTY alone does not eliminate clipboard/terminal risks.

### Desktop or Foot unavailable

Install the missing dependency named by the launcher. If Weston starts but fails to become ready, inspect `aiuser logs`. Do not broaden the ACL of the primary user's runtime directory or use `xhost +`. Foot warnings about optional Wayland extensions are generally not fatal. Closing Weston disconnects its clients; it is expected for the nested terminal and its child to close. Native Wayland support and GPU access depend on the application/driver stack. XWayland and host audio sockets are deliberately not provided.

## Updating settings, rollback and removal

For a local update, stop Weston, review the new package and run `aiuser update --from ~/Downloads/aiuser`. This preserves installed `aiuser.conf` byte for byte and refreshes the other managed files. No downloads occur. Check the launcher with `aiuser version`. On an installation error the installer attempts to restore replaced files in reverse order and remove newly written files. Backups and created directories remain. This cannot recover from power loss, forced termination or expired sudo credentials in all cases.

For configuration changes, stop Weston, edit the source `aiuser.conf`, and re-run the installer. Keep the source files under the private primary-user account. Do not change the agent UID, runtime paths or service name in only one of the installed components. A coordinated reinstall updates the data file and tmpfiles rule together. Reopen Bash or source the generated completion after upgrading.

To roll back, stop the current managed Weston and close agent applications. Inspect backups:

```bash
find ~/.local/bin ~/.config/aiuser ~/.local/share/bash-completion/completions \
    /etc/tmpfiles.d /etc/aiuser-launcher -maxdepth 1 -name '*backup-*' -ls
```

Restore the matching set of backup files from the same installation stamp, including `commands.sha256` and the system tmpfiles rule (requires sudo). If the previous version had no command record, set the newer record aside. When rolling back to an earlier release without appearance assets, remove only the two verified `/etc/aiuser-launcher/foot.ini` and `/etc/aiuser-launcher/wallpaper.png` files if they did not exist before. Leave backups intact. Inspect the restored rule and runtime directories before applying it. Reboot with the restored rule when necessary. Never apply an unrelated backup or silently change user permissions to make a rollback succeed.

### Uninstall (recommended)

Use `aiuser uninstall --dry-run` followed by `aiuser uninstall`. For recovery use `uninstall.sh` from the trusted AIUser package, kept under the primary user's private home. It imports the validation functions from the adjacent `aiuser` source file; keep the two files together. Do not run it with sudo. The installed `~/.config/aiuser/aiuser.conf`, not the source checkout's configuration, determines the account, service and runtime paths.

Close other `aiuser` launcher/installer commands before uninstalling; do not start them concurrently. Save any work in GUI applications. The following commands are executed from the extracted package directory:

```bash
bash uninstall.sh --dry-run
bash uninstall.sh
```

The dry run lists the exact operations and does not stop a service, acquire/create a lock or change files. With a 0750 home it uses sudo to verify agent exclusion. The actual uninstall asks for confirmation (default: no), authenticates via sudo only if the fixed system rule or shared appearance files need deletion, and stops the configured transient Weston service if active and identifiable as this launcher's service. An existing desktop lock is acquired non-blockingly to avoid overlapping an in-progress start or stop.

It removes only these installed files, if present:

```text
~/.local/bin/aiuser
~/.local/bin/ai                      # optional relative symlink
~/.config/aiuser/uninstall.sh
~/.config/aiuser/migration.py
~/.config/aiuser/weston.ini
~/.local/share/bash-completion/completions/aiuser
~/.local/share/bash-completion/completions/ai  # optional symlink
/etc/aiuser-launcher/foot.ini
/etc/aiuser-launcher/wallpaper.png
/etc/tmpfiles.d/aiuser-desktop.conf
~/.config/aiuser/commands.sha256
~/.config/aiuser/aiuser.conf                 # removed last
```

The system rule must be a regular, root-owned, non-group/world-writable file whose directives match the installed configuration, including the numeric account IDs. The uninstaller checks ownership, permissions and symlinks and stops on an unexpected rule, unsafe path, unrelated active user service or unmanaged socket.

If the installed launcher changed, run `bash uninstall.sh --dry-run` from the trusted package. A changed launcher or completion appears as `KEEP`. Files marked for removal are checked again after confirmation. The checksum record covers only the launcher and its Bash completion. Review the other paths in the plan, especially if you have repurposed them.

No recursive deletion or `systemd-tmpfiles --remove` is performed. Runtime directories and the existing `desktop.lock` are deliberately retained: removing a live runtime directory or replacing a lock inode can interfere with running applications or another process. Empty parent directories (including `/etc/aiuser-launcher/`) and backups are also preserved. The agent's normal Foot configuration and any older host-local appearance images are not touched. The account, Codex credentials and history, workspace, home ACLs, packages, sudoers, groups and network settings are not changed. `aiuser stop`/uninstallation can disconnect GUI applications, but neither terminates all agent processes. After exiting other agent applications, reboot if you want the old temporary runtime objects to disappear.

The installed config is removed last, so a partially completed removal can normally be retried using the same command. If every managed file is already absent, a repeated invocation succeeds without changes. If the installed config is missing while other managed files remain, or the configured account has been deleted/re-created, restore the matching configuration/identity or inspect the remaining files manually; the script does not infer settings from the source checkout.

The current interactive Bash may retain an already loaded completion function. Clear it after removal or open a new terminal:

```bash
complete -r aiuser ai 2>/dev/null || true
```

## Security boundaries and limitations

- Only the primary user controls the installed scripts and configuration. The launcher does not elevate the agent to root. The default environment is an explicit allowlist (`env -i`); no primary display, user D-Bus, SSH agent or personal runtime is passed to the agent.
- Weston remains a host-user process receiving untrusted client messages. The disabled panel and XWayland reduce the exposed interface but do not provide a security boundary equivalent to a VM. Native GPU and kernel attack surfaces are shared.
- Network access, local services, clipboard protocols, terminal controls, agent-held tokens and the harness's internal sandbox are not comprehensively audited or restricted. Existing processes, credentials and historical data under the agent UID remain accessible to that UID. The launcher cannot guarantee that a shared project is safe to execute under the host account.
- No automatic user creation, group changes, ACL repair on existing directories, package installation, process killing across all agent sessions, Codex migration or firewall management is implemented.
- The fixed sudo policy parser is intentionally conservative. A different sudo implementation/local policy may require inspection before it can be supported. Do not bypass isolation checks to force a launch.
