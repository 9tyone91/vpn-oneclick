#!/bin/bash

# ================= Relay 中转管理 =================
# 配置: /etc/relay/conf/<port>.conf (listen/remote/base_link)
# 汇总: /etc/relay/relay.toml (realm 读取)

conf_dir=$is_conf_dir
toml=$is_config_json
relay_ip=

# 取本机公网 IPv4（Cloudflare trace，fallback ipify）
relay_public_ip() {
    [[ -n "$relay_ip" ]] && { echo "$relay_ip"; return; }
    if command -v wget >/dev/null 2>&1; then
        relay_ip=$(wget -qO- --timeout=5 https://one.one.one.one/cdn-cgi/trace 2>/dev/null | sed -n 's/^ip=//p' | head -1)
    else
        relay_ip=$(curl -s4 --max-time 5 https://one.one.one.one/cdn-cgi/trace 2>/dev/null | sed -n 's/^ip=//p' | head -1)
    fi
    [[ -z "$relay_ip" ]] && relay_ip=$(wget -qO- --timeout=5 https://api.ipify.org 2>/dev/null)
    [[ -z "$relay_ip" ]] && relay_ip=$(curl -s4 --max-time 5 https://api.ipify.org 2>/dev/null)
    echo "$relay_ip"
}

# 把原链接里的 @host:port 换成 @中转IP:监听端口，其余参数不动
relay_link_gen() {
    local base="$1" port="$2" prefix rest tail ip
    [[ -z "$base" ]] && return
    [[ "$base" != *"@"* ]] && {
        _yellow "不支持的链接格式(旧版 vmess base64)，请用新版 @host:port 格式"
        return
    }
    ip=$(relay_public_ip)
    [[ -z "$ip" ]] && {
        _red "取不到公网 IP，跳过链接生成"
        return
    }
    prefix="${base%%@*}"
    rest="${base#*@}"
    if [[ "$rest" == *"?"* ]]; then
        tail="?${rest#*\?}"
    elif [[ "$rest" == *"#"* ]]; then
        tail="#${rest#*\#}"
    else
        tail=
    fi
    echo "${prefix}@${ip}:${port}${tail}"
}

# 从 conf/*.conf 生成 relay.toml
relay_gen() {
    # 注意: base_link 也必须 local，否则 source 其它 conf 时会污染调用者的 base_link
    local f listen remote base_link found=
    mkdir -p "$conf_dir"
    {
        echo "[network]"
        echo "no_tcp = false"
        echo "use_udp = true"
        for f in "$conf_dir"/*.conf; do
            [[ -f "$f" ]] || continue
            found=1
            listen=
            remote=
            . "$f"
            echo
            echo "[[endpoints]]"
            echo "listen = \"$listen\""
            echo "remote = \"$remote\""
        done
        # realm 至少需要一个 endpoint（空配置会 panic），没有转发时给占位
        if [[ -z "$found" ]]; then
            echo
            echo "[[endpoints]]"
            echo 'listen = "127.0.0.1:65535"'
            echo 'remote = "127.0.0.1:65535"'
        fi
    } > "$toml"
}

relay_add() {
    local port="$1" target="$2" base_link="$3" link
    if [[ -z "$port" ]]; then
        echo -ne "监听端口 [443]: "
        read -r port
        port=${port:-443}
    fi
    while [[ -z "$target" ]]; do
        echo -ne "目标 host:port (必填, 如 1.2.3.4:443): "
        read -r target
    done
    [[ "$port" =~ ^[0-9]+$ ]] || { _red "端口不合法"; return 1; }
    [[ "$target" == *:* ]] || { _red "目标格式应为 host:port"; return 1; }
    [[ -f "$conf_dir/$port.conf" ]] && { _yellow "端口 $port 已存在"; return 1; }
    [[ -z "$base_link" ]] && { echo -ne "粘贴原 REALITY 链接 (回车跳过, 只加转发不出链接): "; read -r base_link; }
    cat > "$conf_dir/$port.conf" <<CONF
listen="[::]:$port"
remote="$target"
base_link='$base_link'
CONF
    relay_gen
    systemctl restart relay 2>/dev/null
    _green "已添加: :$port -> $target"
    if [[ -n "$base_link" ]]; then
        link=$(relay_link_gen "$base_link" "$port")
        if [[ -n "$link" ]]; then
            echo "──────────────── 客户端链接 ────────────────"
            echo "$link"
            echo "──────────────────────────────────────────"
        fi
    fi
}

relay_del() {
    local port="$1"
    [[ -z "$port" ]] && { echo -ne "要删除的端口: "; read -r port; }
    [[ -f "$conf_dir/$port.conf" ]] || { _red "端口 $port 不存在"; return 1; }
    rm -f "$conf_dir/$port.conf"
    relay_gen
    systemctl restart relay 2>/dev/null
    _green "已删除: $port"
}

relay_list() {
    local f listen remote base_link found= link p
    echo "----- 当前转发 -----"
    for f in "$conf_dir"/*.conf; do
        [[ -f "$f" ]] || continue
        found=1
        listen=
        remote=
        base_link=
        . "$f"
        p=$(basename "$f" .conf)
        echo "$p  $listen -> $remote"
        if [[ -n "$base_link" ]]; then
            link=$(relay_link_gen "$base_link" "$p")
            [[ -n "$link" ]] && echo "   链接: $link"
        fi
    done
    [[ -z "$found" ]] && echo "(暂无转发)"
}

relay_link() {
    local port="$1" f listen remote base_link link
    while [[ -z "$port" ]]; do
        echo -ne "查看哪个端口的链接: "
        read -r port
    done
    f="$conf_dir/$port.conf"
    [[ -f "$f" ]] || { _red "端口 $port 不存在"; return 1; }
    listen=
    remote=
    base_link=
    . "$f"
    [[ -z "$base_link" ]] && { _yellow "这个转发没有存原链接，无法生成"; return 1; }
    link=$(relay_link_gen "$base_link" "$port")
    [[ -n "$link" ]] && echo "$link"
}

relay_manage() {
    case "$1" in
    start | stop | restart | status) systemctl "$1" relay ;;
    *) systemctl status relay --no-pager 2>/dev/null | head -5 ;;
    esac
}

relay_uninstall() {
    local r
    echo -ne "确认卸载 relay? [y/N]: "
    read -r r
    [[ "$r" == [yY] ]] || return
    systemctl stop relay 2>/dev/null
    systemctl disable relay 2>/dev/null
    rm -rf /etc/relay /var/log/relay /usr/local/bin/relay /lib/systemd/system/relay.service
    sed -i '/relay/d' /root/.bashrc 2>/dev/null
    systemctl daemon-reload
    _green "已卸载"
}

relay_menu() {
    local c
    while :; do
        echo
        echo "----- Relay 中转管理 -----"
        echo "1) 添加转发"
        echo "2) 删除转发"
        echo "3) 查看转发"
        echo "4) 查看客户端链接"
        echo "5) 运行管理"
        echo "6) 卸载"
        echo "0) 退出"
        echo -ne "请选择: "
        read -r c
        case "$c" in
        1) relay_add ;;
        2) relay_del ;;
        3) relay_list ;;
        4) relay_link ;;
        5)
            echo "1) 启动 2) 停止 3) 重启 4) 状态"
            echo -ne "请选择: "
            read -r c
            case "$c" in
            1) relay_manage start ;;
            2) relay_manage stop ;;
            3) relay_manage restart ;;
            4) relay_manage status ;;
            esac
            ;;
        6) relay_uninstall && break ;;
        0) break ;;
        esac
    done
}

relay_main() {
    case "$1" in
    add) relay_add "$2" "$3" "$4" ;;
    del) relay_del "$2" ;;
    list) relay_list ;;
    link) relay_link "$2" ;;
    start | stop | restart | status) relay_manage "$1" ;;
    uninstall) relay_uninstall ;;
    -h | --help)
        echo "用法: relay [add <port> <host:port> [原链接] | del <port> | list | link <port> | start|stop|restart|status | uninstall]"
        ;;
    '') relay_menu ;;
    *)
        echo "未知参数: $1"
        echo "用法: relay [add <port> <host:port> [原链接] | del <port> | list | link <port> | start|stop|restart|status | uninstall]"
        ;;
    esac
}
