FROM ubuntu:26.04

ENV DEBIAN_FRONTEND=noninteractive
LABEL org.opencontainers.image.title="QSH-RunPodOS" \
      org.opencontainers.image.description="Custom Pure-C Quantum-Secured OS for RunPod with PQC, Verbose Boot & XRDP"

RUN apt-get update && apt-get install -y \
    gcc libc6-dev libssl-dev openssl ca-certificates \
    xfce4 xfce4-goodies xfce4-terminal dbus-x11 xrdp \
    sudo curl htop net-tools pciutils && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# Brand OS Identity (/etc/os-release) as QSH-RunPodOS
RUN printf 'NAME="QSH-RunPodOS"\nVERSION="3.2 LTS (Quantum-Secured Cloud OS)"\nID=qsh-runpodos\nID_LIKE=debian\nPRETTY_NAME="QSH-RunPodOS 3.2 LTS (Post-Quantum + XRDP)"\nVERSION_ID="3.2"\n' > /etc/os-release

# Compile Pure-C PID-1 Boot Supervisor & Pure-C Mining/Wallet Core
COPY qsh_init.c /tmp/qsh_init.c
COPY qsh_mining_os.c /tmp/qsh_mining_os.c
RUN gcc -std=c17 -O3 /tmp/qsh_init.c -lcrypto -o /sbin/qsh_init && \
    gcc -std=c17 -O3 -pthread /tmp/qsh_mining_os.c -lcrypto -o /usr/local/bin/qsh_os && \
    rm -f /tmp/qsh_init.c /tmp/qsh_mining_os.c

# Configure XFCE4 Desktop & Auto-open QSH-OS Console on RDP Login
RUN echo "xfce4-session" > /root/.xsession && \
    mkdir -p /root/.config/autostart && \
    printf "[Desktop Entry]\nType=Application\nName=QSH-OS Console\nExec=xfce4-terminal --maximize -e /usr/local/bin/qsh_os\n" > /root/.config/autostart/qsh-os.desktop

EXPOSE 3389 22
ENTRYPOINT ["/sbin/qsh_init"]
