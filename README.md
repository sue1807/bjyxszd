# 📚 五谷丰登

私人阅读记录 · 书籍管理 · 云端同步

一个为 BL 小说及其他书目打造的轻量级阅读记录与阅历统计工具，支持多用户云端同步、每日阅读打卡、仿多看排版的阅历时长看板、跨天甘特图阅读日历、书籍生命周期流转（仓库 → 计划 → 在读 → 已读 → 公共书架）以及备忘录/Word 批量导入。

---

## ✨ 功能概览

### 我的书架（`index.html`）
- **阅读记录 CRUD**：新增、编辑、删除、查看读书记录，支持开始/结束阅读日期、三维半星评分（文笔 / 情节 / 人设 → 自动换算 0~10 分及档位）、内置与自定义标签、锐评、故事梗概、读后感、封面截图压缩上传。
- **顶部双卡面板（手机端左右并排）**：
  - 左卡：同步阅历总览（脱口秀/喜人风格 6 档称号徽章、累计阅读时长、连续阅读 / 累计出勤 / 已读书目）。
  - 右卡：月度打卡热力日历（4 档暖绿时长色阶 + 满勤进度 + 点击日期筛选下方书架）。
- **快捷悬浮操作**：右下角「✓ 今日打卡」与「+ 新增记录」，支持固定当日打卡、关联在读/计划书目、阅读小结与云端同步。
- **搜索与备份**：跨库模糊搜索（同时检索书架、计划、仓库）、录入书名实时查重、草稿自动保存（localStorage）、CSV 按范围导出备份。

### 阅读阅历（`reading-stats.html`）
- **Hero 阅历档案卡**：累计阅读时长（小时/分钟）、连续阅读与最长连读、累计出勤天数、已读书目与笔记字数。
- **6 档阅历等级**：`0-50h 开放麦新人` → `50-100h 专职拍灯手` → `100-200h 熬夜炸场王` → `200-300h 个人专场选手` → `300-500h 书海大王` → `500h+ 精神状态已飞升`。
- **阅读时长柱状图**：周 / 月 / 年切换，点击柱子查看当日阅读明细与小结。
- **月度打卡热力日历 & 单书阅读时长排行**：按书名汇总阅读时长与最新小结，一键「写书评 →」自动带入书名与起止阅读日期。
- **Kindle KOReader 同步预留**：底层 `reading_sessions` 表已预留页数、来源与幂等去重键 `external_key`，后续越狱安装 KOReader 后可直接同步。

### 阅读日历 & 小说仓库（`reading-calendar.html`）
- **甘特图式跨天阅读日历**：按书目分类着色（BL小说 / 文学小说 / 非虚构 / 广播剧 / 在读 / 计划），把起止日期拉成连续高亮色条，跨周自动衔接、多书并行智能分轨；色条展示评分与档位，悬浮按有打卡时长显示 `XhYm`、老书无时长显示天数。
- **在读自动同步**：当日打卡但尚未写书评的书目自动以「在读」色条出现在日历中，写完书评入书架后自动升级为已读条。
- **书籍生命周期闭环**：`仓库（待读） → 计划 → 在读（打卡） → 已读书架 → 公共书架`，删除计划自动退回仓库。

### 公共书架（`public.html`）
- 登录后查看所有用户公开书目，按书名聚合、支持类型筛选、搜索、按评分/时间切换排序及展开锐评。

### 导入工具（`import_2025.html`）
- 支持上传 **iPhone 备忘录 Markdown（`.md` / `.txt`）**、**直接粘贴备忘录文本** 与 **幕布 Word（`.docx`）**。
- 自动识别月份、书名、作者、主角、标签、星级评分与完整未截断的故事梗概/读后感，导入前可逐条勾选并修改日期与评分，自动跳过已存在书名。

---

## 🛠 技术栈

| 层级 | 技术 |
|------|------|
| 前端 | 纯静态 HTML + CSS + Vanilla JS（无构建工具） |
| 公共层 | `common.css`（设计令牌、统一 54px 顶栏）+ `common.js`（常量与工具函数） |
| 字体 | Noto Sans SC + Noto Serif SC（`fonts.googleapis.cn`） |
| 后端 | [Supabase](https://supabase.com)（Auth + PostgreSQL + Storage `covers` + RLS） |
| 托管 | GitHub Pages（Branch: `main`） |

---

## 🗄 数据库结构（Supabase）

所有表均启用 RLS（行级安全策略），仅允许用户读写自己的记录（`spirit_records` 中 `is_public = true` 的记录对已登录用户开放公共书架有限字段只读）。

1. **`spirit_records`**（已读记录）：`id`, `user_id`, `name`, `type`, `author`, `main_characters`, `rating`, `rating_writing`, `rating_plot`, `rating_character`, `start_date`, `review_date`, `tags`, `story_summary`, `notes`, `quick_review`, `cover_url`, `is_public`, `created_at`
2. **`reading_sessions`**（云端打卡 & 阅读时长，建表脚本见 `supabase_reading_sessions.sql`）：`id`, `user_id`, `session_date`, `book_name`, `duration_minutes`, `pages_read`, `source`, `note`, `external_key`, `created_at`, `updated_at`
3. **`reading_plans`**（阅读计划）：`id`, `user_id`, `name`, `type`, `author`, `planned_start`, `tags`, `cover_url`, `created_at`
4. **`novel_warehouse`**（小说仓库）：`id`, `user_id`, `name`, `type`, `author`, `tags`, `cover_url`, `created_at`
5. **`profiles`**（用户昵称）：`id`, `nickname`, `created_at`

---

## 📁 文件结构

```
├── index.html                    # 我的书架（主应用）
├── reading-stats.html            # 阅读阅历（多看风时长统计与打卡）
├── reading-calendar.html         # 阅读日历（甘特图）与小说仓库
├── public.html                   # 公共书架
├── import_2025.html              # 批量导入工具（.md / 粘贴 / .docx）
├── common.css                    # 全站公共样式与设计令牌
├── common.js                     # 全站公共常量与工具函数
├── config.js                     # Supabase 配置
├── supabase_reading_sessions.sql # 云端打卡与时长表建表 SQL
└── README.md
```

---

*私人项目，仅供学习交流*
