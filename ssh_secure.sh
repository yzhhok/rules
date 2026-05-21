#!/bin/bash

# 1. 检查是否为 root 权限
if [[ $EUID -ne 0 ]]; then
   echo "错误：此脚本必须以 root 权限运行 (请使用 sudo 或 root 账号)。"
   exit 1
fi

echo "开始自动部署公钥并配置 SSH 安全设置..."

# ---------------------------------------------------------
# 新增：智能公钥部署逻辑
# ---------------------------------------------------------
# 自动检测当前用户：如果使用了 sudo，则为原用户添加公钥；如果直接是 root，则为 root 添加
TARGET_USER=${SUDO_USER:-$(whoami)}
# 获取该用户的家目录路径
TARGET_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6)

echo "正在为用户 $TARGET_USER ($TARGET_HOME) 拉取并添加 SSH 公钥..."

# 确保 .ssh 目录存在并设置正确的 700 权限
mkdir -p "$TARGET_HOME/.ssh"
chmod 700 "$TARGET_HOME/.ssh"

# 拉取公钥并写入 (如果拉取失败则直接退出，防止后续关闭密码导致彻底失联)
if curl -fs https://sshid.io/sunup >> "$TARGET_HOME/.ssh/authorized_keys"; then
    # 设置 authorized_keys 必须的 600 权限
    chmod 600 "$TARGET_HOME/.ssh/authorized_keys"
    # 确保文件所有者正确 (防止 root 创建的文件导致普通用户无法读取)
    chown -R "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/.ssh"
    echo "✅ 公钥拉取并添加成功！"
else
    echo "❌ 公钥拉取失败，请检查网络或网址 (https://sshid.io/sun23) 是否正确！"
    echo "⚠️ 为防止您被锁在服务器外，脚本已终止，未修改任何 SSH 登录设置。"
    exit 1
fi
# ---------------------------------------------------------

SSHD_CONFIG="/etc/ssh/sshd_config"

# 2. 备份原配置文件
BACKUP_FILE="${SSHD_CONFIG}.bak_$(date +%Y%m%d_%H%M%S)"
cp "$SSHD_CONFIG" "$BACKUP_FILE"
echo "已备份 SSH 配置文件至: $BACKUP_FILE"

# 3. 确保开启密钥登录
sed -i 's/^#*PubkeyAuthentication.*/PubkeyAuthentication yes/' "$SSHD_CONFIG"

# 4. 关闭密码登录
sed -i 's/^#*PasswordAuthentication.*/PasswordAuthentication no/' "$SSHD_CONFIG"

# 5. 重启 SSH 服务
echo "正在重启 SSH 服务..."
if systemctl restart sshd 2>/dev/null || systemctl restart ssh 2>/dev/null; then
    echo -e "\n🎉 终极加固完成！"
    echo "👉 1. 您的公钥已成功安装到 $TARGET_USER 账户下。"
    echo "👉 2. 密码登录已永久关闭，密钥登录已开启。"
    echo "⚠️ 请不要关闭当前终端窗口，新开一个终端尝试使用密钥登录，确认无误后再退出！"
else
    echo -e "\n❌ SSH 服务重启失败，正在尝试回滚..."
    cp "$BACKUP_FILE" "$SSHD_CONFIG"
    systemctl restart sshd 2>/dev/null || systemctl restart ssh 2>/dev/null
    echo "已回滚至原配置文件，请手动检查系统状态。"
    exit 1
fi
