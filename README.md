# Colendar

Colendar 是 macOS 菜单栏里的日历与提醒事项工具。通过 EventKit 使用系统已接入的日历和提醒列表，无需单独登录日历服务商。

## 安装

从 [GitHub Releases](https://github.com/maoxinyu/Colendar/releases/latest) 下载通用 DMG，将 Colendar 拖入 Applications。支持 macOS 14 及以上的 Apple 芯片和 Intel Mac。当前版本使用 ad hoc 签名，未经 Apple 公证，可能被系统阻止。下载同一版本的校验文件，可在下载目录执行 `shasum -a 256 -c Colendar-0.1.0-universal.dmg.sha256`。

## 使用

- 点击菜单栏图标或按 ⌥E 打开。快捷键优先使用当前前台窗口所在屏幕。再次按 ⌥E、按 Esc 或点击其他窗口可隐藏。
- 点击年月回到今天。滚动日程列表时，月视图高亮跟随日期。
- 点击提醒左侧方框完成任务，按 ⌘Z 撤销。点击事项查看详情或删除。
- 顶部工具栏提供新增日程、新增提醒与搜索。右键工具栏可切换天气城市或关闭天气。
- 字体优先使用本机 MiSans，安装包不附带字体。

## 数据和 Codex

首次使用需授予日历和提醒事项权限。天气来自 [Open-Meteo](https://open-meteo.com/)，默认使用北京的预设坐标。天气请求不包含日程内容。

启动时如果检测到支持的 Codex CLI，应用会尝试注册本地 MCP 服务 `colendar`，并在尚未安装时写入 `~/.agents/skills/colendar/SKILL.md`。已有同名配置不会被覆盖。重新连接 Codex 后可使用以下工具。

| 工具 | 用途 |
| --- | --- |
| `list_agenda` | 按时间范围读取日程和未完成提醒，包含无日期提醒 |
| `list_reminders` | 读取所有未完成提醒，包括逾期事项与备注 |
| `create_task` | 在默认日历写入事件，省略开始时间时创建今天的全天事件 |
| `create_reminder` | 写入默认提醒列表，指定到期时间时设置闹钟 |

写入请求使用稳定的 `task_id` 防止重试重复创建。工具通过本机进程间通信使用 Colendar 的系统授权。调用读取工具会将查询结果交给调用方，使用前请确认接受 Codex 访问相关数据。

## 从源码构建

需要支持 Swift 和 macOS 15 SDK 或更高版本的 Xcode 或命令行工具。在仓库根目录运行以下命令。

```sh
./script/build_and_run.sh --verify
```

本地构建会在登录钥匙串创建或复用专用开发证书，替换并启动 `dist/Colendar.app`。发布包使用独立的构建流程，运行 `./script/package_dmg.sh` 在 dist 目录生成通用 DMG 和 SHA-256 校验文件。推送与 Info.plist 版本匹配的 v 开头标签会触发 GitHub Actions 发布。
