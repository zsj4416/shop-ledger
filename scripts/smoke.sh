#!/usr/bin/env bash
# 部署后冒烟检查：健康检查 -> 登录页 -> 未登录跳转
# 用法：./scripts/smoke.sh [主机:端口/上下文]，默认 http://localhost:8080/shop-ledger
set -u
BASE="${1:-http://localhost:8080/shop-ledger}"
fail=0

check() {
    local name="$1" url="$2" expect="$3"
    local code
    code=$(curl -s -o /dev/null -w "%{http_code}" "$url")
    if [ "$code" = "$expect" ]; then
        echo "PASS  $name  HTTP $code"
    else
        echo "FAIL  $name  期望 $expect 实际 $code"
        fail=1
    fi
}

check "健康检查"   "$BASE/health" 200
check "登录页"     "$BASE/login" 200
check "未登录跳转" "$BASE/dashboard" 302

if [ "$fail" -eq 0 ]; then
    echo "全部通过：$BASE"
else
    echo "存在失败项，请看上面的输出"
    exit 1
fi
