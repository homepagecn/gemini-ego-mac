#!/bin/zsh -f
# Gemini + ego lite for macOS. Double-click in Finder, or run with --check.
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin
export LC_CTYPE=UTF-8
cd /
mode=${1:-install}
case "$mode" in
  install|--check) ;;
  -h|--help)
    print '双击安装缺少的应用，或使用 --check 检查已安装的应用和 MCP 工具。'
    exit 0 ;;
  *) print -u2 '可用参数为 --check 或 --help。'; exit 2 ;;
esac

fail() { print -u2 -r -- "✗  $*"; exit 1; }

print
print '  Gemini  ×  ego lite     /     Mac 安装助手'
print '  ─────────────────────────────────────────'
[[ $(uname -s) == Darwin && $(sysctl -n hw.optional.arm64 2>/dev/null) == 1 ]] ||
  fail 'Gemini 桌面版需要 Apple 芯片的 Mac。未进行安装。'
os_version=$(sw_vers -productVersion)
(( ${os_version%%.*} >= 15 )) || fail "当前系统为 $os_version。Gemini 桌面版需要 macOS 15 或更高版本。"
(( EUID != 0 )) || fail '请用自己的 Mac 账号运行，无需 sudo。'

system_apps=/Applications
user_apps="$HOME/Applications"
target=$system_apps
[[ -w $target ]] || target=$user_apps
ego_team=JGQLC6YQYJ
gemini_team=EQHXZ8M8AV
ego_id=com.citrolabs.ego.lite
gemini_id=com.google.GeminiMacOS
tmp=''
mounted=''
cleanup() {
  if [[ -n $mounted ]]; then
    hdiutil detach -quiet "$mounted" || {
      print -u2 -r -- "请在 Finder 中推出安装磁盘，临时目录暂时保留在 $tmp"
      return 0
    }
    mounted=''
  fi
  if [[ -n $tmp ]]; then
    rm -rf -- "$tmp"
    tmp=''
  fi
}
trap cleanup EXIT
trap 'exit 130' INT TERM HUP

# The official HFS image carries FinderInfo. Check signed contents and sealed
# symlinks without rewriting any metadata. New apps must also pass Gatekeeper.
publisher_ok() {
  codesign --verify --strict=symlinks -R="anchor apple generic and identifier \"$2\" and certificate leaf[subject.OU] = \"$3\"" "$1"
}

typeset -a launch
install_app() {
  local name=$1 bundle=$2 team=$3 url=$4 app src current
  for app in "$system_apps/$name.app" "$user_apps/$name.app"; do
    if [[ -e $app || -L $app ]]; then
      current=$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist" 2>/dev/null || true)
      [[ $current == $bundle ]] || fail "同名目录并非预期的应用，已保留原文件 $app"
      print -r -- "  已安装，保留 $app"
      if ! publisher_ok "$app" "$bundle" "$team"; then
        [[ $bundle != $ego_id ]] || fail '已有 ego lite 的签名未通过验证，未运行其工具。请通过官网更新。'
        print -u2 -r -- "  提醒：已有 $name 未通过整包签名验证，不会自动启动。请用官方版本核对。"
      else
        launch+=("$app")
      fi
      REPLY=$app
      return
    fi
  done
  [[ $mode != --check ]] || fail "未找到 $name。双击 Install.command 安装。"

  if [[ $bundle == $ego_id ]]; then
    # Read the current ARM64 URL as text. Never run the remote installer script.
    current=$(curl -q -fsSL --proto '=https' --max-time 12 \
      https://raw.githubusercontent.com/citrolabs/ego-lite/main/skills/ego-browser/scripts/install.sh 2>/dev/null |
      sed -nE 's@^DMG_URL_ARM64="(https://cdn\.ego\.app/setup/macos/arm64/egolite-[a-zA-Z0-9_-]+\.dmg)"$@\1@p' || true)
    if [[ -n $current && $current != *$'\n'* ]]; then url=$current; fi
  fi

  app="$target/$name.app"
  mkdir -p "$target"
  tmp=$(mktemp -d "$target/.gemini-ego.XXXXXX")
  print -r -- "  正在从官方站点下载 $name …"
  curl -q -fL --proto '=https' --connect-timeout 20 --retry 2 --progress-bar \
    -o "$tmp/setup.dmg" "$url" || fail "下载失败，请联网后重试。下载地址为 $url"
  mkdir "$tmp/volume"
  hdiutil attach -quiet -readonly -nobrowse -mountpoint "$tmp/volume" "$tmp/setup.dmg" ||
    fail "无法打开 $name 安装镜像。"
  mounted="$tmp/volume"
  src="$mounted/$name.app"
  [[ -d $src && ! -L $src ]] || fail "镜像中没有找到 $name.app。"
  print '  正在核验发布者签名和 macOS 安全评估 …'
  ditto "$src" "$tmp/$name.app"
  publisher_ok "$tmp/$name.app" "$bundle" "$team" || fail "$name 签名验证失败，已停止安装。"
  spctl --assess --type execute "$tmp/$name.app" || fail "macOS 未通过 $name 安全评估。"
  [[ ! -e $app ]] || fail "安装期间发现同名应用，已保留 $app。"
  mv -n "$tmp/$name.app" "$app"
  cleanup
  print -r -- "  已安装 $app"
  launch+=("$app")
  REPLY=$app
}

print
print '  1 / 3    检查应用'
install_app 'ego lite' "$ego_id" "$ego_team" \
  https://cdn.ego.app/setup/macos/arm64/egolite-fHoqgZ74bOEM.dmg
ego=$REPLY
install_app Gemini "$gemini_id" "$gemini_team" https://gemini.google/download/mac/

print
print '  2 / 3    检查本地 MCP'
helper="$ego/Contents/Frameworks/ego Framework.framework/Helpers/ego-browser-mcp"
[[ -x $helper ]] || fail '当前 ego lite 缺少 ego-browser-mcp，请在应用内更新后再运行。'
publisher_ok "$helper" com.citrolabs.ego.ego-browser-mcp "$ego_team" ||
  fail 'ego-browser-mcp 发布者验证失败，未执行此程序。'
tools=$("$helper" serve <<'MCP'
{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"gemini-ego-setup","version":"1.0"}}}
{"jsonrpc":"2.0","method":"notifications/initialized"}
{"jsonrpc":"2.0","id":2,"method":"tools/list"}
MCP
) || fail '本机 MCP 无法启动，请在 ego lite 中完成初始设置后重试。'
[[ $tools == *'"name":"space_open"'* && $tools == *'"name":"code_run"'* ]] ||
  fail '未找到 space_open 和 code_run，请更新 ego lite 后重试。'
print '  ✓  本机 MCP 已响应，包含 space_open 和 code_run。'
print '  Gemini 中的授权和实际网页操作需在应用内确认。'
mcp_cmd=${(qqq)helper}
description='使用本机 ego lite 浏览器打开和操作网页'
sample='请只用本机 ego lite 打开 https://example.com/，读取网页标题，完成后关闭本次任务空间。如果工具调用失败，请直接报告错误。'
print
print '  3 / 3    关联 Gemini'
print '  已能从 @ 菜单选择 ego-browser 的 Mac 可以跳过关联。'
print '  首次使用请先完成 ego lite 欢迎页，Chrome 数据可不导入。'
print '  在 Gemini 打开「自定义 → 关联应用 → ＋ 自定义 → 本地 MCP」。'
print '  名称    ego-browser'
print -r -- "  说明    $description"
print '  命令    请保留下方的双引号'
print -r -- "$mcp_cmd"
print
print '  确认工具权限后，新对话输入 @ego 并选中 ego-browser，再输入'
print -r -- "$sample"
print '  预期标题为 Example Domain。请确认 Code run 成功。'
if [[ $mode == --check ]]; then
  (( ${#launch} == 2 )) || exit 3
  exit 0
fi

for app in "${launch[@]}"; do
  open "$app"
done
if [[ -t 0 ]]; then
  print
  print '  需要复制时输入数字并回车，粘贴后可回到此窗口继续。'
  while true; do
    printf '  [1] 名称   [2] 说明   [3] 命令   [4] 测试提示词    [回车] 退出  › '
    read -r choice || break
    case $choice in
      1) value=ego-browser ;;
      2) value=$description ;;
      3) value=$mcp_cmd ;;
      4) value=$sample ;;
      '') break ;;
      *) continue ;;
    esac
    printf '%s' "$value" | pbcopy
    print '  已复制，回到 Gemini 按 ⌘V 粘贴。'
  done
fi
