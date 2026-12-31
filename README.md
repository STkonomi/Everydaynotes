# 随心记 · Everydaynotes

一张常驻 Mac 桌面的日笺。按下 **⌥ 空格** 记下安排和灵感，按 **Esc** 收起。每天按北京时间换页，原文保留为普通 Markdown 文件。

**v1.0** · macOS 15+ · SwiftUI / AppKit · 中文界面

## 开始使用

从 [GitHub Releases](https://github.com/STkonomi/Everydaynotes/releases/latest) 下载 Apple Silicon 版 ZIP，解压后把「随心记.app」放进应用程序文件夹。首次使用需允许访问桌面，以便创建和保存日记。需要登录时打开，可将应用加入 macOS 的登录项。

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

本地记录无需登录。AI 功能需另行安装并登录 [Codex CLI](https://github.com/openai/codex)，可用 `codex login status` 检查。应用依次查找 Homebrew 的两个标准安装路径和 Codex.app 内置命令。使用 AI 会消耗你所登录账号的额度。

**首次安装默认关闭自动整理。** 点击「立即整理」会把当日原文、部分历史摘要、相关记忆和未完成任务交给 Codex，可能使用联网检索。在「···」开启自动整理后，当天停笔约 10 分钟会触发整理，也会处理以往尚未整理的日期文件和手动待办。关闭自动整理不撤回已提交的请求。请勿在启用 AI 的笔记中写入敏感资料。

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
