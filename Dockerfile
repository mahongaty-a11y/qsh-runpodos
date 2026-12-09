FROM ubuntu:26.04

ENV DEBIAN_FRONTEND=noninteractive
LABEL org.opencontainers.image.title="QSH-RunPodOS" \
      org.opencontainers.image.description="Custom Pure-C Quantum-Secured OS for RunPod with PQC, XRDP, & Pre-loaded DistilBERT"

RUN apt-get update && apt-get install -y \
    gcc libc6-dev libssl-dev openssl ca-certificates \
    xfce4 xfce4-goodies xfce4-terminal dbus-x11 xrdp \
    sudo curl wget openssh-server htop net-tools pciutils python3 python3-pip && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

# Brand OS Identity (/etc/os-release) as QSH-RunPodOS
RUN printf 'NAME="QSH-RunPodOS"\nVERSION="3.3 LTS (Quantum-Secured Cloud OS + AI)"\nID=qsh-runpodos\nID_LIKE=debian\nPRETTY_NAME="QSH-RunPodOS 3.3 LTS (Post-Quantum + XRDP + DistilBERT)"\nVERSION_ID="3.3"\n' > /etc/os-release

# Compile Pure-C PID-1 Boot Supervisor & Pure-C Mining/Wallet Core
COPY qsh_init.c /tmp/qsh_init.c
COPY qsh_mining_os.c /tmp/qsh_mining_os.c
RUN gcc -std=c17 -O3 /tmp/qsh_init.c -lcrypto -o /sbin/qsh_init && \
    gcc -std=c17 -O3 -pthread /tmp/qsh_mining_os.c -lcrypto -o /usr/local/bin/qsh_os && \
    rm -f /tmp/qsh_init.c /tmp/qsh_mining_os.c

# Pre-load DistilBERT SST-2 Model Files (Step 5 Option 2 from RunPod Docs)
RUN mkdir -p /app/models/distilbert-model && \
    cd /app/models/distilbert-model && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/config.json && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/model.safetensors && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/tokenizer_config.json && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/vocab.txt

# Configure XFCE4 Desktop & Auto-open QSH-OS Console on RDP Login
RUN echo "xfce4-session" > /root/.xsession && \
    mkdir -p /root/.config/autostart && \
    printf "[Desktop Entry]\nType=Application\nName=QSH-OS Console\nExec=xfce4-terminal --maximize -e /usr/local/bin/qsh_os\n" > /root/.config/autostart/qsh-os.desktop

COPY qsh_init.c /dev/null
RUN mkdir -p /run/sshd /root/.ssh /etc/ssh/qsh_ca && chmod 700 /root/.ssh && \
    printf "PermitRootLogin prohibit-password\nPasswordAuthentication no\nPubkeyAuthentication yes\nHostKey /etc/ssh/ssh_host_ecdsa_key\nTrustedUserCAKeys /etc/ssh/qsh_ca/user_ca.pub\nCASignatureAlgorithms ecdsa-sha2-nistp384,ecdsa-sha2-nistp521,ssh-ed25519\nPubkeyAcceptedAlgorithms +ecdsa-sha2-nistp384-cert-v01@openssh.com,ecdsa-sha2-nistp384\nKexAlgorithms mlkem768x25519-sha256,sntrup761x25519-sha512@openssh.com,ecdh-sha2-nistp384\nHostKeyAlgorithms ecdsa-sha2-nistp384,ecdsa-sha2-nistp384-cert-v01@openssh.com\n" > /etc/ssh/sshd_config.d/99-qsh-p384-pqc.conf

COPY qsh_motd.txt /etc/motd
RUN chmod -x /etc/update-motd.d/* 2>/dev/null || true && rm -f /etc/legal

EXPOSE 3389 22
ENTRYPOINT ["/sbin/qsh_init"]
