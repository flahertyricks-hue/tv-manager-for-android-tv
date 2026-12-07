# 怎么把它发到 GitHub

这个文件夹**已经是一个初始化好的 git 仓库，并且已经提交了第一个版本**（分支 `main`）。
你只需要在 GitHub 上建一个空仓库，然后把它推上去，两条命令的事。

---

## 第一步：在 GitHub 建空仓库

1. 打开 https://github.com/new
2. **Repository name**：建议 `tv-manager-for-android-tv`
3. **Description**：`Windows GUI toolkit to manage Android TV over ADB: install APKs, device info, wallpaper, debloat, remote, uninstall`
4. 选 **Public**
5. **不要**勾 "Add a README file" / .gitignore / license（本地已经有了，勾了会冲突）
6. 点 **Create repository**
7. 复制页面上那串 `https://github.com/你的用户名/tv-manager-for-android-tv.git`

---

## 第二步：推上去

### 方式 A：命令行（最快）

打开这个文件夹，在地址栏输入 `powershell` 回车，然后：

```powershell
$git = "C:\Program Files\Git\cmd\git.exe"
& $git remote add origin https://github.com/你的用户名/tv-manager-for-android-tv.git
& $git push -u origin main
```

第一次推送会弹窗让你登录 GitHub：

- 弹的是**浏览器授权**：点一下就行
- 弹的是**用户名/密码**：密码那一栏要填 **Personal Access Token**，不是账号密码
  （生成：GitHub → 头像 → Settings → Developer settings → Personal access tokens → Tokens (classic) → Generate new token，勾 `repo` 权限，复制那串 `ghp_...`）

### 方式 B：GitHub Desktop（不想碰命令行）

1. 装 [GitHub Desktop](https://desktop.github.com/) 并登录
2. `File → Add local repository` → 选这个 `tv-toolkit` 文件夹
3. 右上角 `Publish repository`
4. 取消勾 "Keep this code private"，填名字，发布

---

## 第三步：把仓库信息补好看

建完之后在仓库页面右侧 `About` 点齿轮：

- **Description**：上面那句英文
- **Topics**：`android-tv`、`adb`、`powershell`、`winforms`、`smart-tv`、`hisense`、`debloat`、`apk-installer`
- 勾上 **Releases** / **Packages** 视需要

---

## 发之前再确认三件事

1. **`tvip.txt` 不会被传**：已经在 `.gitignore` 里（里面有你家电视的内网 IP）
2. **截图里的 IP 已经打码**：`docs/screenshots/` 下六张图统一改成 `192.168.1.100:5555`
3. **代码里没有硬编码地址**：默认地址为空，首次使用让用户自己填

如果以后想改代码，改完：

```powershell
& "C:\Program Files\Git\cmd\git.exe" add -A
& "C:\Program Files\Git\cmd\git.exe" commit -m "说明这次改了什么"
& "C:\Program Files\Git\cmd\git.exe" push
```

---

## 需要发 Release（可选）

打包一份 zip（apk 工具本体 + 两个 cmd + vbs + 说明），在仓库 `Releases → Draft a new release`：

- Tag：`v2.0.0`
- Title：`v2.0.0 — 首个公开版本`
- 把 zip 拖进附件区
- 说明直接抄 `CHANGELOG.md` 的 2.0.0 段

---

## 一点提醒

开源不等于放弃署名：`LICENSE` 里是 MIT，别人可以自由使用和修改，但必须保留版权声明。
如果你希望别人二次分发时也开源，把 `LICENSE` 换成 GPL-3.0 即可（README 里的 License 一节同步改）。
