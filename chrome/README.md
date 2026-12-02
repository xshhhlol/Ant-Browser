# Browser Core Placeholder

Place downloaded browser cores under this directory when running from source.

Published macOS and Linux packages include this placeholder only. Actual browser core binaries are user-managed and should live under the writable `chrome/` directory in the runtime state root.

## Custom window label

The instance editor saves the label and its visibility under 常规 → 窗口标识. On the next launch, Ant Browser passes the visible text in a single `--ant-window-label=<text>` argument. The desktop Views toolbar in the patched core displays it immediately before the address bar. Hidden and blank labels occupy no space.

The [toolbar patch](../tools/chromium/window-label.patch) targets fingerprint-chromium `148.0.7778.215`. For an existing build tree at this version, run the following from its Chromium source root, with the absolute path to the patch:

```sh
git apply --check /path/to/Ant-Browser/tools/chromium/window-label.patch
git apply /path/to/Ant-Browser/tools/chromium/window-label.patch
ninja -C out/Default chrome
```

For a fresh macOS build, use the [148.0.7778.215-1.1 macOS build instructions](https://github.com/ungoogled-software/ungoogled-chromium-macos/tree/148.0.7778.215-1.1) with [fingerprint-chromium 148.0.7778.215](https://github.com/adryfish/fingerprint-chromium/tree/148.0.7778.215) as the `ungoogled-chromium` submodule. Copy `window-label.patch` to the macOS packaging repository's `patches/` directory and append `window-label.patch` to its `patches/series` before running the upstream build. Register the resulting core separately in Ant Browser's 内核管理 and select it in the instance editor.

### Free GitHub Actions build for Apple Silicon

In a public repository, open **Actions → Build Chromium core (macOS arm64) → Run workflow** and leave the checkpoint field empty. The workflow uses the standard `macos-26` runner, pins Xcode 26.5 and the upstream sources, and restores matching Ninja output. Before the six-hour job limit it saves a checkpoint and starts a continuation on a fresh runner. The workflow stops if it cannot verify the free cache policy or save the checkpoint.

After a successful signature check and headless launch, the ZIP and its SHA-256 appear in a draft under **Releases**. GitHub automatically starts **Verify native Chromium toolbar** on that exact package. Its two-window test checks separate labels, their positions, and the space reclaimed after hiding a label. Download the ZIP and import it in Ant Browser's **内核管理 → 导入本地**. The build also works in a dedicated public repo containing this workflow, `tools/chromium/`, and the accompanying license. [GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions) · [Runner limits](https://docs.github.com/en/actions/reference/limits)
