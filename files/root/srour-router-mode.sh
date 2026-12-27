#!/bin/sh
# SROUR: back to standalone router mode (DHCP server on, WAN separate).
set -e
uci -q set dhcp.lan.ignore='0'
uci -q set dhcp.lan.start='150'
uci -q set dhcp.lan.limit='50'
uci -q commit dhcp

IDX=0
while uci -q get "network.@device[$IDX]" >/dev/null 2>&1; do
	if [ "$(uci -q get "network.@device[$IDX].name")" = "br-lan" ]; then
		uci -q del_list "network.@device[$IDX].ports=wan"
	fi
	IDX=$((IDX + 1))
done

uci -q set network.wan=interface
uci -q set network.wan.device='wan'
uci -q set network.wan.proto='dhcp'
uci -q commit network

/etc/init.d/network reload
/etc/init.d/dnsmasq restart
echo "Router mode: DHCP on, WAN separate, address $(uci get network.lan.ipaddr)"
