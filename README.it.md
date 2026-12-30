# aic8800d80-mcu1-dkms (Arch Linux)

[![Arch Linux](https://img.shields.io/badge/Arch%20Linux-DKMS-1793D1?logo=archlinux&logoColor=white)](https://archlinux.org/)
[![Licenza: GPL-2.0](https://img.shields.io/badge/Licenza-GPL--2.0-blue.svg)](https://www.gnu.org/licenses/old-licenses/gpl-2.0.en.html)

🇮🇹 **Italiano** | 🇬🇧 [Read in English](README.md)

Soluzione per le chiavette USB Wi-Fi 6 **Tenda AX900 / U11** (e altri adattatori **AIC8800D80** con **`chip_id=7, chip_mcu_id=1`**) su **Arch Linux**, impacchettata come pacchetto locale **DKMS** che funziona subito da **PC spento (cold boot)** senza dover passare prima da Windows — e **non viene mai sovrascritta da `yay -Sua`**.

---

## 🧩 Il Problema

### 1. Fallimento dell'upload firmware da PC spento (`err:-32` a `0x170400`)

All'avvio di Arch Linux da spegnimento completo, la chiavetta parte come disco virtuale (`a69c:5723`), udev la espelle in modalità bootloader (`a69c:8d80`), e il pacchetto AUR standard `aic8800d80-dkms` (che segue il branch `main` di `shenmintao/aic8800d80`) prova a caricare `fmacfw_8800d80_u02.bin` (`358 KB`).

Sulle revisioni hardware che riportano:

```text
chip_id=7, chip_mcu_id = 1
```

il caricamento fallisce **sempre** esattamente allo stesso indirizzo:

```text
### Upload fmacfw_8800d80_u02.bin firmware, @ = 120000  size=358072
bin upload fail: 170400, err:-32
aicwf_bus_deinit
usb_err:<aicwf_usb_rx_submit_all_urb,234>: bus is not up=0
```

Avviare prima Windows nascondeva il problema perché il driver Windows inizializzava il chip in RAM (`2604:001f`), stato che sopravviveva ai riavvii a caldo.

### 2. La Causa

Il firmware del branch `main` (`358.072` byte) è incompatibile con **`chip_mcu_id = 1`**.  
Il repository upstream mette a disposizione il branch **`legacy-mcu1`**, con il firmware corretto (`327.037` byte) e il profilo loader `Radxa SDK V3`.

### 3. Perché un pacchetto locale rinominato (`aic8800d80-mcu1-dkms`)?

Avendo un nome distinto con `provides=('aic8800d80-dkms')` e `conflicts=('aic8800d80-dkms')`:
- è tracciato pulitamente da **`pacman`**;
- viene ricompilato automaticamente da **`dkms`** a ogni aggiornamento del kernel;
- **non viene mai sovrascritto** da `yay -Sua` o da aggiornamenti AUR di `aic8800d80-dkms`.

---

## 🚀 Installazione

### 1. Clona e compila/installa il pacchetto

```bash
git clone https://github.com/sokkaUmB/aic8800d80-mcu1-dkms.git
cd aic8800d80-mcu1-dkms
makepkg -si
```

Quando chiede se rimuovere il pacchetto in conflitto `aic8800d80-dkms`, rispondi **`s`**.

### 2. Installa `wireless-regdb` (consigliato per i 5 GHz)

```bash
sudo pacman -S --needed wireless-regdb
```

Elimina l'avviso `cfg80211: failed to load regulatory.db` e garantisce la corretta gestione delle frequenze a 5 GHz.

### 3. Verifica da PC spento (cold boot)

1. **Spegni completamente** il PC e attendi 20–30 secondi.
2. Riaccendi ed entra **direttamente su Arch Linux** (senza Windows!).
3. Controlla il log:

```bash
journalctl -b -k | grep -iE 'a69c|chip_id|fw download|legacy:'
```

Dovresti vedere:

```text
usb 5-1: New USB device found, idVendor=a69c, idProduct=5723
usb 5-1: New USB device found, idVendor=a69c, idProduct=8d80
chip_id=7, chip_mcu_id = 1, product_id=0x8820
AIC8800D80 legacy: using Radxa SDK V3 loader profile
fw download complete
usb 5-1: New USB device found, idVendor=a69c, idProduct=8d81
```

---

## ⚠️ Fix: Reti WPA2 rifiutate con `auth_type=3` / `status_code=13`

### Sintomo

Dopo aver installato `legacy-mcu1`, `wlan0` compare regolarmente e trova tutte le reti a 2.4 GHz e 5 GHz, **ma rifiuta la connessione** alle reti WPA2.  
Nel log di `wpa_supplicant` (`journalctl -u wpa_supplicant`) compare:

```text
wlan0: CTRL-EVENT-AUTH-REJECT <bssid> auth_type=3 auth_transaction=1 status_code=13
wlan0: CTRL-EVENT-ASSOC-REJECT bssid=00:00:00:00:00:00 status_code=13
```

### Perché succede

Anche se GNOME mostra **"WPA & WPA2 Personal"**, lascia `proto`, `pmf` e `auth-alg` su default. `wpa_supplicant` include quindi comunque **`WLAN_AKM_SUITE_SAE` (WPA3)** nella lista degli algoritmi proposti.

In `rwnx_msg_tx.c` del branch `legacy-mcu1`, appena il driver vede `WLAN_AKM_SUITE_SAE`, forza **`req->auth_type = WLAN_AUTH_SAE` (`auth_type=3`)**. Un router solo WPA2 lo rifiuta con **`status_code=13`** (*algoritmo di autenticazione non supportato*).

### Soluzione

Forza **WPA2-PSK puro** (`proto=rsn`, `pmf=disable`, `auth-alg=open`) sul profilo Wi-Fi salvato in NetworkManager:

```bash
sudo nmcli connection modify "<NOME_WIFI>" \
    wifi-sec.key-mgmt wpa-psk \
    wifi-sec.proto rsn \
    wifi-sec.pmf disable \
    wifi-sec.auth-alg open

nmcli connection up "<NOME_WIFI>"
```

Oppure usa lo script incluso nel repository:

```bash
chmod +x fix-wpa2-nm.sh
./fix-wpa2-nm.sh "NomeWiFi"
```

*(Ripeti il comando su ogni altra rete Wi-Fi salvata che dà `status_code=13`, incluse le reti miste WPA2/WPA3.)*

---

## ❓ Domande Frequenti (FAQ)

**Se domani si aggiorna il kernel, smetterà di funzionare il Wi-Fi?**  
No. **DKMS** ricompila automaticamente `aic8800_fdrv`, `aic_load_fw` e `aic_zlp_quirk` ogni volta che `pacman` aggiorna kernel e headers.

**Cosa significa `aic_load_fw ... probe failed with error -1` nel journal?**  
È normale e innocuo dopo il passaggio a `a69c:8d81`: il firmware è già stato caricato e l'interfaccia Wi-Fi viene gestita subito dopo da `aic8800_fdrv`.

**Perché `iwd` può creare conflitti con il Wi-Fi?**  
Se usi NetworkManager con il backend predefinito `wpa_supplicant`, assicurati che `iwd.service` non giri in parallelo (`sudo systemctl disable iwd.service`, poi riavvia).

---

## 📦 Contenuto del Repository

```text
.
├── PKGBUILD          # Pacchetto DKMS per Arch Linux sul branch legacy-mcu1
├── fix-wpa2-nm.sh    # Script rapido per forzare WPA2-PSK puro in NetworkManager
├── .gitignore
├── README.md         # Documentazione in inglese
└── README.it.md      # Documentazione in italiano (questo file)
```

---

## 👤 Autore e Crediti

- **Pacchettizzazione e guida**: **sokkaUmB**
- **Driver upstream**: [shenmintao/aic8800d80](https://github.com/shenmintao/aic8800d80) (branch `legacy-mcu1`, licenza `GPL-2.0-only`)
- **Base PKGBUILD AUR**: `aic8800d80-dkms`

---

## ☕ Sostieni il Progetto

Se questa guida ti ha risparmiato ore di test (o il giro obbligatorio su Windows!), puoi offrirmi un caffè tramite Revolut:

👉 **[Sostieni via Revolut (revolut.me/sokkapkd)](https://revolut.me/sokkapkd)**

*(Supporta Apple Pay, Google Pay, Revolut e tutte le principali carte di debito/credito internazionali).*

---

## ⚠️ Disclaimer

*Questo repository contiene solo il `PKGBUILD` per Arch Linux, la documentazione e uno script di supporto per NetworkManager. I sorgenti del driver e il firmware vengono scaricati direttamente dal repository upstream `shenmintao/aic8800d80` sotto licenza `GPL-2.0-only`.*
