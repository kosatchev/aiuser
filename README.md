# AIUser

[Русский](README.ru.md) · [Operator guide](docs/guide.md) · [Security](SECURITY.md) · [Changes](CHANGELOG.md)

Run coding agents and graphical applications under a separate Linux account. AIUser switches identity before entering the workspace. Its optional desktop uses nested Weston and a dedicated Wayland socket.

```bash
aiuser run codex
ai desktop codex -C my-project
ai desktop --terminal
```

`ai` is a case-sensitive shortcut to `aiuser`. Existing programs called `ai` are preserved.

## Install from a release

Download the archive and its matching `.sha256` file from [GitHub Releases](https://github.com/kosatchev/aiuser/releases). In a trusted directory under your home, verify the download and extract it.

```bash
sha256sum --check aiuser-0.5.0.tar.gz.sha256 &&
tar -xzf aiuser-0.5.0.tar.gz &&
cd aiuser-0.5.0
```

For an existing AIUser installation, stop Weston and run `aiuser update --from "$PWD"` from the extracted directory. The update preserves the installed `aiuser.conf`. Run `aiuser doctor` afterwards.

## First installation

Use a systemd-based Debian, Ubuntu or Linux Mint host. Run the launcher from your regular account. Keep the checkout in a trusted directory under your home. The host home must have mode 0700 or 0750 and exclude the agent. Review the [account setup](docs/setup.md) first.

The default target account is `aiuser` with workspace `/home/aiuser/workspace`. The installer leaves accounts, memberships, project data and sudo policies unchanged. Edit `aiuser.conf` to select another existing account.

```bash
sudo apt install acl util-linux
# Optional desktop and terminal
sudo apt install weston wayland-utils foot
./aiuser doctor --preinstall
./aiuser install
~/.local/bin/aiuser doctor
```

Include `~/.local/bin` in your PATH. When another executable called `ai` is found, the installer skips the shortcut. Use `aiuser` directly in that case.

If the old launcher owns `ai`, save its configuration and check the account name. Preview its removal with the old uninstaller before retiring it. After freeing the name, run `./aiuser install` from the reviewed checkout. Compare `ai version` with `aiuser version` before using the shortcuts below.

## Everyday use

| Command | Action |
|---|---|
| `ai run id` | Check the effective account |
| `ai run codex -C my-project` | Open a project relative to the current agent working directory |
| `ai run --memory=4G --cpu=200% codex` | Limit one invocation with a systemd scope |
| `ai desktop` | Start or reuse Weston |
| `ai status`, `ai logs`, `ai stop` | Inspect or stop the managed desktop |
| `ai doctor --export ~/migration.json` | Record account and permission metadata on the old machine |
| `./aiuser doctor --migration ~/migration.json` | Check a migration using the new checkout |
| `ai update --from ~/Downloads/aiuser` | Update from a trusted local package, keeping installed settings |
| `ai uninstall --dry-run` | Preview removal before running `ai uninstall` |

Weston runs as the host user. Agent processes share the host kernel and may access the network. Read [SECURITY.md](SECURITY.md) before granting tools access to sensitive projects.

Development instructions and release checks live in [CONTRIBUTING.md](CONTRIBUTING.md).
