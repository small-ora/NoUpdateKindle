# No OTA for Kindle

[中文说明](./README.md)

`No OTA` is a KUAL extension for jailbroken Kindle devices that blocks Amazon firmware updates while keeping normal Wi-Fi usage available whenever possible.

## Project Notes

- The code and documentation in this repository were generated with AI assistance and then iterated through real-device testing.
- This project is intended for users who are already familiar with Kindle jailbreak workflows, KUAL, MRPI, and basic recovery steps.
- It is not an official project and does not guarantee compatibility with every model, firmware branch, or jailbreak setup.

## Features

- Enable OTA blocking from KUAL
- Restore the modified OTA components when needed
- Automatically choose a blocking mode based on firmware version
- Provide status reporting and operation logs
- Offer an optional network fallback block
- Ship an optional boot-time self-heal helper script

## How It Works

The extension follows the common Kindle community playbook:

- On firmware `5.11+`, it uses a modern mode and renames the OTA updater binaries. The current targets are `/usr/bin/otaupd` and `/usr/bin/otav3`.
- On older firmware branches, it falls back to the legacy `/mnt/us/update.bin.tmp.partial` directory block.
- An optional network fallback appends a managed OTA block section to `/etc/hosts`.

## Requirements

Before using it, make sure:

- Your Kindle is jailbroken
- KUAL is installed and working
- Your device can remount the root filesystem writable through `mntroot rw` or an equivalent remount path
- You understand how to restore modified system files if needed

Current design assumptions and validation:

- The modern/legacy split is based on whether the device firmware is before or after `5.11.0`
- The KUAL menu flow and modern OTA blocking flow were validated on `Kindle 11 / 5.16.21`
- Newer firmware branches may still require adjustments if Amazon changes paths, services, or update behavior

## Installation

### Option 1: Copy the extension directory directly

1. Connect the Kindle over USB storage mode.
2. Copy the local [`no-ota`](./no-ota) directory to `extensions/no-ota` on the Kindle storage.
3. Safely eject the device.
4. Open KUAL and verify that the `禁止 OTA 更新` menu is visible.

### Option 2: Use the packaged ZIP

1. Run [`scripts/package.ps1`](./scripts/package.ps1) to build the release ZIP.
2. Extract `dist/no-ota-extension.zip`.
3. Copy the included `no-ota` directory to `extensions/no-ota` on the Kindle.
4. The `support` directory is not required for the core extension, but it is useful if you want the optional boot-time helper later.

## Usage

Menu items:

- `诊断：写入测试日志`
  Purpose: verify that KUAL can execute this extension's scripts.
  Result: writes a test record to `extensions/no-ota/diagnose.log`.
- `查看状态`
  Purpose: report firmware version, selected block mode, updater binary status, and network fallback state.
  Result: writes output to `extensions/no-ota/no-ota.log`.
- `启用 OTA 屏蔽`
  Purpose: apply the modern or legacy block automatically.
- `恢复 OTA 更新`
  Purpose: restore renamed updater binaries or remove the legacy marker directory.
- `重新确保屏蔽`
  Purpose: re-apply the block; if network fallback was previously enabled, it is re-applied as well.
- `启用网络后备屏蔽`
  Purpose: append a managed OTA block section to `/etc/hosts`.
- `关闭网络后备屏蔽`
  Purpose: remove the managed OTA block section from `/etc/hosts`.

Recommended first-run sequence:

1. Run `诊断：写入测试日志` and confirm that `diagnose.log` is created.
2. Run `查看状态` and confirm the script can detect firmware and OTA state.
3. Run `启用 OTA 屏蔽`.
4. Run `查看状态` again and confirm both updater binaries report `blocked`.

## Repository Layout

- [`no-ota/`](./no-ota): the KUAL extension
- [`no-ota/bin/no-ota.sh`](./no-ota/bin/no-ota.sh): main script
- [`support/autostart/no-ota-hotfix.sh`](./support/autostart/no-ota-hotfix.sh): optional boot-time helper sample
- [`scripts/package.ps1`](./scripts/package.ps1): packaging script
- [`scripts/validate.ps1`](./scripts/validate.ps1): validation script

## Optional Boot-Time Self-Heal

If you want the device to run `ensure` at boot, use the sample [`support/autostart/no-ota-hotfix.sh`](./support/autostart/no-ota-hotfix.sh) with whatever persistent boot hook mechanism your jailbreak setup provides.

Notes:

- This repository does not install a boot hook automatically.
- Boot hook locations differ across Kindle jailbreak setups.
- If you are unsure, stick to manual KUAL usage.

## Network Fallback

The network fallback edits `/etc/hosts` and writes a managed section based on [`no-ota/etc/network-blocklist.conf`](./no-ota/etc/network-blocklist.conf).

Use it only as a secondary layer:

- Amazon may move OTA traffic across domains and CDNs
- Some blocked domains may overlap with non-update services
- `/etc/hosts` is more brittle than disabling OTA locally

## Logs and Troubleshooting

- Main log: `extensions/no-ota/no-ota.log`
- Diagnostic log: `extensions/no-ota/diagnose.log`

Suggested troubleshooting flow:

1. Run `诊断：写入测试日志`
2. Confirm that `diagnose.log` exists
3. Run `查看状态`
4. Inspect `no-ota.log` for firmware detection, mode selection, and binary status

## Recovery and Risks

- Before performing an official firmware update, run `恢复 OTA 更新`.
- The extension does not delete update payloads from USB storage automatically.
- If firmware detection fails, the script falls back to the more conservative legacy mode.
- Changes under `/usr/bin` and `/etc/hosts` are system-level modifications; make sure you understand how to recover them.

## Good Future Additions

If you continue maintaining this repository, the next useful additions would be:

- A tested device and firmware matrix
- GitHub releases with prebuilt ZIP assets
- A simple changelog
- A license file
