# BOOTSTRAP — deploying this repo on a second Mac

Instructions for an **agent** bringing a fresh (or half-configured) Mac up to the
state of the reference machine, and proving it end to end.

The repo is cloned **as `~/.config` itself**, not into a subfolder. Most tools
find their config there natively — only three things need explicit wiring
(§3). The rest of this document is about dependencies, verification, and the
steps a machine cannot do for itself.

---

## 0. Contract

**You may**, without asking: `brew install`, `make`, `make install`, create the
symlinks in §3, `defaults import` the plists in §6, run every read-only check.

**You must not**, without asking:

- run `mon private` / `mon company` / `mon toggle …` — these physically move a
  monitor's input to the other machine and can leave the human without a screen.
  Verify with `mon status`, which only reads.
- run `mxbolt 1` / `mxbolt 2` / `mxbolt 3` — these hand the mouse to another
  host, and it cannot be taken back from this side (see `handoff/README.md`,
  "Switching is one-way"). Verify with bare `mxbolt`, which only reports.
- edit tracked files to hardcode this machine's user name. Everything is meant
  to work on both users (`adamwilczek` and `adam.wilczek`). §7 lists the places
  that are not there yet — report them, do not silently fork them.
- install casks the config does not reference, or change macOS settings beyond
  §6.

**Finish with the report in §9.** A step you could not complete is a line in the
report, not a reason to stop — do every independent step first.

---

## 1. Preflight

| # | Check | Command | Pass |
|---|-------|---------|------|
| 1.1 | Apple Silicon | `uname -m` | `arm64` (paths below assume `/opt/homebrew`) |
| 1.2 | Homebrew | `brew --prefix` | `/opt/homebrew` |
| 1.3 | Xcode CLT | `xcode-select -p` | a path; else `xcode-select --install` (**interactive GUI — hand to human**) |
| 1.4 | Repo location | `git -C ~/.config rev-parse --show-toplevel` | `/Users/<user>/.config` |
| 1.5 | Branch clean | `git -C ~/.config status --short` | empty |

If 1.4 fails, the repo is in the wrong place. Clone it as `~/.config`:

```sh
git clone <this-repo> ~/.config
```

Do not move an existing `~/.config` aside without asking — it may hold
unversioned state (`gh`, `gcloud`, `atuin`, `raycast` all live there).

---

## 2. Dependencies

### 2.1 Formulae the tracked config actually references

```sh
brew install \
  atuin bat carapace direnv eza fd fzf fzf-tab hidapi lazygit m1ddc \
  neovim nushell powerlevel10k reattach-to-user-namespace ripgrep \
  starship tmux zoxide zsh-autosuggestions zsh-syntax-highlighting
```

| Package | Referenced by | Missing ⇒ |
|---|---|---|
| `powerlevel10k` | `home/.zshrc` theme block | no prompt, bare zsh |
| `zsh-autosuggestions`, `zsh-syntax-highlighting`, `fzf-tab` | `home/.zshrc` plugins | completion/UX gone, shell still works |
| `zoxide` | `.zshrc`, `nushell/env.nu` | `cd` alias breaks (`alias cd="z"`) |
| `atuin` | `.zshrc`, `nushell/env.nu` | history search gone |
| `carapace`, `starship` | `nushell/env.nu` | nushell has no completions / no prompt |
| `fzf`, `fd`, `ripgrep`, `bat`, `eza` | `.zshrc` aliases + fzf-tab previews + nvim/telescope | previews empty, `ls`/`cat` fall back |
| `tmux` | `ghostty/config` launches it on every terminal | **Ghostty opens to an error** |
| `reattach-to-user-namespace` | tmux-yank clipboard on macOS | copy out of tmux fails |
| `neovim`, `lazygit` | `nvim/` (LazyVim) | — |
| `hidapi` | `handoff/Makefile` | `mxbolt` will not compile |
| `m1ddc` | `handoff/bin/mon` (hardcoded `/opt/homebrew/bin/m1ddc`) | monitor switching dead |
| `direnv` | `.envrc` in this repo | repo's SSH-key override never applies |

### 2.2 Optional — only if the human uses that role

`aichat` (needed by `tmux/scripts/tmux-ai-ask.sh` and `aichat/`), `pyenv`, `uv`,
`go`, `terraform`, `jq`, `gh`, `yazi`, `google-cloud-sdk`, `kubectl`.
All are guarded by `command -v` in `home/.zshrc` — their absence is silent and
harmless. Report which ones are missing; do not install them unprompted.

### 2.3 Casks

```sh
brew install --cask karabiner-elements ghostty font-hack-nerd-font
```

`iterm2` only if the human wants it (see §6.4). `logi-options+` is needed once,
to pair the mouse to this machine's Bolt receiver (§6.6).

### 2.4 Verify

```sh
for b in tmux rg fd fzf bat eza zoxide atuin carapace starship nvim nu \
         m1ddc direnv lazygit git; do
  printf '%-12s %s\n' "$b" "$(command -v $b || echo 'MISSING')"
done
brew list --formula | grep -qx hidapi && echo 'hidapi ok' || echo 'hidapi MISSING'
```

Pass: no `MISSING` in the required set.

---

## 3. Wiring — the things that are not automatic

Everything else (`nvim/`, `tmux/`, `ghostty/`, `karabiner/`, `opencode/`,
`aichat/`, `starship/`) is read straight out of `~/.config` by the tool itself.

```sh
ln -sfn ~/.config/home/.zshrc    ~/.zshrc
ln -sfn ~/.config/home/.p10k.zsh ~/.p10k.zsh
ln -sfn ~/.config/nushell "$HOME/Library/Application Support/nushell"
```

The third one is the easy one to miss: nushell does **not** read
`~/.config/nushell` on macOS, it reads `~/Library/Application Support/nushell`.

Before running that third line, check whether the target is already a **real
directory** — if nushell has ever been started on this machine it is, and it
holds `history.sqlite3`. `ln -sfn` would then quietly create the link *inside*
it and nothing would take effect. Move it aside first and ask the human whether
the old history is worth keeping:

```sh
ls -ld "$HOME/Library/Application Support/nushell"   # symlink, real dir, or absent?
```

Then TPM, which tmux cannot bootstrap itself:

```sh
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
```

Verify:

```sh
ls -ld ~/.zshrc ~/.p10k.zsh "$HOME/Library/Application Support/nushell"
ls -d ~/.tmux/plugins/tpm
```

(`-d`, not plain `-l` — otherwise the listing follows the nushell symlink into
the directory and you cannot see whether the link exists at all.)

### 3.1 Shared git settings

`git/config` holds the settings both machines want — notably
`push.autoSetupRemote`, without which `git push` (and the `gp` alias) refuses
every branch that does not exist on the remote yet. Git does **not** load it on
its own: `~/.config/git/config` is read only when `~/.gitconfig` is absent, and
it is not. Wire it in once:

```sh
git config --global include.path "~/.config/git/config"
```

Keep the tilde quoted — git stores it literally and expands it per user, which
is the whole point on a machine with a different user name.

Identity stays out of the repo. `~/.gitconfig` keeps `user.name` / `user.email`
(different address on the company Mac) and anything else machine-local.

Verify:

```sh
git config --get push.autoSetupRemote     # true
git config --get init.defaultBranch       # main
git config --get user.email               # the right address for THIS machine
```

Pass: all three are symlinks pointing into `~/.config`, and tpm exists.

---

## 4. handoff — build and install

Full background: `handoff/README.md`. Short version:

```sh
cd ~/.config/handoff
make && make install        # -> ~/.local/bin/mxbolt
```

`bin/mon` is deliberately **not** installed — Karabiner calls it in place at
`$HOME/.config/handoff/bin/mon`.

`~/.local/bin` must be on `PATH` for interactive use; Karabiner does not care,
it uses the full path.

Verify (both read-only):

```sh
~/.local/bin/mxbolt            # expect: hostow=N  aktualny=M
~/.config/handoff/bin/mon status
m1ddc display list
```

| Output | Meaning |
|---|---|
| `mxbolt` prints host/slot | receiver found, device index auto-discovered — done |
| `Zadne urzadzenie na odbiorniku nie wspiera ChangeHost` | receiver is visible but the mouse is not paired to **it** → §6.6 |
| `Nie moge otworzyc odbiornika` | no Bolt receiver on this machine's USB → §6.5 |
| `mon status` lists both monitors | DDC works |
| `mon status` says `unknown` | that monitor is not reachable over DDC from here → §6.5 (no hub/dock passes DDC) |

---

## 5. Karabiner

The config is already in place: Karabiner reads `~/.config/karabiner/karabiner.json`,
which **is** the tracked file in this repo. Nothing to copy.

Automated check — confirm every `shell_command` resolves under Karabiner's own
environment (minimal `PATH`, but `HOME` is set, which is why the rules use
`$HOME/...`):

```sh
python3 -c "import json;json.load(open(\"$HOME/.config/karabiner/karabiner.json\"));print('JSON ok')"

grep -o '"shell_command": "[^"]*"' ~/.config/karabiner/karabiner.json |
  sed 's/.*: "//;s/"$//' | while read -r cmd; do
    bin=$(env -i PATH=/usr/bin:/bin:/usr/sbin:/sbin HOME="$HOME" /bin/sh -c "set -- $cmd; echo \$1")
    printf '%-45s %s\n' "$cmd" "$([ -x "$bin" ] && echo OK || echo "MISSING $bin")"
  done
```

Pass: `JSON ok` and six `OK` lines (F19/F20 → `mxbolt`, F13–F16 → `mon`).

This proves the paths resolve. It does **not** prove Karabiner fires the rule —
that needs a key press, which is §6.1.

Note: `karabiner/assets/` and `karabiner/automatic_backups/` are gitignored, so
they are not on this machine. That is intentional — adding a rule through the UI
*copies* it out of `assets/`, so only `karabiner.json` is the source of truth.

---

## 6. Manual — human only

An agent cannot do these. List the ones still outstanding in the report.

**6.1 Karabiner permissions and devices.** System Settings → Privacy & Security
→ **Input Monitoring** and **Accessibility**: enable Karabiner-Elements and its
helpers. Then Karabiner Settings → **Devices**: the Glove80 (`0x16C0:0x27DB`)
must **not** be marked *ignore*, or no rule applies to it — and
Karabiner-EventViewer will still show the keypresses, which makes this look like
something else. Finally press **F13** and **F19** once each and confirm a
monitor and the mouse actually move. This is the only real end-to-end proof.

**6.2 macOS keyboard preferences.** See `macos/README.md`:

```sh
defaults import com.apple.symbolichotkeys ~/.config/macos/com.apple.symbolichotkeys.plist
defaults import com.apple.HIToolbox ~/.config/macos/com.apple.HIToolbox.plist
/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u
```

Agent may run these; the **log out / log back in** afterwards is the human's.
Note this overwrites the machine's current shortcut set — confirm before running
on a Mac that is already in use.

**6.3 Secrets.** `~/.secretsrc` is not in the repo and never will be. Without it
`tmux/scripts/tmux-ai-ask.sh` and `aichat` have no API keys. The human copies it
over out of band.

**6.4 direnv and the SSH key.** `.envrc` in this repo forces
`GIT_SSH_COMMAND='ssh -i ~/.ssh/id_ed25519_private'`. On a machine where that
key does not exist, **every git operation in this repo fails**. The human must
either place the key or adjust `.envrc` for this machine. Then:

```sh
direnv allow ~/.config
```

**6.5 iTerm2** (skip if using Ghostty only): Settings → General → Settings →
*Load settings from a custom folder* → `~/.config/iterm2/config`.

**6.6 Desk hardware.** From `handoff/README.md`:

- cables per the wiring table — each Mac reaches one monitor over USB-C and the
  other over DP, mirrored;
- the Bolt receiver must sit in the **P3425WE** hub, because that monitor's USB
  hub belongs to this Mac. In the U3824DW hub it travels to the other Mac;
- connect monitors **directly** — no dock or USB-C hub passes DDC (seven tested);
- pair the MX Master 3S to this machine's Bolt receiver via Logi Options+;
- verify the `mon` input table at the top of `handoff/bin/mon` still matches the
  physical wiring — the roles are mirrored per machine but the *input numbers*
  are a property of the desk, not of the Mac.

**6.7 Glove80 keymap.** The macros that emit F13–F16 / F19/F20 live in the
keyboard's own keymap repo, not here. The sentinel table in
`handoff/README.md` is the contract between the two — if the keyboard was never
flashed with it, Karabiner will never see a sentinel.

**6.8 Stream Deck profile.** `handoff/streamdeck/` is **gitignored** — the
profile and its icons are not in this repo and will not arrive with the clone.
Copy them from the reference machine if the human wants the Stream Deck buttons.

**6.9 tmux plugins.** Open tmux and press `prefix` + `I` once (TPM installs the
plugins listed in `tmux/tmux.conf`).

**6.10 nvim plugins.** First `nvim` launch syncs lazy.nvim. Mason then pulls
`pyright`/`ruff`/`gopls` on demand. `markdown-preview.nvim` has a build step
needing node/yarn.

---

## 7. Known machine-specific leftovers

These tracked files still hardcode `/Users/adamwilczek`. Report what you find;
change only what the human approves.

| File | What breaks on the other user | Severity |
|---|---|---|
| `home/.zshrc:105-107` (Docker init) | guarded by `[ -f ]` → silently skipped | cosmetic |
| `home/.zshrc:126-128` (bun completions) | guarded by `[ -s ]` → silently skipped | cosmetic |
| `nvim/lua/plugins/obsidian.lua:28` | obsidian.nvim points at a vault that does not exist | breaks the plugin |
| `opencode/opencode.json:15` (`VAULT_PATH`) | the `nobleBrainer` MCP server starts with a bad path | breaks that MCP |
| `iterm2/config/com.googlecode.iterm2.plist:956` | a stale default path inside an exported plist | cosmetic |

Already fixed and expected to stay fixed — if you see these regress, something
re-forked the config:

- `karabiner/karabiner.json` uses `$HOME/...`, never `/Users/<name>/...`
- `handoff/mxbolt.c` auto-discovers the receiver device index instead of
  assuming `1` (the two Macs pair in different orders)

---

## 8. Symptom → cause

| Symptom | First thing to check |
|---|---|
| Ghostty opens and immediately errors | `tmux` not installed (§2.1) |
| Prompt is bare `%` | `powerlevel10k` missing, or `~/.zshrc` is not a symlink (§3) |
| nushell starts with no prompt/completions | the `Library/Application Support` symlink (§3) |
| A Karabiner rule does nothing, EventViewer shows the key | device marked *ignore* in Devices tab (§6.1) |
| Karabiner rule fires only with no modifier held | missing `"modifiers": {"optional": ["any"]}` in the rule |
| `shell_command` does nothing | `PATH` is minimal in Karabiner's env — spell the binary out; `$HOME` *is* available |
| `mxbolt` says no device supports ChangeHost | mouse not paired to **this** receiver (§6.6), or try `-d 1` … `-d 6` |
| `mon` says a monitor "refused input" | monitor behind a dock/hub — DDC does not pass (§6.6) |
| `mon status` shows `other(-7)` or `unknown` intermittently | a read failure is noise, not signal — re-run; do not treat it as state |
| `git push` says "current branch has no upstream" | `git/config` not included from `~/.gitconfig` (§3.1) |
| `gm` says "no origin/HEAD" | `git remote add` never sets it — `git remote set-head origin --auto` |
| Any git command in `~/.config` fails on SSH | `.envrc` points at a key this machine does not have (§6.4) |

---

## 9. Report template

```
## Bootstrap report — <hostname>, user <name>, <date>

### Done
- [component] — <verification command> → <actual output>

### Degraded (works, something optional missing)
- [component] — <what is missing> — <consequence>

### Blocked / needs a human
- [§ref] <what> — <why an agent cannot do it>

### Not verified
- <check that could not be run, and what it would have proven>

### Hardcoded-path findings (§7)
- <file:line> — <still present / fixed with approval>
```

Be explicit in **Not verified**. The two checks an agent cannot close by itself
are a physical key press on the Glove80 (§6.1) and the desk wiring (§6.6);
everything else in this document is machine-checkable.
