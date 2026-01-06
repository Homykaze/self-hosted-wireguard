# WireGuard VPN Docker Setup Guide
Guide for setting up a WireGuard VPN server in Docker on a Linux Arch host. Utility scripts under `scripts/` are AI-generated.

## Table of Contents
1. [Prerequisites](#1-prerequisites)
2. [Building and Running the WireGuard Container](#2-building-and-running-the-wireguard-container)
3. [Connecting to the VPN](#3-connecting-to-the-vpn)
4. [Auto-Starting on Boot](#4-auto-starting-on-boot)
5. [Managing Peers](#5-managing-peers)
6. [Troubleshooting](#6-troubleshooting)


## 1. Prerequisites
- Linux host with Docker and Docker Compose installed
- Port 51820/UDP open in the router/firewall (forward to the server)
- Know your server's public IP address or domain name
- For optimal VPN performance, WireGuard kernel module should be installed on the host:
```bash
sudo pacman -S linux-headers wireguard-dkms
sudo modprobe wireguard

# Verify module is loaded.
lsmod | grep wireguard
```


## 2. Building and Running the WireGuard Container
### Step 1: Configure the service

Edit `compose.yaml` to customize settings:

Key settings to modify:
- `SERVERURL`: Set to your public IP or domain (or leave as `auto` to auto-detect)
- `SERVERPORT`: Default is 51820
- `PEERS`: Number of client configurations to generate (default: 16)
- `INTERNAL_SUBNET`: VPN subnet (default: 10.13.13.0)
- `ALLOWEDIPS`: 
  - `0.0.0.0/0` - Route all traffic through VPN (full tunnel)
  - `10.13.13.0/24` - Only route VPN subnet traffic (split tunnel)

### Step 2: Build and start the container
```bash
docker-compose up -d --build
```

This will:
- Build the Docker image from the Dockerfile
- Create and start the WireGuard container
- Generate server and peer configurations
- Start the VPN server

### Step 3: View the logs and peer configurations
```bash
docker-compose logs -f
```

The logs will show:
- Each peer's configuration file
- QR codes for easy mobile setup

Press `Ctrl+C` to exit the logs (container continues running).

### Step 4: Check WireGuard status
```bash
docker exec wireguard-vpn wg
```

You should see the WireGuard interface with all configured peers.


## 3. Connecting to the VPN
### For Mobile Devices (iOS/Android)
1. Install the WireGuard app from the device's app store
2. View a peer's QR code on the server:
   ```bash
   docker exec wireguard-vpn show-peer 1
   ```
3. In the WireGuard app, tap "+" → "Create from QR code"
4. Scan the QR code displayed in the terminal
5. Give the tunnel a name and tap "Save"
6. Toggle the VPN on to connect

### For Windows
#### Step 1: Install WireGuard
Download and install from: https://www.wireguard.com/install/

#### Step 2: Get the configuration file

From the Linux server, display a peer configuration:

```bash
docker exec wireguard-vpn show-peer 1
```

Copy the text from `[Interface]` to the end (not the QR code).

#### Step 3: Import the configuration
1. Open WireGuard on Windows
2. Click "Add Tunnel" → "Add empty tunnel"
3. Paste the configuration
4. Name the tunnel (e.g., "Home VPN")
5. Click "Save"

#### Step 4: Connect
Click "Activate" in the WireGuard Windows app.

### For Linux Desktop
#### Step 1: Install WireGuard
```bash
# Ubuntu/Debian.
sudo apt install wireguard

# Arch.
sudo pacman -S wireguard-tools
```

#### Step 2: Get the configuration file

Copy a peer configuration from the server to your client machine:

```bash
docker exec wireguard-vpn cat /config/peer_configs/peer1/peer1.conf

# Copy this to /etc/wireguard/wg0.conf on your client machine.
sudo nano /etc/wireguard/wg0.conf
# Paste the configuration and save.
```

#### Step 3: Connect
```bash
# Start the VPN.
sudo wg-quick up wg0

# Stop the VPN.
sudo wg-quick down wg0
```

### For macOS
1. Install WireGuard from the App Store
2. Get a peer configuration from the server (same as Windows)
3. Import it using the "Import tunnel(s) from file" option
4. Activate the tunnel


## 4. Auto-Starting on Boot
### Using Docker Compose

The `compose.yaml` already includes `restart: unless-stopped`, which means:
- Container starts automatically on boot
- Container restarts if it crashes
- Container won't restart if you manually stop it

Ensure Docker service starts on boot:

```bash
sudo systemctl enable docker
```


## 5. Managing Peers
### View existing peer configuration and QR code
```bash
docker exec wireguard-vpn show-peer 1
# Or by name.
docker exec wireguard-vpn show-peer peer1
```

### Add a new peer
```bash
docker exec wireguard-vpn add-peer laptop
docker exec wireguard-vpn add-peer phone2
```

### List all peers
```bash
docker exec wireguard-vpn ls -1 /config/peer_configs/
```

### View active connections
```bash
docker exec wireguard-vpn wg
```

This shows:
- Connected peers
- Last handshake time
- Data transferred

### Access peer configuration files

Peer configurations are stored in the `config` directory on the host:

```bash
ls -la ~/wireguard-vpn/config/peer_configs/
cat ~/wireguard-vpn/config/peer_configs/peer1/peer1.conf
```

You can copy these files directly to your devices.


## 6. Troubleshooting
### Check container logs
```bash
docker-compose logs -f wireguard
```

### Check if the container is running
```bash
docker ps
```

### Check WireGuard interface inside container
```bash
docker exec wireguard-vpn wg show
docker exec wireguard-vpn ip addr show wg0
```

### Cannot connect to VPN
1. **Check firewall on the server:**
   ```bash
   sudo iptables -L -n -v | grep 51820
   ```

2. **Ensure port forwarding is configured on the router the Linux host is connected to:**
   - Forward UDP port 51820 to the server's local IP

3. **Verify server's public IP:**
   ```bash
   curl ifconfig.me
   ```
   Make sure this matches the `Endpoint` in the client config.

4. **Check if WireGuard is running:**
   ```bash
   docker exec wireguard-vpn wg
   ```

### Container won't start
1. **Check if kernel modules are loaded:**
   ```bash
   lsmod | grep wireguard
   ```

2. **Load modules manually if needed:**
   ```bash
   sudo modprobe wireguard
   ```

3. **Check Docker logs:**
   ```bash
   docker logs wireguard-vpn
   ```

### Peer can't access internet through VPN
1. **Verify IP forwarding is enabled in the container:**
   ```bash
   docker exec wireguard-vpn sysctl net.ipv4.ip_forward
   # Should return: net.ipv4.ip_forward = 1
   ```

2. **Check iptables rules:**
   ```bash
   docker exec wireguard-vpn iptables -t nat -L -n -v
   ```

3. **Ensure client config has correct AllowedIPs:**
   - For full tunnel: `AllowedIPs = 0.0.0.0/0`
   - For split tunnel: `AllowedIPs = 10.13.13.0/24`

### Reset everything

To completely reset and start fresh:

```bash
docker-compose down
sudo rm -rf config/
docker-compose up -d --build
```


## Security Notes
1. **Keep private keys secure**: Never share the files in `config/server/` or peer private keys
2. **Use strong firewall rules**: Only expose port 51820/UDP
3. **Regular updates**: Keep the server and Docker images updated
4. **Limit peers**: Only create peer configurations for devices you trust
5. **Monitor connections**: Regularly check `docker exec wireguard-vpn wg` to see who's connected


## Additional Commands Reference
### Stop the VPN server
```bash
docker-compose down
```

### Restart the VPN server
```bash
docker-compose restart
```

### Rebuild after making changes
```bash
docker-compose down
docker-compose up -d --build
```

### View container resource usage
```bash
docker stats wireguard-vpn
```

### Access container shell
```bash
docker exec -it wireguard-vpn bash
```

### Backup configurations
```bash
tar -czf wireguard-backup-$(date +%Y%m%d).tar.gz config/
```

### Restore configurations
```bash
tar -xzf wireguard-backup-YYYYMMDD.tar.gz
docker-compose restart
```


## Network Diagram
```
Internet
    ↓
Router (port forward 51820/UDP)
    ↓
Linux Server
    ↓
Docker Container (WireGuard)
    ↓
VPN Subnet (10.13.13.0/24)
    ├── Server: 10.13.13.1
    ├── Peer 1: 10.13.13.2
    ├── Peer 2: 10.13.13.3
    └── ...
```


## Summary of Command Locations
| Task | Where to Run | Example Command |
|------|--------------|-----------------|
| Build and start VPN | Linux server (SSH) | `docker-compose up -d --build` |
| View peer config | Linux server (SSH) | `docker exec wireguard-vpn show-peer 1` |
| Add new peer | Linux server (SSH) | `docker exec wireguard-vpn add-peer phone` |
| Check VPN status | Linux server (SSH) | `docker exec wireguard-vpn wg` |
| View logs | Linux server (SSH) | `docker-compose logs -f` |


## Quick Start Summary
1. **On Linux server:**
   ```bash
   cd ~/wireguard-vpn
   docker-compose up -d --build
   docker exec wireguard-vpn show-peer 1
   ```

2. **On Windows client:**
   - Install WireGuard
   - Copy peer configuration from server
   - Import and activate

3. **Enjoy your VPN!**


For more information:
- WireGuard Official: https://www.wireguard.com/
- Docker Documentation: https://docs.docker.com/
