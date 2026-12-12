## v0.2.2~rc5-2 — 沙箱默认开启，新增 AppImage

### 亮点

- **Electron 默认跑在 Chromium 的 SUID 沙箱里**（`.deb`），不再是无条件 `--no-sandbox`。
  `postinst` 会在安装、升级、`--reinstall` 时把 `chrome-sandbox` 设为 `root:root 4755`；
  沙箱没配好（`dpkg -x` 手工解包、`nosuid` 挂载、从旧版本升级）时启动器自动退回
  `--no-sandbox` 并打印原因与修复命令，不会再出现「点了图标什么都没发生」。
- **新增 AppImage 产物**：`chmod +x` 后双击即用，Fedora / Arch / openSUSE 等非 Debian 系也能跑。
- **新增两个开关**：`DSH_DESKTOP_REQUIRE_SANDBOX=1`（沙箱不可用则拒绝启动）、
  `DSH_DESKTOP_NO_SANDBOX=1`（强制关闭沙箱）。
- **新增 `packaging/verify-sandbox.sh`**：一条命令自测启动器三条分支与产物权限位。
- 包元数据补上 `Homepage:`；`packaging/build-deb.sh` 补上可执行位。

### 下载

| 你的系统 | 文件 | 说明 |
|---|---|---|
| Ubuntu / Debian / 银河麒麟 | `deepseek-harness-desktop_0.2.2~rc5-2_amd64.deb` | **推荐**，沙箱开启 |
| 同上，ARM64 | `deepseek-harness-desktop_0.2.2~rc5-2_arm64.deb` | 树莓派 / 鲲鹏 / 飞腾 |
| Fedora / Arch / openSUSE | `DeepSeek-Harness-0.2.2-rc5-2-amd64.AppImage` | 免安装，无沙箱 |

```bash
# .deb
sudo dpkg -i deepseek-harness-desktop_*.deb && sudo apt install -f
stat -c '%U:%G %a' /opt/deepseek-harness/electron/chrome-sandbox   # root:root 4755

# AppImage
chmod +x DeepSeek-Harness-*.AppImage && ./DeepSeek-Harness-*.AppImage
```

### 已知限制

- AppImage 挂载点只读且通常 `nosuid`，装不进 setuid helper，因此 **AppImage 没有沙箱**（启动器会提示）；需要沙箱请用 `.deb`。
- 首次启动需要 10–30 秒拉起本地服务，之后秒开。
- 未签名；Release 附 `SHA256SUMS.txt`，介意就从源码构建。
- 无自动更新（上游更新通道只覆盖 Windows / macOS）。

### 升级

```bash
sudo dpkg -i deepseek-harness-desktop_0.2.2~rc5-2_amd64.deb
```

用户数据（`~/.dsh`）与启动器状态（`~/.local/state/dsh-desktop`）不会被改动。
