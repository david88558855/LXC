#!/bin/bash
# Reinstall Any LXC VPS to Alpine Linux
# Author: Lloyd@nodeseek.com
# WARNING: A fresh system will be installed and all old data will be wiped.
# License: GPLv3; Partly based on https://gist.github.com/trimsj/c1fefd650b5f49ceb8f3efc1b6a1404d
# Modified: LXC only, Alpine only; rootfs url is asked interactively
#
# 用法:
#   ./OsMutation.sh                       # 交互式询问 rootfs 地址
#   ./OsMutation.sh <rootfs-url>          # 跳过询问
#   ROOTFS_URL=<url> ./OsMutation.sh      # 同上，通过环境变量
#
# 地址必须指向 .tar.gz 格式的 Alpine rootfs。

function print_help(){
    echo -ne "\e[1;32m"
    cat <<- EOF
                                                                                     
		 ██████╗ ███████╗███╗   ███╗██╗   ██╗████████╗ █████╗ ████████╗██╗ ██████╗ ███╗   ██╗
		██╔═══██╗██╔════╝████╗ ████║██║   ██║╚══██╔══╝██╔══██╗╚══██╔══╝██║██╔═══██╗████╗  ██║
		██║   ██║███████╗██╔████╔██║██║   ██║   ██║   ███████║   ██║   ██║██║   ██║██╔██╗ ██║
		██║   ██║╚════██║██║╚██╔╝██║██║   ██║   ██║   ██╔══██║   ██║   ██║██║   ██║██║╚██╗██║
		╚██████╔╝███████║██║ ╚═╝ ██║╚██████╔╝   ██║   ██║  ██║   ██║   ██║╚██████╔╝██║ ╚████║
		 ╚═════╝ ╚══════╝╚═╝     ╚═╝ ╚═════╝    ╚═╝   ╚═╝  ╚═╝   ╚═╝   ╚═╝ ╚═════╝ ╚═╝  ╚═══╝
                                                                                     
		将任意 LXC VPS 重装为 Alpine Linux;
		[警告] 将安装全新系统，所有旧数据都会被清空!
		Author: Lloyd@nodeseek.com
	EOF
    echo -ne "\e[m"
}

function read_virt_tech(){
    cttype=$(virt-what | sed -n 1p)
    if [[ $cttype == "lxc" ]]; then
        echo -e '\e[1;33m容器类型: lxc\e[m'
    else
        echo -e "\e[1;31m错误: 本脚本仅支持 LXC 容器 (检测到: ${cttype:-未知})。\e[m"
        exit 1
    fi
}

# yes/no 询问；直接回车取默认值。返回 0 表示 yes，返回 1 表示 no。
function confirm(){
    local prompt="$1" default="${2:-no}" ans
    while :; do
        echo -ne "\e[1;33m${prompt} (yes/no) [直接回车默认为 ${default}]:\e[m"
        read ans < /dev/tty
        case "$ans" in
            "")                        ans="$default" ;;
            yes|y|Y|YES|Yes|是)        ans='yes' ;;
            no|n|N|NO|No|否)           ans='no' ;;
            *) echo -e "\e[1;31m请输入 yes 或 no。\e[m"; continue ;;
        esac
        if [ "$ans" == 'yes' ]; then
            return 0
        else
            return 1
        fi
    done
}

function install(){
    if [ -n "$(command -v apt)" ] ; then
        cmd1="apt-get"
        cmd2="apt-get install -y"
    elif [ -n "$(command -v yum)" ] ; then
        cmd1="yum"
        cmd2="yum install -y"
    elif [ -n "$(command -v dnf)" ] ; then
        cmd1="dnf"
        cmd2="dnf install -y"
    elif [ -n "$(command -v apk)" ] ; then
        cmd1="apk"
        cmd2="apk add"
    else
        echo "错误: 不支持的操作系统"
        exit 1
    fi
    $cmd1 update
    $cmd2 "$@"
}

# Rootfs url; preset it via $1 or the ROOTFS_URL env var to skip the prompt
ROOTFS_URL="${ROOTFS_URL:-$1}"

function host_arch(){
    case "$(uname -m)" in
        x86_64|amd64)  echo "x86_64" ;;
        aarch64|arm64) echo "aarch64" ;;
        *)             uname -m ;;
    esac
}

function url_arch(){
    case "$1" in
        *x86_64*|*amd64*)  echo "x86_64" ;;
        *aarch64*|*arm64*) echo "aarch64" ;;
        *)                 echo "" ;;
    esac
}

function read_rootfs_url(){
    local now want
    now=$(host_arch)

    echo -e "\e[1;33m本机架构: $(uname -m) (${now})\e[m"
    cat <<- EOF
		rootfs 格式: .tar.gz (Alpine 官方 minirootfs)
		示例:
		  https://dl-cdn.alpinelinux.org/alpine/v3.25/releases/x86_64/alpine-minirootfs-3.25.0-x86_64.tar.gz
	EOF

    if [ -z "$ROOTFS_URL" ]; then
        while :; do
            echo -ne "\e[1;33m请输入 rootfs 下载地址:\e[m"
            read -r ROOTFS_URL < /dev/tty
            ROOTFS_URL=$(echo "$ROOTFS_URL" | tr -d '[:space:]')
            if [ -z "$ROOTFS_URL" ]; then
                echo -e "\e[1;31m地址不能为空。\e[m"
                continue
            fi
            case "$ROOTFS_URL" in
                http://*|https://*) break ;;
                *) echo -e "\e[1;31m地址必须以 http:// 或 https:// 开头。\e[m" ;;
            esac
        done
    fi

    # 地址明显指向另一种架构时给出警告
    want=$(url_arch "$ROOTFS_URL")
    if [ -n "$want" ] && [ "$want" != "$now" ]; then
        echo -e "\e[1;31m警告: 该地址看起来是 ${want} 架构，但本机是 ${now}。\e[m"
        confirm "是否继续?" no || exit 1
    fi

    # 只能解压 gzip 归档
    case "${ROOTFS_URL%%\?*}" in
        *.tar.gz|*.tgz) ;;
        *)
            echo -e "\e[1;31m警告: 该地址不以 .tar.gz 结尾，而本脚本仅支持 gzip 格式的 rootfs。\e[m"
            confirm "是否继续?" no || exit 1
            ;;
    esac

    echo -e "\e[1;33m已确认 rootfs 地址: ${ROOTFS_URL}\e[m"
}

function download_rootfs(){
    cd /
    mkdir /x || {
        echo -e "\e[1;31m错误: /x 已存在，请先删除后重试。\e[m"
        exit 1
    }

    echo -e "\e[1;33m下载源: ${ROOTFS_URL}\e[m"
    if ! wget -q -O /x/rootfs.tar.gz "$ROOTFS_URL" ; then
        echo -e "\e[1;31m错误: rootfs 下载失败，已中止，旧系统未被改动。\e[m"
        rm -rf /x
        exit 1
    fi

    if [ ! -s /x/rootfs.tar.gz ] ; then
        echo -e "\e[1;31m错误: 下载到的 rootfs 为空，已中止，旧系统未被改动。\e[m"
        rm -rf /x
        exit 1
    fi

    # Alpine 官方 minirootfs 是 gzip 归档
    if ! tar -C /x -xzvf /x/rootfs.tar.gz ; then
        echo -e "\e[1;31m错误: rootfs 解压失败 (不是有效的 .tar.gz)，已中止，旧系统未被改动。\e[m"
        rm -rf /x
        exit 1
    fi
    rm -f /x/rootfs.tar.gz

    # 完整性校验: 绝不在一个损坏的 rootfs 之上抹掉旧系统
    local f
    for f in /x/etc/passwd /x/etc/shadow ; do
        if [ ! -e "$f" ] ; then
            echo -e "\e[1;31m错误: 解压出的 rootfs 不完整 (缺少 ${f})，已中止，旧系统未被改动。\e[m"
            rm -rf /x
            exit 1
        fi
    done
    if [ ! -d /x/bin ] && [ ! -d /x/usr/bin ] ; then
        echo -e "\e[1;31m错误: 解压出的 rootfs 缺少 /bin 和 /usr/bin，已中止，旧系统未被改动。\e[m"
        rm -rf /x
        exit 1
    fi

    # 本脚本只重装 Alpine，趁旧系统还完好时拒绝其他系统
    if [ ! -f /x/etc/alpine-release ] && ! grep -qi '^ID=alpine' /x/etc/os-release 2> /dev/null ; then
        echo -e "\e[1;31m错误: 该 rootfs 不是 Alpine Linux，已中止，旧系统未被改动。\e[m"
        echo -e "\e[1;31m请使用 Alpine rootfs，例如 https://dl-cdn.alpinelinux.org/alpine/v3.25/releases/x86_64/alpine-minirootfs-3.25.0-x86_64.tar.gz\e[m"
        rm -rf /x
        exit 1
    fi
    if [ ! -x /x/sbin/apk ] ; then
        echo -e "\e[1;31m错误: 该 Alpine rootfs 缺少 /sbin/apk，已中止，旧系统未被改动。\e[m"
        rm -rf /x
        exit 1
    fi
}


function migrate_configuration(){
    # save root password and ssh directory
    sed -i '/^root:/d' /x/etc/shadow
    grep '^root:' /etc/shadow >> /x/etc/shadow
    [ -d /root/.ssh ] && cp -a /root/.ssh /x/root/

    # save network configuration
    dev=$(awk '$2 == 00000000 { print $1 }' /proc/net/route)
    [ -d /x/etc/network/ ] || mkdir -p /x/etc/network/
    ipaddr_with_mask=$(ip addr show dev $dev | sed -nE '/global/s/.*inet (.+) brd.*$/\1/p' | head -n 1)
    hostname=$(hostname)
    route_part="$(ip route show default 0.0.0.0/0 | sed -E 's/^(.*dev [^ ]+).*$/\1/')"
    gateway_line="up ip route add $route_part"

    # manual save network
    if [ -f /etc/network/interfaces ] && grep static /etc/network/interfaces > /dev/null ; then
        cp -rf /etc/network/interfaces /x/etc/network/interfaces
    else
        cat > /x/etc/network/interfaces <<- EOF
			auto lo
			iface lo inet loopback

			auto $dev
			iface $dev inet static
			address $ipaddr_with_mask
			$gateway_line

			hostname $hostname
		EOF
    fi

    # Alpine minirootfs ships no resolv.conf, so this must not fail
    rm -f /x/etc/resolv.conf
	cat > /x/etc/resolv.conf <<- EOF
		nameserver 8.8.8.8
		nameserver 2001:4860:4860::8888
	EOF
}

function install_requirement(){
    # prevent no access on ipv6 only vps: probe the host the rootfs comes from
    local host="${ROOTFS_URL#*://}"
    host="${host%%/*}"
    host="${host%%:*}"
    [ -n "$host" ] && { ping -c 3 "$host" || echo "nameserver 2a00:1098:2c::1"  >  /etc/resolv.conf ; }

    if [ -n "$(command -v apk)" ] ; then
        install curl sed gawk wget gzip tar virt-what
    else
        install curl sed gawk wget gzip virt-what
    fi
}

# replace_os needs a shell inside the new rootfs; make sure one usable exists.
# curl is installed in the same step so the finished system has it ready to use.
function chroot_run(){
    if [ ! -x /x/bin/bash ] || [ ! -x /x/usr/bin/curl ] ; then
        if [ -x /x/sbin/apk ] ; then
            chroot "/x/" sh -c "apk add bash curl" || true
        fi
    fi
    if [ -x /x/bin/bash ] ; then
        chroot "/x/" /bin/bash -c "$*"
    else
        chroot "/x/" /bin/sh -c "$*"
    fi
}

function replace_os(){
    mkdir /x/oldroot
    mount --bind / /x/oldroot
    chroot_run 'cd /oldroot; '`
        `'rm -rf $(ls /oldroot | grep -vE "(^dev|^proc|^sys|^run|^x)") ; '`
        `'cd /; '`
        `'mv -f $(ls / | grep -vE "(^dev|^proc|^sys|^run|^oldroot)") /oldroot'
    umount /x/oldroot
}

function post_install(){
    export PATH="/usr/sbin:/usr/bin:/sbin:/bin"

    # The target is always Alpine Linux; download_rootfs already refused
    # anything else before the old system was replaced.
    # A minirootfs ships no init system, so alpine-base (openrc plus the
    # busybox-*-openrc init scripts) is required before any rc-update call.
    # curl is installed here as well, so the new system can use it right away.
    install openssh bash curl alpine-base ifupdown-ng
    rc-update add sshd default
    rc-update add mdev sysinit
    rc-update add devfs sysinit
    rc-update add networking default
    [ -f /etc/init.d/networking ] && sed -i 's/--auto/-a/' /etc/init.d/networking # fix bug in networking script of lxc

    if [ -f /etc/ssh/sshd_config ] ; then
        echo PermitRootLogin yes >> /etc/ssh/sshd_config
    fi

    # make sure bash and curl really landed in the new system
    for c in bash curl ; do
        if command -v "$c" > /dev/null 2>&1 ; then
            echo -e "\e[1;32m已就绪: ${c} -> $(command -v "$c")\e[m"
        else
            echo -e "\e[1;31m警告: 新系统中未找到 ${c}，请手动执行 apk add ${c}\e[m"
        fi
    done

    rm -rf /x
    sync
    confirm "现在重启?" yes && reboot -f
}

function main(){
    print_help

    # 读地址不需要任何工具，且安装依赖时要探测该域名
    read_rootfs_url

    echo -e '\e[1;32m安装依赖...\e[m'
    install_requirement
    read_virt_tech

    echo -e '\e[1;32m下载 rootfs...\e[m'
    download_rootfs
    echo -e '\e[1;32m迁移配置...\e[m'
    migrate_configuration
    echo -e '\e[1;32m替换系统文件...\e[m'
    replace_os
    echo -e '\e[1;32m收尾处理...\e[m'
    post_install
}

main "$@" 2>&1 | tee reinstall.log
