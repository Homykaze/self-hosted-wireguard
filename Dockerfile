FROM archlinux:latest

# Set environment variables.
ENV LANG=C.UTF-8
ENV LC_ALL=C.UTF-8

# Update system and install required packages.
RUN pacman -Syu --noconfirm && \
    pacman -S --noconfirm \
    wireguard-tools \
    iptables \
    iproute2 \
    net-tools \
    openresolv \
    bash \
    qrencode \
    nano \
    procps-ng && \
    pacman -Scc --noconfirm

# Create necessary directories.
RUN mkdir -p /config/server /config/peer_configs /config/templates

# Copy scripts
COPY scripts/entrypoint.sh /entrypoint.sh
COPY scripts/add-peer.sh /usr/local/bin/add-peer
COPY scripts/show-peer.sh /usr/local/bin/show-peer

# Make scripts executable.
RUN chmod +x /entrypoint.sh /usr/local/bin/add-peer /usr/local/bin/show-peer

# Expose WireGuard port.
EXPOSE 51820/udp

# Enable IP forwarding.
RUN echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf && \
    echo "net.ipv6.conf.all.forwarding=1" >> /etc/sysctl.conf

# Set working directory.
WORKDIR /config

# Entrypoint.
ENTRYPOINT ["/entrypoint.sh"]
