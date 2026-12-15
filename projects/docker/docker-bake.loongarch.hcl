# Build only the LoongArch Anolis 23 variant when this file is applied after
# docker/packaging's docker-bake.hcl.
variable "DISTROS" {
  default = ["anolis23"]
}

variable "PKG_PLATFORMS_EXTRA" {
  default = {
    docker-engine = ["linux/loong64"]
    docker-cli    = ["linux/loong64"]
    containerd    = ["linux/loong64"]
    buildx        = ["linux/loong64"]
    compose       = ["linux/loong64"]
  }
}

target "_distro-anolis23" {
  args = {
    DISTRO_NAME    = "anolis23"
    DISTRO_TYPE    = "rpm"
    DISTRO_RELEASE = "anolis"
    DISTRO_ID      = "23"
    DISTRO_SUITE   = "23"
    DISTRO_IMAGE   = "lcr.loongnix.cn/openanolis/anolisos:23"
    TEST_ONLY      = "1"
  }
}
