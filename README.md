# Remove Tencent Androws / U校园

一个 Windows PowerShell 清理脚本：删除腾讯移动应用引擎（Androws，应用宝电脑版的安卓运行环境）以及装在里面的 U校园。

> ⚠️ **这是破坏性操作**：会删除服务、驱动、注册表项、安装目录和快捷方式。先备份注册表，确认你确实要卸载；脚本只针对 Androws / U校园，不碰其他 Tencent 程序。

## 基于什么 / 实现了什么

**基于**：Windows PowerShell 5.1、`sc.exe`、Appx cmdlets 和 Windows 注册表；针对一次实际清理中观察到的 Androws 5.10.x / U校园安装结构整理。

**实现**：

- 结束 Androws 相关进程；
- 停止并删除 `AndrowsSvr` 服务、`ABoxSup` 驱动；
- 删除 `PCyyb*` / `Androws*` 的 Appx 包（如存在）；
- 删除 Androws / U校园 的卸载项、`.apk` 关联、App Paths 等注册表键；
- 删除 `Androws` / `AndrowsData` 安装目录、`%APPDATA%\Tencent\Androws` 和 U校园快捷方式；
- 把仍被占用的文件写入 `PendingFileRenameOperations`，重启后删除；
- 最后做一次残留检查。

## 用法

必须以**管理员** PowerShell 运行：

```powershell
# 默认安装位置 D:\Program Files\Tencent
.\remove-androws.ps1

# 自定义安装根目录
.\remove-androws.ps1 -InstallRoot "C:\Program Files\Tencent"

# 跳过交互确认（不推荐）
.\remove-androws.ps1 -Force
```

脚本会先要求输入 `YES` 确认；`-InstallRoot` 下应包含 `Androws` / `AndrowsData` 文件夹。

## 清理前后

1. 先备份注册表（至少导出卸载项和 `HKLM\SOFTWARE\Tencent\Androws`）；
2. 关闭应用宝 / U校园 / Androws 进程；
3. 运行脚本，按提示确认；
4. 重启 Windows，让 `PendingFileRenameOperations` 删除残留；
5. 日志在脚本同目录的 `remove-androws.log`（已加入 `.gitignore`）。

## 注意

- 清理 U校园 会连带删除 Androws 虚拟磁盘里的账号登录状态、下载的课本/音频等数据，**无法从脚本恢复**；如果还需要这些数据，先不要运行。
- 不同版本的 Androws 安装路径、服务名、Appx 包名可能不同；脚本按常见布局处理，执行前请先浏览一遍 `remove-androws.ps1`。
- 该脚本只在 Windows 上测试/使用；需要管理员权限；不保证适用于所有版本。
- 本项目与腾讯、U校园 无关联，未获得其授权或认可；产品名称归其各自权利人。

## 引用与第三方

- Windows PowerShell / `sc.exe` / Appx cmdlets：Windows 系统组件。
- 没有第三方脚本或二进制。

## License

MIT
