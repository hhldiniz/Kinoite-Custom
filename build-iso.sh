#!/usr/bin/env bash
# Gera o ISO instalador a partir da imagem localhost/lxqt-atomic:latest.
# Usa o bootc-image-builder rodando sobre o Fedora 45 (ver
# iso-builder/Containerfile). Precisa de root (monta dispositivos loop):
# o sudo pede sua senha UMA vez, depois que a imagem estiver exportada.
#
# Uso: ./build-iso.sh            (usa a imagem local já construída)
#      ./build-iso.sh --rebuild  (reconstrói a imagem antes)
set -euo pipefail

cd "$(dirname "$0")"
IMAGE=localhost/lxqt-atomic:latest
BUILDER=localhost/iso-builder:45
CACHE="$PWD/.iso-cache"

# Dentro de um distrobox, o podman/sudo de verdade estão no hospedeiro.
if [[ -e /run/.containerenv ]] && command -v distrobox-host-exec >/dev/null; then
    HOST=(distrobox-host-exec)
else
    HOST=()
fi
host() { "${HOST[@]}" "$@"; }

if [[ "${1:-}" == "--rebuild" ]]; then
    host podman build -t "$IMAGE" .
fi

# 1. Exporta a imagem do seu usuário (sem sudo). Fica em cache: se der
#    errado depois, a próxima execução não precisa exportar de novo.
id="$(host podman image inspect --format '{{.Id}}' "$IMAGE")"
archive="$CACHE/$id.tar"
if [[ ! -f "$archive" ]]; then
    echo ">> Exportando a imagem (alguns minutos)..."
    rm -rf "$CACHE"; mkdir -p "$CACHE"
    host podman save --format oci-archive -o "$archive.part" "$IMAGE"
    mv "$archive.part" "$archive"
fi

# 2. Tudo o que precisa de root roda numa chamada só do sudo.
mkdir -p output
echo
echo ">> Agora o sudo vai pedir sua senha. Depois disso leva de 10 a 20 minutos."
host sudo bash -euo pipefail -c '
    podman image exists "$6" || podman load -i "$1"
    podman build -t "$3" "$2/iso-builder"
    mkdir -p "$2/.iso-cache/store"
    podman run --rm -it --privileged \
        --security-opt label=type:unconfined_t \
        -v "$2/output:/output" \
        -v "$2/.iso-cache/store:/store" \
        -v "$2/disk_config/iso.toml:/config.toml:ro" \
        -v /var/lib/containers/storage:/var/lib/containers/storage \
        "$3" --type anaconda-iso --rootfs btrfs "$4"
    chown -R "$5" "$2/output"
    rm -rf "$2/.iso-cache"   # imagem exportada + cache de downloads (do root)
' _ "$archive" "$PWD" "$BUILDER" "$IMAGE" "$(id -u):$(id -g)" "$id"
echo
echo ">> Pronto:"
find output -name '*.iso' -exec ls -lh {} +
