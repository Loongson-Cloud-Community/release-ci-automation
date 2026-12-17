#!/bin/bash

## 源码中 Python/WASM UDF 只有运行时开关，编译时仍依赖
## 实现一个 feature 开关，将 Python/WASM UDF 相关依赖变为可选，默认不启用

SRC="$1"
VER_NUM="$2"

cargo_toml="${SRC}/core/iox_query/Cargo.toml"
config="${SRC}/core/iox_query/src/config.rs"
exec_context="${SRC}/core/iox_query/src/exec/context.rs"

# 通用补丁
universal_adaptation()
{
    # 1) 相关依赖改为可选
    sed -i 's/datafusion-udf-wasm-host = { workspace = true/&, optional = true/' "${cargo_toml}"
    sed -i 's/datafusion-udf-wasm-query = { workspace = true/&, optional = true/' "${cargo_toml}"
    sed -i 's/iox_query_udf = { path = "..\/iox_query_udf"/&, optional = true/' "${cargo_toml}"

    # 2) 新增 feature
    sed -i '/\[features\]/a\
python-udf = [\
  "dep:datafusion-udf-wasm-host",\
  "dep:datafusion-udf-wasm-query",\
  "dep:iox_query_udf",\
]' "${cargo_toml}"

    # 3) config.rs：为 wasm host 的 import 加条件编译
    sed -i '/^use datafusion_udf_wasm_host/i\
#[cfg(feature = "python-udf")]' "${config}"

    # 4) exec/context.rs：为 wasm 相关 import 加条件编译
    sed -i '/^use datafusion_udf_wasm_host/i\
#[cfg(feature = "python-udf")]' "${exec_context}"
    sed -i '/^use datafusion_udf_wasm_query/i\
#[cfg(feature = "python-udf")]' "${exec_context}"
    sed -i 's/use executor::{DedicatedExecutor, get_io_runtime};/use executor::DedicatedExecutor;\
#[cfg(feature = "python-udf")]\
use executor::get_io_runtime;/' "${exec_context}"

    # 5) exec/context.rs：将 UDF 解析逻辑整体置于 feature 开关内
    sed -i '/let sql = if config_ext.udfs_enabled {/a\
            #[cfg(not(feature = "python-udf"))]\
            {\
                return Err(DataFusionError::Plan(\
                    "Python/WASM UDF support is disabled in this build".to_owned(),\
                 ));\
            }\
            #[cfg(feature = "python-udf")]\
            {' "${exec_context}"
    sed -i '/let sql = if config_ext.udfs_enabled {/,/} else {/ {/} else {/i\
            }
}' "${exec_context}"
}

# 不同版本针对性补丁
multi_version_adaptation()
{
    if [ "${VER_NUM}" -ge 3012000 ]; then
        # v3.12.0 起：config 中 HTTP 权限项的类型由本地 UDFHttpAllowList
        # 变为 wasm crate 的 AllowCertainHttpRequests，本地已无该类型定义，
        # 因此在关闭 feature 时补一个同名占位类型，并实现
        # extensions_options! 展开所需的 trait：Default/Clone/Debug/Display/ConfigField
        cat << 'EOF' >> "${config}"

#[cfg(not(feature = "python-udf"))]
#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct AllowCertainHttpRequests(pub Vec<()>);

#[cfg(not(feature = "python-udf"))]
impl FromStr for AllowCertainHttpRequests {
    type Err = ParseError;
    fn from_str(s: &str) -> Result<Self, Self::Err> {
        if s.is_empty() {
            Ok(Self(vec![]))
        } else {
            Err(ParseError(
                "Python/WASM UDF support is disabled in this build".to_owned(),
            ))
        }
    }
}

#[cfg(not(feature = "python-udf"))]
impl std::fmt::Display for AllowCertainHttpRequests {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        let _ = self;
        write!(f, "")
    }
}

#[cfg(not(feature = "python-udf"))]
impl ConfigField for AllowCertainHttpRequests {
    fn visit<V: Visit>(&self, v: &mut V, key: &str, description: &'static str) {
        v.some(key, self, description)
    }

    fn set(&mut self, _key: &str, value: &str) -> Result<()> {
        *self = value.parse().map_err(|e| {
            DataFusionError::Context(
                format!("Error parsing '{value}' as AllowCertainHttpRequests"),
                Box::new(DataFusionError::External(Box::new(e))),
            )
        })?;
        Ok(())
    }
}
EOF
    else
        # v3.12.0 之前：HTTP 白名单是本地实现的类型，需连同其实现一起裁剪
        sed -i '/^use std::{borrow::Cow,/a\
#[cfg(feature = "python-udf")]\
use std::borrow::Cow;' "${config}"
        sed -i 's/use std::{borrow::Cow, /use std::{/' "${config}"

        sed -i '/#\[derive(Debug, Default/,/pub struct UDFHttpAllowList/ {/#\[derive/i\
#[cfg(feature = "python-udf")]
}' "${config}"
        sed -i '/impl UDFHttpAllowList {/i\
#[cfg(feature = "python-udf")]' "${config}"
        sed -i '/impl FromStr for UDFHttpAllowList {/i\
#[cfg(feature = "python-udf")]' "${config}"
        sed -i '/impl std::fmt::Display for UDFHttpAllowList {/i\
#[cfg(feature = "python-udf")]' "${config}"
        sed -i '/#\[cfg(test)\]/{
  N
  /#\[cfg(test)\]\nmod tests {/s/#\[cfg(test)\]/#[cfg(all(test, feature = "python-udf"))]/
}' "${config}"

        # 补充无 UDF 版占位类型
        sed -i '/pub struct UDFHttpAllowList/a\
#[cfg(not(feature = "python-udf"))]\
#[derive(Debug, Default, Clone, PartialEq, Eq)]\
pub struct UDFHttpAllowList(pub Vec<()>);' "${config}"
        cat << 'EOF' > /tmp/insert_block
#[cfg(not(feature = "python-udf"))]
impl FromStr for UDFHttpAllowList {
    type Err = ParseError;
    fn from_str(s: &str) -> Result<Self, Self::Err> {
        if s.is_empty() {
            Ok(Self(vec![]))
        } else {
            Err(ParseError(
                "Python/WASM UDF support is disabled in this build".to_owned(),
            ))
        }
    }
}
EOF
        sed -i '/^#\[cfg(feature = "python-udf")\]$/{
  N
  /^#\[cfg(feature = "python-udf")\]\nimpl FromStr for UDFHttpAllowList {/e cat /tmp/insert_block
}' "${config}"
        cat << 'EOF' > /tmp/insert_block
#[cfg(not(feature = "python-udf"))]
impl std::fmt::Display for UDFHttpAllowList {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        let _ = self;
        write!(f, "")
    }
}
EOF
        sed -i '/^#\[cfg(feature = "python-udf")\]$/{
  N
  /^#\[cfg(feature = "python-udf")\]\nimpl std::fmt::Display for UDFHttpAllowList {/e cat /tmp/insert_block
}' "${config}"
    fi
}

patch()
{
    echo "patching..."
    universal_adaptation
    multi_version_adaptation
    echo "done"
}

patch
