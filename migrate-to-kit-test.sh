#!/bin/bash
set -euo pipefail

echo "=== kit.local → kit.test 마이그레이션 ==="
echo

# 1. dnsmasq 설정 교체
echo "[1/5] dnsmasq 설정 교체"
sudo rm -f /opt/homebrew/etc/dnsmasq.d/kit.local.conf
sudo tee /opt/homebrew/etc/dnsmasq.d/kit.test.conf > /dev/null << 'EOF'
# kit.test wildcard DNS
# Resolve *.kit.test to localhost
listen-address=127.0.0.1
bind-interfaces
address=/kit.test/127.0.0.1
EOF
echo "  /opt/homebrew/etc/dnsmasq.d/kit.test.conf 생성 완료"

# 2. macOS resolver 교체
echo "[2/5] macOS resolver 교체"
sudo rm -f /etc/resolver/kit.local
echo "nameserver 127.0.0.1" | sudo tee /etc/resolver/kit.test > /dev/null
echo "  /etc/resolver/kit.test 생성 완료"

# 3. dnsmasq 재시작
echo "[3/5] dnsmasq 재시작"
sudo brew services restart dnsmasq
echo

# 4. Caddy 리로드
echo "[4/5] Caddy 리로드"
caddy reload --config /Users/karian7/workspace/caddy/Caddyfile 2>/dev/null && echo "  Caddy 리로드 완료" || echo "  Caddy가 실행 중이 아닙니다 (caddy run으로 시작 후 리로드하세요)"

# 5. loopback alias 정리
echo "[5/5] loopback alias 정리"
if [ -f /Library/LaunchDaemons/com.loopback.alias.plist ]; then
    sudo launchctl bootout system /Library/LaunchDaemons/com.loopback.alias.plist 2>/dev/null || true
    sudo rm -f /Library/LaunchDaemons/com.loopback.alias.plist
    echo "  LaunchDaemon 제거 완료"
else
    echo "  LaunchDaemon 이미 없음 (스킵)"
fi
if ifconfig lo0 | grep -q "10.0.0.1"; then
    sudo ifconfig lo0 -alias 10.0.0.1
    echo "  lo0 alias 10.0.0.1 제거 완료"
else
    echo "  lo0 alias 이미 없음 (스킵)"
fi

# 검증
echo
echo "=== 검증 ==="
echo -n "DNS 해석: "
result=$(dig @127.0.0.1 langfuse.kit.test +short 2>/dev/null)
if [ "$result" = "127.0.0.1" ]; then
    echo "OK ($result)"
else
    echo "FAIL (expected 127.0.0.1, got '$result')"
fi

echo -n "loopback alias 제거: "
if ifconfig lo0 | grep -q "10.0.0.1"; then
    echo "FAIL (10.0.0.1 아직 존재)"
else
    echo "OK (10.0.0.1 없음)"
fi

echo
echo "마이그레이션 완료!"
