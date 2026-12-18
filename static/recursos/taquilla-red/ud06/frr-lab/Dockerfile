# Imagen de router para el laboratorio de la UD06: Debian 13 + FRRouting
FROM debian:13-slim
RUN apt-get update \
 && apt-get install -y --no-install-recommends frr iproute2 iputils-ping traceroute tcpdump procps busybox \
 && rm -rf /var/lib/apt/lists/* \
 && sed -i 's/^bgpd=no/bgpd=yes/; s/^ospfd=no/ospfd=yes/; s/^bfdd=no/bfdd=yes/' /etc/frr/daemons
CMD ["/bin/bash", "-c", "/usr/lib/frr/frrinit.sh start && exec sleep infinity"]
