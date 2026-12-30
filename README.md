<div align="center">

<img src="assets/readme-badge.png" alt="MagicBoard项目横幅" />

# MagicBoard

*面向TrollStore iPad的Mac风格全尺寸键盘*

<img src="https://img.shields.io/badge/平台-iPadOS%2016%2B-blue.svg?style=flat-square" alt="平台：iPadOS 16及以上" />
<img src="https://img.shields.io/badge/语言-Swift-orange.svg?style=flat-square" alt="语言：Swift" />
<img src="https://img.shields.io/badge/%E4%B8%BB%E7%95%8C%E9%9D%A2-SwiftUI-green.svg?style=flat-square" alt="主界面：SwiftUI" />

[English](README_EN.md) · [下载安装包](https://github.com/yourpapayouknow/MagicBoard/releases/latest)

</div>

---

MagicBoard为iPad提供六行键盘布局，支持离线Rime中文输入、实体键盘常用快捷键，以及向macOS和Windows转发按键。

## 功能特性

| 能力 | 说明 |
| --- | --- |
| Mac键盘 | 支持横竖屏、明暗外观和自定义尺寸、间距与颜色 |
| 编辑辅助 | 支持Shift、Caps Lock、长按删除、下滑输入副字符和触控板式光标移动 |
| 功能键 | 通过HID发送Esc、Tab、F1–F12、Ctrl、Option、Command和方向键 |
| 修饰键 | 支持按住、切换与混合模式，键盘离场、宿主进入后台或扩展重启时释放 |
| 离线中文 | 支持Rime全拼和六种双拼方案，可用系统词典补充候选 |
| 本机剪贴板 | 自动收录纯文本和图片，支持暂停、单条删除和清空 |
| 按键反馈 | 可配置按键音、扬声器模拟触感和强调色 |
| 远程伴侣 | 可向macOS或Windows转发功能键、修饰键或完整键盘输入 |

## 快速开始

将以下内容发送给AI编程助手。

```text
帮我下载最新的MagicBoard.tipa，并安装到已连接且装有TrollStore的iPad。
https://github.com/yourpapayouknow/MagicBoard
```

## 传统开始

### 环境要求

| 设备 | 要求 |
| --- | --- |
| iPad | iPadOS 16.0及以上，系统版本须符合[TrollStore兼容范围](https://github.com/opa334/TrollStore#compatibility)，并已安装TrollStore |
| Mac | 从源码构建需要Xcode 16与Swift 6、XcodeGen、`ldid`和系统自带的`zip`、`unzip`、`plutil`，并能联网解析依赖 |

键盘的HID按键派发依赖私有权限，需要通过TrollStore安装。

### 1. 下载并安装

下载[MagicBoard.tipa](https://github.com/yourpapayouknow/MagicBoard/releases/latest/download/MagicBoard.tipa)，在iPad上用TrollStore打开并安装。

### 2. 启用键盘

打开MagicBoard，按引导进入「设置 → 通用 → 键盘 → 键盘」。添加MagicBoard并开启「允许完全访问」，然后在文本框里用地球键切换到MagicBoard。

密码框和禁用第三方输入法的应用会由iPadOS切回系统键盘。

> **隐私提示**　TrollStore安装包中的主应用和键盘扩展均声明剪贴板权限。只有键盘扩展读取剪贴板。开启完全访问后，键盘显示期间默认自动保存复制的图文，其中可能包含验证码或其他敏感信息。可在剪贴板面板点「暂停收录」。

在 iPad 的窄窗口中，MagicBoard 保留独立数字行及下滑副符号，移除 F 键、媒体键和独立方向键。长按空格仍能移动光标；点「符号」查看其他标点。中文未组字时点方案名快切，组字时可从右侧展开全部候选；微软、四通双拼直接保留分号键。宽窗口保留原有 Mac 布局。

## 使用指南

![MagicBoard在iPad Pro模拟器中的输入测试](docs/magicboard-simulator.png)

### 中文输入与外观

在主应用的「中文输入」页点选全拼或双拼方案，拖动右侧手柄调整顺序。中文键盘未组字时，轻点左上角的方案名可按该顺序循环切换。

输入拼音后，轻点右上角的箭头可展开全部候选词，上下滚动选词。再次轻点箭头即可收起，不会清空拼音。长按 Delete 会先连续删除未上屏的拼音，再删除正文。

键盘尺寸、间距、颜色、按键反馈和修饰键行为可在主应用中调整。

### 本机剪贴板

未组字时点候选栏右侧的剪贴板图标。点文字直接插入本机输入框。点图片会把原图复制到本机剪贴板，再在支持图片的应用里选择「粘贴」。点键盘图标返回。

键盘显示时监听系统剪贴板变更通知，隐藏时停止监听。键盘重新显示、所在应用回到前台或打开剪贴板面板时，会补查当前内容。期间连续复制多次，可能只收录最后一条。

历史仅保存在本机，不发送给远程伴侣。重复内容移至首位，最多保留30条或64MiB。单条文本上限为1MiB，图片上限为8MiB和4800万像素。文件、文件夹和带文件地址的预览图会被过滤。

点记录右上角删除单条，点垃圾桶并确认可清空历史。删除历史不会清空系统剪贴板。

#### 如何关闭剪贴板弹窗

1. 打开TrollStore，在应用列表中点选 **MagicBoard**。
2. 选择 `Switch to "User" Registration`，将注册方式切换为 **User**。如果已是 **User**，跳过这一步。
3. 打开iPad的「设置」，找到并点选 **MagicBoard**。
4. 将「从其他App粘贴」设为「允许」。

如果之前拒绝过粘贴，且收录已暂停，请在剪贴板面板点「恢复收录」。

### 远程伴侣

远程桌面软件无法传递全部按键时，可在被控电脑上运行伴侣。MagicBoard通过局域网UDP发送标准USB HID用法码，由macOS系统事件接口或Windows的`SendInput`派发。

| 被控电脑 | 下载 |
| --- | --- |
| macOS（Apple Silicon） | [cpmac](https://github.com/yourpapayouknow/MagicBoard/releases/latest/download/cpmac) |
| Windows 11 x64 | [cpwin.exe](https://github.com/yourpapayouknow/MagicBoard/releases/latest/download/cpwin.exe) |

macOS首次运行时，在「系统设置 → 隐私与安全性 → 辅助功能」中授权终端或`cpmac`。

```zsh
chmod +x ./cpmac
./cpmac --port 52088
```

Windows使用PowerShell 7启动。若当前窗口没有管理员权限，`--elevate`会请求UAC提权。

```powershell
.\cpwin.exe --elevate --port 52088
```

在主应用的「远程伴侣」页启用伴侣，选择目标系统，填写局域网地址、`.local` 域名或 Tailscale IP，确保两端端口一致。Ping 只确认测试报文已发出，不代表对端已收到。

在该页的「控制源」中选择「本机」（默认）、「远端键」（只转发特殊按键）或「远端全」（另转发文字按键）。选择会保留；关闭伴侣或更换目标后恢复为「本机」。请只在可信网络上使用。

> [!WARNING]
> MBCP v1使用无认证、无加密的UDP。请在可信局域网或Tailscale私有网络中使用。若Windows需要放行UDP 52088，仅对可信网络放行。

## 开发

### 构建与测试

```zsh
git clone https://github.com/yourpapayouknow/MagicBoard.git
cd MagicBoard
./scripts/build-tipa.zsh
```

脚本生成Xcode项目，构建arm64 Release，为主应用和键盘扩展应用各自的权限，并校验包结构，最终输出`build/MagicBoard.tipa`。

| 命令 | 用途 |
| --- | --- |
| `swift test --package-path Packages/MagicBoardShared` | 验证共享配置与输入状态 |
| `./scripts/build-tipa.zsh` | 构建并校验TrollStore安装包 |

发布前在TrollStore iPad真机复测HID快捷键、第三方应用、系统限制输入框和多指组合键。

### 目录

| 路径 | 说明 |
| --- | --- |
| `App/` | SwiftUI设置主应用 |
| `Keyboard/` | UIKit键盘扩展、Objective-C HID桥接和Rime资源 |
| `Packages/MagicBoardShared/` | 通过App Group共享的配置、输入状态与测试 |
| `Companion/` | macOS与Windows伴侣源码、构建和验收脚本 |
| `project.yml` | XcodeGen项目、版本、依赖与权限定义 |
| `scripts/` | 安装包构建与Rime资源维护脚本 |

### 上游项目

中文输入使用[LibrimeKit](https://github.com/zhanggenlove/LibrimeKit)、[Rime](https://github.com/rime/librime)及OpenCC转换数据。资源来源与许可见[第三方资源声明](Keyboard/RimeResources/NOTICE.md)。
