#!/bin/sh
# Copyright © 2026 SROUR — SROUR OS 0.4.0-lab. All rights reserved.
# أول إقلاع بعد التثبيت: يتأكد من الحزم والخدمات ويطبع عنوان اللوحة.
set -e
say() { printf '  %s\n' "$*"; }
[ "$(id -u)" = 0 ] || { echo "run as root" >&2; exit 1; }

say "SROUR OS: فحص أول إقلاع"
if ! command -v srourd >/dev/null 2>&1; then
  for d in /tmp/srour/*.deb /cdrom/pool/srour-os_*_amd64.deb /media/*/pool/srour-os_*_amd64.deb; do
    [ -f "$d" ] && { dpkg -i "$d"; break; }
  done
fi
command -v srourd >/dev/null 2>&1 || { echo "srourd غير مثبّت" >&2; exit 1; }

systemctl daemon-reload
systemctl enable --now srour-priv.socket
systemctl enable --now srourd.service
sleep 1
systemctl is-active --quiet srourd.service && say "اللوحة تعمل" || say "اللوحة لم تقلع — راجع journalctl -u srourd"
ip="$(hostname -I 2>/dev/null | awk '{print $1}')"
say "اللوحة: https://${ip:-<العنوان>}:8443/"
say "كلمة السر الأولى: /var/lib/srourd/initial-password.txt (اقرأها بـsudo)"
say "لاحظ أن الشهادة ذاتية، فالمتصفح سيعرض تحذيراً."
