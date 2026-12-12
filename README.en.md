# DeepSeek Harness Desktop for Linux

[简体中文](README.md) · **English**

A **double-click-to-run** desktop build of DeepSeek Harness for Linux, packaged as a single `.deb` for **amd64 (x86-64)** and **arm64**.

> ⚠️ **Unofficial project.** The engine (DeepSeek Harness) is developed and open-sourced by DeepSeek. This repository only provides the desktop shell and packaging scripts. See [NOTICE](NOTICE).

---

## What this is

A small program that does four things:

1. Starts the local DeepSeek Harness service (`dsh web`, bound to 127.0.0.1 only)
2. Shows it in a native window so it feels like a real desktop app
3. Keeps the server alive when you close the window, so it reopens instantly
4. Renders inside Chromium's SUID sandbox — it does not run with `--no-sandbox`

The package bundles Electron, Node.js and the engine itself — nothing else to install.

## Install

Grab the package for your architecture from [Releases](../../releases):

```bash
# Intel / AMD
sudo dpkg -i deepseek-harness-desktop_*_amd64.deb
# Raspberry Pi / ARM servers
sudo dpkg -i deepseek-harness-desktop_*_arm64.deb

# if dependencies are missing
sudo apt install -f
```

Then launch **DeepSeek Harness** from the application menu, or run `dsh-desktop`.

There is also a self-contained AppImage, for Fedora / Arch / openSUSE and other
non-Debian systems:

```bash
chmod +x DeepSeek-Harness-*.AppImage
./DeepSeek-Harness-*.AppImage
```

> An AppImage cannot carry a setuid helper, so it runs **without the sandbox**;
> install the `.deb` when you want Chromium's SUID sandbox.

Uninstall: `sudo dpkg -r deepseek-harness-desktop` (user data in `~/.dsh` is kept).

## Build it yourself

Needs a **Debian/Ubuntu** machine whose architecture matches the target package.

```bash
# 1. engine
npm i -g @deepseek-ai/dsh

# 2. Electron (version matching the engine, see packaging/README.md)
mkdir -p ~/.dsh/electron
unzip electron-v43.3.0-linux-x64.zip -d ~/.dsh/electron

# 3. package
git clone https://github.com/youngererer/dsh-desktop.git
cd dsh-desktop
./packaging/build-deb.sh              # detects the current arch
ARCH=arm64 ./packaging/build-deb.sh   # force a target
VERSION=0.2.2~rc5-2 MAINTAINER="You <you@example.com>" ./packaging/build-deb.sh
```

Output lands in `dist/`. For a single-file AppImage (same staging, different
wrapper):

```bash
./packaging/build-appimage.sh
ARCH=arm64 ./packaging/build-appimage.sh
```

## Known issues

- **The AppImage has no sandbox.** A mounted AppImage is read-only and normally `nosuid`, so it cannot carry a setuid helper; the launcher falls back to `--no-sandbox` and says so. Use the `.deb` when the sandbox matters.
- **The sandbox is on by default; `--no-sandbox` is only a fallback.** `postinst` sets `/opt/deepseek-harness/electron/chrome-sandbox` to `root:root 4755`, so Electron uses Chromium's SUID sandbox. Only when the helper is not configured — a hand-unpacked `dpkg -x` tree, `/opt` on a `nosuid` mount, or an upgrade from an older package — does the launcher fall back to `--no-sandbox`, and it prints why plus the one-line fix. `DSH_DESKTOP_REQUIRE_SANDBOX=1` refuses to start unsandboxed; `DSH_DESKTOP_NO_SANDBOX=1` forces it off.
- **Slow first launch.** Spinning up the local service takes 10–30 s; later launches are instant.
- **The `.deb` targets Ubuntu/Debian.** Other distros should use the AppImage; on a Debian-family system you can also `dpkg -x` the package and run `/opt/deepseek-harness/app/launch.sh` by hand.

## License

The shell code in this repository is MIT — see [LICENSE](LICENSE). Bundled third-party components (DeepSeek Harness, Electron, Node.js, …) are MIT or their own licenses — see [NOTICE](NOTICE).

No API keys are included; bring your own.
