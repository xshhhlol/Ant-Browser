#!/usr/bin/env bash
# Prepare identical Chromium inputs on each disposable macOS runner.
set -euo pipefail
: "${GITHUB_WORKSPACE:?}" "${CORE_ROOT:?}" "${DEVELOPER_DIR:?}"
[[ ${RUNNER_ENVIRONMENT:-} == github-hosted && $(uname -m) == arm64 ]]
[[ -d "$DEVELOPER_DIR" && ! -e "$CORE_ROOT" ]]
mkdir -p "$CORE_ROOT/bin"
cd "$CORE_ROOT"

# Xcode bundles occupy most of the stock runner disk. Keep the selected SDK.
sudo xcode-select --switch "$DEVELOPER_DIR"
for app in /Applications/Xcode_*.app; do
  if [[ -d "$app" && ! -L "$app" && ! "$app/Contents/Developer" -ef "$DEVELOPER_DIR" ]]; then
    sudo rm -rf -- "$app"
  fi
done
df -h .
if ! xcrun metal --version >/dev/null 2>&1; then
  xcodebuild -downloadComponent MetalToolchain
fi
if ! xcrun metal --version >/dev/null 2>&1; then
  # Xcode 26 can leave the xcrun stub pointing at an unmounted component.
  metadata=$(xcodebuild -showComponent MetalToolchain -json)
  metal_root="$(jq -er '.toolchainSearchPath' <<<"$metadata")/Metal.xctoolchain"
  test -x "$metal_root/usr/bin/metal"
  ln -s "$metal_root/usr/bin" "$CORE_ROOT/metal-bin"
  cat > bin/xcrun <<'WRAPPER'
#!/bin/bash
case "$1" in
  metal) shift; exec "$CORE_ROOT/metal-bin/metal" -fmodules-cache-path="$CORE_ROOT/metal-modules" "$@" ;;
  metallib) shift; exec "$CORE_ROOT/metal-bin/metallib" "$@" ;;
  *) exec /usr/bin/xcrun "$@" ;;
esac
WRAPPER
  chmod +x bin/xcrun
fi
export PATH="$CORE_ROOT/bin:$PATH"
echo "$CORE_ROOT/bin" >> "$GITHUB_PATH"
xcrun metal --version
command -v greadlink >/dev/null || brew install coreutils

# Pin the same packaging and fingerprint sources used for the local arm64 build.
fetch_tree() {
  mkdir -p "$3"
  curl -fsSL --retry 3 "https://codeload.github.com/$1/tar.gz/$2" |
    tar -xz --strip-components=1 -C "$3"
}
fetch_tree ungoogled-software/ungoogled-chromium-macos 6a00dfe08591a15cfb0aed0edd292ba789d9a0d7 packaging
cd packaging
fetch_tree adryfish/fingerprint-chromium 13b89eae304123f0710f2d33fd0816a2f61d7ffc ungoogled-chromium
cp "$GITHUB_WORKSPACE/tools/chromium/window-label.patch" patches/
printf '\nwindow-label.patch\n' >> patches/series
# The upstream macOS manifest omits the Rust archive checksum.
echo 'sha256 = a7cfb30246204096d1d77481e0aa274b98762c529f85bd5a2064fcb68b777d97' >> downloads-arm64.ini
mkdir -p build/download_cache build/src
./retrieve_and_unpack_resource.sh -d -g arm64
python3 ungoogled-chromium/utils/prune_binaries.py build/src ungoogled-chromium/pruning.list
python3 ungoogled-chromium/utils/patches.py apply build/src ungoogled-chromium/patches patches
python3 ungoogled-chromium/utils/domain_substitution.py apply -r ungoogled-chromium/domain_regex.list -f ungoogled-chromium/domain_substitution.list build/src
./retrieve_and_unpack_resource.sh -d -p arm64
rm -rf build/download_cache

cd build/src
mkdir -p out/Default
cat ../../ungoogled-chromium/flags.gn ../../flags.macos.gn | sed 's/^symbol_level=1$/symbol_level=0/' > out/Default/args.gn
printf '\ntarget_cpu="arm64"\nuse_thin_lto=false\n' >> out/Default/args.gn
curl -fsSL --retry 3 'https://chrome-infra-packages.appspot.com/dl/gn/gn/mac-arm64/+/git_revision:6e8dcdebbadf4f8aa75e6a4b6e0bdf89dce1513a' -o "$CORE_ROOT/gn.zip"
(cd "$CORE_ROOT" && echo '7a8553970e70e04091b803b98e64dac242c7848f740c7b425b0d3e5fd439cfe4  gn.zip' | shasum -a 256 -c - && unzip -q gn.zip gn -d bin)
chmod +x "$CORE_ROOT/bin/gn"
python3 tools/rust/build_bindgen.py --skip-test
# A fresh VM must not make unchanged inputs newer than restored Ninja outputs.
find . -path ./out -prune -o -exec touch -h -t 202606010000.00 {} +
