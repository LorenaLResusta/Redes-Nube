#!/bin/bash
# UD06 · Práctica 6.3: interfaz de túnel (XFRM) para la VPN basada en rutas.
# Uso:  sudo ./tunel-bgp.sh nube      (en vpn-nube)
#       sudo ./tunel-bgp.sh oficina   (en gw-oficina)
set -euo pipefail
LADO=${1:?indica nube u oficina}
IFACE=$(ip -o -4 route show to default | awk '{print $5}' | head -n1)
case "$LADO" in
  nube)    IP_TUNEL=169.254.10.1/30 ;;
  oficina) IP_TUNEL=169.254.10.2/30 ;;
  *) echo "Lado desconocido: $LADO" >&2; exit 1 ;;
esac
# if_id 42 debe coincidir con if_id_in / if_id_out del hijo en swanctl
ip link del xfrm-taquilla 2>/dev/null || true
ip link add xfrm-taquilla type xfrm dev "$IFACE" if_id 42
ip addr add "$IP_TUNEL" dev xfrm-taquilla
ip link set xfrm-taquilla up mtu 1400
sysctl -qw net.ipv4.ip_forward=1
sysctl -qw net.ipv4.conf.xfrm-taquilla.disable_policy=1
ip -br addr show xfrm-taquilla
