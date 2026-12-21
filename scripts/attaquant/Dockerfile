FROM kalilinux/kali-rolling
RUN apt-get update \
 && apt-get install -y --no-install-recommends nikto hydra nuclei curl ca-certificates \
 && rm -rf /var/lib/apt/lists/*
