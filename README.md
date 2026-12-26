
# Hysteria2 IPv6-Only Deploy

[简体中文](#简体中文)

A Bash deployment script for installing and configuring a Hysteria 2
server with IPv6-only direct outbound traffic.

> **Project status:** Review the deployment script and test it in your
> own environment before using it on a production server. Commands,
> certificate issuance, and firewall behavior may vary across Linux
> distributions and cloud providers.

## Features

-   Checks for root privileges.
-   Supports package installation through `apt`, `dnf`, or `yum`.
-   Detects the server's public IPv6 address, with a local
    interface-address fallback.
-   Checks connectivity to the Hysteria installation source.
-   Installs or updates Hysteria 2 using the official installation
    script.
-   Interactive configuration for:
    -   UDP listen port
    -   ACME certificate or self-signed ECDSA certificate
    -   TLS SNI / server name
    -   Authentication password
    -   Salamander obfuscation
    -   Masquerade URL
-   Configures the `direct` outbound to use IPv6 (`mode: 6`).
-   Tunes UDP socket buffers.
-   Configures UFW or firewalld when detected.
-   Enables and starts `hysteria-server.service`.
-   Displays a client connection URI at the end of setup.

## Requirements

-   A Linux server using a supported `apt`, `dnf`, or `yum` package
    manager.
-   Root access.
-   Working IPv6 connectivity and DNS resolution.
-   Access to the Hysteria installation source.
-   An available UDP port.

### ACME certificate requirements

If you choose ACME certificate issuance:

1.  Own or control a domain name.
2.  Configure its `AAAA` record to point to the server's public IPv6
    address.
3.  Ensure the selected ACME challenge can reach the server as required.
4.  Check cloud security-group rules and host firewall rules.

If your server is IPv6-only, some installation or certificate endpoints
may not be reachable unless they provide IPv6 access or your network has
a suitable DNS64/NAT64 route.

## Installation

After `deploy.sh` is committed to the repository, download and run it:

``` bash
curl -fL -o deploy.sh https://raw.githubusercontent.com/lanjiangqaq/Hysteria2-IPv6-Deploy/main/deploy.sh
chmod +x deploy.sh
sudo ./deploy.sh
```

Alternatively:

``` bash
bash <(curl -fsSL https://raw.githubusercontent.com/lanjiangqaq/Hysteria2-IPv6-Deploy/main/deploy.sh)
```

Review the script before execution. The commands above assume the script
is stored at `deploy.sh` in the repository's `main` branch.

## Firewall and cloud security group

Open the UDP port selected during installation in both:

-   The Linux host firewall (UFW or firewalld, if used).
-   Your cloud provider's security group or network firewall.

Do not open unrelated ports. Certificate validation may require
additional access depending on the selected ACME challenge.

## IPv6 outbound behavior

The server configuration sets the Hysteria `direct` outbound to IPv6
mode (`mode: 6`). This directs that outbound traffic to use IPv6.

This setting does **not** provide IPv6 connectivity to a server or
network that has no working IPv6 route. Verify IPv6 routing, DNS
resolution, and upstream connectivity separately.

## Security notes

-   Treat the generated client URI, authentication password, and
    obfuscation password as secrets.
-   Do not publish `/etc/hysteria/config.yaml`, private keys,
    certificates containing private key material, or generated
    credentials.
-   Restrict access to the server and keep the operating system and
    Hysteria installation updated.
-   Confirm that the UDP port is permitted by your cloud firewall and
    host firewall.
-   A self-signed certificate requires appropriate client-side trust
    configuration. Do not disable certificate verification casually.
-   Run the script only after reviewing its contents and understanding
    the changes it makes.

## Troubleshooting

-   **No public IPv6 detected:** Check that the VPS has an assigned
    global IPv6 address and a working IPv6 default route.
-   **Installation source unreachable:** Check DNS and IPv6
    connectivity. An IPv6-only VPS may need provider-supported IPv6
    access or DNS64/NAT64.
-   **ACME issuance fails:** Check the domain's `AAAA` record, challenge
    reachability, and firewall/security-group rules.
-   **Client cannot connect:** Confirm the server service is active, the
    configured UDP port is open, and the client URI matches the server
    configuration.
-   **IPv4 is still used by other system processes:** The IPv6 mode
    described here applies to the Hysteria `direct` outbound; it is not
    a system-wide IPv6 enforcement mechanism.

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE).

------------------------------------------------------------------------

## 简体中文

一个用于部署 **Hysteria 2 IPv6-only 出站** 的 Bash 自动化脚本。

> **项目提示：**
> 正式使用前，请先检查脚本内容，并在自己的服务器环境中测试。不同 Linux
> 发行版和云厂商的命令、证书签发及防火墙行为可能有所不同。

### 功能特性

-   检查是否以 root 权限运行。
-   支持通过 `apt`、`dnf` 或 `yum` 安装依赖。
-   自动检测服务器公网 IPv6；检测失败时尝试从本机网卡地址获取。
-   检查 Hysteria 安装源的连通性。
-   使用 Hysteria 官方安装脚本安装或更新 Hysteria 2。
-   交互配置以下项目：
    -   UDP 监听端口
    -   ACME 证书或自签名 ECDSA 证书
    -   TLS SNI / 服务端名称
    -   认证密码
    -   Salamander 混淆
    -   Masquerade 伪装 URL
-   将 `direct` 出站设置为 IPv6 模式（`mode: 6`）。
-   调整 UDP Socket 缓冲区。
-   检测到 UFW 或 firewalld 时尝试配置防火墙。
-   启用并启动 `hysteria-server.service`。
-   部署完成后输出客户端连接 URI。

### 环境要求

-   使用 `apt`、`dnf` 或 `yum` 的 Linux 服务器。
-   root 权限。
-   可用的 IPv6 网络和 DNS 解析。
-   能够访问 Hysteria 安装源。
-   一个可用的 UDP 端口。

### ACME 证书注意事项

如果选择 ACME 自动申请证书：

1.  需要拥有或控制一个域名。
2.  将域名的 `AAAA` 记录解析到服务器公网 IPv6 地址。
3.  确保证书验证方式所需的网络流量能够到达服务器。
4.  检查云安全组和系统防火墙规则。

如果服务器只有 IPv6，而安装源或证书服务无法通过 IPv6
访问，则需要服务商提供兼容的 IPv6 访问能力，或配置可用的 DNS64/NAT64
网络。

### 安装方法

将 `deploy.sh` 提交到仓库 `main` 分支后，可以执行：

``` bash
curl -fL -o deploy.sh https://raw.githubusercontent.com/lanjiangqaq/Hysteria2-IPv6-Deploy/main/deploy.sh
chmod +x deploy.sh
sudo ./deploy.sh
```

也可以直接运行：

``` bash
bash <(curl -fsSL https://raw.githubusercontent.com/lanjiangqaq/Hysteria2-IPv6-Deploy/main/deploy.sh)
```

执行前请先检查脚本内容。以上命令假设脚本文件位于仓库 `main`
分支根目录，文件名为 `deploy.sh`。

### 防火墙与云安全组

请在以下位置放行安装时选择的 UDP 端口：

-   Linux 系统防火墙（如使用 UFW 或 firewalld）。
-   云厂商安全组或网络防火墙。

不要开放无关端口。根据所选 ACME
验证方式，证书验证可能还需要额外的网络访问条件。

### IPv6 出站说明

脚本会将 Hysteria 的 `direct` 出站设置为 IPv6
模式（`mode: 6`），使该出站通过 IPv6 发送流量。

这项设置**不能**让没有 IPv6 路由的服务器或网络自动获得 IPv6
能力。请单独检查 IPv6 路由、DNS 解析和上游网络连通性。

### 安全提示

-   客户端 URI、认证密码和混淆密码都属于敏感信息，请妥善保管。
-   不要公开
    `/etc/hysteria/config.yaml`、私钥或包含私钥内容的证书文件，也不要公开生成的账号凭据。
-   限制服务器访问权限，并及时更新系统和 Hysteria。
-   确认云防火墙和系统防火墙均已放行正确的 UDP 端口。
-   使用自签名证书时，需要在客户端正确配置证书信任；不要随意关闭证书验证。
-   执行脚本前，请阅读脚本并了解它将对系统进行的修改。

### 常见问题

-   **检测不到公网 IPv6：** 检查 VPS 是否分配了 Global IPv6 地址，以及
    IPv6 默认路由是否正常。
-   **无法访问安装源：** 检查 DNS 和 IPv6 连通性。纯 IPv6 VPS
    可能需要服务商提供 IPv6 访问能力或 DNS64/NAT64。
-   **ACME 申请失败：** 检查域名 `AAAA`
    记录、验证流量是否可达，以及防火墙和安全组规则。
-   **客户端无法连接：** 检查服务状态、UDP 端口放行情况，以及客户端 URI
    是否与服务端配置一致。
-   **其他程序仍使用 IPv4：** 这里的 IPv6 模式只针对 Hysteria 的
    `direct` 出站，并不代表整个系统都强制使用 IPv6。

### 许可证

本项目采用 MIT License，详情请查看 [LICENSE](LICENSE)。
