# LXC
 LXC 系统 重装脚本
## 一键下载并执行

> 注意：执行远程脚本前请先审查脚本内容，确保来源可信。

### 使用 wget

```bash
wget -qO- https://raw.githubusercontent.com/david88558855/LXC/main/lxc.sh | bash
```

### 使用 curl

```bash
curl -fsSL https://raw.githubusercontent.com/david88558855/LXC/main/lxc.sh | bash
```

### 需要 root 权限时

使用 wget：

```bash
wget -qO- https://raw.githubusercontent.com/david88558855/LXC/main/lxc.sh | sudo bash
```

使用 curl：

```bash
curl -fsSL https://raw.githubusercontent.com/david88558855/LXC/main/lxc.sh | sudo bash
```

### 脚本需要交互输入时

使用 wget：

```bash
bash <(wget -qO- https://raw.githubusercontent.com/david88558855/LXC/main/lxc.sh)
```

使用 curl：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/david88558855/LXC/main/lxc.sh)
```
