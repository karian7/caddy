# Caddy + dnsmasq 로컬 개발 환경

`*.kit.test` 와일드카드 DNS + HTTPS 로컬 개발 환경 구성.

## 구성 요소

| 구성 요소 | 역할 |
|---|---|
| **dnsmasq** | `*.kit.test` → `127.0.0.1` 와일드카드 DNS |
| **Caddy** | 와일드카드 리버스 프록시 + 내부 CA 자동 HTTPS (`tls internal`) |

## 설정 파일 위치

- **Caddyfile**: `/Users/karian7/workspace/caddy/Caddyfile`
- **dnsmasq 설정**: `/opt/homebrew/etc/dnsmasq.d/kit.test.conf`
- **dnsmasq 메인 설정**: `/opt/homebrew/etc/dnsmasq.conf` (`conf-dir` 활성화됨)
- **macOS resolver**: `/etc/resolver/kit.test`

## Caddyfile 구조

와일드카드 블록 하나에서 `host` matcher로 서브도메인별 분기:

```
*.kit.test {
    tls internal

    @langfuse host langfuse.kit.test
    handle @langfuse {
        reverse_proxy localhost:13000
    }

    handle {
        respond "Unknown subdomain" 404
    }
}
```

## dnsmasq 설정 내용

`/opt/homebrew/etc/dnsmasq.d/kit.test.conf`:
```
listen-address=127.0.0.1
bind-interfaces
address=/kit.test/127.0.0.1
```

`.test` TLD는 RFC 6761 예약 도메인으로 macOS가 가로채지 않아 `127.0.0.1`을 직접 사용할 수 있다.

## 서비스 관리

```bash
# dnsmasq 시작/중지/재시작
sudo brew services start dnsmasq
sudo brew services stop dnsmasq
sudo brew services restart dnsmasq

# Caddy 시작 (이 디렉토리에서)
caddy run
# 또는 백그라운드
caddy start
caddy stop
caddy reload
```

## 새 서브도메인 추가

스킬 사용 (`/add-subdomain`):

```
/add-subdomain grafana 3000
```

Caddyfile에 handle 블록 추가 → fmt → validate → reload 자동 수행.

## 초기 설정 (새 머신)

```bash
# 1. dnsmasq 설치
brew install dnsmasq

# 2. macOS resolver 설정
sudo mkdir -p /etc/resolver
echo "nameserver 127.0.0.1" | sudo tee /etc/resolver/kit.test

# 3. dnsmasq 시작
sudo brew services start dnsmasq

# 4. Caddy trust (최초 1회)
caddy trust
```

## 메모: 포트 자동 매핑

`8080.kit.test` → `localhost:8080` 자동 매핑은 `reverse_proxy localhost:{labels.2}`로 기술적으로 가능하나 미적용.

```
handle {
    reverse_proxy localhost:{labels.2}
}
```

제약사항:
- active health check 불가 (placeholder가 요청 컨텍스트에서만 동작)
- 비숫자 서브도메인(`random.kit.test`) 진입 시 에러 발생
- `map` + regex로 숫자만 필터링 가능하나 깔끔하지 않음

필요 시 fallback handle에 적용 가능.

## 주의사항

- dnsmasq는 `sudo`로 실행되어 관련 경로가 `root:admin` 소유. `brew upgrade/uninstall dnsmasq` 시 수동 삭제 필요:
  ```bash
  sudo rm -rf /opt/homebrew/Cellar/dnsmasq
  sudo rm -rf /opt/homebrew/opt/dnsmasq
  sudo rm -rf /opt/homebrew/var/homebrew/linked/dnsmasq
  ```
- Caddy 내부 CA trust는 최초 1회 `caddy trust` 실행