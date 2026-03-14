# Kindle 禁止 OTA 更新

[English README](./README.en.md)

`No OTA` 是一个面向已越狱 Kindle 的 KUAL 插件，用来阻止亚马逊固件 OTA 更新，同时尽量保留正常的 Wi-Fi 使用能力。

## 项目说明

- 这个仓库中的代码和文档由 AI 生成，并经过实际设备上的功能验证与迭代修正。
- 它适合已经熟悉 Kindle 越狱环境、KUAL、MRPI 和基本恢复流程的用户使用。
- 这不是官方项目，也不保证覆盖所有机型、固件分支或越狱环境组合。

## 功能

- 通过 KUAL 菜单一键启用 OTA 屏蔽
- 恢复被修改的 OTA 组件，方便后续手动升级或回退
- 根据固件版本自动选择现代或传统屏蔽方式
- 提供状态查看和操作日志
- 提供可选的网络后备屏蔽
- 提供可选的开机自恢复辅助脚本

## 工作原理

插件遵循 Kindle 社区常见的两套 OTA 屏蔽思路：

- 在 `5.11+` 固件上，采用现代模式，重命名系统中的 OTA updater 二进制文件，当前目标为 `/usr/bin/otaupd` 和 `/usr/bin/otav3`。
- 在更旧的固件分支上，采用传统模式，使用 `/mnt/us/update.bin.tmp.partial` 目录作为历史兼容的阻断标记。
- 可选的网络后备方案会向 `/etc/hosts` 追加一段受控的域名屏蔽区段，用作次级保险措施。

## 使用条件

使用前请确认：

- Kindle 已成功越狱
- 已安装可正常运行的 KUAL
- 设备允许通过 `mntroot rw` 或等效 remount 方式把根文件系统切换为可写
- 你理解如何恢复系统文件，以及如何在需要时恢复 OTA 组件

当前代码主要按以下环境验证和设计：

- 现代固件以 `5.11.0` 为分界线选择模式
- 在 `Kindle 11 / 5.16.21` 上已验证 KUAL 菜单与现代模式 OTA 屏蔽流程可用
- 新固件如果路径、服务名或系统行为发生变化，可能需要再调整

## 安装步骤

### 方式一：直接使用源码目录

1. 确保 Kindle 已连接电脑，并能以 USB 存储方式访问。
2. 将本地 [`no-ota`](./no-ota) 目录完整复制到 Kindle 的 `extensions/no-ota`。
3. 安全断开 Kindle。
4. 打开 KUAL，确认能看到 `禁止 OTA 更新` 菜单。

### 方式二：使用打包后的 ZIP

1. 运行 [`scripts/package.ps1`](./scripts/package.ps1) 生成发布包。
2. 解压 `dist/no-ota-extension.zip`。
3. 将其中的 `no-ota` 目录复制到 Kindle 的 `extensions/no-ota`。
4. `support` 目录不是插件本体，但建议一并保留，便于后续使用开机自恢复脚本。

## 使用说明

KUAL 菜单项含义如下：

- `诊断：写入测试日志`
  作用：仅验证 KUAL 是否能执行插件脚本。
  结果：成功后会在 `extensions/no-ota/diagnose.log` 写入一条测试记录。
- `查看状态`
  作用：读取当前固件版本、屏蔽模式、二进制状态和网络后备状态。
  结果：输出会写入 `extensions/no-ota/no-ota.log`。
- `启用 OTA 屏蔽`
  作用：根据固件自动应用现代模式或传统模式屏蔽。
- `恢复 OTA 更新`
  作用：恢复现代模式下被重命名的 updater，或移除传统模式标记目录。
- `重新确保屏蔽`
  作用：再次执行屏蔽逻辑；如果之前启用过网络后备屏蔽，也会一并重新应用。
- `启用网络后备屏蔽`
  作用：向 `/etc/hosts` 添加受控的 OTA 域名屏蔽区段。
- `关闭网络后备屏蔽`
  作用：删除插件写入的 `/etc/hosts` 屏蔽区段。

推荐的首次使用顺序：

1. 先执行 `诊断：写入测试日志`，确认 `diagnose.log` 能生成。
2. 再执行 `查看状态`，确认脚本能读取固件版本和 OTA 状态。
3. 最后执行 `启用 OTA 屏蔽`。
4. 再次执行 `查看状态`，确认两个目标 updater 都显示为 `blocked`。

## 文件结构

- [`no-ota/`](./no-ota)：KUAL 插件主体
- [`no-ota/bin/no-ota.sh`](./no-ota/bin/no-ota.sh)：主逻辑脚本
- [`support/autostart/no-ota-hotfix.sh`](./support/autostart/no-ota-hotfix.sh)：可选开机自恢复示例脚本
- [`scripts/package.ps1`](./scripts/package.ps1)：打包脚本
- [`scripts/validate.ps1`](./scripts/validate.ps1)：校验脚本

## 可选：开机自恢复

如果你希望设备开机后自动重新执行 `ensure`，可以参考 [`support/autostart/no-ota-hotfix.sh`](./support/autostart/no-ota-hotfix.sh)。

注意：

- 这个仓库不会自动安装 boot hook。
- 不同 Kindle 越狱环境的开机钩子路径可能不同。
- 如果你不确定自己的 boot hook 机制，建议只使用手动 KUAL 操作。

## 网络后备方案

网络后备方案会编辑 `/etc/hosts`，并根据 [`no-ota/etc/network-blocklist.conf`](./no-ota/etc/network-blocklist.conf) 写入受控区段。

它只建议作为次级措施：

- 亚马逊可能变更域名和 CDN
- 某些域名可能与非更新服务重叠
- `/etc/hosts` 方案比直接禁用 OTA 二进制更脆弱

## 日志与排错

- 主日志：`extensions/no-ota/no-ota.log`
- 诊断日志：`extensions/no-ota/diagnose.log`

如果点击菜单没有效果，建议按顺序排查：

1. 先运行 `诊断：写入测试日志`
2. 确认 `diagnose.log` 是否生成
3. 再运行 `查看状态`
4. 查看 `no-ota.log` 中的固件版本、模式选择和二进制状态

## 恢复与风险说明

- 如果将来需要官方升级，请先执行 `恢复 OTA 更新`。
- 本插件不会自动删除 USB 存储中的更新文件。
- 如果固件检测失败，脚本会回退到更保守的传统模式。
- 修改 `/usr/bin` 和 `/etc/hosts` 均属于系统级变更，请确保你知道如何恢复。

## 适合补充的内容

如果你后续继续维护这个仓库，建议再补充：

- 具体机型与固件测试矩阵
- 发布页和预打包 ZIP
- 一份简单的变更日志
- 许可证说明
