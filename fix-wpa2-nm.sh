#!/usr/bin/env bash
# Forces pure WPA2-PSK (RSN, PMF disabled, open auth-alg) on a saved NetworkManager
# Wi-Fi profile so the legacy-mcu1 AIC8800D80 driver does not force SAE (WPA3).
set -euo pipefail

if [[ $# -lt 1 ]]; then
    echo "Usage: $0 <Wi-Fi connection name>"
    echo "Example: $0 Aruba5"
    exit 1
fi

CONN="$1"
sudo nmcli connection modify "$CONN" \
    wifi-sec.key-mgmt wpa-psk \
    wifi-sec.proto rsn \
    wifi-sec.pmf disable \
    wifi-sec.auth-alg open

echo "Updated '$CONN' to pure WPA2-PSK (RSN, PMF disabled, auth-alg open)."
echo "Run: nmcli connection up \"$CONN\""
