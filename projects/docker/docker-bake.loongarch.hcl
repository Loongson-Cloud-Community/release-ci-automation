# Build only the LoongArch variants when this file is applied after
# docker/packaging's docker-bake.hcl.
variable "DISTROS" {
  default = ["anolis23", "loongnixserver23", "openeuler2403"]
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

target "_distro-loongnixserver23" {
  args = {
    DISTRO_NAME    = "loongnixserver23"
    DISTRO_TYPE    = "rpm"
    DISTRO_RELEASE = "loongnix-server"
    DISTRO_ID      = "23"
    DISTRO_SUITE   = "23"
    DISTRO_IMAGE   = "lcr.loongnix.cn/loongnix-server/loongnix-server:23.3"
    TEST_ONLY      = "1"
  }
}

target "_distro-openeuler2403" {
  args = {
    DISTRO_NAME    = "openeuler2403"
    DISTRO_TYPE    = "rpm"
    DISTRO_RELEASE = "openEuler"
    DISTRO_ID      = "24.03"
    DISTRO_SUITE   = "24.03"
    DISTRO_IMAGE   = "lcr.loongnix.cn/openeuler/openeuler:24.03-LTS-SP4"
    TEST_ONLY      = "1"
  }
}
