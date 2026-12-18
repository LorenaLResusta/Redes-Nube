#!/bin/bash
# UD03 · Práctica 3.3: instancia NAT con nftables (user data de una Debian 13).
# Requisitos en AWS: subred pública, IP pública o elástica, comprobación de
# origen/destino DESACTIVADA y la ruta 0.0.0.0/0 de la capa de aplicación
# apuntando a la interfaz de esta instancia.
set -euo pipefail

RED_VPC="10.20.0.0/16"
IFACE=$(ip -o -4 route show to default | awk '{print $5}' | head -n1)

# 1. Reenvío de paquetes entre interfaces
cat > /etc/sysctl.d/90-nat.conf <<CONF
net.ipv4.ip_forward = 1
CONF
sysctl --system >/dev/null

# 2. Cortafuegos y traducción de direcciones
apt-get update -q
DEBIAN_FRONTEND=noninteractive apt-get install -y -q nftables

cat > /etc/nftables.conf <<CONF
#!/usr/sbin/nft -f
flush ruleset

table inet filtro {
  chain entrada {
    type filter hook input priority 0; policy drop;
    ct state established,related accept
    iif lo accept
    ip saddr ${RED_VPC} icmp type echo-request accept
  }
  chain reenvio {
    type filter hook forward priority 0; policy drop;
    ct state established,related accept
    # Solo salen de la VPC las conexiones web y DNS-sobre-TLS; nada entra
    ip saddr ${RED_VPC} oif "${IFACE}" tcp dport { 80, 443, 853 } accept
    ip saddr ${RED_VPC} oif "${IFACE}" udp dport 123 accept
    log prefix "nat-descartado " limit rate 5/minute drop
  }
}

table ip nat {
  chain salida {
    type nat hook postrouting priority 100;
    ip saddr ${RED_VPC} oif "${IFACE}" masquerade
  }
}
CONF

systemctl enable --now nftables
nft list ruleset
