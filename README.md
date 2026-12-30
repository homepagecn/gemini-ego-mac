# Gemini × ego lite for Mac

在 Gemini 桌面版里用 `@ego-browser` 打开网页、读取内容或操作表单。这个社区安装助手会下载缺少的应用，检查本机 MCP 工具，并给出这台 Mac 对应的关联命令。

**适用环境**　Apple 芯片 Mac，macOS 15 或更高版本，Gemini 桌面版需提供「本地 MCP」入口。安装时需联网，无需 Node.js、Homebrew 或管理员密码。

## 1. 安装

在 Mac 的「终端」中粘贴下面一行。它会下载并运行 [v1.0.0 的安装脚本](https://github.com/homepagecn/gemini-ego-mac/blob/v1.0.0/Install.command)，运行前可先查看源码。

```sh
setup=$(curl -qfsSL https://raw.githubusercontent.com/homepagecn/gemini-ego-mac/v1.0.0/Install.command) && /bin/zsh -f -c "$setup"
```

也可以 **[下载 Mac 安装包](https://github.com/homepagecn/gemini-ego-mac/releases/download/v1.0.0/Gemini-ego-lite-Mac.zip)**，解压后双击 `Install.command`。同目录的 `关联指南.html` 可以离线打开，里面有复制按钮。

脚本从 [ego lite](https://github.com/citrolabs/ego-lite) 和 [Google](https://gemini.google/mac/) 的官方渠道下载应用，检查发布者签名和 macOS 安全评估。优先安装到 `/Applications`，没有写入权限时安装到 `~/Applications`。已安装的应用会保留，更新请使用应用自己的更新功能。

首次打开 ego lite 时，自行决定是否导入 Chrome 数据。测试公开网页可以跳过导入。登录 Gemini 后继续。

## 2. 在 Gemini 里关联一次

在 Gemini 桌面版依次点击 **自定义 → 关联应用 → ＋ 自定义 → 本地 MCP**。如果已经能使用 `@ego-browser`，直接跳到第 3 步。

| 字段 | 填写内容 | 在安装窗口输入数字并回车即可复制 |
| --- | --- | --- |
| 名称 | `ego-browser` | `1` |
| 说明 | 使用本机 ego lite 浏览器打开和操作网页 | `2` |
| 命令 | 使用安装窗口显示的完整路径，保留双引号 | `3` |

如果安装在系统「应用程序」目录，命令如下。

```sh
"/Applications/ego lite.app/Contents/Frameworks/ego Framework.framework/Helpers/ego-browser-mcp"
```

点击「继续」，核对要授权的操作并确认关联。不同版本或账号的菜单可能有差异，也可以从 **设置 → 个性化智能服务 → 关联的应用 → 管理** 进入。

> `code_run` 可以执行本机代码，ego lite 也能操作已登录的网页。请保留需要的操作确认，谨慎授予完整文件访问权限。安装脚本不会替你同意授权、导入浏览器数据或添加后台转接服务。

## 3. 验证浏览器操作

新建 Gemini 对话，输入 `@ego`，从「关联的应用」中选中 **ego-browser**。粘贴下面的测试提示词，或在安装窗口输入 `4` 并回车复制。

> 请只用本机 ego lite 打开 https://example.com/，读取网页标题，完成后关闭本次任务空间。如果工具调用失败，请直接报告错误。

预期标题是 **Example Domain**。展开 Gemini 的执行记录，确认 **Ego Browser → Code run** 成功。脚本的本机检查只验证 `space_open` 和 `code_run` 可被列出，实际控制浏览器还取决于 Gemini 的权限。

## 排查问题

| 现象 | 处理方法 |
| --- | --- |
| 找不到「本地 MCP」 | 确认使用 Mac 桌面版，并核对当前账号和版本是否提供此功能。GitHub 上的 `npx skills add` 只安装技能。 |
| 启动失败，退出码 126 | 查看 Gemini 的服务器日志，核对路径、双引号和本地执行权限。 |
| Space open 成功，Code run 返回退出码 4 | 确认本机 ego lite 已完成初始设置并正在运行，在新对话中重试。如日志显示系统拦截了进程间通信，请参考 [ego lite 的本机连接说明](https://lite.ego.app/document/zh/docs/custom-agent-harness)。 |
| 已安装的 Gemini 整包签名验证失败 | 脚本会保留现有应用并跳过自动启动。请核对报错组件及官方版本。只检查模式会返回退出码 3。 |

在解压目录运行 `./Install.command --check` 可以只检查安装和本机工具，不下载或打开应用。要解除关联，在 Gemini 的「关联应用」中选择 ego-browser 并解除关联。要移除应用，退出后将相应应用移至废纸篓。

## 开发与测试

在 Apple 芯片 Mac 上准备两个官方下载的 DMG 文件。集成测试使用 Python 3，在临时目录内挂载镜像、复制应用、核验签名并检查 MCP 工具列表。测试会模拟打开应用的请求，保留已有安装和对话。

```sh
/bin/zsh -n Install.command
python3 tests/test_install.py /path/to/ego.dmg /path/to/Gemini.dmg
```
