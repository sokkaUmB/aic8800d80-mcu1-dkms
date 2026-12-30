# aic8800d80-mcu1-dkms (Arch Linux)

[![Arch Linux](https://img.shields.io/badge/Arch%20Linux-DKMS-1793D1?logo=archlinux&logoColor=white)](https://archlinux.org/)
[![License: GPL-2.0](https://img.shields.io/badge/License-GPL--2.0-blue.svg)](https://www.gnu.org/licenses/old-licenses/gpl-2.0.en.html)

🇬🇧 **English** | 🇮🇹 [Leggi in Italiano](README.it.md)

Fix for **Tenda AX900 / U11** (and other **AIC8800D80** USB Wi-Fi 6 adapters with **`chip_id=7, chip_mcu_id=1`**) on **Arch Linux**, packaged as a clean local **DKMS** package that works from **cold boot** without having to boot into Windows first — and is **never overwritten by `yay -Sua`**.

---

## 🧩 The Problem

### 1. Cold-boot firmware upload failure (`err:-32` at `0x170400`)

When powering on Arch Linux from a full shutdown, the adapter starts in virtual storage mode (`a69c:5723`), udev ejects it into bootloader mode (`a69c:8d80`), and the standard AUR package `aic8800d80-dkms` (tracking the `main` branch of `shenmintao/aic8800d80`) tries to upload `fmacfw_8800d80_u02.bin` (`358 KB`).

On hardware revisions reporting:

```text
chip_id=7, chip_mcu_id = 1
```

the upload deterministically fails at the exact same address every single time:

```text
### Upload fmacfw_8800d80_u02.bin firmware, @ = 120000  size=358072
bin upload fail: 170400, err:-32
aicwf_bus_deinit
usb_err:<aicwf_usb_rx_submit_all_urb,234>: bus is not up=0
```

Booting Windows first hid the issue because the Windows driver initialized the chip into RAM (`2604:001f`), which persisted across warm reboots.

### 2. The Root Cause

The `main` branch firmware (`358,072` bytes) is incompatible with `chip_mcu_id = 1`.  
The upstream repository provides the **`legacy-mcu1`** branch with the matching firmware (`327,037` bytes) and the `Radxa SDK V3` loader profile.

### 3. Why a renamed local package (`aic8800d80-mcu1-dkms`)?

Because it uses a distinct package name with `provides=('aic8800d80-dkms')` and `conflicts=('aic8800d80-dkms')`:
- Tracked cleanly by **`pacman`**
- Automatically rebuilt by **`dkms`** on every kernel update
- **Never overwritten** by `yay -Sua` / AUR updates of `aic8800d80-dkms`

---

## 🚀 Installation

### 1. Clone and build/install the package

```bash
git clone https://github.com/sokkaUmB/aic8800d80-mcu1-dkms.git
cd aic8800d80-mcu1-dkms
makepkg -si
```

When prompted to remove the conflicting `aic8800d80-dkms`, answer **`y`** (`s` in Italian).

### 2. Install `wireless-regdb` (recommended for 5 GHz)

```bash
sudo pacman -S --needed wireless-regdb
```

This resolves `cfg80211: failed to load regulatory.db` warnings and ensures proper 5 GHz channel handling.

### 3. Full cold-boot test

1. **Shut down** the PC completely and wait 20–30 seconds.
2. Power on directly into **Arch Linux** (no Windows!).
3. Verify the log:

```bash
journalctl -b -k | grep -iE 'a69c|chip_id|fw download|legacy:'
```

You should see:

```text
usb 5-1: New USB device found, idVendor=a69c, idProduct=5723
usb 5-1: New USB device found, idVendor=a69c, idProduct=8d80
chip_id=7, chip_mcu_id = 1, product_id=0x8820
AIC8800D80 legacy: using Radxa SDK V3 loader profile
fw download complete
usb 5-1: New USB device found, idVendor=a69c, idProduct=8d81
```

---

## ⚠️ Fix: WPA2 Networks Rejected with `auth_type=3` / `status_code=13`

### Symptom

After installing `legacy-mcu1`, `wlan0` appears and scans all 2.4 GHz and 5 GHz networks normally, **but refuses to connect** to WPA2 networks.  
In `journalctl -u wpa_supplicant` you see:

```text
wlan0: CTRL-EVENT-AUTH-REJECT <bssid> auth_type=3 auth_transaction=1 status_code=13
wlan0: CTRL-EVENT-ASSOC-REJECT bssid=00:00:00:00:00:00 status_code=13
```

### Why This Happens

Even when GNOME shows **"WPA & WPA2 Personal"**, it leaves `proto`, `pmf`, and `auth-alg` at their defaults. `wpa_supplicant` still includes **`WLAN_AKM_SUITE_SAE` (WPA3)** in its advertised AKM list.

In `legacy-mcu1`'s `rwnx_msg_tx.c`, seeing `WLAN_AKM_SUITE_SAE` causes the driver to force **`req->auth_type = WLAN_AUTH_SAE` (`auth_type=3`)**. A WPA2-only router rejects it with **`status_code=13`** (*authentication algorithm not supported*).

### Fix

Force pure **WPA2-PSK** (`proto=rsn`, `pmf=disable`, `auth-alg=open`) on your saved NetworkManager profile:

```bash
sudo nmcli connection modify "<WIFI_NAME>" \
    wifi-sec.key-mgmt wpa-psk \
    wifi-sec.proto rsn \
    wifi-sec.pmf disable \
    wifi-sec.auth-alg open

nmcli connection up "<WIFI_NAME>"
```

Or use the included helper script:

```bash
chmod +x fix-wpa2-nm.sh
./fix-wpa2-nm.sh "MyWiFi"
```

*(Apply the same command to any other saved Wi-Fi profile that fails with `status_code=13`, including mixed WPA2/WPA3 routers.)*

---

## ❓ FAQ

**Will a kernel update break my Wi-Fi?**  
No. **DKMS** automatically rebuilds `aic8800_fdrv`, `aic_load_fw`, and `aic_zlp_quirk` whenever `pacman` updates your kernel and headers.

**Wait — what about `aic_load_fw ... probe failed with error -1` in the journal?**  
That single message after the dongle switches to `a69c:8d81` is normal and harmless: the firmware is already loaded, and `aic8800_fdrv` takes over the Wi-Fi interface right after.

**Why does `iwd` sometimes conflict with Wi-Fi?**  
If you use NetworkManager with the default `wpa_supplicant` backend, make sure `iwd.service` is **not** running at the same time (`sudo systemctl disable iwd.service`, then reboot).

---

## 📦 Repository Contents

```text
.
├── PKGBUILD          # Arch Linux DKMS package targeting legacy-mcu1
├── fix-wpa2-nm.sh    # Helper script to switch a NetworkManager profile to pure WPA2-PSK
├── .gitignore
├── README.md         # English documentation (this file)
└── README.it.md      # Italian documentation
```

---

## 👤 Author & Credits

- **Packaged & documented by**: **sokkaUmB**
- **Upstream driver**: [shenmintao/aic8800d80](https://github.com/shenmintao/aic8800d80) (`legacy-mcu1` branch, `GPL-2.0-only`)
- **AUR PKGBUILD base**: `aic8800d80-dkms`

---

## ☕ Support the Project

If this guide saved you hours of troubleshooting (or rebooting into Windows!), you can buy me a coffee via Revolut:

👉 **[Support via Revolut (revolut.me/sokkapkd)](https://revolut.me/sokkapkd)**

*(Supports Apple Pay, Google Pay, Revolut, and all major debit/credit cards worldwide).*

---

## ⚠️ Disclaimer

*This repository only provides the Arch Linux `PKGBUILD`, documentation, and a helper script for NetworkManager. The kernel driver source and firmware are fetched directly from the upstream `shenmintao/aic8800d80` repository under `GPL-2.0-only`.*
