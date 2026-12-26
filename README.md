# 喵修匠 · MiaoXiuJiang

**一个完全免费的 Windows 游戏环境扫描与修复工具。** 无广告、无会员、无登录、不收集任何数据。

对标付费的「暴喵修复匠」——它解决的问题（运行库缺失、DirectX 报错、DLL 找不到），这里用系统自带能力重新实现了一遍，一分钱不花。

![license](https://img.shields.io/badge/license-MIT-7A5CDC) ![platform](https://img.shields.io/badge/platform-Windows%2010%20%2F%2011-FFBE78) ![size](https://img.shields.io/badge/size-14%20KB-78D791)

## 为什么会有这个

游戏装好了却点不开，报 `找不到 d3dx9_43.dll`、`应用程序无法正常启动 0xc000007b`、`缺少 MSVCP140.dll`……这些 90% 是系统运行环境缺东西。

市面上修这个的工具大多要开 SVIP。但这个活本身没什么黑魔法：装微软官方运行库、补齐 DirectX 运行时、开个长路径开关。既然都是几行命令的事，就自己写了一个。

## 功能

一键扫描 **28 项**系统环境，逐条给状态（正常 / 建议修复 / 缺失 / 警告 / 信息）：

| 分类 | 检查内容 |
| --- | --- |
| 运行环境 | 管理员权限、Windows 版本、系统架构、DirectX 注册版本 |
| 运行库 | DirectX 组件 DLL（10 个）、核心运行库 DLL（7 个）、VC++ 2010/2012/2013/2015-2022 |
| 框架 | .NET Framework 4.x、.NET 运行时、PhysX、XNA、OpenAL、GFWL |
| 硬件 | 显卡与驱动日期、物理内存、页面文件、C 盘空间、硬盘健康 |
| 游戏库 | Steam（读 libraryfolders.vdf，支持多盘库） / Epic（读 Manifests） |
| 系统项 | 长路径支持、DirectPlay、Windows Update 服务、时间服务、微软服务器连通性 |
| 其他 | 杀软识别、非 Unicode 程序语言 |

**一键修复**会自动做这几件事：

1. 安装 VC++ 运行库 2010 / 2012 / 2013 / 2015-2022（x64 + x86，共 8 个包）
2. 安装 DirectX 9/10/11 运行时组件（用 96MB 的微软离线包，不依赖在线安装器）
3. 开启长路径支持（`LongPathsEnabled`）
4. 启用 DirectPlay 组件
5. 同步系统时间、恢复被禁用的 Windows Update 相关服务

修完会自动重新扫描一遍，你能直接看到从红变绿。

**深度修复**调 `DISM /Online /Cleanup-Image /RestoreHealth` + `sfc /scannow`，专治莫名的闪退、报错、蓝屏后的残留问题。

## 使用

### 方式一：直接跑脚本（推荐，不用编译任何东西）

1. 下载本仓库（`Code → Download ZIP`）并解压
2. 双击 **`运行喵修匠.bat`**
3. UAC 弹窗点「是」
4. 窗口出来后点「一键修复」

> `运行喵修匠.bat` 会自动申请管理员权限，并且用 `ReadAllText(UTF8)` 加载脚本，所以源码存成无 BOM 的 UTF-8 也不会中文乱码。

### 方式二：编译成 exe

仓库不含预编译的 exe（二进制不进仓库）。自己编一个启动器很简单，用系统自带的 csc：

```bat
C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe /target:winexe /win32manifest:app.manifest /out:喵修匠.exe Program.cs
```

`Program.cs` 的内容就是一个 `Process.Start`：

```csharp
using System.Diagnostics;
class P {
    static void Main() {
        var psi = new ProcessStartInfo("powershell.exe",
            "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File \"" +
            System.IO.Path.Combine(System.AppDomain.CurrentDomain.BaseDirectory, "MiaoXiuJiang.ps1") + "\"");
        psi.UseShellExecute = false;
        Process.Start(psi);
    }
}
```

`app.manifest` 加一行 `requestedExecutionLevel level="requireAdministrator"` 就能双击自动提权。

### 方式三：命令行直接跑

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -STA -File .\MiaoXiuJiang.ps1
```

（需要管理员身份启动 PowerShell）

## 修复要多久

- 一键修复：**15-25 分钟**（8 个运行库包 + 96MB DirectX 离线包）
- 深度修复：**20-60 分钟**（DISM 和 SFC 都很慢）

期间窗口看起来像卡住是正常的，**别关**。

## 常见问题

**杀毒软件报毒？**

会。它是一个 PowerShell 脚本在调系统修复命令、下载微软安装包，行为和恶意脚本很像，属于误报。脚本只有 700 多行且全是明文，自己看一眼就明白。加白名单即可。

**会删我的文件吗？**

不会。只做「补齐和开关」：装官方运行库、改一个注册表值、跑 DISM/SFC。不碰用户目录，不碰游戏目录，不动存档。

**以后会收费吗？**

不会。它没有服务端、没有登录、没有付费通道，想收费都没地方收。

**支持 Win7 / 8 吗？**

理论上 Win7 SP1 以上能跑，但只在 **Windows 11 24H2** 上实测通过。老系统如果没 `winget`，会自动退回微软官方离线安装包。

**和「暴喵修复匠」什么关系？**

没关系，完全独立实现。它多了云端游戏库和人工服务，这个只有本地检测和修复。如实说：**功能上没有它全**，但该修的都能修。

## 免责声明

本工具按「现状」提供，会修改系统设置并安装微软官方运行库。**首次使用前建议创建系统还原点**。作者不对因使用本工具造成的任何直接或间接损失负责。

## 许可

[MIT](LICENSE) —— 随便用、随便改、随便分发，保留版权声明即可。
