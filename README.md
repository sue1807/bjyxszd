# 📚 五谷丰登

私人阅读记录 · 书籍管理 · Kindle KOReader 无线同步

一个以**护眼墨水屏黑白漫画风**打造的轻量级个人阅读记录与阅历统计小站，兼容手机、电脑与 Kindle 内置浏览器。支持多用户云端同步、Kindle KOReader 自动静默同步阅读时长、阅读日/书/月/年卡生成导出、跨天甘特图阅读日历、书籍生命周期流转（仓库 → 计划 → 在读 → 已读 → 公共书架）以及备忘录/Word 批量导入。

---

## ✨ 功能概览

### 我的书架（`index.html`）
- **阅读记录管理**：新增、编辑、删除、查看读书记录，支持开始/结束阅读日期、三维半星评分（文笔 / 情节 / 人设 → 自动换算 0~10 分及档位）、内置与自定义标签、锐评、故事梗概、读后感、封面截图压缩上传。
- **顶部双卡面板（手机端左右并排）**：
  - 左卡：同步阅历总览（喜人/脱口秀风格 6 档称号、累计阅读时长、今日打卡状态胶囊、连续阅读 / 累计出勤 / 已读书目）。
  - 右卡：月度打卡热力日历（柔和灰阶时长色阶 + 满勤进度 + 点击日期筛选下方书架）。
- **搜索与备份**：跨库模糊搜索（书架 / 计划 / 仓库）、书名查重、草稿自动保存（localStorage）、CSV 按范围导出备份。

### 阅读阅历（`reading-stats.html`）
- **Hero 阅历档案卡**：累计阅读时长、绿色「今日打卡/今日已读」按钮、6 档喜人/脱口秀段位（`0-50h 开放麦新人` → `50-100h 专职拍灯手` → `100-200h 熬夜炸场王` → `200-300h 个人专场选手` → `300-500h 书海大王` → `500h+ 精神状态已飞升`）、连续阅读 / 累计出勤 / 已读书目与笔记字数。
- **Kindle 式四标签布局**：
  - **每日时长**：月历热力格（显示中文时长与 `✦` 书评星标）+ 当日阅读详情预览 + 点击弹出日票详情弹窗。
  - **阅读书籍**：近 7 日 / 本月 / 今年 / 全部排行，展示时长占比细条、分页与一键「写书评 →」。
  - **累计时长**：周期总时长/天数/日均汇总框 + 本周/本月/今年平顶墨水屏柱状图 + 点击查看明细。
  - **年报**：支持切换任意年份，合并书架已读与时长记录，展示全年核心指标、12 月阅读节奏条与全年书单（含作者、主角与评分）。
- **四合一墨水屏阅读卡（日卡 / 书卡 / 月卡 / 年卡）**：纯前端 Canvas 离线绘制高清卡片预览，支持浏览器内直接欣赏或一键保存 PNG 图片（完整展示全部书目、评分、时长、作者与角色名）。
- **KOReader 无线同步管理**：一键生成个人同步令牌（`wgfd_...`）并下载 `config.lua`，Kindle 端不存账号密码。

### Kindle KOReader 静默同步插件（`koreader/wugufengdeng.koplugin/`）
- 读取 KOReader 本地 `statistics.sqlite3`，按「日期 + 书名」聚合每日阅读分钟数与页数，自动过滤系统入门指南。
- **自动静默同步**：退书时自动上传；平时可全程开飞行模式省电看书，连上 Wi-Fi 时自动补传最近 14 天记录并按 `external_key` 幂等去重。
- **删除防复活**：云端触发器自动记录网页端手动删除过的 `external_key`（`koreader_deleted_keys`），后续同步自动跳过已删条目（换新日期再读仍正常记录）。

### 阅读日历 & 小说仓库（`reading-calendar.html`）
- **甘特图式跨天阅读日历**：把起止日期拉成连续色条（苔绿高亮「在读」），展示评分与档位，悬浮按有计时显示 `XhYm`、早年记录显示阅读天数。
- **书籍生命周期闭环**：`仓库（待读） → 计划 → 在读（打卡/同步） → 已读书架 → 公共书架`，删除计划自动退回仓库。

### 公共书架（`public.html`）& 批量导入（`import_2025.html`）
- **公共书架**：登录后浏览所有用户公开书目，支持类型筛选、搜索与排序。
- **批量导入**：支持 iPhone 备忘录 `.md`/`.txt` 上传、直接粘贴文本及幕布 `.docx` 解析，导入前可逐条核对并自动去重。

---

## 🛠 技术栈

| 层级 | 技术 |
|------|------|
| 前端 | 纯静态 HTML + CSS + Vanilla JS（无构建工具，本地打包 `vendor/supabase.min.js`，兼容 Kindle 浏览器与国内直连） |
| 公共层 | `common.css`（柔和墨水屏设计令牌、统一 54px 顶栏）+ `common.js`（公共常量与工具函数） |
| 后端 | [Supabase](https://supabase.com)（Auth + PostgreSQL + Storage `covers` + RLS + RPC） |
| 阅读器同步 | Lua 插件 `wugufengdeng.koplugin`（适配 KOReader） |
| 托管 | GitHub Pages（Branch: `main`） |

---

## 🗄 数据库结构（Supabase）

所有表均启用 RLS（行级安全策略），仅允许用户读写自己的记录（`spirit_records` 中 `is_public = true` 的记录对已登录用户开放公共书架只读）。

1. **`spirit_records`**（已读记录）：`id`, `user_id`, `name`, `type`, `author`, `main_characters`, `rating`, `rating_writing`, `rating_plot`, `rating_character`, `start_date`, `review_date`, `tags`, `story_summary`, `notes`, `quick_review`, `cover_url`, `is_public`, `created_at`
2. **`reading_sessions`**（云端打卡 & KOReader 时长，建表见 `supabase_reading_sessions.sql`）：`id`, `user_id`, `session_date`, `book_name`, `duration_minutes`, `pages_read`, `source`, `note`, `external_key`, `created_at`, `updated_at`
3. **`koreader_sync_tokens` & `koreader_deleted_keys`**（同步令牌、安全 RPC 与防复活黑名单，见 `supabase_koreader_sync.sql`）
4. **`reading_plans`**（阅读计划）& **`novel_warehouse`**（小说仓库）& **`profiles`**（用户昵称）

---

## 📁 文件结构

```
├── index.html                        # 我的书架（主应用）
├── reading-stats.html                # 阅读阅历（四标签统计 + 四合一阅读卡 + KOReader 同步配置）
├── reading-calendar.html             # 阅读日历（甘特图）与小说仓库
├── public.html                       # 公共书架
├── import_2025.html                  # 批量导入工具（.md / 粘贴 / .docx）
├── common.css                        # 全站墨水屏公共样式与设计令牌
├── common.js                         # 全站公共常量与工具函数
├── config.js                         # Supabase 配置
├── vendor/supabase.min.js            # 本地打包的 Supabase JS SDK（免外网 CDN）
├── supabase_reading_sessions.sql     # 云端打卡与时长表建表 SQL
├── supabase_koreader_sync.sql        # KOReader 同步令牌、RPC 与防复活触发器 SQL
├── koreader/wugufengdeng.koplugin/   # Kindle KOReader 自动静默同步插件（config.lua 已加入 .gitignore）
└── README.md
```

---

*私人项目，仅供学习交流*
