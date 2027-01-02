TRX_ENDIAN := be

define Device/zyxel_ex3301-t0
  DEVICE_VENDOR := Zyxel
  DEVICE_MODEL := EX3301-T0
  DEVICE_DTS := en751627_zyxel_ex3301-t0
  IMAGES := tclinux.trx
  IMAGE/tclinux.trx := append-kernel | lzma | tclinux-trx
  DEVICE_PACKAGES := kmod-usb3 kmod-mt7915e kmod-mt7915-firmware
endef
TARGET_DEVICES += zyxel_ex3301-t0

# D-Link DSL-245GE R1 - EcoNet EN7516, SPI-NAND, MT7530-integrated switch.
# تجريبي: محتاج سيريال كونسول، ومفيش وايفاي ولا DSL.
define Device/dlink_dsl-245ge
  DEVICE_VENDOR := D-Link
  DEVICE_MODEL := DSL-245GE
  DEVICE_DTS := en751627_dlink_dsl-245ge
  IMAGES := tclinux.trx dlink_enc.bin
  IMAGE/tclinux.trx := append-kernel | lzma | tclinux-trx
  IMAGE/dlink_enc.bin := append-kernel | lzma | tclinux-trx | dlink-enc
  DEVICE_PACKAGES := kmod-usb3 luci luci-i18n-base-ar \
    kmod-mt76x2 kmod-mt7615e kmod-mt7615-firmware \
    kmod-mt7663-firmware-ap kmod-mt7663-firmware-sta \
    f2fs-tools kmod-fs-f2fs block-mount \
    kmod-usb-net kmod-usb-net-rtl8152 kmod-usb-net-asix \
    kmod-usb-net-asix-ax88179 kmod-usb-net-cdc-ether \
    kmod-usb-storage kmod-usb-storage-uas \
    kmod-fs-ext4 kmod-fs-vfat kmod-fs-exfat kmod-fs-ntfs3 \
    kmod-nls-cp437 kmod-nls-iso8859-1 \
    kmod-usb-serial kmod-usb-serial-ch341 kmod-usb-serial-ftdi \
    kmod-usb-serial-cp210x kmod-usb-serial-option usb-modeswitch \
    kmod-usb-printer p910nd \
    nftables ip-full tc-full kmod-ifb kmod-sched-core kmod-sched-htb \
    usbutils ksmbd-server kmod-fs-ksmbd \
    python3-light python3-sqlite3 python3-openssl python3-codecs \
    python3-urllib python3-email python3-decimal python3-xml \
    ca-bundle luci-app-commands luci-app-ttyd ttyd
  TRX_MODEL := DSL-245GE
  # 0x80020000 = عنوان تحميل الكيرنل الحقيقي (CONFIG_ZBOOT_LOAD_ADDRESS).
  # قيمة D-Link الأصلية 0x80002000 بتاعة كيرنلهم هم، مش كيرنلنا.
  TRX_LOADADDR := 0x80020000
endef
TARGET_DEVICES += dlink_dsl-245ge

# نفس الجهاز بس بمجموعة بارتشنات السلو A (0x80000). بتتبني عشان لو
# صفحة الريكفري في البووت لودر بتكتب الفيرموير الرئيسي، تبقى الصورة
# المناسبة جاهزة — ولو كتبتها في السلو B تفشل من غير ضرر.
define Device/dlink_dsl-245ge-slota
  DEVICE_VENDOR := D-Link
  DEVICE_MODEL := DSL-245GE (slot A)
  DEVICE_DTS := en751627_dlink_dsl-245ge-slota
  IMAGES := tclinux.trx
  IMAGE/tclinux.trx := append-kernel | lzma | tclinux-trx
  DEVICE_PACKAGES := kmod-usb3 luci luci-i18n-base-ar \
    kmod-mt76x2 kmod-mt7615e kmod-mt7615-firmware \
    kmod-mt7663-firmware-ap kmod-mt7663-firmware-sta \
    f2fs-tools kmod-fs-f2fs block-mount \
    kmod-usb-net kmod-usb-net-rtl8152 kmod-usb-net-asix \
    kmod-usb-net-asix-ax88179 kmod-usb-net-cdc-ether \
    kmod-usb-storage kmod-usb-storage-uas \
    kmod-fs-ext4 kmod-fs-vfat kmod-fs-exfat kmod-fs-ntfs3 \
    kmod-nls-cp437 kmod-nls-iso8859-1 \
    kmod-usb-serial kmod-usb-serial-ch341 kmod-usb-serial-ftdi \
    kmod-usb-serial-cp210x kmod-usb-serial-option usb-modeswitch \
    kmod-usb-printer p910nd \
    nftables ip-full tc-full kmod-ifb kmod-sched-core kmod-sched-htb \
    usbutils ksmbd-server kmod-fs-ksmbd \
    python3-light python3-sqlite3 python3-openssl python3-codecs \
    python3-urllib python3-email python3-decimal python3-xml \
    ca-bundle luci-app-commands luci-app-ttyd ttyd
  TRX_MODEL := DSL-245GE
  # 0x80020000 = عنوان تحميل الكيرنل الحقيقي (CONFIG_ZBOOT_LOAD_ADDRESS).
  # قيمة D-Link الأصلية 0x80002000 بتاعة كيرنلهم هم، مش كيرنلنا.
  TRX_LOADADDR := 0x80020000
endef
TARGET_DEVICES += dlink_dsl-245ge-slota
