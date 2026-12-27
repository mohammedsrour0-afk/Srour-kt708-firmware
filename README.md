# SROUR KT-708 firmware

فيرموير SROUR لراوتر/أكسس **KT GiGA WiFi Wave2 — Mercury KM08-708H**، مبني على OpenWrt 25.12.7.

كل حاجة بتتبني بأمر واحد على GitHub Actions، والصورة الناتجة بتتفحص أوتوماتيك قبل ما تتحفظ.

## إيه اللي جوه الصورة

| الحاجة | فين |
| --- | --- |
| OpenWrt 25.12.7 + باتش الجهاز (PR #19607) + إصلاح منافذ الشبكة و USB | خطوات البناء |
| LuCI (واجهة الويب) بالعربي + uhttpd | حزم |
| هوية SROUR: بانر، اسم الجهاز، التوقيت | `files/etc/banner`, `files/etc/uci-defaults/99-srour` |
| LAN جاهز على 192.168.1.20 + سيرفر DHCP (150–199) | `files/etc/uci-defaults/99-srour` |
| واي فاي باسم SROUR وباسورد عشوائي في `/etc/srour-wifi.txt` | نفس الملف |
| **SROUR RADIUS + لوحة الهوت سبوت** (v26 / build 26): ترخيص أوفلاين، HTTPS على 8443، حدود لكل جهاز، تبويب الضيوف، قوالب سرعات، ١٢ تصميم دخول | `files/etc/srour-radius/payload.tar.gz` |
| بيانات اللوحة والترخيص بتفضل بعد تحديث الفيرموير | `files/etc/sysupgrade.conf` |
| سكربتات تحويل الجهاز لوضع أكسس/راوتر | `files/root/srour-ap-mode.sh`, `files/root/srour-router-mode.sh` |

## البناء

1. Actions ← **build-kt708** ← Run workflow.
2. البناء بياخد ~ساعة.
3. الـworkflow بيفحص الصورة بنفسه قبل ما يحفظها: `uhttpd`، LuCI، `etc/config/dhcp`، بايلود الراديوس **ببصمته** ووجود مفتاح الترخيص جواه (وبصمة المفتاح 48AB719F)، الهوية، الواي فاي، والترجمة العربية — ولو أي واحد ناقص الـrun بيفشل.

## التركيب

اقرا [`docs/INSTALL-AR.md`](docs/INSTALL-AR.md).

## تحذير

الصورة دي للـ **KT 708 (KM08-708H)** بس. فلاش جهاز تاني بيها ممكن يحرقه. خد نسخة احتياطية كاملة من الفلاش قبل أي تركيب.
