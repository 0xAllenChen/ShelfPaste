<div align="center">
  <img src="Resources/Preview/AppIcon.png" alt="ShelfPaste 应用图标" width="96" height="96" />
  <h1>ShelfPaste</h1>
  <p><strong>专为 macOS 打造的轻量级本地剪贴板管理器：底部可视化卡片、收藏板、本地图片 OCR 搜索与顺序粘贴堆栈。</strong></p>

  <p>
    <a href="README.md">English</a> · <strong>简体中文</strong>
  </p>

  <p>
    <a href="https://github.com/0xAllenChen/ShelfPaste/releases/latest"><img src="https://img.shields.io/github/v/release/0xAllenChen/ShelfPaste?label=Release&color=0071E3" alt="最新版本" /></a>
    <img src="https://img.shields.io/badge/macOS-14%2B-0071E3?logo=apple&logoColor=white" alt="macOS 14+" />
    <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white" alt="Swift 5.9+" />
    <img src="https://img.shields.io/badge/第三方依赖-0-2EA043" alt="零依赖" />
    <img src="https://img.shields.io/badge/数据存储-100%25%20本地-6E40C9" alt="纯本地存储" />
  </p>

  <p>
    <a href="https://github.com/0xAllenChen/ShelfPaste/releases/latest/download/ShelfPaste-macOS-arm64.zip">下载最新 Release（Apple 芯片）</a> ·
    <a href="https://github.com/0xAllenChen/ShelfPaste/releases/latest">版本说明</a> ·
    <a href="#快速开始">快速开始</a> ·
    <a href="#30-秒快速上手">30 秒上手</a> ·
    <a href="#常用快捷键">常用快捷键</a> ·
    <a href="#常见问题与权限说明">常见问题</a>
  </p>
</div>

<br />

<p align="center">
  <img src="Resources/Preview/Clipboard.png" alt="ShelfPaste 底部卡片面板，展示文本、图像、链接和颜色卡片" width="100%" />
</p>

在任意应用中按 <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> 或点击菜单栏剪贴板图标，即可从屏幕底部展开最近复制的历史记录。用 <kbd>←</kbd> / <kbd>→</kbd> 或 <kbd>⌘</kbd><kbd>1</kbd>–<kbd>9</kbd> 选中心仪的卡片，按 <kbd>Return</kbd> 或双击即可直接粘贴回当前应用。

完全基于原生 SwiftUI 与 AppKit 构建，**零第三方依赖**，**100% 本地离线运行**。原生支持**简体中文**与**英文**界面（默认跟随 macOS 系统语言，也可在「设置 → 通用 → 语言」随时切换）。

---

## 核心特性

- **底部可视化卡片面板** — 按来源应用自动提取主题色与图标。支持纯文本、富文本（RTF / RTFD / HTML）、网页链接、图片、色值（`#RGB` / `#RRGGBB` / `#RRGGBBAA`）、文件与 PDF。拖动面板上边缘即可调整高度，或收窄进入**紧凑模式**。
- **自定义收藏板** — 支持按颜色分类建立多个收藏板（默认内置「重要」「常用」），拖放卡片即可固定与调整顺序；收藏板中的内容不会随历史过期被清理。
- **即时搜索与离线图片 OCR** — 打开面板后直接打字（或按 <kbd>⌘</kbd><kbd>F</kbd>）即可跨所有收藏板搜索，支持按内容类型、来源应用、时间范围（1 / 7 / 30 天）筛选。内置 Apple Vision 本地文字识别，自动索引新复制图片中的文字，支持搜索和一键提取。
- **顺序粘贴堆栈** — 连续复制多项内容并按序排队，支持拖放排序、反转顺序、纯文本模式、逐项 <kbd>⌘</kbd><kbd>V</kbd> 粘贴以及 <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>V</kbd> 一键全部粘贴。
- **快速预览与就地编辑** — 按 <kbd>空格</kbd> 快速查看任意内容（链接使用独立非持久化 WebView 预览），支持重命名（<kbd>⌘</kbd><kbd>R</kbd>）、文本编辑与图片旋转/文字提取（<kbd>⌘</kbd><kbd>E</kbd>）、新建文本项目（<kbd>⌘</kbd><kbd>N</kbd>）以及撤销上次编辑或删除（<kbd>⌘</kbd><kbd>Z</kbd>）。
- **隐私优先** — 无任何联网上报。自动跳过密码管理器及系统标记为机密、临时、自动生成的剪贴板内容，支持设置忽略应用列表与一键暂停记录（<kbd>⌘</kbd><kbd>T</kbd>）。

---

## 界面预览

### 实时搜索与快速粘贴角标（<kbd>⌘</kbd><kbd>1</kbd>–<kbd>⌘</kbd><kbd>9</kbd>）
按住 <kbd>⌘</kbd> 会在前九张卡片右上角显示数字角标；搜索状态下再次按 <kbd>⌘</kbd><kbd>F</kbd> 可展开内容类型、来源应用与时间筛选面板。

<p align="center">
  <img src="Resources/Preview/Search.png" alt="搜索栏、筛选按钮与快速粘贴数字角标" width="100%" />
</p>

### 紧凑模式
向下拖动面板上边缘（高度小于 216 pt）自动隐藏卡片顶部和底部信息，以更低空间占用快速浏览内容。

<p align="center">
  <img src="Resources/Preview/Compact.png" alt="隐藏卡片标题栏的紧凑模式" width="88%" />
</p>

### 悬浮粘贴堆栈（<kbd>⇧</kbd><kbd>⌘</kbd><kbd>C</kbd>）
适合填表与批量整理场景：置顶悬浮显示待粘贴队列，支持拖放排序、单项移除、反转与一键全部粘贴。

<p align="center">
  <img src="Resources/Preview/Stack.png" alt="展示待粘贴队列的悬浮粘贴堆栈面板" width="320" />
</p>

---

## 快速开始

### 系统要求
- **macOS 14 (Sonoma)** 及以上版本
- 自行编译需 **Swift 5.9+**（Xcode 或 Apple 开发者命令行工具）；运行测试需带 Swift Testing 的 **Swift 6** 工具链

### 方式一：直接下载（Apple 芯片 Mac）

1. 前往 **[GitHub Releases](https://github.com/0xAllenChen/ShelfPaste/releases/latest)** 下载 **`ShelfPaste-macOS-arm64.zip`**（[一键直链下载](https://github.com/0xAllenChen/ShelfPaste/releases/latest/download/ShelfPaste-macOS-arm64.zip)，附带 `SHA256SUMS.txt` 校验文件）。
2. 解压后，将 **`ShelfPaste.app`** 拖入「**应用程序**」文件夹。
3. 双击打开 **ShelfPaste**。

> **首次打开提示说明：** 预编译安装包默认采用本机临时签名（`codesign --sign -`）。如果 macOS 提示“无法验证开发者”或“已损坏”，请右键点击 `ShelfPaste.app` 选择「**打开**」（或前往「系统设置 → 隐私与安全性」点击「**仍要打开**」），也可以在终端执行：
> ```bash
> xattr -dr com.apple.quarantine /Applications/ShelfPaste.app
> ```

### 方式二：从源码编译（支持 Apple 芯片与 Intel Mac）

```bash
git clone https://github.com/0xAllenChen/ShelfPaste.git
cd ShelfPaste
./scripts/build.sh
```

编译完成后，将生成的 `dist/ShelfPaste.app` 拖入「应用程序」即可打开。

> 如需使用自己的开发者证书签名，可通过 `CODE_SIGN_IDENTITY` 指定：
> ```bash
> CODE_SIGN_IDENTITY="Developer ID Application: Your Name" ./scripts/build.sh
> ```

---

## 30 秒快速上手

第一次用剪贴板管理器？只需 4 步就能流畅使用：

1. **照常复制（`⌘C`）** — 在任意应用中复制文字、截图、网页链接、色值或文件，ShelfPaste 会在后台自动离线记录。
2. **呼出底部面板（`⇧⌘V`）** — 按 <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> 或点击屏幕顶部菜单栏的剪贴板图标，屏幕底部会展开历史卡片。
3. **选择并粘贴（`Return` 或 `⌘1`–`⌘9`）** — 用 <kbd>←</kbd> / <kbd>→</kbd> 选中卡片后按 <kbd>Return</kbd>（或直接双击 / 按 <kbd>⌘</kbd><kbd>1</kbd>–<kbd>9</kbd>）即可粘贴；随时直接打字就能实时搜索。
4. **拖入收藏板永久保存** — 把常用话术、链接或素材直接拖到顶部的「重要」「常用」等收藏板标签上，历史过期也不会丢失。

> **应用内随时查看指引：** 面板打开时按 <kbd>⌘</kbd><kbd>/</kbd>，或右键点击菜单栏图标选择「**使用指南与快捷键…**」，即可随时打开内置速查手册。

---

## 首次使用引导

首次启动 ShelfPaste 时，三步引导会帮你完成基础配置：

1. **设置唤起快捷键** — 默认为 <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd>。如果原版 Paste 等工具已占用该快捷键，可直接录制其他组合键，或后续点击菜单栏图标打开面板，在「`…` → 设置 → 快捷键」（或右键点击菜单栏图标 → 设置）中修改。
2. **设置历史保留时长** — 支持 `1 天`、`7 天`、`30 天`、`90 天`、`365 天` 或 `永久`。固定在收藏板中的项目始终保留。
3. **开启直接粘贴权限（可选）** — 点击「**打开授权设置…**」会自动跳转到系统设置：
   - **macOS 14–26**：位于「**系统设置 → 隐私与安全性 → 辅助功能**」，勾选 **ShelfPaste** 即可。
   - **新版 macOS（macOS 27+）**：Apple 将效率类工具的该权限页更名为「**系统与 App 保护覆盖 (System & App Protection Override)**」，属于系统正常名称变更，详见下方 [常见问题与权限说明](#常见问题与权限说明)。
   - **不想授权也可以用**：跳过授权同样可以正常使用——按 <kbd>Return</kbd> 或双击会把选中内容放回系统剪贴板，切回原应用手动按 <kbd>⌘</kbd><kbd>V</kbd> 粘贴即可。

若 macOS 弹出剪贴板读取授权询问，请选择「**允许**」以开启自动记录。

---

## 常用快捷键

| 操作 | 快捷键或手势 |
| --- | --- |
| 显示或收起剪贴板面板 | <kbd>⇧</kbd><kbd>⌘</kbd><kbd>V</kbd> / <kbd>Esc</kbd> |
| 复制到系统剪贴板并移到历史首位，保持面板打开 | 单击卡片 |
| 选中卡片 / 扩展多选 | <kbd>←</kbd> <kbd>→</kbd> / <kbd>⇧</kbd><kbd>←</kbd> <kbd>⇧</kbd><kbd>→</kbd>（或 <kbd>⇧</kbd> / <kbd>⌘</kbd> + 单击） |
| 跳到首项 / 末项 / 全选 | <kbd>⌘</kbd><kbd>↑</kbd> / <kbd>⌘</kbd><kbd>↓</kbd> / <kbd>⌘</kbd><kbd>A</kbd> |
| 粘贴 / 纯文本粘贴 | <kbd>Return</kbd> / <kbd>⇧</kbd><kbd>Return</kbd>（或双击） |
| 快速粘贴前九项 | <kbd>⌘</kbd><kbd>1</kbd> – <kbd>⌘</kbd><kbd>9</kbd>（同时按住 <kbd>⇧</kbd> 转纯文本） |
| 仅拷贝选中项目到剪贴板 | <kbd>⌘</kbd><kbd>C</kbd> |
| 搜索 / 展开筛选条件 | 直接输入文字或 <kbd>⌘</kbd><kbd>F</kbd>，搜索框内再按 <kbd>⌘</kbd><kbd>F</kbd> |
| 在搜索框与卡片列表间切换焦点 | <kbd>Tab</kbd> / <kbd>↓</kbd> |
| 快速查看 / 打开链接或文件 | <kbd>空格</kbd> / <kbd>⌘</kbd><kbd>O</kbd> |
| 重命名 / 编辑内容或图片 / 新建文本 | <kbd>⌘</kbd><kbd>R</kbd> / <kbd>⌘</kbd><kbd>E</kbd> / <kbd>⌘</kbd><kbd>N</kbd> |
| 新建收藏板 / 切换收藏板 | <kbd>⇧</kbd><kbd>⌘</kbd><kbd>N</kbd> / <kbd>⌘</kbd><kbd>←</kbd> <kbd>⌘</kbd><kbd>→</kbd> |
| 固定到收藏板 | 拖动卡片到收藏板标签，或右键选择「固定到收藏板」 |
| 删除项目 / 撤销上次编辑或删除 | <kbd>Delete</kbd> / <kbd>⌘</kbd><kbd>Z</kbd> |
| 开启粘贴堆栈 / 粘贴堆栈全部内容 | <kbd>⇧</kbd><kbd>⌘</kbd><kbd>C</kbd> / <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>V</kbd> |
| 暂停或恢复剪贴板记录 | <kbd>⌘</kbd><kbd>T</kbd> |
| 打开使用指南 / 打开设置 | <kbd>⌘</kbd><kbd>/</kbd> / <kbd>⌘</kbd><kbd>,</kbd>（或右键菜单栏图标） |

> **小技巧：** 鼠标滚轮上下滚动同样可以直接横向滚动卡片列表；快速粘贴与纯文本粘贴的修饰键均可在「设置 → 快捷键」中自由更换。

---

## 粘贴堆栈用法

1. 在任意应用中按 <kbd>⇧</kbd><kbd>⌘</kbd><kbd>C</kbd>（或在面板中选中卡片后按 <kbd>⇧</kbd><kbd>⌘</kbd><kbd>C</kbd>）打开悬浮的**粘贴堆栈**。
2. 照常依次复制多条内容，它们会自动按序入队（在堆栈菜单中可切换「反转顺序」或「粘贴为纯文本」），也可以直接将卡片或外部文本/文件拖入堆栈窗口。
3. 授权直接粘贴后，在目标应用中连续按 <kbd>⌘</kbd><kbd>V</kbd> 即可按队列顺序逐项粘贴，或按 <kbd>⌃</kbd><kbd>⌥</kbd><kbd>⌘</kbd><kbd>V</kbd> 一次性全部粘贴。清空后会自动关闭堆栈并释放 <kbd>⌘</kbd><kbd>V</kbd>。

---

## 隐私与本地数据

- **存储路径：** 所有历史记录、收藏板与缩略图均保存在 `~/Library/Application Support/ShelfPaste/`（目录权限为 `0700`）。
- **敏感内容自动过滤：** 自动跳过带有 `org.nspasteboard.ConcealedType`、`org.nspasteboard.TransientType`、`org.nspasteboard.AutoGeneratedType`、`com.agilebits.onepassword` 及 `de.petermaurer.TransientPasteboardType` 标记的剪贴板内容。
- **灵活的隐私开关：** 可在「设置 → 隐私」中随时添加忽略应用，或关闭图片文字识别（OCR）。
- **文件项目说明：** 文件类型仅保存路径与剪贴板表示，粘贴时原文件需保留在可访问位置。

---

## 常见问题与权限说明

<details>
<summary><strong>点击「打开授权设置…」后跳转到「System &amp; App Protection Override（系统与 App 保护覆盖）」，这正常吗？安全吗？</strong></summary>

- **完全正常，属于新版 macOS 的系统改名：** 在 macOS 14–26 中，应用向其他软件发送模拟按键（如自动粘贴 <kbd>⌘</kbd><kbd>V</kbd>）需要「隐私与安全性 → 辅助功能」权限；从较新版本 macOS（macOS 27+）开始，Apple 将 Paste、Raycast、Maccy、ShelfPaste 这类效率工具的权限页统一更名为 **「系统与 App 保护覆盖 (System & App Protection Override)」**，而「无障碍 / Accessibility」仅保留给屏幕朗读器等真正无障碍软件。
- **为什么需要这项权限：** 仅用于在开启「直接粘贴到原应用」时替你发送一次 <kbd>⌘</kbd><kbd>V</kbd>。ShelfPaste 完全开源、零第三方依赖、纯本地运行且无任何网络请求。
- **此权限完全可选：** 如果你不想开启，直接不授权（或在设置中关闭「直接粘贴到原应用」）即可正常使用——选中卡片按回车会把内容放入剪贴板，再按 <kbd>⌘</kbd><kbd>V</kbd> 手动粘贴即可。

</details>

<details>
<summary><strong>更新或重新编译 ShelfPaste 后，明明已经勾选权限但直接粘贴不生效？</strong></summary>

由于本机打包默认使用临时签名（`codesign --sign -`），重新编译后签名哈希会改变。请在「系统设置 → 隐私与安全性 → 辅助功能 / 系统与 App 保护覆盖」中选中旧的 **ShelfPaste**，点击左下角 **`-`** 移除旧条目，再重新添加并勾选新版应用。

</details>

<details>
<summary><strong>下载后 macOS 提示“无法验证开发者”或“已损坏”？</strong></summary>

右键点击 `ShelfPaste.app` 选择「**打开**」（或前往「系统设置 → 隐私与安全性」点击「**仍要打开**」），或在终端执行：
```bash
xattr -dr com.apple.quarantine /Applications/ShelfPaste.app
```
或者直接通过源码 `./scripts/build.sh` 本地编译（不会触发下载隔离提示）。

</details>

<details>
<summary><strong><code>⇧⌘V</code> 和原版 Paste 或其他软件冲突了怎么办？</strong></summary>

点击顶部菜单栏的 ShelfPaste 图标（或右键菜单栏图标 →「**设置…**」），进入「**快捷键**」标签页即可重新录制任意组合键。

</details>

---

## 开发与测试

运行自动化测试（使用独立具名临时剪贴板和临时目录，覆盖剪贴板格式往返、敏感类型过滤、保留策略、收藏板、搜索、撤销、键盘选择、粘贴堆栈与界面布局）：

```bash
./scripts/test.sh
```

重新生成 `Resources/Preview/` 下的全部示例截图：

```bash
SHELFPASTE_PREVIEW_DIR="$PWD/Resources/Preview" ./scripts/test.sh
```

---

## 功能边界与致谢

本项目独立实现了 Paste 风格的 macOS 底部剪贴板界面与常用快捷键交互，应用图标为原创，零外部依赖。当前专注于轻量级本机使用，尚未实现 iCloud 多设备同步、共享收藏板和智能建议。

参考资料：[Paste 官方 Mac 使用说明](https://pasteapp.io/help/paste-on-mac) · [官方快捷键参考](https://pasteapp.io/help/keyboard-shortcuts)
