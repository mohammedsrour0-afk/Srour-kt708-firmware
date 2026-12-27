#!/bin/sh
# SROUR: switch the box to access-point mode, to sit behind the WE router.
#   - DHCP server off
#   - the WAN port becomes a LAN port (any port works as the uplink)
# Run: sh /root/srour-ap-mode.sh      Undo: sh /root/srour-router-mode.sh
set -e
uci -q set dhcp.lan.ignore='1'
uci -q commit dhcp

uci -q delete network.wan
uci -q delete network.wan6

IDX=0
while uci -q get "network.@device[$IDX]" >/dev/null 2>&1; do
	if [ "$(uci -q get "network.@device[$IDX].name")" = "br-lan" ]; then
		uci -q add_list "network.@device[$IDX].ports=wan"
	fi
	IDX=$((IDX + 1))
done
uci -q commit network

/etc/init.d/network reload
/etc/init.d/dnsmasq restart
echo "AP mode: DHCP off, WAN port bridged into LAN, address $(uci get network.lan.ipaddr)"
