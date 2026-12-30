# تقرير تفكيك فيرموير D-Link DSL-245GE

كل اللي تحت طالع من صورة D-Link الرسمية نفسها، مش من مواقع.

## 1. الحاوية: `4RDH` = نفس `tclinux.trx` بتاع OpenWrt + تشفير

الصورة اللي نزّلناها: `tclinux_DSL-245GE_AU_1.01_enc.bin`
(`support.dlink.com.au`)، 20,203,632 بايت.

الهيدر 256 بايت وبيطابق حاوية `2RDH` اللي OpenWrt نفسها بتنتجها
(`target/linux/econet/image/tclinux-trx.sh`) في كل الحقول:

| الإزاحة | القيمة | المعنى |
|---|---|---|
| 0x00 | `4RDH` | نفس `2RDH` بس مشفّرة (HDR4) |
| 0x04 | 0x00000100 | طول الهيدر = 256 |
| 0x08 | 20,203,625 | طول الملف (هيدر + كيرنل + روت فس) |
| 0x0C | 0xc67c3d4c | CRC32 للحمولة بعد فك التشفير |
| 0x10 | `AU_1.01` | نسخة الفيرموير |
| 0x50 | 4,127,853 | حجم الكيرنل |
| 0x54 | 16,075,516 | حجم الروت فس |
| 0x58 | 0 | حجم romfile |
| 0x5C | `3 6035 122 0` | حقل الموديل (D-Link حاطط build id) |
| 0x7C | 0x80002000 | عنوان تحميل الكيرنل (free bootbase) |

الحمولة من 0x100 مشفّرة **AES-128-CBC** بمفتاح ثابت في البووت لودر:

```
key = 11223344556677889900aabbccddeeff
iv  = a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5a5
crc = crc32(plaintext) ^ 0xa5a5a5a5 ^ 0xffffffff
```

المفتاح من أداة HexF العامة (DLink HDR4 Decryptor). **تحقّق:** فك التشفير ثم
إعادة التشفير بترجع نفس البايتات بالظبط (`scripts/dlink-enc.py`).

## 2. الكيرنل

- LZMA، 11,261,760 بايت بعد الفك، Linux **3.18.21** (Buildroot 2015.08.1، بناء
  يوليو 2023).
- فيه درايفرات: `TC3162 UART`، `EcoNet EN751221/EN751627/EN7528/EN7580 SOC`،
  `MT7530LanPortMap2Switch_hook`، `MT7613 V6.0.2.0`.
- `mtdparts` الافتراضي: `bootloader`, `romfile`, `25m[tclinux]`, `25m[tclinux_slave]`
  وجوّه `tclinux`: `kernel` + `rootfs`.

## 3. الروت فس (squashfs 4.0، LZMA، 128KB blocks)

اتفك بالكامل (1522 ملف). أهم الملفات:

### `userfs/profile.cfg` — إعدادات بناء الـSDK

```
TCSUPPORT_CPU_EN7516=y
TCSUPPORT_NAND_FLASH=y
TCSUPPORT_NAND_BMT=y
TCSUPPORT_MT7530_EXTERNAL is not set
TCSUPPORT_FIRST_IF_MT7592=y
TCSUPPORT_SECOND_IF_MT7613E=y
TCSUPPORT_WLAN_MT7613_BUILD_IN=y
TCSUPPORT_PARTITIONS_CMDLINE_STR="25m[tclinux],25m[tclinux_slave]"
TCSUPPORT_MTD_PARTITION_NUM=9
```

### `userfs/led.conf` — خريطة الليدز والأزرار

| LED | GPIO | الوظيفة |
|---|---|---|
| 0 (DSL) | 5 | DSL status |
| 36/37 | 4 / 6 | Internet bicolor (أحمر/أخضر) |
| 43-45 (WPS) | 7 | WPS |
| 40/41 | 10 / 8 | Power booting / booted |
| 10-12 (USB) | 11 | USB |
| 49/50 | 9 / 22 | VoIP hook |

والأزرار (mode 5 = input): `SYS_RESET` → GPIO 0، `WLAN_RADIO` → GPIO 28،
`WLAN_WPS` → GPIO 26.

### `usr/etc/`

- `inittab`: `getty -L ttyS0 115200` → سرعة الكونسول.
- `deviceParaStatic.conf`: `ModelName=DSL-245GE`, `CustomerHWVersion=R1`,
  `CustomerSWVersion=AU_1.01`.
- `devInf.conf`: `Manufacturer=ECONET`, `ProductClass=trendchip`.

### اسم البورد

مسارات البناء جوه المكتبات: `/home/yuanaijie/code/AZ618/AZ618_DSL-G245GE_AU_Retail/releasebsp/...`

## 4. حاجات لسه مش معروفة

- **حجم الرام** — مش موجود في الفيرموير ولا في أي مصدر منشور. لازم من السيريال
  (سطر `Memory:` في بووت لوج البووت لودر أو الكيرنل).
- **حدود `bootloader` / `romfile` / `reservearea`** — التخطيط في الـDTS مأخوذ من
  جهاز Zyxel EX3301-T0 (نفس الـSDK): 0x40000 / 0x40000 / الباقي.
- **كاليبريشن الواي فاي** — مفيش بارتشن `factory` واضح، وغالباً الكاليبريشن جوه
  `romfile` أو منطقة خاصة.
- **تحقق التوقيع في البووت لودر** — مش معروف لو بيقبل صورة من غير توقيع D-Link.

## 5. ليه محتاج سيريال

كل الحاجات اللي فوق جزئية. أول بووت على الجهاز هو اللي هيقول: حجم الرام، حدود
البارتشنات الحقيقية، ترتيب pinout السيريال، وهل البووت لودر بيقبل الصورة.
