# 五谷丰登 · KOReader 无线同步插件 (`wugufengdeng.koplugin`)

让越狱后的 Kindle（KOReader）在**退出书本 / 合上盖子连网后**自动静默把每日单书阅读时长与页数同步到「五谷丰登」云端阅历。

## 3 步安装指南

### 第 1 步：在 Supabase 执行同步 SQL（仅需一次）
打开 Supabase 控制台 → **SQL Editor** → 粘贴并运行仓库根目录的 `supabase_koreader_sync.sql`。

### 第 2 步：在网页端生成个人同步配置文件
1. 登录你的「五谷丰登」网站 → 进入 **阅读阅历**（`reading-stats.html`）。
2. 拉到底部找到 **Kindle 阅读抓取** 卡片 → 点击 **「无线同步配置」**。
3. 点击 **「生成同步令牌」**，然后点击 **「下载 config.lua」**。
4. 把下载好的 `config.lua` 放进 `koreader/wugufengdeng.koplugin/` 文件夹内（与 `main.lua` 同级）。

### 第 3 步：把插件文件夹拷进 Kindle
将整个 `wugufengdeng.koplugin` 文件夹（包含 `_meta.lua`、`main.lua`、`config.lua`）复制到 Kindle 的：

```text
/mnt/us/koreader/plugins/wugufengdeng.koplugin/
```
（即插数据线连电脑后看到的 `Kindle 盘符\koreader\plugins\wugufengdeng.koplugin\`）

> **今天手头没有数据线？** 也可以在 KOReader 里打开 **设置（齿轮）→ 网络 → SSH 服务器**，用电脑的 WinSCP / FileZilla 通过 Wi-Fi（SFTP）直接把文件夹传进 `/mnt/us/koreader/plugins/`。

重启一次 KOReader 后，在顶部菜单 **工具（扳手图标）→ 五谷丰登同步** 里即可看到菜单。

## 日常使用说明
- **自动静默同步（默认开启）**：每次关闭/退出一本书后延迟 1.5 秒自动静默上传，不卡顿、不弹窗；如果离线或直接合上盖子休眠，会在下次连上 Wi-Fi 时自动补传。
- **不会重复累加**：同一本书同一天反复看、反复同步，只会按 `external_key` 自动覆盖更新为当日最新总时长。
- **不会覆盖你的书评或备注**：在网页端补充的笔记和书评不会被 Kindle 同步冲掉。
