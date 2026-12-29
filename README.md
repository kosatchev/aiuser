# AIUser

[Русский](README_RU.md) · [Account setup](docs/setup.md) · [Operator guide](docs/guide.md) · [Security](SECURITY.md) · [Changes](CHANGELOG.md)

Run coding agents and graphical applications under a separate Linux account. AIUser switches to the agent account before entering the workspace. Its optional desktop uses nested Weston and a dedicated Wayland socket.

![AIUser command help in a Foot terminal on a nested Weston desktop](docs/aiuser-help.png)

## Get AIUser

Download the archive and its matching `.sha256` file from [GitHub Releases](https://github.com/kosatchev/aiuser/releases). Verify and extract them in a trusted directory under your home. This example uses 0.5.0.

```bash
sha256sum --check aiuser-0.5.0.tar.gz.sha256 &&
tar -xzf aiuser-0.5.0.tar.gz &&
cd aiuser-0.5.0
```

You can also use a reviewed source checkout in your home. No compilation is required. The checkout includes [changes since 0.5.0](CHANGELOG.md), including extra checks before replacing or removing commands.

## First installation

Use Debian, Ubuntu or Linux Mint with systemd. Run the launcher from your regular account. Its home must be a physical directory with mode `0700` or `0750`, inaccessible to the agent.

```bash
sudo apt install acl util-linux
# Optional desktop and terminal
sudo apt install weston wayland-utils foot
```

Follow [account setup](docs/setup.md) before installing. The default agent is `aiuser` with workspace `/home/aiuser/workspace`. To use a different existing account, set `AGENT_USER` in `aiuser.conf`. The installer leaves accounts, memberships, sudo policies and project data unchanged.

From the package directory, run the preflight check. Resolve failures before proceeding.

```bash
./aiuser doctor --preinstall
./aiuser install
~/.local/bin/aiuser doctor
~/.local/bin/aiuser run id
```

The last command should show the agent's UID. Include `~/.local/bin` in `PATH`. The installer creates a relative link `ai → aiuser` when the name is free. If another program owns `ai`, use `aiuser` for every command below. Verify `type -a ai` before trying the shortcut.

## Everyday use

| Command | Action |
|---|---|
| `ai run codex` | Start Codex in the current terminal |
| `ai run codex -C my-project` | Open a project relative to the agent's working directory |
| `ai run --memory=4G --cpu=200% codex` | Limit one invocation with a systemd scope |
| `ai desktop` | Start or reuse Weston |
| `ai desktop --terminal` | Open Foot on the nested desktop |
| `ai desktop codex -C my-project` | Run Codex with access to the nested display |
| `ai status`, `ai logs`, `ai stop` | Inspect or stop the managed desktop |
| `ai doctor --export ~/migration.json` | Save permission metadata on the old machine |
| `./aiuser doctor --migration ~/migration.json` | Check a migration using the new checkout |
| `ai uninstall --dry-run` | Preview removal before running `ai uninstall` |

The agent starts in the workspace root unless the current directory is already inside the workspace. Install and authorize Codex separately as the agent. Transfer migration reports privately.

## Updates and older launchers

From the verified new package directory, stop Weston, update and run diagnostics. Updates keep the installed `~/.config/aiuser/aiuser.conf`.

```bash
aiuser stop
aiuser update --from "$PWD"
aiuser doctor
```

If you have the earlier standalone `ai` launcher, [check its version and removal procedure](docs/setup.md#older-launchers) first. Save its configuration before removing it.

Weston runs as the host user. Agent processes share the host kernel and may access the network. Use a VM for deliberately hostile code. Read the [security model](SECURITY.md) before granting tools access to sensitive projects.

## Project

Created by [Dmitry Kosatchev](https://github.com/kosatchev) and distributed under the [Apache License 2.0](LICENSE). For ordinary bugs and suggestions, open an [issue](https://github.com/kosatchev/aiuser/issues). See [Contributing](CONTRIBUTING.md) for tests and release checks.
