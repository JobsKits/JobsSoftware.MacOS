# <span id="前言">【MacOS】⏬JobsSoftware</span>

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Collection Software](https://img.shields.io/badge/collection-Software-0369a1)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、目录结构](#repository-layout)
- [二、脚本流程](#repository-script-flows)
  - [【MacOS】⏬双击浏览器跳转第三方软件官网下载.command](#jobs-toc-heading-3)
  - [打开显示桌面快捷键.command](#jobs-toc-heading-4)
  - [文件拆分与合并 App](#jobs-toc-heading-5)
  - [【MacOS】✂️源文件压缩拆分➤子卷.command](#jobs-toc-heading-6)
  - [【MacOS】🧩子卷➤合而为一源文件.command](#jobs-toc-heading-7)

</details>
<!-- jobs-toc:end -->

[目录结构](#repository-layout) · [脚本流程](#repository-script-flows)

本仓保存 Mac 软件安装包、软件网站入口、显示桌面快捷键设置入口，以及大文件拆分和合并工具。

## 一、<span id="repository-layout">目录结构</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

```text
【MacOS】⏬JobsSoftware/
├── README.md / icon.png
├── *.dmg / *.zip / *.pkg                   # 本仓现有软件安装包，按实际文件名取用
├── googlechrome/
│   └── googlechrome.dmg@001of007 … @007of007
├── 【MacOS】⏬双击浏览器跳转第三方软件官网下载.command/
├── 打开显示桌面快捷键.command/
│   ├── 打开显示桌面快捷键.command
│   └── README.md
├── 【MacOS】JobsFileParts/
│   ├── 文件拆分与合并.app/                # 双击打开拆分与合并面板
│   ├── 构建.command
│   ├── Resources/
│   ├── Sources/
│   ├── 【MacOS】✂️源文件压缩拆分➤子卷.command/
│   ├── 【MacOS】🧩子卷➤合而为一源文件.command/
│   └── README.md
└── 项目相关报告/
```

安装包和分卷是本仓保存的文件；浏览器入口只打开预设页面，实际下载和安装仍由用户完成。拆分脚本按字节切片，不对内容做压缩。

## 二、<span id="repository-script-flows">脚本流程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

### <span id="jobs-toc-heading-3" data-jobs-toc="v2">[【MacOS】⏬双击浏览器跳转第三方软件官网下载.command](./【MacOS】⏬双击浏览器跳转第三方软件官网下载.command/【MacOS】⏬双击浏览器跳转第三方软件官网下载.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 批量打开脚本预设的软件网站，方便在浏览器中选择下载。

* 阅读自述并确认，准备本次日志。
* 依次用系统浏览器打开预设的软件官网及指定第三方下载页。
* 在浏览器中自行核对软件和来源并下载；脚本结束时输出访问结果，不自动安装软件。

### <span id="jobs-toc-heading-4" data-jobs-toc="v2">[打开显示桌面快捷键.command](./打开显示桌面快捷键.command/打开显示桌面快捷键.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 打开“显示桌面”快捷键的系统设置入口，方便手动配置按键。

* 双击包内脚本后，直接请求系统打开“桌面与程序坞 → 调度中心 → 快捷键”，没有回车确认。
* 在设置中手动选择“显示桌面”的按键；脚本不会自动绑定快捷键或触发显示桌面。
* 不同系统版本可能只打开设置页面，届时手动进入对应区域；运行方式和排查见[配套 README](./打开显示桌面快捷键.command/README.md)。

### <span id="jobs-toc-heading-5" data-jobs-toc="v2">[文件拆分与合并 App](./【MacOS】JobsFileParts/README.md)</span><!-- jobs-toc:heading-end -->

> **目的：** 在一个窗口内拆分文件或还原子卷。

* 双击 `【MacOS】JobsFileParts/文件拆分与合并.app`，选择「文件拆分」或「文件合并」。
* 输入路径、点「选择」或直接从 Finder 拖入文件／文件夹，点击「开始」，在底部查看当前任务日志。
* 拆分进行中可切换到合并页并启动合并。应用会保留源文件和子卷，已有输出遇到同名时会提示。
* 修改源码后运行 `【MacOS】JobsFileParts/构建.command`，重新生成应用。

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">[【MacOS】✂️源文件压缩拆分➤子卷.command](./【MacOS】JobsFileParts/【MacOS】✂️源文件压缩拆分➤子卷.command/【MacOS】✂️源文件压缩拆分➤子卷.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 把超过所选体积阈值的文件拆成连续编号子卷，便于分批保存或传输。

* 阅读说明，选择是否自检依赖，再设置分卷阈值（默认 50 MB，也可选预设或自定义值）。
* 选择单个文件或一个目录作为来源。
  * 目录模式只处理该目录第一层中超过阈值的文件，不递归扫描。
* 为符合条件的文件建立同名目录，按原文件名和 `@001ofNNN` 格式生成编号子卷。
* 检查生成结果，再决定是否删除原文件。
  * 只有精确输入 `YES` 才删除；其它输入保留原文件。

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">[【MacOS】🧩子卷➤合而为一源文件.command](./【MacOS】JobsFileParts/【MacOS】🧩子卷➤合而为一源文件.command/【MacOS】🧩子卷➤合而为一源文件.command)</span><!-- jobs-toc:heading-end -->

> **目的：** 按编号顺序把已有子卷合并回完整文件。

* 阅读说明，选择是否自检依赖，再选择保存分卷的目录。
* 识别编号分卷组，选择单组或全部处理，并核对分卷是否齐全。
* 按编号拼接并生成原文件。
  * 输出文件已存在时，直接回车会覆盖，输入非空内容则跳过该项。
* 合并完成后决定是否删除子卷目录。
  * 只有精确输入 `YES` 才删除；其它输入保留子卷。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
