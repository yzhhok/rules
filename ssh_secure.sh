#!/bin/bash

# 1. 检查是否为 root 用户
if [[ $EUID -ne 0 ]]; then
   echo "错误：此脚本必须以 root 权限运行 (请使用 sudo 或 root 账号)。"
   exit 1
fi

echo "开始配置 SSH 安全设置..."

SSHD_CONFIG="/etc/ssh/sshd_config"

# 2. 备份原配置文件，以防万一
BACKUP_FILE="${SSHD_CONFIG}.bak_$(date +%Y%m%d_%H%M%S)"
cp "$SSHD_CONFIG" "$BACKUP_FILE"
echo "已备份原配置文件至: $BACKUP_FILE"

# 3. 确保开启密钥登录 (PubkeyAuthentication yes)
# 使用 sed 查找并替换，如果被注释则取消注释并设置为 yes
sed -i 's/^#*PubkeyAuthentication.*/PubkeyAuthentication yes/' "$SSHD_CONFIG"

# 4. 关闭密码登录 (PasswordAuthentication no)
# 查找 PasswordAuthentication，无论是否注释，都改为 no
sed -i 's/^#*PasswordAuthentication.*/PasswordAuthentication no/' "$SSHD_CONFIG"

# 5. 重启 SSH 服务以应用更改
# 兼容不同的 Linux 发行版 (CentOS/RHEL 通常是 sshd, Debian/Ubuntu 通常是 ssh 或 sshd)
echo "正在重启 SSH 服务..."
if systemctl restart sshd 2>/dev/null || systemctl restart ssh 2>/dev/null; then
    echo -e "\n✅ 配置成功！"
    echo "密码登录已关闭，密钥登录已开启。"
    echo "请不要关闭当前终端窗口，新开一个终端尝试使用密钥登录，确认无误后再退出！"
else
    echo -e "\n❌ SSH 服务重启失败，请手动检查配置文件: $SSHD_CONFIG"
    # 尝试回滚
    cp "$BACKUP_FILE" "$SSHD_CONFIG"
    echo "已自动回滚至原配置文件。"
    systemctl restart sshd 2>/dev/null || systemctl restart ssh 2>/dev/null
    exit 1
fi
