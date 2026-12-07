# TopStickies

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)
![Swift 5.9](https://img.shields.io/badge/Swift-5.9-orange)
[English](README.en.md)

**v1.3.2** · 一款为 macOS 打造的桌面便签：像系统便签一样好用，并且可以**选择悬浮在其他 App 的全屏空间之上**。看全屏视频、上网课、演示、写代码时，便签都能留在最上面。

![TopStickies 预览](docs/preview.png)

## 最近更新

### 1.3.2
- 关于窗口最后加了一句小彩蛋

### 1.3.1
- 底部模式切换按钮增加窗内 tooltip，全屏悬浮时也能显示
- 修复画板拖动画布时整个便签跟着移动：现在只有拖动顶部头部区域才会移动便签

### 1.3.0
- 画板新增 6 种笔迹颜色，也可以选择「跟随便签」自动使用便签文字颜色
- 画板新增橡皮擦：擦除笔迹，并且和普通笔画一样可以撤销
- 画板新增重做：工具条按钮或 `⌘⇧Z`，撤销 / 重做都可用
- 待办新增完成进度条与「清除已完成」
- 待办支持拖动行首手柄排序；回车新增下一条，空行按退格删除
- 画板便签最小宽度调整为 260，保证工具条完整显示；旧版便签数据自动兼容

### 1.2.0
- 新增待办便签：添加、勾选、编辑、删除待办；完成后划线
- 新增画板便签：三种笔刷粗细、撤销、清空；笔迹矢量保存并随便签缩放
- 菜单栏和便签「⋯ → 新建」都可以选择便签 / 待办 / 画板
- 旧便签数据自动按文本便签加载，不受影响

### 1.1.5
- 文字格式面板的文字颜色增加选中效果：当前颜色带蓝色外圈 + 勾选
- 打开面板时自动高亮当前选区/输入位置的颜色，切换颜色立即更新


### 1.1.4
- 修复文字颜色只改变选区、不同步“当前输入颜色”：设置颜色后继续输入仍沿用旧颜色的问题
- 颜色/粗体/斜体/下划线/字号/对齐应用后都会同步 typing attributes
- 选中文字改色时，选区本身也会立即显示新颜色


### 1.1.3
- 修复格式面板 S 按钮比 B/I/U 高 2pt、初始外观不一致的问题
- 修复选中文字时修改文字颜色“看起来没变化”：选区不再强制覆盖文字前景色
- 文字颜色现在选中状态下即可实时看到效果


### 1.1.2
- 修复关闭格式弹层后旧选区被恢复：点击其他行后选区不消失、打字会替换旧内容的问题
- 格式弹层改为“应用后恢复当前光标”，不再在后台改动选区


### 1.1.1
- 文字格式按钮现在有明显的选中/未选中外观（蓝色底 + 边框）
- 修复 Noteworthy、苹方等无斜体字形字体的斜体效果（回退为倾斜）
- 修复打开格式弹层后选区丢失导致斜体/下划线不生效的问题
- 修复在最后一行按回车后光标消失的问题
- 顶部关闭 / 层级 / 颜色 / Aa / 更多 / 锁按钮改为窗内自定义 tooltip，全屏悬浮时也能显示

## 为什么做它

macOS 自带的「便笺」很好用，但笔记窗口无法盖住其他 App 的原生全屏空间；一旦进入全屏，便签就消失了。TopStickies 在保留便签体验的同时，把「窗口层级」做成了每张便签都可以单独选择的选项。

## 功能

- **一张便签，三种模式**：文字 / 待办 / 画板，用底部左侧三个图标切换；三份内容同时保存在同一张便签里
- **待办清单**：添加、勾选完成、编辑、删除、拖动排序、完成进度、清除已完成，完成后自动划线
- **画板**：三种笔刷粗细、7 种颜色（含跟随便签）、橡皮擦、撤销 / 重做、清空
- **三档窗口层级**（每张便签独立设置）
  - **普通窗口**：像普通窗口一样，只留在当前桌面
  - **置顶**：浮在当前桌面的其他窗口之上
  - **浮于全屏**：出现在所有桌面，并覆盖其他 App 的全屏空间
- **非激活面板**：点击便签即可输入，不需要先切换 App；全屏应用仍保持全屏
- 富文本编辑：粗体、斜体、下划线、删除线、字号、对齐、文字颜色、系统字体面板
- 7 种便签颜色，随时切换
- 双击标题栏折叠 / 展开；拖动边缘调整大小
- 不透明度可调（100% / 90% / 80% / 70% / 60%）
- 内容、位置、大小、颜色、层级全部自动保存并恢复
- 菜单栏常驻，无 Dock 图标打扰
- 可自定义的全局快捷键（新建 / 显示隐藏 / 搜索），带按键录制
- 便签锁定：防止误移动、误编辑、误删除
- 搜索与管理窗口：按内容搜索所有便签，点开即跳转
- 最近关闭（关闭的便签可恢复，最多 25 条）
- 导入 / 导出 RTF、纯文本，打印便签
- 可选登录时自动启动
- 完全本地保存，没有任何网络请求

## 下载 & 安装

从 [GitHub Releases](../../releases/latest) 下载最新的 `.zip` 或 `.dmg`，把 `TopStickies.app` 拖进「应用程序」。

当前发布包使用 ad-hoc 签名，未经过 Apple 公证（方案 A）。首次打开如果被 Gatekeeper 拦截：

1. 在 Finder 里右键 `TopStickies.app` →「打开」→ 再点「打开」。
2. 或到「系统设置 → 隐私与安全性」点「仍要打开」。

如果系统提示“已损坏”，这是未公证下载的预期提示，不是文件真的损坏，执行：

```bash
xattr -dr com.apple.quarantine /Applications/TopStickies.app
```

后再打开。也可以直接从源码构建，见下方「构建 & 运行」。

## 使用

1. 打开 `TopStickies.app`，菜单栏会出现一个便签图标。
2. 点击菜单栏图标 →「新建便签」，或按 `⌃⌥N`。菜单里的「新建待办 / 新建画板」也是同一张多模式便签，只是创建后直接进入对应模式。
3. 便签底部左侧有三个小图标，切换 **文字 / 待办 / 画板**；三份内容会同时保存、互不覆盖。
   - 文字：直接输入；顶部 Aa 调整格式
   - 待办：底部「＋ 添加待办」；勾选完成、点 × 删除；拖动行首的 ≡ 手柄排序；回车新增下一条，空行按退格删除
   - 画板：工具栏提供三种粗细、调色板、橡皮擦、撤销 / 重做和清空；按住拖动即可绘画
4. 便签顶部左侧的 **×** 关闭便签（会进入「最近关闭」，可恢复）；右侧按钮分别是：
   - **层级**：普通窗口 / 置顶 / 浮于全屏
   - **颜色**：7 种颜色
   - **Aa**：文字格式
   - **⋯**：折叠、不透明度、导出、打印、删除等
5. 双击顶部空白处折叠 / 展开；拖动右下角改变大小。
6. 想看它悬浮在全屏之上：把层级设为「浮于全屏」，然后打开 Safari / QuickTime / 演示文稿的全屏模式即可。

> 关闭和删除的区别：**×** 只是把便签放进「最近关闭」，可以从菜单栏恢复；「⋯ → 删除便签」才会永久删除。

### 锁定便签

点击便签顶部 **⋯ → 锁定便签**。锁定后会：

- 禁止输入、格式修改、拖动和缩放
- 隐藏关闭按钮，禁用删除和 ⌘W，避免误删
- 顶部出现一个锁图标；点击它（或菜单里的「解锁便签」）即可解锁
- 锁定状态会随便签保存，重启后仍然有效

适合把便签放在视频或演示画面上长期展示。

![锁定状态](docs/locked.png)

### 待办清单

![待办清单](docs/todo.png)

- 底部「＋ 添加待办」新增一条，输入后按回车直接创建下一条
- 点复选框标记完成，完成后自动划线；点右侧 × 删除
- 拖动每行左侧的 ≡ 手柄调整顺序，顺序会自动保存
- 顶部显示完成进度，点「清除已完成」一次移除所有勾选项

### 画板

![画板](docs/drawing.png)

- 工具栏左侧三种圆点代表细 / 中 / 粗画笔，点击切换
- 调色板提供「跟随便签」和 6 种颜色，颜色会随每一笔保存
- 橡皮擦会擦掉经过的笔迹；切换颜色会自动退出橡皮擦
- 撤销 / 重做支持工具条按钮和 `⌘Z` / `⌘⇧Z`，清空前会确认

### 搜索与管理

菜单栏 →「搜索便签…」，或按 `⌃⌥S`。搜索窗口会按内容实时过滤所有便签，显示颜色、标题、摘要、修改时间和锁定状态。

- 双击一行或按回车：跳转到该便签
- 搜索框里直接按回车：打开当前选中的结果
- 搜索结果按修改时间排序

![便签管理](docs/manager.png)

## 构建 & 运行

要求：macOS 13+、Xcode Command Line Tools（不要求完整 Xcode）。

```bash
./build.sh              # release 构建，产物在 dist/TopStickies.app
# 或
./build.sh debug        # debug 构建
open dist/TopStickies.app
```

debug 构建还带一个无界面的自检，用来检查旧数据兼容、画板撤销/重做和待办排序：

```bash
.build/debug/TopStickies --self-test
```

生成拖拽安装用的 DMG：

```bash
./make_dmg.sh           # dist/TopStickies-1.3.2.dmg（环境不允许磁盘映像时自动生成 zip）
```

建议把 `TopStickies.app` 拖到「应用程序」文件夹后再使用（登录时自动启动也更可靠）。

重新生成 App 图标：

```bash
python3 Tools/make_icon.py   # 需要 Pillow；会写入 Assets/AppIcon.icns
```

## 「浮于全屏」是怎么实现的

关键代码在 `Sources/TopStickies/NoteWindowController.swift`：

```swift
panel.level = .floating
panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
panel.hidesOnDeactivate = false
```

- 使用 `NSPanel`（普通 `NSWindow` 无法可靠地跨全屏空间）
- `.canJoinAllSpaces`：让窗口加入所有桌面 / 全屏空间
- `.fullScreenAuxiliary`：允许出现在其他 App 的全屏空间
- `.nonactivatingPanel`：点击便签输入时，不打断当前全屏 App 的播放 / 演示
- `hidesOnDeactivate = false`：切换到其他 App 时便签不自动隐藏

### 一个客观限制

普通窗口无法覆盖**独占全屏 / 直接写屏**的程序（部分游戏、受保护的 DRM 视频、虚拟机直通画面等）。这类程序绕过了 macOS 的 WindowServer 合成，任何普通 App 的悬浮窗都盖不上去。macOS 原生全屏空间、Safari / QuickTime / Keynote 等常规全屏应用不受影响。

## 数据与隐私

所有数据都在本地：

```
~/Library/Application Support/TopStickies/
├── notes.json           # 便签内容（RTF，内嵌 base64）、位置、颜色、层级
└── notes.backup.json    # 每次启动后的第一轮保存前自动备份
```

- 不上传、不联网、不需要账号
- 写入采用原子写入；损坏时会保留 `notes.corrupt-*.json` 并尝试从备份恢复
- 调试时可以用 `TOPSTICKIES_DATA_DIR=/tmp/notes ./dist/TopStickies.app/Contents/MacOS/TopStickies` 指定数据目录

## 快捷键

全局快捷键可以在「设置 → 全局快捷键」里点击录制，下表中是默认值。

| 快捷键 | 功能 |
| --- | --- |
| `⌃⌥N` | 全局新建便签 |
| `⌃⌥H` | 全局显示 / 隐藏全部便签 |
| `⌃⌥S` | 全局搜索便签 |
| `⌘N` | 新建便签（App 激活时） |
| `⌘B` / `⌘I` / `⌘U` | 粗体 / 斜体 / 下划线 |
| `⌘T` | 字体面板 |
| `⌘Z` / `⇧⌘Z` | 撤销 / 重做（文本或画板） |
| `回车` | 待办编辑时新增下一条 |
| `退格` | 待办为空行时删除该行 |
| `⌘F` | 查找 |
| `⌘W` | 关闭当前便签（进入最近关闭） |

## 项目结构

```
Sources/TopStickies/
├── main.swift                    入口、--snapshot 开发工具
├── AppDelegate.swift             生命周期、菜单、导入导出
├── Models.swift                  Note / NoteColor / FloatMode / TodoItem / DrawingStroke
├── NoteStore.swift               JSON + RTF 持久化、备份、最近关闭
├── NoteWindowController.swift    NSPanel 窗口、层级、折叠、锁定、菜单、保存
├── NoteManagerWindowController.swift  搜索 / 管理窗口
├── TodoEditorView.swift          待办清单编辑器（进度、拖动排序、键盘流）
├── DrawingCanvasView.swift       画板（笔刷、颜色、橡皮擦、撤销重做）
├── StickyPanel.swift             可跨全屏的非激活面板
├── NoteContentView.swift         便签布局、悬停、页脚、缩放手柄
├── NoteHeaderView.swift          顶部拖动条与按钮
├── NoteTextView.swift            富文本编辑与格式操作
├── Popovers.swift                颜色 / 文字格式弹层
├── StatusItemController.swift    菜单栏菜单
├── SettingsWindowController.swift 设置
├── HotKey.swift                  快捷键模型与显示
├── HotKeyManager.swift           Carbon 全局快捷键
├── ShortcutRecorderView.swift    快捷键录制控件
├── MainMenu.swift                隐藏的主菜单（保证 ⌘C/⌘V/⌘Z 可用）
├── WelcomeNote.swift             首次启动的欢迎便签
├── SnapshotTool.swift            Headless 渲染（用于生成预览图）
├── SelfTest.swift                debug 构建的 --self-test 检查
├── Preferences.swift             设置项
└── Utils.swift                   日期、屏幕定位、绘图辅助
```

## 已知限制

- 独占全屏游戏 / DRM 内容无法覆盖（原因见上）
- 没有 iCloud 同步，也不会自动读取系统「便笺」的旧数据
- 画板暂不支持选中或移动单笔，也还没有导出为图片；可以用撤销 / 清空重新开始
- 自定义快捷键如果与系统保留组合冲突，可能无法注册；设置里会提示并自动恢复旧值
- 发布包为 ad-hoc 签名、未经过 Apple 公证；首次打开请按「下载 & 安装」里的步骤放行
- 在 macOS 14.1 / Apple Silicon 上开发和测试

## 贡献

欢迎提交 Issue 和 PR。开发、构建和测试说明见 [CONTRIBUTING.md](CONTRIBUTING.md)；安全问题请按 [SECURITY.md](SECURITY.md) 私下报告。

## License

[MIT](LICENSE) © 2026 xiaoqing.huang

TopStickies 仅使用 macOS 系统框架；SF Symbols 和系统字体由系统提供，不随仓库分发。App 图标由 `Tools/make_icon.py` 生成。TopStickies 与 Apple Inc. 无关。
