set -ex && \
    if [ -f server/etcdmain/etcd.go ]; then \
        sed -i '/runtime\.GOARCH == "amd64"/{N;/arm64/{N;s/runtime\.GOARCH == "arm64"/runtime.GOARCH == "arm64" || runtime.GOARCH == "loong64"/}}' server/etcdmain/etcd.go && \
        perl -i -0pe 's/switch runtime\.GOARCH \{\s*case "amd64", "arm64", "ppc64le", "s390x":/switch runtime.GOARCH {\n\tcase "amd64", "arm64", "ppc64le", "s390x", "loong64":/s' server/etcdmain/etcd.go && \
        echo "✅ loong64 添加完成: server/etcdmain/etcd.go"; \
    else \
        echo "⚠️  跳过 loong64 插入，文件不存在：server/etcdmain/etcd.go"; \
    fi && \
    if [ -f scripts/test_lib.sh ]; then \
        sed -i 's#run env GO111MODULE=off go get github.com/myitcv/gobin#go install github.com/myitcv/gobin@latest || exit 1#' scripts/test_lib.sh && \
        sed -i 's#GO111MODULE=off go get github.com/myitcv/gobin#go install github.com/myitcv/gobin@latest#' scripts/test_lib.sh && \
        echo "✅ test_lib.sh 中 go get 替换完成"; \
    else \
        echo "⚠️  跳过 test_lib.sh 替换，文件不存在"; \
    fi

set -ex && \
    [ -d vendor ] && rm -rf vendor || echo "No vendor dir to remove" && \
    for dir in server tests etcdctl etcdutl tools; do \
      if [ -d "$dir" ]; then \
        if [ -f "$dir/go.mod" ]; then \
          echo "📦 Running go mod tidy in $dir"; \
          if [ "$dir" = "server" ]; then \
            echo "🔧 Updating bbolt in $dir"; \
            (cd "$dir" && go get go.etcd.io/bbolt@latest); \
          fi; \
          (cd "$dir" && go mod tidy); \
        else \
          echo "⚠️  Skipping $dir: no go.mod found"; \
        fi; \
      else \
        echo "⚠️  Skipping $dir: not found"; \
      fi; \
    done; \
    echo "Running go mod in project root dir"; \
    go get go.etcd.io/bbolt@latest \
    && go mod tidy
#    && make

