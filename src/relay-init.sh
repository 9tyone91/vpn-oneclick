#!/bin/bash

author=9tyone91

red='\e[31m'
yellow='\e[33m'
green='\e[92m'
none='\e[0m'

_green() { echo -e "${green}$*${none}"; }
_red() { echo -e "${red}$*${none}"; }
_yellow() { echo -e "${yellow}$*${none}"; }

is_core=relay
is_core_name=Realm
is_core_dir=/etc/relay
is_core_bin=$is_core_dir/bin/realm
is_conf_dir=$is_core_dir/conf
is_log_dir=/var/log/relay
is_sh_bin=/usr/local/bin/relay
is_sh_dir=$is_core_dir/sh
is_config_json=$is_core_dir/relay.toml

load() {
    . "$is_sh_dir/src/$1"
}

load relay-core.sh
relay_main $args
