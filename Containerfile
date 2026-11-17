ARG OS_VERSION=45

FROM quay.io/fedora-ostree-desktops/sway-atomic:$OS_VERSION

ARG OS_VERSION
ENV OS_VERSION=$OS_VERSION

ARG GITHUB_SHA
ENV GITHUB_SHA=$GITHUB_SHA

ARG GITHUB_PR_HEAD_SHA
ENV GITHUB_PR_HEAD_SHA=$GITHUB_PR_HEAD_SHA

ARG GITHUB_REF_NAME
ENV GITHUB_REF_NAME=$GITHUB_REF_NAME


COPY files/usr /usr

# Setup automatic updates
RUN systemctl enable system-update.timer

# Swap SDDM for GDM
RUN \
  dnf remove -y sddm sddm-wayland-sway && \
  dnf install -y gdm && \
  systemctl enable gdm

# Misc. packages
RUN dnf install -y \
  fish \
  distrobox \
  kubernetes-client \
  grim \
  slurp \
  swappy \
  wf-recorder

# DankMaterial Shell
RUN yes | dnf copr enable avengemedia/dms && \
  dnf install -y dms && \
  systemctl --global enable dms.service && \
  dnf remove -y \
  dunst \
  network-manager-applet \
  rofi \
  rofi-themes
RUN systemctl --global is-enabled dms.service

# Docker
RUN curl -o "/etc/yum.repos.d/docker.com.linux.fedora.docker-ce.repo" "https://download.docker.com/linux/fedora/docker-ce.repo" && \
  dnf install -y docker-ce docker-ce-cli && \
  systemctl enable docker

# DisplayLink driver
COPY --from=ghcr.io/ublue-os/akmods-extra:main-${OS_VERSION} /rpms/ /tmp/rpms
RUN rpm-ostree install /tmp/rpms/kmods/kmod-evdi*.rpm

# Fingerprint reader setup
RUN authselect enable-feature with-fingerprint && \
  authselect apply-changes

# Fonts
COPY --chmod=744 scripts/google-fonts.sh scripts/nerd-fonts.sh /tmp/
RUN /tmp/google-fonts.sh "Roboto" "Open Sans"
RUN /tmp/nerd-fonts.sh "FiraCode" "Hack" "SourceCodePro" "Terminus" "JetBrainsMono" "NerdFontsSymbolsOnly"

# Enable kanshi service
RUN systemctl --global enable kanshi

# Enable ssh agent (socket activated, prompts via gcr)
RUN systemctl --global enable gcr-ssh-agent.socket

# Setup signing
COPY signing/policy.json /usr/etc/containers/
COPY signing/cosign.pub /usr/etc/pki/containers/sediment.pub
COPY signing/registry-config.yaml /usr/etc/containers/registries.d/sediment.yaml

# Set boot entry name
COPY --chmod=700 scripts/set-os-release-pretty-name.sh /tmp/
RUN /tmp/set-os-release-pretty-name.sh

# Finally, validate
RUN ostree container commit
