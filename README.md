# Rewrite Wrist · 腕上七日

给小米手环 9 做的《Rewrite》同人互动表盘。周一到周日，每天都有一位角色陪你。轻点人物打个招呼，或让步数、心率等数据触发表情和台词。七个人共用八种事件，各有八句回应。

[下载表盘文件](https://github.com/Eaglewzw/rewrite-wrist/raw/refs/heads/main/reactions/output/RewriteReact.face) · [下载完整工程 ZIP](https://github.com/Eaglewzw/rewrite-wrist/archive/refs/heads/main.zip) · [查看 56 句台词](image/角色台词总览.png) · [素材来源](CREDITS.md)

![同样晃动手腕时，七位角色各自的反应](image/互动预览.png)

## 先试一试

**在电脑上预览**　下载工程 ZIP 并解压，用浏览器打开 [reactions/事件预览.html](reactions/事件预览.html)。选一天，点人物或事件按钮。台词显示期间切换星期，可以对比其他人对同一件事的回应。预览使用模拟数据，图片依赖相邻的 `assets` 目录。

**在手环上试用**　目标设备为小米手环 9，分辨率 192 × 490。将 [RewriteReact.face](reactions/output/RewriteReact.face) 传到安卓手机，通过支持该型号和 `.face` 文件的表盘工具本地导入。安装只需这一个文件。仓库不附带第三方 APK。

已通过本地构建和模拟测试，尚未完成真机验证。传感器数据能否读取、亮屏时的触发效果会受固件影响。

## 一周角色

| 周一 | 周二 | 周三 | 周四 | 周五 | 周六 | 周日 |
| --- | --- | --- | --- | --- | --- | --- |
| 天王寺瑚太朗 | 神户小鸟 | 凤千早 | 千里朱音 | 中津静流 | 此花露西娅 | 篝 |

![七位角色的日常表盘](image/一周预览.png)

## 互动规则

每次回应显示约 5 秒。多个事件同时发生时，轻点和晃腕优先。部分事件有冷却时间，具体见 [main.lua](reactions/app/lua/main.lua)。

| 事件 | 默认触发条件 | 台词示例 |
| --- | --- | --- |
| 轻点人物 | 短按人物区域 | 朱音「找魔女有何事」 |
| 晃动手腕 | 亮屏时检测到两次明显晃动 | 瑚太朗「喂！要飞了！」 |
| 走路 | 60 秒内步数增加至少 20 | 千早「行李我来扛！」 |
| 早晨见面 | 06:00–09:59 首次显示表盘 | 小鸟「今天也悠着点」 |
| 闹钟到点 | 根据下次闹钟的计划时间判断 | 篝「篝酱警报！」 |
| 心率较快 | 读数达到 110 次/分 | 露西娅「我才没担心！」 |
| 心率较慢 | 读数降至 55 次/分或更低 | 静流「……好安静。」 |
| 元气值较低 | 12:00–20:59，近七天元气值低于 30，每天一次 | 千早「肚子饿了啦～」 |

心率、元气值阈值仅用于触发表情。早晨问候不判断睡眠状态，闹钟回应不监听实际响铃，系统界面可能遮挡表盘。

## 修改和构建

在 Windows 上准备 PowerShell 7、Node.js、Inkscape、带 `texlua` 的 TeX 环境和 Mi Create。确保 `node`、`inkscape`、`texlua` 在 PATH 中。渲染中文需要微软雅黑。表盘构建使用 Node.js 内置模块，无需安装 npm 包。

在仓库根目录运行下列命令，将编译器路径改成你的安装位置。

```powershell
pwsh -File .\reactions\build.ps1 -Compiler 'D:\Programs\Mi Create\compiler\compile.exe'
```

构建脚本渲染预览图和台词，生成手环所需的 RLE 图片，运行 Lua 测试，最后编译并检查 `reactions/output/RewriteReact.face`。如果要从 [Mi Create 工程](reactions/RewriteReact.fprj) 打开，请先执行构建，生成本地 RLE 文件。

- 修改 [角色台词.json](reactions/角色台词.json) 可替换对白。每句 1–7 个字符，56 句须互不重复。
- [main.lua](reactions/app/lua/main.lua) 中的 `cfg` 控制阈值，`frames` 指定每个事件使用的表情编号。调整映射时也要同步 HTML 预览和测试。
- [image/独立表情](image/独立表情) 包含透明素材及索引。只有需要重新拆分原图时才运行 `pwsh -File .\reactions\tools\extract.ps1`，该操作会覆盖拆分结果。
- [reactions/assets](reactions/assets) 也包含时钟、日期和星期等基础图层，浏览器预览直接读取这里的 PNG。

仅验证互动逻辑可运行 `texlua reactions/tools/test.lua`。构建后加上 `--files` 可同时检查 132 张手环图片的尺寸。

## 许可与致谢

原创代码采用 [GNU GPL v3.0](LICENSE)（GPL-3.0-only）。本项目为非官方同人作品。角色、美术、商标及第三方素材不包含在代码授权内，详见[素材说明](CREDITS.md)和[台词出处](reactions/台词出处.md)。
