#!/bin/bash

# ================= Relay 中转管理 =================
# 配置: /etc/relay/conf/<port>.conf (listen/remote)
# 汇总: /etc/relay/relay.toml (realm 读取)

conf_dir=$is_conf_dir
toml=$is_config_json

# 从 conf/*.conf 生成 relay.toml
relay_gen() {
    local f listen remote found=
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
    local port="$1" target="$2"
    [[ -z "$port" ]] && { echo -ne "监听端口 (如 443): "; read -r port; }
    [[ -z "$target" ]] && { echo -ne "目标 host:port (如 1.2.3.4:443): "; read -r target; }
    [[ "$port" =~ ^[0-9]+$ ]] || { _red "端口不合法"; return 1; }
    [[ "$target" == *:* ]] || { _red "目标格式应为 host:port"; return 1; }
    [[ -f "$conf_dir/$port.conf" ]] && { _yellow "端口 $port 已存在"; return 1; }
    cat > "$conf_dir/$port.conf" <<CONF
listen="[::]:$port"
remote="$target"
CONF
    relay_gen
    systemctl restart relay 2>/dev/null
    _green "已添加: :$port -> $target"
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
    local f listen remote found=
    echo "----- 当前转发 -----"
    for f in "$conf_dir"/*.conf; do
        [[ -f "$f" ]] || continue
        found=1
        listen=
        remote=
        . "$f"
        echo "$(basename "$f" .conf)  $listen -> $remote"
    done
    [[ -z "$found" ]] && echo "(暂无转发)"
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
        echo "4) 运行管理"
        echo "5) 卸载"
        echo "0) 退出"
        echo -ne "请选择: "
        read -r c
        case "$c" in
        1) relay_add ;;
        2) relay_del ;;
        3) relay_list ;;
        4)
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
        5) relay_uninstall && break ;;
        0) break ;;
        esac
    done
}

relay_main() {
    case "$1" in
    add) relay_add "$2" "$3" ;;
    del) relay_del "$2" ;;
    list) relay_list ;;
    start | stop | restart | status) relay_manage "$1" ;;
    uninstall) relay_uninstall ;;
    -h | --help)
        echo "用法: relay [add <port> <host:port> | del <port> | list | start|stop|restart|status | uninstall]"
        ;;
    '') relay_menu ;;
    *)
        echo "未知参数: $1"
        echo "用法: relay [add <port> <host:port> | del <port> | list | start|stop|restart|status | uninstall]"
        ;;
    esac
}
