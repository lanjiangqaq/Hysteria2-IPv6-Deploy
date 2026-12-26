#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# Hysteria 2 IPv6-Only 自动化部署脚本
# 规范参考: https://v2.hysteria.network/docs/advanced/Full-Server-Config/
# ==============================================================================

if [[ $EUID -ne 0 ]]; then
    echo "[错误] 请使用 root 权限运行本脚本。" >&2
    exit 1
fi

CONFIG_DIR="/etc/hysteria"
CONFIG_FILE="${CONFIG_DIR}/config.yaml"

echo "=== 1. 检查系统依赖与 IPv6 网络环境 ==="

install_deps() {
    if command -v apt-get >/dev/null 2>&1; then
        apt-get update -qq
        apt-get install -y -qq curl openssl iproute2 ca-certificates
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y -q curl openssl iproute ca-certificates
    elif command -v yum >/dev/null 2>&1; then
        yum install -y -q curl openssl iproute ca-certificates
    else
        echo "[错误] 未识别的包管理器，请手动安装 curl、openssl、iproute2。" >&2
        exit 1
    fi
}

install_deps

# 获取本机公网 IPv6 地址
SERVER_IPV6=$(curl -6 -fsSL --max-time 8 https://api6.ipify.org 2>/dev/null || \
              curl -6 -fsSL --max-time 8 https://ifconfig.co 2>/dev/null || \
              ip -6 addr show scope global | awk '/inet6/{split($2,a,"/"); print a[1]; exit}')

if [[ -z "${SERVER_IPV6}" ]]; then
    echo "[错误] 未检测到有效的全局 IPv6 地址，请检查网络接口配置。" >&2
    exit 1
fi
echo "[信息] 检测到本机 IPv6 地址: ${SERVER_IPV6}"

# 检测 GitHub 连通性（纯 IPv6 主机访问 GitHub 需具备 DNS64/NAT64）
if ! curl -fsSLI --max-time 10 https://get.hy2.sh/ >/dev/null 2>&1; then
    echo "[警告] 无法直接连接 get.hy2.sh。" >&2
    echo "[提示] 若主机为纯 IPv6 且无 NAT64，请先在 /etc/resolv.conf 配置公共 DNS64 服务后重试。" >&2
    exit 1
fi

echo "=== 2. 安装/更新 Hysteria 2 官方服务端 ==="
bash <(curl -fsSL https://get.hy2.sh/)

echo "=== 3. 配置部署参数 ==="

read -rp "请输入监听端口 (默认 443): " LISTEN_PORT
LISTEN_PORT=${LISTEN_PORT:-443}

echo "请选择 TLS 证书模式:"
echo "  1) ACME 自动申请证书 (需已将域名 AAAA 记录解析至 ${SERVER_IPV6})"
echo "  2) 自签名 ECDSA 证书 (无需域名，生成 SHA-256 证书指纹供客户端校验)"
read -rp "请输入选项 [1/2] (默认 2): " CERT_MODE
CERT_MODE=${CERT_MODE:-2}

DOMAIN=""
ACME_EMAIL=""
SNI_HOST=""
PIN_SHA256=""

if [[ "${CERT_MODE}" == "1" ]]; then
    read -rp "请输入已解析 AAAA 记录的域名: " DOMAIN
    if [[ -z "${DOMAIN}" ]]; then
        echo "[错误] 域名不能为空。" >&2
        exit 1
    fi
    read -rp "请输入用于 ACME 通知的邮箱 (默认 admin@${DOMAIN}): " ACME_EMAIL
    ACME_EMAIL=${ACME_EMAIL:-"admin@${DOMAIN}"}
    SNI_HOST="${DOMAIN}"
else
    read -rp "请输入自签名证书伪装域名 SNI (默认 bing.com): " SNI_HOST
    SNI_HOST=${SNI_HOST:-"bing.com"}
fi

read -rp "请输入认证密码 (留空则自动生成高强度随机密码): " AUTH_PASS
if [[ -z "${AUTH_PASS}" ]]; then
    AUTH_PASS=$(openssl rand -base64 24 | tr -dc 'A-Za-z0-9' | head -c 24)
fi

read -rp "是否启用 Salamander 混淆 (默认 N，标准 HTTP/3 伪装通常无需开启) [y/N]: " ENABLE_OBFS
ENABLE_OBFS=${ENABLE_OBFS:-N}
OBFS_PASS=""
if [[ "${ENABLE_OBFS}" =~ ^[Yy]$ ]]; then
    OBFS_PASS=$(openssl rand -base64 24 | tr -dc 'A-Za-z0-9' | head -c 24)
fi

read -rp "请输入回落伪装目标 URL (默认 https://www.bing.com/): " MASQ_URL
MASQ_URL=${MASQ_URL:-"https://www.bing.com/"}

echo "=== 4. 生成证书与服务端配置文件 ==="
mkdir -p "${CONFIG_DIR}"

TLS_BLOCK=""
if [[ "${CERT_MODE}" == "1" ]]; then
    TLS_BLOCK=$(cat <<EOF
acme:
  domains:
    - ${DOMAIN}
  email: ${ACME_EMAIL}
  ca: letsencrypt
  dir: ${CONFIG_DIR}/acme
EOF
)
else
    CERT_FILE="${CONFIG_DIR}/server.crt"
    KEY_FILE="${CONFIG_DIR}/server.key"
    openssl ecparam -genkey -name prime256v1 -out "${KEY_FILE}"
    openssl req -new -x509 -days 3650 -key "${KEY_FILE}" -out "${CERT_FILE}" -subj "/CN=${SNI_HOST}"
    PIN_SHA256=$(openssl x509 -noout -fingerprint -sha256 -in "${CERT_FILE}" | cut -d= -f2 | tr -d ':')
    chmod 600 "${KEY_FILE}"
    TLS_BLOCK=$(cat <<EOF
tls:
  cert: ${CERT_FILE}
  key: ${KEY_FILE}
EOF
)
fi

OBFS_BLOCK=""
if [[ -n "${OBFS_PASS}" ]]; then
    OBFS_BLOCK=$(cat <<EOF
obfs:
  type: salamander
  salamander:
    password: ${OBFS_PASS}
EOF
)
fi

cat > "${CONFIG_FILE}" <<EOF
listen: "[::]:${LISTEN_PORT}"

${TLS_BLOCK}

auth:
  type: password
  password: ${AUTH_PASS}

${OBFS_BLOCK}

masquerade:
  type: proxy
  proxy:
    url: ${MASQ_URL}
    rewriteHost: true

# 纯 IPv6 环境出站配置：强制仅使用 IPv6，避免无 IPv4 路由时产生回退延迟
# 若本机已额外配置 WARP 等 IPv4 出口，可将 mode 调整为 64 或 auto
outbounds:
  - name: ipv6_direct
    type: direct
    direct:
      mode: 6
EOF

# 修正目录属主，确保 hysteria 系统用户拥有读取密钥与写入 ACME 凭据的权限
if id "hysteria" >/dev/null 2>&1; then
    chown -R hysteria:hysteria "${CONFIG_DIR}"
fi
chmod 600 "${CONFIG_FILE}"

echo "=== 5. 优化内核 UDP 缓冲区与防火墙规则 ==="
cat > /etc/sysctl.d/99-hysteria2.conf <<EOF
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
EOF
sysctl -p /etc/sysctl.d/99-hysteria2.conf >/dev/null 2>&1 || true

if command -v ufw >/dev/null 2>&1 && ufw status | grep -q "Status: active"; then
    ufw allow "${LISTEN_PORT}/udp" >/dev/null
    [[ "${CERT_MODE}" == "1" ]] && ufw allow 80/tcp >/dev/null && ufw allow 443/tcp >/dev/null
elif command -v firewall-cmd >/dev/null 2>&1 && systemctl is-active --quiet firewalld; then
    firewall-cmd --permanent --add-port="${LISTEN_PORT}/udp" >/dev/null
    [[ "${CERT_MODE}" == "1" ]] && firewall-cmd --permanent --add-port=80/tcp --add-port=443/tcp >/dev/null
    firewall-cmd --reload >/dev/null
fi

echo "=== 6. 启动并校验服务状态 ==="
systemctl daemon-reload
systemctl enable --now hysteria-server.service
systemctl restart hysteria-server.service
sleep 2

if ! systemctl is-active --quiet hysteria-server.service; then
    echo "[错误] hysteria-server 启动失败，近期日志如下:" >&2
    journalctl -u hysteria-server.service -n 20 --no-pager >&2
    exit 1
fi

# 组装符合官方规范的 Hysteria 2 URI
# 规范格式: hysteria2://[auth@]hostname[:port]/?[key=value]...[#name]
QUERY_PARAMS=""
if [[ "${CERT_MODE}" == "1" ]]; then
    URI_HOST="${DOMAIN}"
    QUERY_PARAMS="sni=${SNI_HOST}"
else
    URI_HOST="[${SERVER_IPV6}]"
    QUERY_PARAMS="sni=${SNI_HOST}&insecure=1&pinSHA256=${PIN_SHA256}"
fi

if [[ -n "${OBFS_PASS}" ]]; then
    QUERY_PARAMS="${QUERY_PARAMS}&obfs=salamander&obfs-password=${OBFS_PASS}"
fi

SHARE_URI="hysteria2://${AUTH_PASS}@${URI_HOST}:${LISTEN_PORT}/?${QUERY_PARAMS}#Hysteria2-IPv6"

echo ""
echo "=============================================================================="
echo "部署完成。服务端配置路径: ${CONFIG_FILE}"
echo "服务状态: $(systemctl is-active hysteria-server.service)"
echo "------------------------------------------------------------------------------"
echo "客户端标准连接 URI:"
echo "${SHARE_URI}"
echo "=============================================================================="
