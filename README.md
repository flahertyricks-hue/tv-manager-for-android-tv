# TV 装机助手 · TV Manager for Android TV

一个跑在 Windows 上的智能电视图形小工具：**装 APK、看设备信息、换桌面壁纸、管预装应用、遥控电视、卸载应用**，全部通过 ADB 完成，不用 Root，不用 U 盘，不用碰电视的 USB 口。

适合那种"电视挂在墙上、够不到接口、遥控器又难用"的场景。

![装应用](docs/screenshots/01-install.png)

- 平台：Windows 10 / 11（PowerShell 5.1，系统自带）
- 目标：Android TV / 国产智能电视（海信 VIDAA 实测）
- 依赖：`adb.exe`（可选 `aapt.exe`，用来读应用真实中文名）
- 许可证：MIT

---

## 目录

- [功能](#功能)
- [截图](#截图)
- [快速开始](#快速开始)
- [项目结构](#项目结构)
- [功能详解](#功能详解)
- [技术细节](#技术细节)
- [无界面模式](#无界面模式)
- [兼容性](#兼容性)
- [隐私](#隐私)
- [常见问题](#常见问题)
- [已知限制](#已知限制)
- [路线图](#路线图)
- [免责声明](#免责声明)
- [贡献](#贡献)

---

## 功能

| 页签 | 能干什么 |
| --- | --- |
| 装应用 | 拖 APK 进窗口批量安装，自动识别 32/64 位不匹配、签名冲突、存储不足 |
| 电视信息 | 品牌、型号、设备代号、主板、系统版本、CPU 架构、序列号、分辨率、DPI、内存、存储、包数、当前桌面、内网 IP |
| 换壁纸 | 选一张图自动缩放到电视真实分辨率并应用；支持多张轮播 + 间隔；可一键关闭壁纸 |
| 桌面与精简 | 新桌面 / 原厂桌面一键互切；8 个广告与上报类预装应用可停用、可恢复，勾选状态反映真实状态 |
| 遥控与截屏 | 方向键 + 确定、返回、主页、菜单、后台任务、音量、静音、播放暂停；一键截电视画面到电脑 |
| 卸载应用 | 应用名 / 包名 / 占用 / 安装时间 / 来源 五列，标出"本工具装的"，可直接卸载或停用 |

另外提供**无界面模式**（`-Info`、`-Wallpaper`、`-SetHome`），方便脚本化和远程排查。

---

## 截图

| 装应用 | 电视信息 |
| --- | --- |
| ![install](docs/screenshots/01-install.png) | ![info](docs/screenshots/02-info.png) |

| 换壁纸 | 桌面与精简 |
| --- | --- |
| ![wallpaper](docs/screenshots/03-wallpaper.png) | ![desktop](docs/screenshots/04-desktop.png) |

| 遥控与截屏 | 卸载应用 |
| --- | --- |
| ![remote](docs/screenshots/05-remote.png) | ![manage](docs/screenshots/06-manage.png) |

---

## 快速开始

### 1. 让电视允许调试

不同品牌入口不一样，本质都是打开 **ADB / 网络调试**：

- **海信 VIDAA**：`我的应用 → VIDAA 助手 → 电视调试授权`，打开后电视会显示 IP
- **小米 / 创维 / TCL**：设置里找 `关于 → 版本号` 连点 7 次开开发者模式，再进 `开发者选项 → USB 调试 / 网络调试`
- **原生 Android TV**：`设置 → 系统 → 开发者选项 → USB 调试`

电视和电脑必须在**同一个 WiFi / 局域网**。

### 2. 准备 adb

任选一种：

- 把 `adb.exe`（连同 `AdbWinApi.dll`、`AdbWinUsbApi.dll`）直接放进本文件夹
- 已装 Android SDK：工具会自动去 `%LOCALAPPDATA%\Android\Sdk\platform-tools`、`D:\Android\Sdk\platform-tools` 找
- 把 platform-tools 加进系统 PATH

想要"应用名称"准确显示中文，再放一个 `aapt.exe`（Android SDK build-tools 里），或者把 build-tools 留在 `D:\Android\Sdk\build-tools\<版本>\`，工具会自己找最新的。

### 3. 告诉工具电视地址

在本文件夹新建一个纯文本 `tvip.txt`，第一行写：

```
192.168.1.50:5555
```

也可以先双击打开工具，在顶部"电视地址"里填，连接成功后会自动写进 `tvip.txt`，下次免填。

### 4. 启动

双击 **`打开装机助手.cmd`**（无黑框，直接出界面）。

第一次连接电视会弹"允许 USB 调试吗"，用遥控器勾上**一律允许使用这台计算机**，再点确定。

顶部变成绿色 `● 已连接` 就可以开始动手了。

> 也可以把它当"拖拽安装器"：把 `.apk` 拖到 **`拖进来就装.cmd`** 的图标上，松手就装。

---

## 项目结构

```
tv-manager-for-android-tv/
├─ TV装机助手.ps1        主程序，全部逻辑（WinForms + adb）
├─ 打开装机助手.cmd       双击这个启动，无控制台窗口
├─ 启动.vbs            上面那个 cmd 的转门神，负责静默拉起 ps1
├─ 拖进来就装.cmd       把 apk 拖到它图标上，直接安装
├─ 使用说明.txt         给不看 README 的人准备的纯文本手册
├─ README.md / README.en.md
├─ CHANGELOG.md
├─ LICENSE
└─ docs/
   └─ screenshots/     六张界面截图
```

运行时会在同目录生成三个本地文件（已加入 `.gitignore`，不会被提交）：

| 文件 | 内容 |
| --- | --- |
| `tvip.txt` | 电视地址，例如 `192.168.1.50:5555` |
| `安装记录.tsv` | 用本工具装过什么、什么时候装的 |
| `应用名称缓存.tsv` | 从安装包里读出来的应用中文名 |

---

## 功能详解

### 装应用

1. 把 apk 拖进中间的白框（可以一次拖多个），或点"添加 APK"
2. 点"开始安装"，下方日志一行行输出
3. 装完回电视桌面，图标就在那儿

失败会给出人话解释：

- `NO_MATCHING_ABIS` → 这是 64 位包，你的电视是 32 位（armeabi-v7a）
- `signatures do not match` → 电视上有同名但签名不同的版本，先卸载
- `INSTALL_FAILED_INSUFFICIENT_STORAGE` → 空间不够

每次安装成功会记进 `安装记录.tsv`（时间 + 包名 + 装的哪个 apk）。

### 电视信息

一键读取并支持"复制全部"，方便贴给别人排查。读的是：

```
getprop ro.product.brand / model / device / board
getprop ro.build.version.release / sdk
getprop ro.product.cpu.abilist
wm size / wm density
/proc/meminfo
df /data
pm list packages（总数 / 第三方数）
cmd package resolve-activity -c android.intent.category.HOME
ip addr show wlan0
```

### 换壁纸

选图 → 自动等比裁切到电视分辨率 → 写入桌面 → 自动重启桌面刷新。

两种模式：

- **设为壁纸（一张）**：写成 `wallpaper.jpg`，立即生效
- **加入轮播（可多张）**：图放进 `wallpapers/`，并设置 `config.json` 的 `wallpaper_rotation_minutes`，到点自动换

"关闭壁纸"会把 `config.json` 的 `wallpaper` 置为 `false`，回到桌面自带的深色底。

> 只有配合支持自定义壁纸的桌面（如开源的 CleanYourTV，Apple TV 风格）才有意义；用原厂桌面时这个页签不起作用。

### 桌面与精简

- **用新桌面 / 切回聚好看**：切换 Home Activity，切回时自动把原厂桌面重新启用，避免"没有桌面"的尴尬
- **一键精简**：8 个常见广告 / 上报类预装包，勾选框反映的**就是电视当前真实状态**（已停用=勾上）
  - `com.jamdeo.tv.vod`（聚好看）
  - `com.hisense.service.ad`、`com.hisense.platformreport`、`com.hisense.logupload`
  - `com.hisense.demonstrate`、`com.hisense.electronictutorial`、`com.hisense.hotelmenu`、`com.meetingroom`

停用只是 `pm disable-user`，不删包，随时能恢复（恢复时要跳过桌面包，工具已经处理）。

### 遥控与截屏

遥控器找不到、按键失灵、电视挂得太高够不着的时候用：

- 方向键 + 确定：`input keyevent 19/20/21/22/23`
- 返回 / 主页 / 菜单 / 后台任务 / 音量± / 静音 / 播放暂停
- **重启桌面**：桌面卡住、图标不刷新时点它，不影响已装应用
- **截一张电视画面**：存到桌面 `电视截图` 文件夹并自动打开

> 电视正在放视频时截图可能是黑的，这是 Android 硬件视频层的限制（`screencap` 抓不到 overlay 层），不是坏了。

### 卸载应用

列表五列：**应用名称 / 包名 / 占用空间 / 安装时间 / 来源**。

- **来源**写 `★ 本工具装的`（绿色）就是从这个工具装进去的，卸了不影响别的东西
- **安装时间**来自电视自己的 `firstInstallTime`，出厂自带显示"出厂预装"
- 右上角 **只看本工具装的**：勾上只剩自己装的那几个
- **卸载选中** / **停用选中**：二选一，删或藏
- **打开 APK 文件夹**：直接跳到放安装包的目录，把下载的 apk 删掉腾空间

名字怎么来的：内置常见包名映射 → 查 `应用名称缓存.tsv` → 都没有就把安装包从电视拉到本地，用 `aapt dump badging` 读出它自己声明的中文名，然后缓存起来。所以"未收录"不会一直是"未收录"。

**安全阀**：新桌面和原厂桌面这两个包，列表里带 `⚠当前桌面`，不允许在这里卸载或停用——卸了电视就没有桌面了。想换桌面请走"桌面与精简"页。

---

## 技术细节

### 壁纸为什么能生效

CleanYourTV 的壁纸目录是 `getExternalFilesDir(null)`，也就是：

```
/sdcard/Android/data/com.gathin.tvhome/files/wallpaper.jpg
```

但**不能直接 `adb push`** 进去：属主会变成 `shell`，应用自己读不到（`fchown failed`）。正确做法是借应用自己的 content provider 写：

```bash
adb push 想换的图.jpg /data/local/tmp/wp.jpg
adb shell content write \
  --uri content://com.gathin.tvhome.theme/wallpaper.jpg \
  < /data/local/tmp/wp.jpg
adb shell am force-stop com.gathin.tvhome
adb shell am start -n com.gathin.tvhome/.MainActivity
```

轮播则是写 `wallpapers/<文件名>`，再更新 `config.json`：

```json
{ "wallpaper": true, "wallpaper_rotation_minutes": 30, "wallpaper_dim": 0, "sky_intensity": 6 }
```

### 应用信息怎么读

```bash
# 包名 + 安装路径（一次拿全，含 /system/preload 预装）
adb shell pm list packages -3 -f

# 占用空间（1K 块）
adb shell du -sk /data/app/~~xxx/com.foo-yyy==

# 安装时间（一次 grep 全设备，比逐包查快 10 倍）
adb shell "dumpsys package | grep -E '^  Package \[|firstInstallTime'"

# 真实中文名
aapt dump badging app.apk | grep application-label
```

### 安全阀

```powershell
if ($pkg -eq 'com.gathin.tvhome' -or $pkg -eq 'com.jamdeo.tv.vod') {
    # 拦截：桌面程序不允许在这里卸载 / 停用
}
```

---

## 无界面模式

```powershell
# 打印设备信息（纯文本，方便贴日志）
powershell -ExecutionPolicy Bypass -File TV装机助手.ps1 -Info

# 换壁纸（单张）
powershell -ExecutionPolicy Bypass -File TV装机助手.ps1 -Wallpaper "D:\pics\a.jpg"

# 换壁纸（轮播，30 分钟一张）
powershell -ExecutionPolicy Bypass -File TV装机助手.ps1 -Wallpaper "D:\pics" -WallpaperMode rotate -RotateMinutes 30

# 切桌面
powershell -ExecutionPolicy Bypass -File TV装机助手.ps1 -SetHome stock
powershell -ExecutionPolicy Bypass -File TV装机助手.ps1 -SetHome gathin
```

---

## 兼容性

| 设备 | 系统 | 结果 |
| --- | --- | --- |
| 海信 VIDAA（T963D4 / calla） | Android 11 / SDK 30 / armeabi-v7a | 全部功能实测可用 |
| 其他 Android TV | Android 7+ | 装应用、信息、遥控、卸载基本通用；壁纸与精简项依赖具体桌面与包名 |
| 非 Android 智能电视（Tizen / webOS / VIDAA 原生） | — | 不适用，这些系统没有 adb |

"桌面与精简"页的包名是按海信 VIDAA 写的，换品牌需要自己改 `$script:BloatList`。

---

## 隐私

- 所有操作都是**本机 adb → 电视**，工具本身不联网、不上传任何数据
- 记录文件都在工具同目录：
  - `tvip.txt`：电视地址
  - `安装记录.tsv`：装过什么、什么时候装的
  - `应用名称缓存.tsv`：认出来的应用中文名
- 截图只落在你自己的桌面上
- 仓库里的截图已隐去真实内网 IP，代码里也没有硬编码任何人的地址

---

## 常见问题

**提示 `unauthorized`**
电视上弹的"允许 USB 调试"没点。用遥控器勾"一律允许使用这台计算机"，点确定，再点一次"连接电视"。

**连不上 / 超时**
① 电视没开机 ② 不在同一 WiFi ③ 电视的调试开关被关了（部分电视重启会关）。另外电视 IP 可能被路由器重新分配，改一下 `tvip.txt`。

**提示 `NO_MATCHING_ABIS`**
包是 64 位的，电视是 32 位。换标注 `armeabi-v7a` / 通用版的包。

**提示签名冲突**
电视上已有同名但不同签名版本。去"卸载应用"页找到它卸掉再装。

**换了壁纸没反应**
确认选的是"设为壁纸（一张）"而不是轮播；应用后等两三秒，桌面会自己重启。若桌面不是 CleanYourTV，这个功能不生效。

**应用名还是显示包名**
说明内置映射和 `aapt` 都没认出来（可能是加固包或分包）。不影响卸载，包名一样能定位。

**卸载按钮点了没反应 / 提示已阻止**
那是桌面程序（带 `⚠当前桌面`），工具故意拦住了。

---

## 已知限制

- 仅 Windows（用了 WinForms + PowerShell 5.1）
- 电视必须开着 ADB 调试；部分机型重启后要重新授权
- 装不了需要 Google 服务框架的应用（Netflix、官方 YouTube 等）
- 装不了 64 位包（arm64-v8a only），工具会提示但无法转换
- 视频播放中的画面截不出来（系统级限制）
- 壁纸、精简名单与"聚好看"相关逻辑只对海信 VIDAA + CleanYourTV 组合验证过

---

## 路线图

- [ ] 界面支持英文
- [ ] 精简名单可编辑（配置文件而非硬编码）
- [ ] 一键备份 / 恢复桌面布局
- [ ] 应用列表支持按大小排序、批量卸载
- [ ] 支持从电视导出 apk 备份
- [ ] 非海信机型的包名预设

---

## 免责声明

- 本工具仅用于**你自己拥有或有权管理**的设备
- 不提供、不内置、不推荐任何影视源、破解、去会员、绕过地区限制的功能
- 停用系统应用、更换桌面、改壁纸都有让电视"看起来坏了"的可能，操作前请确认自己能接受，必要时记下原始状态
- 因使用本工具造成的设备异常、数据丢失，作者不承担责任
- 请遵守你所在地区的法律与各平台的服务条款

---

## 贡献

欢迎 Issue 和 PR。提交前请：

1. 说明电视品牌 / 型号 / Android 版本
2. 附上"电视信息"页复制出来的那段文本（记得打码 IP 和序列号）
3. 描述复现步骤和期望结果

代码风格：单文件 PowerShell，不引第三方模块，保持双击即用。

---

## 许可证

[MIT](LICENSE)

## 致谢

- CleanYourTV — 一个开源的 Apple TV 风格电视桌面，提供了可自定义壁纸与配置的能力
- Android `platform-tools`（adb）与 `aapt`
