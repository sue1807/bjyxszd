# 📚 五谷丰登

私人阅读记录 · 书籍管理 · 云端同步

一个为 BL 小说及其他书目打造的轻量级阅读记录工具，支持完整书籍生命周期管理（仓库→计划→记录→分享）、日历可视化、月度满勤打卡等功能。

---

## ✨ 功能概览

### 我的书架（index.html）

- **阅读记录 CRUD**：新增、编辑、删除、查看读书记录
- **书目类型**：BL小说 ❤️ · 文学小说 💚 · 非虚构书籍 💛 · 广播剧 🎧
- **三维评分**：文笔 / 情节 / 人设（0~5星，支持半星），自动综合评分（0~10）
- **标签系统**：19个内置标签 + 自定义标签，按类型分组
- **字段**：书名、类型、开始/结束阅读日期、作者、主角、标签、评分、锐评、故事梗概、读后感、封面截图
- **草稿自动保存**（localStorage，关闭后可恢复）
- **搜索**：书名 / 标签 / 笔记 / 作者 / 主角全文模糊搜索
- **跨库搜索**：同时搜索记录、计划、仓库，自动跳转对应页面
- **分页**：每页 10 条，支持按日期/月份/类型筛选
- **👁 公开标记**：可选公开到公共书架，显示眼睛图标

#### 统计面板

- 本月记录数 / 累计书写字数（KPI 行）
- **月度满勤金币**：12个月份圆形显示，满勤（全月每天被 start_date~review_date 覆盖）亮 🌸，当月显示时间进度液态填充，可左右切换年份，副标题"谁是勤劳小蜜蜂"
- 书目类型分布（按数量排序，两列显示）
- 统计面板与日历面板等高（`aspect-ratio: 1/1` 固定正方形）

#### 日历视图

- 当月有记录日期高亮（红/黄/绿三色，相邻书不同色）
- 点击日期按日期筛选记录列表
- `✦` 表示已读记录，`▸` 表示阅读计划
- 日期格有淡淡井字格线（`box-shadow: inset 0 0 0 0.5px rgba(180,140,130,0.2)`）
- 左右导航箭头：无背景色，❮ ❯ 图标，字号 13px

---

### 阅读日历（reading-calendar.html）

- **月度日历**：日历格子显示当月记录（`✦`）和计划（`▸`），书名最多显示 2 行
- **阅读计划管理**：新增、编辑、删除阅读计划，点击 `已读→去记录` 转为正式记录
- **小说仓库**：管理待读书单，一键发起计划，一键标记已读，书名允许换行全量显示
- **三个视图**：日历 / 计划列表 / 仓库列表

#### 书籍生命周期流转

```
仓库（待读书单）
  ↓ 未读→去计划（预填表单，自动删除仓库条目）
计划（阅读计划）
  ↓ 已读→去记录（跳转 index.html，预填数据，自动删除计划）
记录（已读书架）
  ↓ 可选公开
公共书架
```

**逆向规则**：删除计划时，若仓库无同名则自动回写仓库

---

### 公共书架（public.html）

- 展示所有用户公开的书目，按书名合并
- 每本书下展示各位用户的评分、标签、日期、快速评论
- 支持书名搜索、类型筛选（❤️💚💛🎧）、评分/时间排序
- 分页加载

---

### 导入工具（import_2025.html）

- 上传 `.docx` 文件，自动解析阅读记录
- 自动提取标签（匹配 19 种关键词库）
- 自动识别月份、书名、作者、星级评分
- 预览表格后批量导入到 Supabase

---

## 🗄 数据库结构

### `spirit_records`（已读记录）

| 字段 | 类型 | 说明 |
|------|------|------|
| id | uuid | 主键 |
| user_id | uuid | 关联用户 |
| name | text | 书名 |
| type | text | 类型 |
| author | text | 作者 |
| main_characters | text | 主角（x号分隔） |
| rating | numeric | 综合评分 0-10 |
| rating_writing | numeric | 文笔评分 |
| rating_plot | numeric | 情节评分 |
| rating_character | numeric | 人设评分 |
| start_date | date | 开始阅读日期 |
| review_date | date | 完成日期（日历依据） |
| tags | text[] | 标签数组 |
| story_summary | text | 故事梗概 |
| notes | text | 读后感 |
| personal_review | text | 锐评 |
| quick_review | text | 公开书架摘要 |
| cover_url | text | 封面图 URL |
| is_public | boolean | 是否公开 |
| created_at | timestamptz | 创建时间 |

### `reading_plans`（阅读计划）

| 字段 | 类型 | 说明 |
|------|------|------|
| id | uuid | 主键 |
| user_id | uuid | 关联用户 |
| name | text | 书名 |
| type | text | 类型 |
| author | text | 作者 |
| planned_start | date | 计划开始日期 |
| tags | text[] | 标签 |
| cover_url | text | 封面图 URL |
| created_at | timestamptz | 创建时间 |

### `novel_warehouse`（小说仓库）

| 字段 | 类型 | 说明 |
|------|------|------|
| id | uuid | 主键 |
| user_id | uuid | 关联用户 |
| name | text | 书名 |
| type | text | 类型 |
| author | text | 作者 |
| tags | text[] | 标签 |
| cover_url | text | 封面图 URL |
| created_at | timestamptz | 创建时间 |

### `profiles`（用户档案）

| 字段 | 类型 | 说明 |
|------|------|------|
| id | uuid | 关联 auth.users |
| nickname | text | 显示昵称 |
| created_at | timestamptz | 创建时间 |

### Storage 桶

- **covers**：书籍封面图片，路径 `{user_id}/plan_{timestamp}.jpg`
- 超过 500KB 自动压缩（最大宽度 1600px，质量 0.82）

---

## 🔄 核心业务规则

| 规则 | 说明 |
|------|------|
| **自动查重** | 新增时跨三库搜索同名，显示警告提示 |
| **自动清理** | 加载时删除冗余数据（有记录→删计划，有计划/记录→删仓库） |
| **计划回写** | 删除计划时，若仓库无同名则自动回写仓库 |
| **月度满勤** | 全月每天都在某条记录的 start_date~review_date 范围内才算满勤（🌸） |
| **日历颜色** | 红/黄/绿三色轮换，相邻书不同色 |
| **标签继承** | 仓库→计划→记录逐级保留标签 |
| **数据隔离** | 所有表启用 RLS，用户只能操作自己的数据 |
| **登录稳定** | onAuthStateChange 只响应 SIGNED_OUT/SIGNED_IN，忽略 TOKEN_REFRESHED |

---

## 🎨 设计系统

```css
--bg: #f7f3ee          /* 米白背景（所有面板/卡片/弹窗统一用此色，无纯白） */
--accent: #c9847a      /* 玫瑰棕主题色 */
--accent-deep: #b06b62
--accent-light: #f2d0cc
--text: #3d2f2d
--muted: #a08880
--line: #ead8d0
--soft: #fdf7f5        /* 仅用于 hover 状态 */
```

**原则：全站无纯白（#fff），所有卡片/面板/弹窗/搜索框/按钮背景统一为 `--bg`**

响应式断点：560px / 480px / 380px

---

## 📐 布局关键规则

| 区域 | 规则 |
|------|------|
| **仪表盘双面板** | `aspect-ratio: 1/1` 固定正方形，`overflow: hidden` |
| **日历格** | `aspect-ratio: 1/0.84`（略扁，适配6行月份不溢出正方形） |
| **书架列表行** | `padding: 10px 10px`（加高，方便点击编辑/查看按钮） |
| **标签chip** | `font-size: 10px; padding: 2px 7px`（紧凑小标签） |
| **日历导航箭头** | 无背景，❮ ❯ 符号，`font-size: 13px` |
| **日期格网格线** | `box-shadow: inset 0 0 0 0.5px rgba(180,140,130,0.2)` |
| **页面横向滚动** | `html, body { overflow-x: hidden; max-width: 100vw; }` |
| **头部导航按钮** | 2字换行：`白<br>鹿`，`white-space: normal` |
| **iOS 日期输入框** | `min-height: 38px; -webkit-appearance: none` |

---

## 🛠 技术栈

| 层级 | 技术 |
|------|------|
| 前端 | 纯静态 HTML + Vanilla JS（无框架） |
| 数据库 | Supabase（PostgreSQL + RLS） |
| 存储 | Supabase Storage（covers 桶） |
| 托管 | GitHub Pages |
| 字体 | Noto Sans SC 300/400/500/700 |
| PWA | manifest.json + Service Worker |

---

## 📁 文件结构

```
├── index.html            # 我的书架（主应用）
├── reading-calendar.html # 阅读日历 + 计划 + 仓库
├── public.html           # 公共书架
├── import_2025.html      # Word 批量导入工具
├── manifest.json         # PWA 配置
├── sw.js                 # Service Worker
├── icon-192.png          # PWA 图标
├── icon-512.png          # PWA 图标
└── README.md
```

---

## 🖥 各页面主要 CSS 类速查

### index.html

| 类名 | 说明 |
|------|------|
| `.auth-card` | 登录卡片 |
| `.dashboard-row` | 仪表盘双面板行 |
| `.panel` | 通用面板（正方形，`--bg` 底色） |
| `#statsPanel` | 左：统计面板（满勤金币+类型分布） |
| `#calPanel` | 右：日历面板 |
| `.cal-nav-btn` | 日历月份切换箭头 |
| `.cal-day` | 日历日期格（有井字格线） |
| `.list-panel` | 书架记录列表区 |
| `.record-row` | 单条记录行 |
| `.rec-title` | 书名（单行截断） |
| `.modal-wrap` | 新增/编辑弹窗容器 |
| `.modal-head` | 弹窗头部（sticky） |
| `.tag-chip` | 标签选择chip |
| `.action-sheet` | 底部操作菜单 |
| `.page-btn` | 分页按钮 |
| `.user-dropdown` | 用户下拉菜单 |

### reading-calendar.html

| 类名 | 说明 |
|------|------|
| `.cal-card` | 主卡片容器 |
| `.month-nav` | 月份导航栏 |
| `.cal-cell` | 日历格（背景 `--bg`） |
| `.book-bar` | 日历格内书目条（名称最多2行） |
| `.bar-name` | 书名（`-webkit-line-clamp: 2`） |
| `.wh-row` | 仓库列表行 |
| `.wh-row-name` | 仓库书名（允许换行） |
| `.modal-wrap` | 弹窗容器 |
| `.tag-chip` | 标签chip |

### public.html

| 类名 | 说明 |
|------|------|
| `#searchInput` | 搜索框 |
| `.filter-chip` | 类型筛选chip |
| `.list-panel` | 公共书架列表区 |
| `.page-btn` | 分页按钮 |

---

## 📱 PWA 安装

支持添加到手机主屏幕作为 App 使用：

- **iOS（Safari）**：底部分享按钮 → 添加到主屏幕
- **Android（Chrome）**：浏览器提示安装 / 菜单 → 添加到主屏幕

---

## 🚀 部署

1. Fork 或 clone 本仓库
2. 在 Supabase 创建项目，建立以上四张表并配置 RLS
3. 修改各 HTML 文件顶部的 Supabase URL 和 anon key
4. 开启 GitHub Pages（Branch: main, / root）

---

*私人项目，仅供学习交流*
