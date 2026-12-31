# 随心记 · Everydaynotes

一张常驻 Mac 桌面的日笺。按下 **⌥ 空格** 记下安排和灵感，按 **Esc** 收起。每天按北京时间换页，原文保留为普通 Markdown 文件。

**v1.2** · macOS 15+ · SwiftUI / AppKit · 中文界面

## 开始使用

使用与源码版本匹配的 Apple Silicon 版 ZIP，解压后把「随心记.app」放进应用程序文件夹。首次使用需允许访问桌面，以便创建和保存日记。需要登录时打开，可将应用加入 macOS 的登录项。

发行包使用本地临时签名，未经过 Apple 公证。如果 macOS 阻止运行，可按下方步骤从源码构建。无需修改全局安全设置。

## 写下想法，再看下一步

- **随记**　边写边保存。点击天气切换城市，默认广州。通过「··· → 背景图片」选择山景、固定照片或每日随机相册，还可以调整透明度、位置和取景。
- **待办**　按截止日期分组，点击 DDL 修改日期和时间。复杂任务可展开 AI 规划参考。完成状态由你勾选。
- **记忆**　搜索长期记录，回看提取依据，也可以手动添加或移除。
- **汇报**　有待办或当天进展时按北京时间 09:00 和 18:00 汇总。应用运行时可收到提示，也可手动生成。
- **AI**　用 Markdown 阅读整理结果、表格和调研链接。请核实自动提取的日期、建议和引用。

## 快捷键

| 按键 | 功能 |
| --- | --- |
| ⌥ 空格 | 全局显示或隐藏，占用时尝试 ⌃⌥ 空格 |
| Esc | 收起窗口，菜单栏的方框铅笔图标可以重新打开 |
| ⌘ ↩ | 立即整理当天笔记 |
| ⌘ 1 / ⌘ 2 | 切换随记 / AI |
| ⌘ P | 切换置顶 |
| ⌘ Q | 退出并停止后台处理 |

## AI 与数据

首次使用会打开 **AI 设置中心**，也可点击底部的服务名称或「··· → AI 设置中心」。新安装默认纯本地，自动整理关闭。已有自动整理的用户升级时保留 Codex 模式。

| 模式 | 连接方法 |
| --- | --- |
| ChatGPT | 安装 [Codex CLI](https://github.com/openai/codex)，点击浏览器登录。已有 CLI 登录可以直接检测。若未打开浏览器，在终端运行 `codex login`。可单独控制整理时的网页搜索。 |
| Gemini | 安装 [官方 Antigravity CLI](https://antigravity.google/docs/install/?tab=cli) 后选择 Gemini，点击「浏览器登录」并完成 Google 授权。已有登录可直接「检测登录」。点击「读取模型」选择账号可用的 Gemini 模型，或保留自动选择。测试通过后保存。 |
| API 密钥 | 从 OpenAI、Google Gemini、xAI Grok、Anthropic Claude 中选择，按界面链接获取自己的 API Key，填写账号可用的模型 ID。也可选择兼容 OpenAI Chat Completions 的 HTTPS Base URL（例如 `https://example.org/v1`）。 |
| 纯本地 | 无需账号。不发起 AI 请求、网页搜索或天气更新。可以手动管理记忆与待办，查看既有报告，使用本地汇报。 |

点击「测试连接」发送一条固定样例，确认模型能返回可解析的 JSON。测试本身可能产生费用。成功后点「保存」。切换服务商会重置自动整理开关，防止历史数据直接发送到新服务。开启 API 自动整理前先通过测试。预填模型可能因账号和地区而不可用，可以自行更改。API 模式不使用搜索工具，仅 Codex 模式提供网页检索。

Gemini 账号模式使用未经修改的官方 agy CLI（本机验证版本 1.5.31）。支持 ~/.local/bin、/opt/homebrew/bin、/usr/local/bin。若浏览器未自动打开，在终端运行 `agy login`。账号和授权由官方 CLI 管理，使用 Antigravity 额度。随心记使用标准输入传递提示词，不读取 Google 令牌。CLI 可能保留会话、加载用户全局设置及扩展，处理敏感内容前请检查相关设置。此模式不提供联网调研。详见 [Google 条款](https://antigravity.google/terms) 和 [无界面模式说明](https://antigravity.google/docs/cli/headless/)。

Claude 和 Grok 使用各自 API 密钥。随心记不收集 Claude.ai 登录信息，不转发个人订阅令牌。[Anthropic 使用说明](https://code.claude.com/docs/en/legal-and-compliance)

API Key 按服务商保存到 macOS 钥匙串，自定义地址单独区分。留空可沿用已保存的密钥，点击删除并确认会立即移除本机副本。切换到纯本地不会删除密钥。API 额度与网页版会员分开，请在服务商控制台核实。自定义接口需要可信的 HTTPS 地址，不能在地址里填写凭据。

「立即整理」会把当日笔记、部分历史摘要、相关记忆和待办发送至所选服务。启用自动整理后，当天停笔约 10 分钟会触发整理，还会处理以往未整理的日期文件和手动待办。关闭自动整理不撤回已提交的请求。请勿在启用 AI 的笔记中写入敏感资料。

| 数据 | 位置 |
| --- | --- |
| 每日原文 | `~/Desktop/schedule/YYYY-MM-DD.md` |
| AI 报告 | `~/Desktop/schedule/AI整理/` |
| 待办、长期记忆、汇报 | `~/Desktop/schedule/知识库/记录.json` |
| 背景照片副本和显示设置 | `~/Library/Application Support/app.everydaynotes.paper/Backgrounds/` |

文件为本地明文。若桌面启用了云同步，归档也可能被同步。天气和城市搜索使用 [Open-Meteo](https://open-meteo.com/)，会发送所选城市坐标或搜索词。背景照片不作为 AI 输入。

## 从源码构建

需 macOS 15 及以上和包含 Swift、macOS SDK 的 Xcode Command Line Tools。使用系统 WebKit 和 libcmark-gfm，无需下载第三方包。已在 Apple Silicon Mac 上测试。

```sh
./scripts/build.sh test
./scripts/build.sh
open build/随心记.app
```

测试使用临时目录和模拟笔记，不需要 AI 登录。备份数据时，请先退出应用并复制完整的 schedule 文件夹。
