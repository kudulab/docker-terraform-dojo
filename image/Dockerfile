# Base image pinned by tag and by digest of the multi-arch index.
# To update: docker buildx imagetools inspect alpine:<version>
FROM alpine:3.24.4@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf AS base

ENV TERRAFORM_VERSION=1.17.2

ENV TF_PROVIDER_CONSUL_VERSION="2.24.0" \
  TF_PROVIDER_OPENSTACK_VERSION="3.4.0" \
  TF_PROVIDER_AWS_VERSION="6.73.0" \
  TF_PROVIDER_GOOGLE_VERSION="8.12.0" \
  TF_PROVIDER_NULL_VERSION="3.3.2" \
  TF_PROVIDER_EXTERNAL_VERSION="2.4.2" \
  TF_PROVIDER_LOCAL_VERSION="2.9.1" \
  TF_PROVIDER_TEMPLATE_VERSION="2.2.0" \
  TF_PROVIDER_TIME_VERSION="0.14.2" \
  TF_PROVIDER_VAULT_VERSION="5.13.0"

############
# Build stage: download Terraform and providers, verify GPG signatures of
# their SHA256SUMS files with pinned public keys (image/gpg/) and verify the
# sha256 of every zip. Nothing from this stage except the verified binaries
# ends up in the final image.
FROM base AS downloader
RUN apk add --no-cache curl gnupg unzip
COPY gpg/hashicorp.asc gpg/terraform-provider-openstack.asc /tmp/keys/
COPY fetch-verified.sh /usr/local/bin/fetch-verified.sh
# HashiCorp key fingerprint: C874 011F 0AB4 0511 0D02 1055 3436 5D94 72D7 468F
#   (https://www.hashicorp.com/trust/security). HashiCorp publishes
#   *_SHA256SUMS.72D7468F.sig made with this key for all releases, including
#   ones originally signed with the pre-2021 key (e.g. template 2.2.0).
# terraform-provider-openstack key fingerprint: 7B15 8EBF 5DA7 26AC 3FF8 7344 4F80 527A 391B EFD2
#   (from https://registry.terraform.io/v1/providers/terraform-provider-openstack/openstack/<version>/download/linux/amd64)
RUN set -eu; cd /tmp/keys &&\
  gpg --dearmor < hashicorp.asc > hashicorp.gpg &&\
  gpg --dearmor < terraform-provider-openstack.asc > openstack.gpg &&\
  gpg --show-keys --with-colons hashicorp.gpg | grep -q '^fpr:::::::::C874011F0AB405110D02105534365D9472D7468F:$' &&\
  gpg --show-keys --with-colons openstack.gpg | grep -q '^fpr:::::::::7B158EBF5DA726AC3FF873444F80527A391BEFD2:$'

RUN set -eu; cd /tmp &&\
  fetch-verified.sh /tmp/keys/hashicorp.gpg \
    "https://releases.hashicorp.com/terraform/${TERRAFORM_VERSION}/terraform_${TERRAFORM_VERSION}_" \
    "terraform_${TERRAFORM_VERSION}_linux_amd64.zip" /tmp/dl/terraform SHA256SUMS.72D7468F.sig &&\
  mkdir -p /out/bin &&\
  unzip -o -q "/tmp/dl/terraform/terraform_${TERRAFORM_VERSION}_linux_amd64.zip" terraform -d /out/bin

# Providers are unpacked whole (binary plus LICENSE/README etc.), exactly as
# Terraform itself populates a plugin cache, so the cached copies match the
# registry "h1:" hashes in dependency lock files generated outside this image.
RUN set -eu; cache=/out/plugin-cache/registry.terraform.io &&\
  install_provider() { \
    ns="$1"; name="$2"; version="$3"; keyring="$4"; url_prefix="$5"; sig_suffix="$6"; \
    zip="terraform-provider-${name}_${version}_linux_amd64.zip"; \
    dir="${cache}/${ns}/${name}/${version}/linux_amd64"; \
    fetch-verified.sh "${keyring}" "${url_prefix}" "${zip}" "/tmp/dl/${name}" "${sig_suffix}" && \
    mkdir -p "${dir}" && \
    unzip -o -q "/tmp/dl/${name}/${zip}" -d "${dir}" && \
    rm -rf "/tmp/dl/${name}"; \
  } &&\
  hc() { install_provider hashicorp "$1" "$2" /tmp/keys/hashicorp.gpg \
    "https://releases.hashicorp.com/terraform-provider-$1/$2/terraform-provider-$1_$2_" SHA256SUMS.72D7468F.sig; } &&\
  install_provider terraform-provider-openstack openstack "${TF_PROVIDER_OPENSTACK_VERSION}" /tmp/keys/openstack.gpg \
    "https://github.com/terraform-provider-openstack/terraform-provider-openstack/releases/download/v${TF_PROVIDER_OPENSTACK_VERSION}/terraform-provider-openstack_${TF_PROVIDER_OPENSTACK_VERSION}_" SHA256SUMS.sig &&\
  hc aws "${TF_PROVIDER_AWS_VERSION}" &&\
  hc google "${TF_PROVIDER_GOOGLE_VERSION}" &&\
  hc vault "${TF_PROVIDER_VAULT_VERSION}" &&\
  hc null "${TF_PROVIDER_NULL_VERSION}" &&\
  hc consul "${TF_PROVIDER_CONSUL_VERSION}" &&\
  hc external "${TF_PROVIDER_EXTERNAL_VERSION}" &&\
  hc local "${TF_PROVIDER_LOCAL_VERSION}" &&\
  hc template "${TF_PROVIDER_TEMPLATE_VERSION}" &&\
  hc time "${TF_PROVIDER_TIME_VERSION}"

# assume-role has no signed checksums upstream; pin the sha256 of the release binary
ENV ASSUME_ROLE_VERSION=0.3.2 \
  ASSUME_ROLE_SHA256=40f9ee534ed3e70baaa5d9bfeafe7ca846771bd760d8ca9a8b746d99847d3a71
RUN set -eu; cd /tmp &&\
  curl -fsSL --retry 3 -o assume-role-Linux "https://github.com/remind101/assume-role/releases/download/${ASSUME_ROLE_VERSION}/assume-role-Linux" &&\
  echo "${ASSUME_ROLE_SHA256}  assume-role-Linux" | sha256sum -c - &&\
  install -m 0755 assume-role-Linux /out/bin/assume-role

############
# Final image
FROM base

############
# For Dojo:
# * entrypoint requires sudo and shadow
# * git is needed to install dojo image configs
# Dojo image scripts are pinned to the commit of tag ${DOJO_VERSION}.
ENV DOJO_VERSION=0.13.3 \
  DOJO_COMMIT=d978b5c8fb1d53197b9f028e3438bc28db2bdd9b
RUN apk add --no-cache bash shadow sudo git && \
  git init -q /tmp/dojo_git && \
  git -C /tmp/dojo_git fetch -q --depth 1 https://github.com/kudulab/dojo.git ${DOJO_COMMIT} && \
  git -C /tmp/dojo_git checkout -q FETCH_HEAD && \
  test "$(git -C /tmp/dojo_git rev-parse HEAD)" = "${DOJO_COMMIT}" && \
  /tmp/dojo_git/image_scripts/src/install.sh && \
  rm -r /tmp/dojo_git
############

# * font-bitstream-type1 is for graphviz, without it, when generating a png file,
# the text just ends up being a string of boxes
# * openssh-client is needed in infra-ai_stc
# * curl-dev is needed for curl to work
# * curl is needed to get next_version from Consul
# * jq to parse json in bash
RUN apk add --no-cache wget graphviz font-bitstream-type1 openssh-client curl curl-dev make jq

# pretty bash prompt
COPY bashrc /home/dojo/.bashrc
COPY profile /home/dojo/.profile
RUN chown dojo:dojo /home/dojo/.bashrc /home/dojo/.profile

# terraform and assume-role (a handy tool), verified in the downloader stage
COPY --from=downloader /out/bin/terraform /bin/terraform
COPY --from=downloader /out/bin/assume-role /usr/bin/assume-role

# terraform providers, verified in the downloader stage
COPY --from=downloader --chown=dojo:dojo /out/plugin-cache /home/dojo/.terraform.d/plugin-cache
RUN chown dojo:dojo /home/dojo/.terraform.d

# AWS CLI from the alpine community repository of the base image's release
# (apk verifies package signatures)
ENV AWS_CLI_VERSION=2.34.63-r0
RUN apk add --no-cache aws-cli=${AWS_CLI_VERSION}

COPY terraformrc /home/dojo/.terraformrc
RUN chown dojo:dojo /home/dojo/.terraformrc

COPY etc_dojo.d/scripts/* /etc/dojo.d/scripts/
COPY inputrc /etc/inputrc

ENTRYPOINT ["/usr/bin/entrypoint.sh"]
CMD ["/bin/bash"]
