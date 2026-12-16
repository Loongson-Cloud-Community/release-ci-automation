#!/bin/bash

set -euo pipefail

SRC="$1"
VERSION="$2"
PATCHES="$3"
CLEAN_VER="${VERSION#release-}"

add_loongson_maven()
{
    cat << 'EOF' > "$PATCHES/insert_block"
                <profile>
                        <id>loongarch64</id>
                        <repositories>
                                <repository>
                                        <id>loongnix-loongarch</id>
                                        <url>https://maven.loongnix.cn/loongarch/maven</url>
                                </repository>
                        </repositories>
                        <pluginRepositories>
                                <pluginRepository>
                                        <id>loongnix-loongarch</id>
                                        <url>https://maven.loongnix.cn/loongarch/maven</url>
                                </pluginRepository>
                        </pluginRepositories>
                </profile>
EOF
    sed -i "/<profiles>/r $PATCHES/insert_block" "$SRC/pom.xml"
}

# 排除 log4j 1 和 reload4j
ban_log4j_reload4j()
{
    local xml="$SRC/flink-filesystems/flink-s3-fs-presto/pom.xml"

    # 在依赖 presto-hive 中排除
    cat << 'EOF' > "$PATCHES/insert_block"
                                <exclusion>
                                        <groupId>ch.qos.reload4j</groupId>
                                        <artifactId>reload4j</artifactId>
                                </exclusion>
                                <exclusion>
                                        <groupId>org.slf4j</groupId>
                                        <artifactId>slf4j-reload4j</artifactId>
                                </exclusion>
                                <exclusion>
                                        <groupId>log4j</groupId>
                                        <artifactId>log4j</artifactId>
                                </exclusion>
                                <exclusion>
                                        <groupId>org.slf4j</groupId>
                                        <artifactId>slf4j-log4j12</artifactId>
                                </exclusion>
EOF

    awk '
  NR == FNR {
    insert = insert $0 ORS
    next
  }

  {
    print
    
    matched = !done &&  
      prev3 ~ /^[[:space:]]*<artifactId>presto-hive<\/artifactId>[[:space:]]*$/ &&
      $0    ~ /^[[:space:]]*<exclusions>[[:space:]]*$/

    if (matched) {
      printf "%s", insert
      done = 1
    }

    prev3 = prev2
    prev2 = prev1
    prev1 = $0
  }
' "$PATCHES/insert_block" "$xml" > "$xml.new"

    mv "$xml.new" "$xml"


    # 在依赖 hadoop-apache2 中排除
    cat << 'EOF' > "$PATCHES/insert_block"
                        <exclusions>
                                <exclusion>
                                        <groupId>ch.qos.reload4j</groupId>
                                        <artifactId>reload4j</artifactId>
                                </exclusion>
                                <exclusion>
                                        <groupId>org.slf4j</groupId>
                                        <artifactId>slf4j-reload4j</artifactId>
                                </exclusion>
                                <exclusion>
                                        <groupId>log4j</groupId>
                                        <artifactId>log4j</artifactId>
                                </exclusion>
                                <exclusion>
                                        <groupId>org.slf4j</groupId>
                                        <artifactId>slf4j-log4j12</artifactId>
                                </exclusion>
                        </exclusions>
EOF

    sed -i "/<artifactId>hadoop-apache2<\/artifactId>/r $PATCHES/insert_block" "$xml"
}

use_local_npm()
{
    cat << 'EOF' > "$PATCHES/insert_block"
                <profile>
                        <id>loongarch64</id>
                        <build>
                                <pluginManagement>
                                        <plugins>
                                                <plugin>
                                                        <groupId>com.github.eirslett</groupId>
                                                        <artifactId>frontend-maven-plugin</artifactId>
                                                        <configuration>
                                                                <skip>true</skip>
                                                        </configuration>
                                                </plugin>
                                        </plugins>
                                </pluginManagement>
                                <plugins>
                                        <plugin>
                                                <groupId>org.codehaus.mojo</groupId>
                                                <artifactId>exec-maven-plugin</artifactId>
                                                <version>3.5.0</version>
                                                <configuration>
                                                        <workingDirectory>${project.basedir}/web-dashboard</workingDirectory>
                                                        <executable>npm</executable>
                                                </configuration>
                                                <executions>
                                                        <execution>
                                                                <id>loongarch64-npm-install</id>
                                                                <phase>generate-resources</phase>
                                                                <goals>
                                                                        <goal>exec</goal>
                                                                </goals>
                                                                <configuration>
                                                                        <commandlineArgs>ci --cache-max=0 --no-save ${npm.proxy}</commandlineArgs>
                                                                        <environmentVariables>
                                                                                <HUSKY_SKIP_INSTALL>true</HUSKY_SKIP_INSTALL>
                                                                        </environmentVariables>
                                                                </configuration>
                                                        </execution>
                                                        <execution>
                                                                <id>loongarch64-npm-run-ci-check</id>
                                                                <phase>generate-resources</phase>
                                                                <goals>
                                                                        <goal>exec</goal>
                                                                </goals>
                                                                <configuration>
                                                                        <commandlineArgs>run ci-check</commandlineArgs>
                                                                </configuration>
                                                        </execution>
                                                </executions>
                                        </plugin>
                                </plugins>
                        </build>
                </profile>
EOF

    sed -i "/<profiles>/r $PATCHES/insert_block" "$SRC/flink-runtime-web/pom.xml"
}

multi_ver_patch()
{
    local MAJOR_VER=$(echo "$CLEAN_VER" | cut -d. -f1)
    local MINOR_VER=$(echo "$CLEAN_VER" | cut -d. -f2)
    local PATCH_VER=$(echo "$CLEAN_VER" | cut -d. -f3)
    local VER_NUM=$(( 10#$MAJOR_VER * 1000000 + 10#$MINOR_VER * 1000 + 10#$PATCH_VER ))

    # 这些版本依赖了不支持 loongarch 的 rollup 版本
    if [ "$VER_NUM" -le 2001002 ] && [ "$VER_NUM" -ge 1019002 ]; then
	sed -i '/"dependencies": {/i\
  "overrides": {\
    "rollup": "npm:@rollup/wasm-node@4.44.1"\
  },' "$SRC/flink-runtime-web/web-dashboard/package.json"
        
        pushd "$SRC/flink-runtime-web/web-dashboard"
	npm install --package-lock-only
	popd
    fi

}

patch()
{
    echo "patching ..."
    add_loongson_maven
    ban_log4j_reload4j
    use_local_npm
    multi_ver_patch

    rm "$PATCHES/insert_block"
    echo "done"
}

patch

