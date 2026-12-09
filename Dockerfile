FROM ubuntu:26.04

ENV DEBIAN_FRONTEND=noninteractive
LABEL org.opencontainers.image.title="QSH-RunPodOS" \
      org.opencontainers.image.description="Custom Pure-C Quantum-Secured OS for RunPod with P-384 Cert SSH, PQC, XRDP, & DistilBERT"
RUN apt-get update && apt-get install -y \
    gcc libc6-dev libssl-dev openssl ca-certificates openssh-server \
    xfce4 xfce4-goodies xfce4-terminal dbus-x11 xrdp \
    sudo curl wget htop net-tools pciutils python3 python3-pip && \
    apt-get clean && rm -rf /var/lib/apt/lists/*
# Brand OS Identity (/etc/os-release) & Custom ASCII MOTD
RUN printf 'NAME="QSH-RunPodOS"\nVERSION="3.4 LTS (Quantum-Secured Cloud OS)"\nID=qsh-runpodos\nID_LIKE=debian\nPRETTY_NAME="QSH-RunPodOS 3.4 LTS (P-384 Cert + PQC + XRDP)"\nVERSION_ID="3.4"\n' > /etc/os-release && \
    chmod -x /etc/update-motd.d/* 2>/dev/null || true && rm -f /etc/legal
COPY qsh_motd.txt /etc/motd
# Compile Pure-C PID-1 Boot Supervisor & 16-Thread Cgroup-Safe Miner/Wallet Core
COPY qsh_init.c /tmp/qsh_init.c
COPY qsh_mining_os.c /tmp/qsh_mining_os.c
RUN gcc -std=c17 -O3 /tmp/qsh_init.c -lcrypto -o /sbin/qsh_init && \
    gcc -std=c17 -O3 -pthread /tmp/qsh_mining_os.c -lcrypto -o /usr/local/bin/qsh_os && \
    rm -f /tmp/qsh_init.c /tmp/qsh_mining_os.c
# Configure Hardened P-384 Certificate + Post-Quantum OpenSSH
RUN mkdir -p /run/sshd /root/.ssh /etc/ssh/qsh_ca && chmod 700 /root/.ssh
COPY sshd_qsh.conf /etc/ssh/sshd_config.d/99-qsh-p384-pqc.conf
COPY default_user_ca.pub /etc/ssh/qsh_ca/user_ca.pub
# Pre-load DistilBERT SST-2 Model Files
RUN mkdir -p /app/models/distilbert-model && \
    cd /app/models/distilbert-model && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/config.json && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/model.safetensors && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/tokenizer_config.json && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/vocab.txt
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/config.json && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/model.safetensors && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/tokenizer_config.json && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/vocab.txt
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/config.json && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/model.safetensors && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/tokenizer_config.json && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/vocab.txt
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/config.json && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/model.safetensors && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/tokenizer_config.json && \
    wget -q https://huggingface.co/distilbert-base-uncased-finetuned-sst-2-english/resolve/main/vocab.txt
# Configure XFCE4 Desktop & Auto-open QSH-OS Console on RDP Login
RUN echo "xfce4-session" > /root/.xsession && \
    mkdir -p /root/.config/autostart && \
    printf "[Desktop Entry]\nType=Application\nName=QSH-OS Console\nExec=xfce4-terminal --maximize -e /usr/local/bin/qsh_os\n" > /root/.config/autostart/qsh-os.desktop
EXPOSE 22 3389
ENTRYPOINT ["/sbin/qsh_init"]
