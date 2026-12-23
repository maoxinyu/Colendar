# Colendar

Colendar 是 macOS 菜单栏里的日历与提醒事项工具。通过 EventKit 使用系统已接入的日历和提醒列表，无需单独登录日历服务商。

## 农历与黄历

月视图在公历日期下显示农历。每月初一显示月名，遇到传统节日、节气或数九节点时显示相应名称。绿色「休」表示放假，红色「班」表示补班。

单击日程列表中日期右侧的 **黄历**，可查看当天的干支年、农历月日和宜忌。下图选中的是 2027 年 1 月 15 日，月历显示「腊八节」，弹窗显示「丙午年腊月初八」。

<p align="center">
  <a href="docs/screenshots/almanac.png"><img src="docs/screenshots/almanac.png" width="615" alt="Colendar 农历月视图、放假和补班标记，以及右侧的黄历宜忌弹窗"></a>
</p>

放假和补班标记依据国务院办公厅公布的 [2026 年安排](https://www.beijing.gov.cn/zhengce/zhengcefagui/202511/t20251104_4258873.html)和 [2027 年安排](https://gaj.wuhan.gov.cn/jmzx/gwyxx/202611/t20261106_2875651.html)。当前内置这两年的调休和节气数据，其他年份仍可查看农历日期和黄历宜忌。

<details>
<summary>更多界面预览 · 日程列表、新增事件和搜索</summary>

| 月视图与日程 | 新增日历事件 | 搜索日程与提醒 |
| :---: | :---: | :---: |
| [![月视图和当天的会议、地点与提醒](docs/screenshots/agenda.png)](docs/screenshots/agenda.png) | [![设置产品设计评审的起止时间](docs/screenshots/compose.png)](docs/screenshots/compose.png) | [![按关键词搜索设计相关事项](docs/screenshots/search.png)](docs/screenshots/search.png) |

截图使用示例日程，点击可查看大图。

</details>

## 快捷键

| 快捷键 | 功能 |
| --- | --- |
| **⌥ E（Option + E）** | 全局显示或隐藏 Colendar。多屏时优先在当前焦点窗口所在的屏幕打开 |
| **Esc** | 收起主弹窗。搜索或新增窗口打开时，先关闭该窗口 |
| **⌘ Z（Command + Z）** | 在日程列表中撤销刚才勾选完成的提醒 |
| **Return（回车）** | 在新增窗口中提交已填写标题的日程或提醒 |

## 安装

从 [GitHub Releases](https://github.com/maoxinyu/Colendar/releases/latest) 下载通用 DMG，将 Colendar 拖入 Applications。支持 macOS 14 及以上的 Apple 芯片和 Intel Mac。当前版本使用 ad hoc 签名，未经 Apple 公证，可能被系统阻止。下载同一版本的校验文件，可在下载目录执行 `shasum -a 256 -c Colendar-0.1.2-universal.dmg.sha256`。

## 使用

- 点击菜单栏图标或按 ⌥E 打开。快捷键优先使用当前前台窗口所在屏幕。再次按 ⌥E、按 Esc 或点击其他窗口可隐藏。
- 点击年月回到今天。滚动日程列表时，月视图高亮跟随日期。
- 点击提醒左侧方框完成任务，按 ⌘Z 撤销。点击事项查看详情或删除。
- 顶部工具栏提供新增日程、新增提醒与搜索。点击日期右侧的「黄历」查看当天宜忌。
- 应用内置 [MiSans](https://hyperos.mi.com/font/download) 的 Light、Regular、Medium、Semibold 和 Bold 五种字重，仅供应用内使用，无需安装到系统。

## 数据和 Codex

首次使用需授予日历和提醒事项权限。黄历使用 [6tail/lunar-javascript 1.7.9](https://github.com/6tail/lunar-javascript/tree/64d4369ce208e72676b51f1ca9aa6232b3938026)（MIT 许可）的每日宜忌算法，在本机离线计算，仅供民俗参考。

启动时如果检测到支持的 Codex CLI，应用会尝试注册本地 MCP 服务 `colendar`，并在尚未安装时写入 `~/.agents/skills/colendar/SKILL.md`。已有同名配置不会被覆盖。重新连接 Codex 后可使用以下工具。

| 工具 | 用途 |
| --- | --- |
| `list_agenda` | 按时间范围读取日程和未完成提醒，包含无日期提醒 |
| `list_reminders` | 读取所有未完成提醒，包括逾期事项与备注 |
| `create_task` | 在默认日历写入事件，省略开始时间时创建今天的全天事件 |
| `create_reminder` | 写入默认提醒列表，指定到期时间时设置闹钟 |

写入请求使用稳定的 `task_id` 防止重试重复创建。工具通过本机进程间通信使用 Colendar 的系统授权。调用读取工具会将查询结果交给调用方，使用前请确认接受 Codex 访问相关数据。

## 从源码构建

需要支持 Swift 和 macOS 15 SDK 或更高版本的 Xcode 或命令行工具。构建前请阅读[小米 MiSans 字体许可协议](https://hyperos.mi.com/font/download)。打包脚本优先使用 MISANS_DIR 或本机字体目录中校验匹配的原版 TTF。缺少文件时会下载小米官方字体包并校验各字重的 SHA-256。字体文件不单独收录在仓库中。

在仓库根目录运行以下命令。

```sh
./script/build_and_run.sh --verify
```

本地构建会在登录钥匙串创建或复用专用开发证书，替换并启动 `dist/Colendar.app`。发布包使用独立的构建流程，运行 `./script/package_dmg.sh` 在 dist 目录生成通用 DMG 和 SHA-256 校验文件。推送与 Info.plist 版本匹配的 v 开头标签会触发 GitHub Actions 发布。
