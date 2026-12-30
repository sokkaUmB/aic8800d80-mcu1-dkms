# Maintainer: sokkaUmB
# Arch Linux PKGBUILD for AIC8800D80 USB Wi-Fi 6 adapters with chip_id=7, chip_mcu_id=1
# (e.g. Tenda AX900 / U11 — cold-boot a69c:5723 -> a69c:8d80 -> a69c:8d81)
# Uses the upstream `legacy-mcu1` branch from shenmintao/aic8800d80.
# Based on the AUR aic8800d80-dkms PKGBUILD.

pkgsubn=aic8800d80
pkgname=aic8800d80-mcu1-dkms
pkgver=1.0.0.r0.g0
pkgrel=1

pkgdesc="DKMS driver for AIC8800D80 / Tenda AX900 USB Wi-Fi 6 (legacy-mcu1 branch for chip_id=7, chip_mcu_id=1)"
arch=('x86_64')
depends=("dkms")
makedepends=("git")
optdepends=("wireless-regdb: regulatory database for proper 5 GHz channel support")
provides=("aic8800d80-dkms")
conflicts=("aic8800d80-dkms")
url="https://github.com/shenmintao/aic8800d80"
license=('GPL-2.0-only')

source=(
  'git+https://github.com/shenmintao/aic8800d80.git#branch=legacy-mcu1'
)
sha512sums=(
  'SKIP'
)

pkgver() {
  cd "$srcdir/aic8800d80"
  printf "1.0.0.r%s.g%s" "$(git rev-list --count HEAD)" "$(git rev-parse --short HEAD)"
}

build() {
  cd "${srcdir}"
}

package() {
  # Copy udev rules (handles USB mode-switch from virtual storage a69c:5723)
  install -dm 755 "${pkgdir}/usr/lib/udev/rules.d"
  install -m 644 "${srcdir}/${pkgsubn}/aic.rules" "${pkgdir}/usr/lib/udev/rules.d/"

  # Copy MCU1-compatible device firmware
  install -dm 755 "${pkgdir}/usr/lib/firmware"
  cp -dr --no-preserve=ownership "${srcdir}/${pkgsubn}/fw/aic8800D80" "${pkgdir}/usr/lib/firmware"

  # Copy driver source and DKMS configuration
  install -dm 755 "${pkgdir}/usr/src/"
  cp -dr --no-preserve=ownership "${srcdir}/${pkgsubn}" "${pkgdir}/usr/src/aic8800-$pkgver"
  sed -i "s/^PACKAGE_VERSION=.*/PACKAGE_VERSION=\"$pkgver\"/" "${pkgdir}/usr/src/aic8800-$pkgver/dkms.conf"
}
