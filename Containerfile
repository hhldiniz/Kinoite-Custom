# Fedora Atomic com LXQt + distrobox, sem aplicativos supérfluos.
#
# Base: "base-atomic" é a mesma fundação do Kinoite/Silverblue
# (rpm-ostree + bootc, imutável, atualizações atômicas), porém SEM
# ambiente gráfico. Assim não é preciso arrancar o KDE do Kinoite: o LXQt
# entra limpo por cima.

ARG FEDORA_VERSION=45
FROM quay.io/fedora-ostree-desktops/base-atomic:${FEDORA_VERSION}

# Listas de pacotes e o script de build (só existem durante o build).
COPY packages/    /tmp/build/packages/
COPY build_files/ /tmp/build/

# Arquivos que vão para a imagem final (units do systemd, scripts...).
COPY files/ /
COPY flatpaks.txt /usr/share/lxqt-atomic/flatpaks.txt

RUN --mount=type=cache,dst=/var/cache \
    --mount=type=cache,dst=/var/log \
    bash /tmp/build/build.sh && \
    rm -rf /tmp/build

# Confere se a imagem segue as regras de uma imagem bootc válida.
RUN bootc container lint

LABEL org.opencontainers.image.title="lxqt-atomic" \
      org.opencontainers.image.description="Fedora Atomic com LXQt, distrobox e sem aplicativos supérfluos" \
      containers.bootc="1" \
      ostree.bootable="1"
