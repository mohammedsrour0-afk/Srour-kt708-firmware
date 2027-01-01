# SROUR OS — بناء صورة ISO قابلة للإقلاع

هذا الفرع يحتوي **مدخلات البناء فقط**: حزمة `.deb` جاهزة، إعداد live-build، preseed، سكربت أول إقلاع، وسير عمل GitHub Actions. لا يحتوي أي كود مصدري للتطبيق، ولا أي سر أو مفتاح.

## المحتوى

```
deb/srour-os_0.4.0-lab_amd64.deb   البرنامج + وحدات systemd + سكربتات التثبيت (بلا توثيق داخلي)
live/config/auto/config            إعداد live-build: Debian bookworm، ISO هجين (BIOS + UEFI)
live/config/package-lists/         حزم الصورة (openssl، smartmontools، mdadm، exfatprogs، ntfs-3g)
live/config/hooks/live/            سكربت داخل الصورة: المجلدات، الشهادة، تفعيل الخدمات
preseed/srour-preseed.cfg          تثبيت غير تفاعلي على قرص النظام فقط
first-boot/srour-first-boot.sh     ما بعد التثبيت: يتأكد من الخدمات ويطبع عنوان اللوحة
.github/workflows/srour-os-iso.yml سير العمل الذي يبني ويختبر ويرفع الصورة
```

## ما يفعله سير العمل

1. يثبّت `live-build` و`qemu-system-x86`.
2. يفكّ حزمة `.deb` داخل شجرة الصورة ويضع نسخة منها في `/pool` لاستخدامها في التثبيت.
3. يبني `live-image-amd64.hybrid.iso` (إقلاع BIOS وUEFI).
4. يقلع الصورة في QEMU بذاكرة 2 جيجا، ويحوّل المنفذ 8443 إلى المضيف، وينتظر حتى ترد اللوحة على `https://127.0.0.1:18443/`. لو ما ردّتش خلال 10 دقائق يفشل السير عمل.
5. يرفع الـISO والحزمة وسجل الإقلاع وسجل البناء كـartifact باسم `srour-os-iso`.

## التشغيل

- عند أي دفع على فرع `srour-os-iso`، أو يدوياً من تبويب Actions (workflow_dispatch).
- الناتج من صفحة تشغيل السير عمل: Artifacts ← `srour-os-iso`.
- المستودع عام، فدقائق Actions مجانية.

## ما تحتويه الصورة عند الإقلاع

- نظام حي على الكونسول، فيه `srourd` مثبّت ووحدات `srourd.service` و`srour-priv.socket` مفعّلة.
- شهادة TLS ذاتية تُولَّد داخل الصورة، واللوحة على المنفذ 8443.
- كلمة السر الأولى تُنشأ عند أول تشغيل في `/var/lib/srourd/initial-password.txt`.
- مجلدات `/srv/srour/{shares,backups,restores,apps,usb,storage,work}`.

## حدود معروفة

- الصورة **حيّة**: تُقلع وتعمل من الذاكرة/القرص المضغوط، ولا تثبّت على القرص بنفسها. مسار التثبيت هو `preseed` (Debian installer) + الحزمة من `/pool`.
- لم يُشغَّل سير العمل بعد. الملفات متحقَّق منها محلياً: صحة YAML، صحة كل سكربت شل، وبناء الحزمة وفحص محتواها.
- اختبار الإقلاع داخل QEMU بدون KVM يكون بطيئاً؛ المهلة 90 دقيقة للسير عمل كله.
- الشهادة ذاتية، فالمتصفح سيعرض تحذيراً حتى تُستبدل بشهادة موثوقة.

---

© 2026 SROUR — SROUR OS 0.4.0-lab. جميع الحقوق محفوظة.
