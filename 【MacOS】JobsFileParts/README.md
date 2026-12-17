# 文件拆分与合并

![Platform MacOS](https://img.shields.io/badge/platform-MacOS-2563eb) ![Tool File Splitter](https://img.shields.io/badge/tool-File%20Splitter-0369a1)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、拆分文件](#jobs-toc-heading-2)
- [二、合并子卷](#jobs-toc-heading-3)
- [三、终端入口与构建](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

双击 `文件拆分与合并.app` 打开 [**MacOS**](https://www.apple.com/macos/) 原生窗口。应用面向 MacOS 13 及更新版本，支持 Intel 和 Apple 芯片。拆分按字节生成编号子卷，合并按编号还原文件。两个独立终端脚本也在本目录内。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、拆分文件 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 打开「文件拆分」，在来源框中输入文件或目录的绝对路径，也可以点「选择」，或者直接从 Finder 拖入。选择目录时只扫描第一层。
- 分卷上限默认 `50 MiB`，可按需要填写其它正整数。仅处理大小超过上限的文件。按原文件名生成 `原文件名@001ofNNN` 格式的子卷。
- 输出目录可输入、点选或拖入一个已有文件夹。留空时在源文件同级创建子卷目录，目录名取去掉扩展名后的文件名。无扩展名的文件使用 `原文件名.parts` 作为子卷目录。点「开始」后可切到「文件合并」继续操作，两个页签分别显示各自的日志。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、合并子卷 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 打开「文件合并」，输入、点选或拖入一个子卷文件或包含子卷的目录。应用按原文件名识别每组子卷，并检查分卷数量和连续编号。
- 输出目录可单独输入、点选或拖入。直接选中一组子卷的目录或组内文件时，留空默认还原到该子卷目录的上一级。选中包含多个子卷目录的上级目录时，默认还原到所选目录。
- 点「开始」合并，结果与错误原因显示在底部。应用保留来源和子卷，已有同名输出会报错。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、终端入口与构建 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 按终端原有交互独立执行，请使用子目录内的 `.command`。各脚本和其 README 可成套移动。
  - [拆分脚本说明](./【MacOS】✂️源文件压缩拆分➤子卷.command/README.md)
  - [合并脚本说明](./【MacOS】🧩子卷➤合而为一源文件.command/README.md)
- `Sources/` 保存界面和处理逻辑，`Resources/` 保存应用包所需资源。修改后，在已安装 [**Xcode**](https://developer.apple.com/xcode/) 工具链的机器上运行 [构建脚本](./构建.command)，生成同级 `文件拆分与合并.app`。功能、代码位置和验收状态见[资产盘点](../项目相关报告/文件拆分合并资产盘点.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
