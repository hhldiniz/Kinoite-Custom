#!/usr/bin/env bash
# Executado dentro do Containerfile. Lê as listas em packages/ e
# monta o sistema.
set -xeuo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"

# Lê uma lista ignorando comentários e linhas vazias.
read_list() {
    sed -e 's/#.*//' -e 's/[[:space:]]*$//' "$1" | grep -v '^[[:space:]]*$' || true
}

mapfile -t INSTALL < <(read_list "$HERE/packages/install.txt")
mapfile -t UNWANTED < <(read_list "$HERE/packages/remove.txt")

# ---------------------------------------------------------------------
# 1. Remove o que veio na base e não queremos
# ---------------------------------------------------------------------
mapfile -t INSTALLED < <(rpm -qa --qf '%{NAME}\n' | sort -u)
TO_REMOVE=()
set +x  # o loop abaixo geraria milhares de linhas de log
for pattern in "${UNWANTED[@]}"; do
    for pkg in "${INSTALLED[@]}"; do
        # shellcheck disable=SC2053  # comparação com curinga intencional
        [[ "$pkg" == $pattern ]] && TO_REMOVE+=("$pkg")
    done
done
set -x

if ((${#TO_REMOVE[@]})); then
    dnf -y remove "${TO_REMOVE[@]}"
fi

# ---------------------------------------------------------------------
# 1b. Atualiza os pacotes que já vêm na base
#     A base-atomic só é republicada de tempos em tempos; sem isto, o que
#     veio nela (cups, samba, gtk...) fica na versão antiga. O kernel fica
#     de fora: trocá-lo exigiria refazer o initramfs dentro do contêiner,
#     então ele continua vindo da base.
# ---------------------------------------------------------------------
dnf -y upgrade --refresh --exclude='kernel*'

# ---------------------------------------------------------------------
# 2. Instala LXQt, distrobox e o resto, bloqueando os indesejados
# ---------------------------------------------------------------------
EXCLUDES="$(IFS=,; echo "${UNWANTED[*]}")"
dnf -y install --exclude="$EXCLUDES" "${INSTALL[@]}"

# ---------------------------------------------------------------------
# 3. Serviços
# ---------------------------------------------------------------------
systemctl set-default graphical.target
systemctl enable sddm.service
systemctl enable lxqt-atomic-flatpaks.service

# ---------------------------------------------------------------------
# 4. Garante que nenhuma remoção levou junto algo essencial
#    (o dnf remove também apaga quem depende do pacote removido)
# ---------------------------------------------------------------------
rpm -q \
    bootc rpm-ostree podman distrobox flatpak \
    NetworkManager pipewire wireplumber \
    ffmpeg-free gstreamer1-plugin-libav \
    sddm lxqt-session lxqt-panel pcmanfm-qt qterminal \
    cups firewalld

# ---------------------------------------------------------------------
# 5. Limpeza
# ---------------------------------------------------------------------
dnf clean all
rm -rf /var/lib/dnf
# /run é recriado a cada boot (tmpfiles.d); não pode ter conteúdo na imagem
rm -rf /run/dnf /run/sddm
