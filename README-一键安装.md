# 一键安装脚本（双内核可选）

一份脚本，安装时选内核：**v2ray-core** 或 **xray-core**。

## 一、包结构

```
vpn-oneclick/
├── install.sh        # 统一安装器（关键：选择内核 + 装对应内核和脚本）
├── v2ray.sh          # v2ray 入口（装 v2ray 时用）
├── xray.sh           # xray 入口（装 xray 时用）
└── src/              # 共享脚本逻辑（core-aware）
    ├── init.sh       # 按 is_core 决定内核名/仓库/路径
    ├── core.sh       # REALITY 仅在 xray 内核时启用
    └── ...
```

## 二、安装方式

### 1) 交互选择（推荐给最终用户）
```bash
bash <(curl -fsSL https://你的域名/install.sh)
```
运行后会问：
```
请选择要安装的内核:
  1) v2ray-core   经典, 通用, 兼容性好
  2) xray-core    支持 REALITY / XTLS, 抗检测更强 (推荐)
请输入 [1-2]:
```

### 2) 指定内核（适合批量/自动化）
```bash
bash <(curl -fsSL https://你的域名/install.sh) -c xray     # 装 Xray
bash <(curl -fsSL https://你的域名/install.sh) -c v2ray    # 装 v2ray
```

### 3) 本地安装（把整个目录传上去）
```bash
cd vpn-oneclick
bash install.sh -l -c xray     # 本地 + 指定内核
bash install.sh -l            # 本地 + 交互选内核
```

## 三、安装时怎么选内核（原理）

`install.sh` 里 `main()` 的顺序是：
```
pass_args  →  choose_core  →  set_core_vars  →  检查已装  →  下载安装
```
- `pass_args` 解析 `-c v2ray|xray`，存到 `core_choice`
- 没给 `-c` 就 `choose_core` 弹菜单（读 `/dev/tty`，兼容 `curl | bash`）
- `set_core_vars` 根据选择设置：
  | core_choice | is_core | 仓库 | 入口 | 路径 |
  |---|---|---|---|---|
  | xray | xray | xtls/xray-core | xray.sh | /etc/xray |
  | v2ray | v2ray | v2fly/v2ray-core | v2ray.sh | /etc/v2ray |

## 四、安装后

- 装 xray → 命令 `xray`，路径 `/etc/xray`，菜单里含 `VLESS-XTLS-uTLS-REALITY`
- 装 v2ray → 命令 `v2ray`，路径 `/etc/v2ray`，菜单里**不含** REALITY（选择逻辑自动过滤）
- 若在 v2ray 内核下强用 `add r`，会提示：`REALITY 仅支持 Xray 内核`

## 五、分发注意

网络安装时，`install.sh` 会从 `9tyone91/vpn-oneclick` 的 release 拉 `code.zip`（即本仓库的二开版）。

更新版本流程：

1. 改完代码后 `git push`
2. 重新打 `code.zip`：`zip -rq code.zip v2ray.sh xray.sh src/`
3. 到 GitHub Release 更新 `code.zip` 资产

本地安装：把 `vpn-oneclick/` 上传，`bash install.sh -l -c xray`

## 六、已验证

- 全部 13 个脚本 `bash -n` 通过
- `set_core_vars` 两内核变量正确（xray→xtls/xray-core，v2ray→v2fly/v2ray-core）
- 协议过滤：v2ray 17 项无 REALITY；xray 18 项含 REALITY（第 10 位）
- `-c XRAY` 大小写归一、非法值拒绝

---

## 七、改成你的（已应用）

- 作者：`author=9tyone91`（菜单标题会显示 `by 9tyone91`）
- 分发仓库：`is_sh_repo=9tyone91/vpn-oneclick`
- about 页：Github → `https://github.com/9tyone91`，脚本仓库 → `https://github.com/9tyone91/vpn-oneclick`
- 主菜单底部链接：改为 `https://github.com/9tyone91`
- 分享链接 remark（`#9tyone91-...`）已替换

> 若仓库名不是 `vpn-oneclick`，改两处：`install.sh` 的 `set_core_vars()` 与 `src/init.sh` 里的
> `is_sh_repo=9tyone91/<你的仓库名>`。

## 八、发布步骤（用它做一键命令）

1. 在 GitHub 建仓库：`9tyone91/vpn-oneclick`
2. 上传 `install.sh`（仓库根目录即可）
3. 新建 Release，把 `code.zip` 作为附件上传
4. 一键命令：

```bash
# 交互选择内核
bash <(curl -fsSL https://raw.githubusercontent.com/9tyone91/vpn-oneclick/main/install.sh)

# 直接指定
bash <(curl -fsSL https://raw.githubusercontent.com/9tyone91/vpn-oneclick/main/install.sh) -c xray
```

`install.sh` 会从
`https://github.com/9tyone91/vpn-oneclick/releases/latest/download/code.zip`
拉你的二开版脚本，再按选择装 Xray 或 v2ray 内核。

### 校验 code.zip
```bash
unzip -l code.zip   # 应含 v2ray.sh xray.sh src/
```

---

## 九、中转机（relay）部署

脚本现在支持第三种角色：**中转机**（realm 转发），用于"你 → 中转(线路好) → 代理服务器"。

### 安装
```bash
bash <(curl -fsSL https://raw.githubusercontent.com/9tyone91/vpn-oneclick/main/install.sh) -c relay
```
或交互选第 3 项。

安装内容：
- realm 二进制（v2.9.6 musl 静态版，兼容 Debian/Ubuntu/CentOS）
- `/usr/local/bin/relay` 管理命令
- `relay.service`（systemd）

### 添加转发
```bash
relay add 443 <目标服务器IP>:443
# 或交互
relay
```

### 管理
```bash
relay list              # 查看转发
relay del 443           # 删除
relay start|stop|restart|status
relay uninstall         # 卸载
```

### 客户端
把链接里的地址换成**中转机 IP**，端口换成中转的监听端口，其他（SNI/密钥/shortId）不变。

### 配置存储
```
/etc/relay/conf/<端口>.conf    # 每个转发一个
/etc/relay/relay.toml          # 汇总，realm 读取
```

### 添加转发并生成客户端链接

`relay add` 支持粘贴原链接，自动改写成指向中转机的链接：

```bash
relay add 443 83.147.13.151:41892
# 监听端口: 443
# 目标: 83.147.13.151:41892
# 粘贴原 REALITY 链接: vless://uuid@83.147.13.151:41892?...&sni=...&pbk=...
# → 输出: vless://uuid@<中转IP>:443?...&sni=...&pbk=...
```

- 支持 **VLESS-REALITY / SS / VMess(新版)**：只替换 `@host:port`，其余参数不动
- 中转 IP 自动取（`one.one.one.one/cdn-cgi/trace`）
- `relay list` 显示转发+链接，`relay link 443` 单独查看
- 不粘原链接也能加转发，只是不生成链接
