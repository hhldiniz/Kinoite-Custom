# lxqt-atomic

Imagem Fedora **imutável** (a mesma tecnologia do Kinoite e do Silverblue:
rpm-ostree + bootc) com:

- **LXQt** como ambiente gráfico (sessão X11 com Openbox e sessão Wayland
  com Miriway), login pelo SDDM;
- **distrobox** já instalado (no lugar do toolbox);
- **sem aplicativos supérfluos**: nada de LibreOffice, leitor de PDF,
  cliente de torrent, calculadora, Firefox em RPM, OCR, leitor de tela,
  adicionais de VirtualBox/VMware/Hyper-V, métodos de entrada asiáticos etc.
  A lista completa e comentada está em [packages/remove.txt](packages/remove.txt);
- **Firefox como Flatpak** (Flathub), instalado no primeiro boot com internet.

> Por que não partir do Kinoite? O Kinoite é o Fedora Atômico **com KDE**.
> Arrancar o KDE dele deixaria muitos restos. Esta imagem parte da
> `base-atomic`, que é exatamente o Kinoite sem o ambiente gráfico, e põe o
> LXQt por cima.

## Estrutura

| Arquivo | Para que serve |
|---|---|
| [Containerfile](Containerfile) | Receita da imagem |
| [packages/install.txt](packages/install.txt) | Pacotes RPM a **instalar** (adicione os seus aqui) |
| [packages/remove.txt](packages/remove.txt) | Pacotes a **remover e bloquear** |
| [flatpaks.txt](flatpaks.txt) | Flatpaks instalados no primeiro boot |
| [build_files/build.sh](build_files/build.sh) | Script que aplica as listas durante o build |
| [files/](files/) | Arquivos copiados para `/` da imagem |
| [.github/workflows/build.yml](.github/workflows/build.yml) | Build diário e publicação no ghcr.io |
| [build-iso.sh](build-iso.sh) | Gera o ISO instalador para pendrive |
| [disk_config/](disk_config/) | Configuração do instalador (ISO) e da VM de teste |
| [iso-builder/](iso-builder/) | Gerador de ISO baseado no Fedora 45 |

## Onde colocar cada software

- **Apps gráficos** (navegador, VLC, editor de imagem...) → `flatpaks.txt`.
- **Ferramentas de desenvolvimento** (gcc, node, python libs...) → dentro de
  um distrobox: `distrobox create -i fedora:45 -n dev && distrobox enter dev`.
- **Coisas de sistema** (drivers, serviços, VPN, utilitários de shell) →
  `packages/install.txt`.

## Build local

```bash
podman build -t localhost/lxqt-atomic:latest .
```

## Publicar (GitHub)

1. Crie um repositório no GitHub e envie estes arquivos para a branch `main`.
2. O workflow constrói e publica `ghcr.io/<seu-usuario>/lxqt-atomic:latest`.
3. Em *Packages* no GitHub, deixe o pacote **público** (ou faça login no
   registry na máquina de destino).

A imagem é reconstruída todo dia, então as atualizações do Fedora chegam
pelo próprio `bootc upgrade` / atualização automática.

## Instalar

### A partir de um Fedora Atômico já instalado (Kinoite, Silverblue...)

```bash
sudo bootc switch ghcr.io/<seu-usuario>/lxqt-atomic:latest
systemctl reboot
```

Para voltar atrás: `sudo bootc rollback` (ou escolha a entrada anterior no
GRUB). Seus arquivos em `/home` não são tocados.

### Instalação nova via ISO (pendrive)

```bash
./build-iso.sh
```

O script exporta a imagem local, pede a senha do `sudo` uma vez e gera
`output/bootiso/install.iso` (~3,6 GB, de 10 a 20 minutos). Use
`./build-iso.sh --rebuild` para reconstruir a imagem antes.

- O instalador é **interativo** ([disk_config/iso.toml](disk_config/iso.toml)):
  o Anaconda pergunta em qual disco instalar e pede para criar o usuário e a
  senha. Idioma, teclado ABNT2 e fuso de São Paulo já vêm preenchidos.
- O gerador é o bootc-image-builder rodando sobre o Fedora 45
  ([iso-builder/Containerfile](iso-builder/Containerfile)). O contêiner
  oficial `quay.io/centos-bootc/bootc-image-builder` é CentOS Stream 10, e
  o `rpm` dele não lê os pacotes do Fedora 45: o build falha com
  `error reading from file`.

Para gravar no pendrive, use o **Fedora Media Writer** (opção "Select .iso
file") ou o `dd`, conferindo antes com `lsblk` qual é o dispositivo do
pendrive (tudo nele será apagado):

```bash
sudo dd if=output/bootiso/install.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

Depois de instalar, aponte as atualizações para a imagem publicada (o ISO
gerado a partir da imagem local registra `localhost/lxqt-atomic:latest`, que
não existe fora desta máquina):

```bash
sudo bootc switch ghcr.io/<seu-usuario>/lxqt-atomic:latest
```

### Testar numa máquina virtual

Em [build-iso.sh](build-iso.sh), troque `--type anaconda-iso` por
`--type qcow2` e `iso.toml` por `vm.toml`. Isso cria o usuário `teste`
(senha `teste`) e gera `output/qcow2/disk.qcow2`, que pode ser aberto no
virt-manager ou no GNOME Boxes.

## Atualizar e manter

- No sistema instalado: `sudo bootc upgrade` (ou deixe o serviço automático).
- Para mudar de versão do Fedora: altere `FEDORA_VERSION` no workflow e no
  `Containerfile`.
- Instalar um RPM avulso sem refazer a imagem: `rpm-ostree install <pacote>`
  continua funcionando, mas o ideal é colocá-lo em `install.txt`.
