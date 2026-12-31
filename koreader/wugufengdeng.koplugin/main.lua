--[[--
五谷丰登 · KOReader 阅读时长自动同步插件 (wugufengdeng.koplugin)

功能：
- 读取 KOReader 本地 statistics.sqlite3，按「日期 + 书名」聚合每日阅读分钟数与页数
- 退出书本时自动静默同步（延迟 1.5 秒，确保内置统计插件先落盘、且不卡顿界面）
- 合上盖子休眠时记下待同步标记，下次亮屏连上 Wi-Fi 时自动补传
- 支持菜单中手动立即同步（最近 30 天）与全量历史同步
- 使用个人同步令牌调用 Supabase RPC，Kindle 上无需保存账号密码，按 external_key 幂等去重
]]--

local DataStorage = require("datastorage")
local InfoMessage = require("ui/widget/infomessage")
local InputDialog = require("ui/widget/inputdialog")
local LuaSettings = require("luasettings")
local NetworkMgr = require("ui/network/manager")
local SQ3 = require("lua-ljsqlite3/init")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")
local https = require("ssl.https")
local json = require("json")
local logger = require("logger")
local ltn12 = require("ltn12")
local socketutil = require("socketutil")
local _ = require("gettext")

local DEFAULT_SUPABASE_URL = "https://rytqmbvcdocwxvjymbnm.supabase.co"
local DEFAULT_SUPABASE_ANON_KEY = "sb_publishable_6b96GEM9O9IyBoxeq-JR6Q_qXfEb0u0"
local BATCH_SIZE = 150
local MIN_DAILY_SECONDS = 20

local Wugufengdeng = WidgetContainer:extend{
    name = "wugufengdeng",
    is_doc_only = false,
}

local function trim(s)
    if type(s) ~= "string" then return "" end
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function fileExists(path)
    local f = io.open(path, "rb")
    if f then
        f:close()
        return true
    end
    return false
end

local function isIgnoredSystemDoc(title)
    local t = trim(title):lower()
    if t == "" then return false end
    if t:find("koreader", 1, true) and (t:find("快速开始", 1, true) or t:find("快速入门", 1, true) or t:find("quickstart", 1, true)) then
        return true
    end
    return false
end

local function cleanBookTitle(raw)
    local t = trim(raw)
    if t == "" then return "Kindle 阅读" end
    -- Strip common ebook file extensions if metadata title fell back to filename
    t = t:gsub("%.[eE][pP][uU][bB]$", "")
    t = t:gsub("%.[tT][xX][tT]$", "")
    t = t:gsub("%.[mM][oO][bB][iI]$", "")
    t = t:gsub("%.[aA][zZ][wW]3?$", "")
    t = t:gsub("%.[pP][dD][fF]$", "")
    t = t:gsub("%.[fF][bB]2$", "")
    t = t:gsub("%.[cC][bB][zZrR]$", "")
    t = t:gsub("%.[dD][oO][cC][xX]?$", "")
    -- Strip outer Chinese book title marks because web UI wraps book names with 《》
    t = t:gsub("^《", ""):gsub("》$", "")
    t = trim(t)
    if t == "" then return "Kindle 阅读" end
    return t
end

local function payloadFingerprint(str)
    local h = 5381
    for i = 1, #str do
        h = ((h * 33) + str:byte(i)) % 2147483647
    end
    return tostring(#str) .. ":" .. tostring(h)
end

function Wugufengdeng:getPluginDir()
    local src = debug.getinfo(1, "S").source
    if type(src) == "string" then
        local dir = src:match("^@(.+)/[^/]+$")
        if dir then return dir end
    end
    return DataStorage:getFullDataDir() .. "/plugins/wugufengdeng.koplugin"
end

function Wugufengdeng:loadFileConfig()
    local cfg_path = self:getPluginDir() .. "/config.lua"
    if not fileExists(cfg_path) then
        return {}
    end
    local ok, cfg = pcall(dofile, cfg_path)
    if ok and type(cfg) == "table" then
        return cfg
    end
    logger.warn("Wugufengdeng: failed to load config.lua:", cfg)
    return {}
end

function Wugufengdeng:init()
    self.settings_path = DataStorage:getSettingsDir() .. "/wugufengdeng.lua"
    self.settings = LuaSettings:open(self.settings_path)
    self.file_cfg = self:loadFileConfig()
    self.pending_sync = false
    self._syncing = false
    self._live_progress = {}
    self._scheduled_task = function()
        self:syncSessions({ silent = true, days = 14 })
    end

    if self.ui and self.ui.menu then
        self.ui.menu:registerToMainMenu(self)
    end
end

function Wugufengdeng:getSupabaseUrl()
    local v = trim(self.settings:readSetting("supabase_url") or "")
    if v == "" then v = trim(self.file_cfg.supabase_url or "") end
    if v == "" then v = DEFAULT_SUPABASE_URL end
    return (v:gsub("/+$", ""))
end

function Wugufengdeng:getSupabaseAnonKey()
    local v = trim(self.settings:readSetting("supabase_anon_key") or "")
    if v == "" then v = trim(self.file_cfg.supabase_anon_key or "") end
    if v == "" then v = DEFAULT_SUPABASE_ANON_KEY end
    return v
end

function Wugufengdeng:getSyncToken()
    local v = trim(self.settings:readSetting("sync_token") or "")
    if v == "" then v = trim(self.file_cfg.sync_token or "") end
    return v
end

function Wugufengdeng:isAutoSyncEnabled()
    local saved = self.settings:readSetting("auto_sync_on_close")
    if saved ~= nil then return saved == true end
    if self.file_cfg.auto_sync_on_close ~= nil then
        return self.file_cfg.auto_sync_on_close == true
    end
    return true
end

function Wugufengdeng:isSilentToastEnabled()
    local saved = self.settings:readSetting("silent_toast")
    if saved ~= nil then return saved == true end
    if self.file_cfg.silent_toast ~= nil then
        return self.file_cfg.silent_toast == true
    end
    return false
end

function Wugufengdeng:hasValidConfig()
    return self:getSupabaseUrl() ~= ""
        and self:getSupabaseAnonKey() ~= ""
        and #self:getSyncToken() >= 16
end

function Wugufengdeng:saveSettings()
    self.settings:flush()
end

-- ── Lifecycle Hooks: 自动静默同步 ──

function Wugufengdeng:scheduleSilentSync(delay_sec)
    if not self:isAutoSyncEnabled() or not self:hasValidConfig() then
        return
    end
    UIManager:unschedule(self._scheduled_task)
    UIManager:scheduleIn(delay_sec or 1.5, self._scheduled_task)
end

-- 采集当前正在阅读书本的真实进度（0~100）
function Wugufengdeng:captureCurrentBookProgress()
    pcall(function()
        local ui = self.ui
        local ds = ui and ui.doc_settings
        if not ds then return end

        local summary = ds:readSetting("summary")
        local pct
        if type(summary) == "table" and summary.status == "complete" then
            pct = 100
        else
            local raw_pct = ds:readSetting("percent_finished")
            if type(raw_pct) == "number" then
                pct = math.max(0, math.min(100, math.floor(raw_pct * 100 + 0.5)))
            end
        end
        if pct == nil then return end

        local md5 = trim(tostring(ds:readSetting("partial_md5_checksum") or ""))
        local doc_props = ds:readSetting("doc_props")
        local title = type(doc_props) == "table" and cleanBookTitle(doc_props.title or "") or ""
        local fp = ui.document and ui.document.file
        local fname = type(fp) == "string" and cleanBookTitle(fp:match("([^/]+)$") or "") or ""

        if md5 ~= "" then self._live_progress["md5:" .. md5] = pct end
        if title ~= "" then self._live_progress["title:" .. title] = pct end
        if fname ~= "" then self._live_progress["title:" .. fname] = pct end
    end)
end

-- 从 KOReader 阅读历史 sidecar（metadata.*.lua）构建精确进度映射表
function Wugufengdeng:buildProgressMap()
    local map = {}
    if type(self._live_progress) == "table" then
        for k, v in pairs(self._live_progress) do
            map[k] = v
        end
    end

    pcall(function()
        local ok_rh, ReadHistory = pcall(require, "readhistory")
        local ok_ds, DocSettings = pcall(require, "docsettings")
        if not (ok_rh and ReadHistory and type(ReadHistory.hist) == "table" and ok_ds and DocSettings) then
            return
        end

        local limit = math.min(#ReadHistory.hist, 80)
        for i = 1, limit do
            local entry = ReadHistory.hist[i]
            local fp = entry and entry.file
            if type(fp) == "string" and fp ~= "" and DocSettings:hasSidecarFile(fp) then
                local ok_open, ds = pcall(DocSettings.open, DocSettings, fp)
                if ok_open and ds then
                    local summary = ds:readSetting("summary")
                    local pct
                    if type(summary) == "table" and summary.status == "complete" then
                        pct = 100
                    else
                        local raw_pct = ds:readSetting("percent_finished")
                        if type(raw_pct) == "number" then
                            pct = math.max(0, math.min(100, math.floor(raw_pct * 100 + 0.5)))
                        end
                    end
                    if pct ~= nil then
                        local md5 = trim(tostring(ds:readSetting("partial_md5_checksum") or ""))
                        local doc_props = ds:readSetting("doc_props")
                        local title = type(doc_props) == "table" and cleanBookTitle(doc_props.title or "") or ""
                        local fname = cleanBookTitle(fp:match("([^/]+)$") or "")
                        if md5 ~= "" and map["md5:" .. md5] == nil then map["md5:" .. md5] = pct end
                        if title ~= "" and map["title:" .. title] == nil then map["title:" .. title] = pct end
                        if fname ~= "" and map["title:" .. fname] == nil then map["title:" .. fname] = pct end
                    end
                end
            end
        end
    end)

    return map
end

-- 退出当前书本时触发：先抓取实时进度，再延迟 1.5s 等内置统计落盘后静默同步
function Wugufengdeng:onCloseDocument()
    self:captureCurrentBookProgress()
    if not self:isAutoSyncEnabled() or not self:hasValidConfig() then
        return
    end
    self.pending_sync = true
    self:scheduleSilentSync(1.5)
end

-- 合上保护套/休眠时只记下待同步标记（不阻塞休眠），下次唤醒连上 Wi-Fi 时自动补传
function Wugufengdeng:onSuspend()
    self:captureCurrentBookProgress()
    if self:isAutoSyncEnabled() and self:hasValidConfig() then
        self.pending_sync = true
    end
end

-- 唤醒后 Wi-Fi 重连成功时，如果有待同步的阅读记录，静默补传
function Wugufengdeng:onNetworkConnected()
    if self.pending_sync and self:isAutoSyncEnabled() and self:hasValidConfig() then
        self:scheduleSilentSync(2.0)
    end
end

function Wugufengdeng:onExit()
    UIManager:unschedule(self._scheduled_task)
end

-- ── SQLite 读取 KOReader statistics.sqlite3 ──

local function hasSqliteTable(conn, name)
    local ok, stmt = pcall(conn.prepare, conn, "SELECT name FROM sqlite_master WHERE type='table' AND name=?;")
    if not ok or not stmt then return false end
    local res = stmt:reset():bind(name):resultset("i")
    stmt:close()
    return res ~= nil and res[1] ~= nil and #res[1] > 0
end

function Wugufengdeng:readDailySessions(days)
    local db_path = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    if not fileExists(db_path) then
        return nil, "未找到 statistics.sqlite3（请先在 KOReader 中翻看几页书）"
    end

    local ok_open, conn = pcall(SQ3.open, db_path, "ro")
    if not ok_open or not conn then
        ok_open, conn = pcall(SQ3.open, db_path)
    end
    if not ok_open or not conn then
        return nil, "无法打开统计数据库：" .. tostring(conn)
    end

    pcall(conn.exec, conn, "PRAGMA busy_timeout = 3000;")

    local stat_sql
    if hasSqliteTable(conn, "page_stat_data") then
        stat_sql = [[
            SELECT
                date(p.start_time, 'unixepoch', 'localtime') AS session_date,
                COALESCE(b.title, '') AS book_title,
                COALESCE(b.md5, '') AS book_md5,
                b.id AS book_id,
                SUM(p.duration) AS total_seconds,
                COUNT(DISTINCT p.page) AS pages_read,
                COALESCE(b.pages, 0) AS book_pages,
                MAX(p.page) AS max_page
            FROM page_stat_data p
            JOIN book b ON b.id = p.id_book
            WHERE p.duration > 0
              AND p.start_time >= ?
            GROUP BY session_date, b.id
            ORDER BY session_date DESC;
        ]]
    elseif hasSqliteTable(conn, "page_stat") then
        stat_sql = [[
            SELECT
                date(p.start_time, 'unixepoch', 'localtime') AS session_date,
                COALESCE(b.title, '') AS book_title,
                COALESCE(b.md5, '') AS book_md5,
                b.id AS book_id,
                SUM(p.duration) AS total_seconds,
                COUNT(DISTINCT p.page) AS pages_read,
                COALESCE(b.pages, 0) AS book_pages,
                MAX(p.page) AS max_page
            FROM page_stat p
            JOIN book b ON b.id = p.id_book
            WHERE p.duration > 0
              AND p.start_time >= ?
            GROUP BY session_date, b.id
            ORDER BY session_date DESC;
        ]]
    else
        pcall(conn.close, conn)
        return nil, "statistics.sqlite3 中尚未生成阅读统计表"
    end

    local min_ts = 0
    if type(days) == "number" and days > 0 then
        min_ts = os.time() - (days * 86400)
    end

    local ok_q, stmt = pcall(conn.prepare, conn, stat_sql)
    if not ok_q or not stmt then
        pcall(conn.close, conn)
        return nil, "读取统计数据失败：" .. tostring(stmt)
    end

    local ok_res, res = pcall(function()
        return stmt:reset():bind(min_ts):resultset("i")
    end)
    pcall(stmt.close, stmt)
    pcall(conn.close, conn)

    if not ok_res then
        return nil, "查询统计数据出错：" .. tostring(res)
    end

    local progress_map = self:buildProgressMap()
    local merged = {}
    local order = {}
    local row_count = (res and res[1]) and #res[1] or 0

    for i = 1, row_count do
        local session_date = res[1][i]
        local raw_title = res[2][i]
        local book_md5 = trim(tostring(res[3][i] or ""))
        local book_id = tostring(res[4][i] or "")
        local total_seconds = tonumber(res[5][i]) or 0
        local pages_read = tonumber(res[6][i]) or 0
        local book_pages = tonumber(res[7][i]) or 0
        local max_page = tonumber(res[8][i]) or 0

        if type(session_date) == "string" and session_date:match("^%d%d%d%d%-%d%d%-%d%d$") and total_seconds > 0 and not isIgnoredSystemDoc(raw_title) then
            local book_name = cleanBookTitle(raw_title)
            local book_key = (book_md5 ~= "" and book_md5) or (book_name ~= "" and book_name) or ("id_" .. book_id)
            local ext_key = "koreader:" .. book_key .. ":" .. session_date

            local pct = nil
            if book_md5 ~= "" and progress_map["md5:" .. book_md5] ~= nil then
                pct = progress_map["md5:" .. book_md5]
            elseif progress_map["title:" .. book_name] ~= nil then
                pct = progress_map["title:" .. book_name]
            elseif book_pages > 0 and max_page > 0 then
                pct = math.max(1, math.min(100, math.floor((max_page / book_pages) * 100 + 0.5)))
            end

            if not merged[ext_key] then
                merged[ext_key] = {
                    session_date = session_date,
                    book_name = book_name,
                    total_seconds = total_seconds,
                    pages_read = pages_read,
                    progress_pct = pct,
                    external_key = ext_key,
                }
                table.insert(order, ext_key)
            else
                merged[ext_key].total_seconds = merged[ext_key].total_seconds + total_seconds
                merged[ext_key].pages_read = merged[ext_key].pages_read + pages_read
                if pct ~= nil and (merged[ext_key].progress_pct == nil or pct > merged[ext_key].progress_pct) then
                    merged[ext_key].progress_pct = pct
                end
            end
        end
    end

    local sessions = {}
    for _, ext_key in ipairs(order) do
        local item = merged[ext_key]
        if item.total_seconds >= MIN_DAILY_SECONDS then
            local mins = math.floor((item.total_seconds + 30) / 60)
            if mins < 1 then mins = 1 end
            if mins > 1440 then mins = 1440 end
            local row = {
                session_date = item.session_date,
                book_name = item.book_name,
                duration_minutes = mins,
                pages_read = math.max(0, math.floor(item.pages_read)),
                external_key = item.external_key,
            }
            if item.progress_pct ~= nil then
                row.progress_pct = item.progress_pct
            end
            table.insert(sessions, row)
        end
    end

    return sessions, nil
end

-- ── HTTPS 推送到 Supabase RPC ──

function Wugufengdeng:postBatch(sessions, timeout_block, timeout_total)
    local url = self:getSupabaseUrl() .. "/rest/v1/rpc/sync_koreader_sessions"
    local anon_key = self:getSupabaseAnonKey()
    local token = self:getSyncToken()

    local ok_enc, body = pcall(json.encode, {
        p_token = token,
        p_sessions = sessions,
    })
    if not ok_enc or not body then
        return false, "JSON 编码失败：" .. tostring(body)
    end

    local resp_chunks = {}
    socketutil:set_timeout(timeout_block or 8, timeout_total or 20)
    local ok_req, ret, code = pcall(https.request, {
        url = url,
        method = "POST",
        headers = {
            ["apikey"] = anon_key,
            ["Authorization"] = "Bearer " .. anon_key,
            ["Content-Type"] = "application/json",
            ["Content-Length"] = tostring(#body),
            ["Accept"] = "application/json",
        },
        source = ltn12.source.string(body),
        sink = ltn12.sink.table(resp_chunks),
    })
    socketutil:reset_timeout()

    if not ok_req then
        return false, "网络请求异常：" .. tostring(ret)
    end
    if not ret then
        return false, "网络连接失败：" .. tostring(code)
    end

    local status_num = tonumber(code)
    local resp_text = table.concat(resp_chunks)
    if status_num ~= 200 and status_num ~= 201 and status_num ~= 204 then
        if resp_text:find("INVALID_SYNC_TOKEN", 1, true) then
            return false, "同步令牌无效，请在网页端重新复制 Token"
        end
        return false, string.format("云端返回 HTTP %s：%s", tostring(code), resp_text:sub(1, 140))
    end

    local synced_n = #sessions
    local ok_dec, parsed = pcall(json.decode, resp_text)
    if ok_dec and type(parsed) == "table" and tonumber(parsed.synced) then
        synced_n = tonumber(parsed.synced)
    end
    return true, synced_n
end

function Wugufengdeng:syncSessions(opts)
    opts = opts or {}
    local silent = opts.silent == true
    local days = opts.days -- nil means all history

    if self._syncing then return end

    if not self:hasValidConfig() then
        if not silent then
            UIManager:show(InfoMessage:new{
                text = _("请先配置「五谷丰登」同步令牌（Token）。\n可在网页端「阅历统计 → Kindle 同步配置」一键生成并下载 config.lua。"),
            })
        end
        return
    end

    -- 静默模式下仅在已连 Wi-Fi 时执行，不弹任何连网提示窗
    if silent then
        local ok_net, connected = pcall(function() return NetworkMgr:isConnected() end)
        if not ok_net or not connected then
            self.pending_sync = true
            logger.dbg("Wugufengdeng: offline during silent sync, will retry when connected")
            return
        end
    end

    self._syncing = true
    local ok_run, err_run = pcall(function()
        local sessions, read_err = self:readDailySessions(days)
        if not sessions then
            self.settings:saveSetting("last_sync_status", "失败：" .. tostring(read_err))
            self:saveSettings()
            if not silent then
                UIManager:show(InfoMessage:new{ text = read_err })
            end
            return
        end

        if #sessions == 0 then
            self.pending_sync = false
            self.settings:saveSetting("last_sync_status", "暂无可同步记录（单日需满 20 秒）")
            self:saveSettings()
            if not silent then
                UIManager:show(InfoMessage:new{
                    text = _("暂无可同步的阅读记录（每本书单日累计满 20 秒后即可同步）。"),
                })
            end
            return
        end

        -- 静默模式下跳过与上次完全一致的数据，省电且减少无效请求
        local sig_ok, raw_json = pcall(json.encode, sessions)
        local sig = (sig_ok and raw_json) and payloadFingerprint(raw_json) or nil
        if silent and sig and sig == self.settings:readSetting("last_payload_sig") then
            self.pending_sync = false
            logger.dbg("Wugufengdeng: stats unchanged, skipping silent sync")
            return
        end

        local total_synced = 0
        local idx = 1
        while idx <= #sessions do
            local chunk = {}
            for j = idx, math.min(idx + BATCH_SIZE - 1, #sessions) do
                table.insert(chunk, sessions[j])
            end
            local ok_post, result = self:postBatch(chunk, silent and 6 or 12, silent and 15 or 35)
            if not ok_post then
                self.pending_sync = true
                self.settings:saveSetting("last_sync_status", "失败：" .. tostring(result))
                self:saveSettings()
                logger.warn("Wugufengdeng sync failed:", result)
                if not silent then
                    UIManager:show(InfoMessage:new{
                        text = _("同步失败：\n") .. tostring(result),
                    })
                end
                return
            end
            total_synced = total_synced + (tonumber(result) or #chunk)
            idx = idx + BATCH_SIZE
        end

        self.pending_sync = false
        local now_str = os.date("%Y-%m-%d %H:%M")
        self.settings:saveSetting("last_sync_time", now_str)
        self.settings:saveSetting("last_sync_count", total_synced)
        self.settings:saveSetting("last_sync_status", string.format("成功（%d 条）", total_synced))
        if sig and days == 14 then
            self.settings:saveSetting("last_payload_sig", sig)
        elseif days == nil then
            -- Clear cached silent fingerprint after full sync so next incremental check refreshes cleanly
            self.settings:saveSetting("last_payload_sig", nil)
        end
        self:saveSettings()

        if not silent then
            UIManager:show(InfoMessage:new{
                text = string.format(_("同步成功！\n已同步 %d 条阅读记录到「五谷丰登」。"), total_synced),
                timeout = 4,
            })
        elseif self:isSilentToastEnabled() then
            UIManager:show(InfoMessage:new{
                text = string.format(_("五谷丰登已静默同步（%d 条）"), total_synced),
                timeout = 2,
            })
        end
    end)
    self._syncing = false

    if not ok_run then
        logger.warn("Wugufengdeng unexpected error:", err_run)
        if not silent then
            UIManager:show(InfoMessage:new{
                text = _("同步出现异常：\n") .. tostring(err_run),
            })
        end
    end
end

-- ── KOReader 菜单项 ──

function Wugufengdeng:promptTokenDialog()
    local dialog
    dialog = InputDialog:new{
        title = _("设置五谷丰登同步令牌 (Token)"),
        input = self:getSyncToken(),
        input_hint = _("粘贴网页端生成的 wgfd_... 令牌"),
        buttons = {
            {
                {
                    text = _("取消"),
                    id = "close",
                    callback = function()
                        UIManager:close(dialog)
                    end,
                },
                {
                    text = _("保存"),
                    is_enter_default = true,
                    callback = function()
                        local val = trim(dialog:getInputText())
                        self.settings:saveSetting("sync_token", val)
                        self.settings:saveSetting("last_payload_sig", nil)
                        self:saveSettings()
                        UIManager:close(dialog)
                        UIManager:show(InfoMessage:new{
                            text = val ~= "" and _("同步令牌已保存！") or _("已清空手动令牌（如存在 config.lua 将回退使用它）"),
                            timeout = 3,
                        })
                    end,
                },
            },
        },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
end

function Wugufengdeng:showStatusDialog()
    local token = self:getSyncToken()
    local token_state = (#token >= 16)
        and (token:sub(1, 8) .. "…" .. token:sub(-4))
        or "未配置"
    local db_path = DataStorage:getSettingsDir() .. "/statistics.sqlite3"
    local db_state = fileExists(db_path) and "已就绪" or "尚未生成（先读几页书）"
    local last_time = self.settings:readSetting("last_sync_time") or "尚未同步"
    local last_status = self.settings:readSetting("last_sync_status") or "-"

    local msg = table.concat({
        "五谷丰登 · Kindle 同步状态",
        "────────────────",
        "同步令牌：" .. token_state,
        "统计数据库：" .. db_state,
        "自动静默同步：" .. (self:isAutoSyncEnabled() and "已开启" or "已关闭"),
        "上次同步时间：" .. tostring(last_time),
        "上次同步结果：" .. tostring(last_status),
    }, "\n")

    UIManager:show(InfoMessage:new{ text = msg })
end

function Wugufengdeng:addToMainMenu(menu_items)
    menu_items.wugufengdeng_sync = {
        text = _("五谷丰登同步"),
        sorting_hint = "tools",
        sub_item_table = {
            {
                text = _("立即同步（最近 30 天）"),
                keep_menu_open = false,
                callback = function()
                    NetworkMgr:runWhenOnline(function()
                        self:syncSessions({ silent = false, days = 30 })
                    end)
                end,
            },
            {
                text = _("全量同步（全部历史记录）"),
                keep_menu_open = false,
                callback = function()
                    NetworkMgr:runWhenOnline(function()
                        self:syncSessions({ silent = false, days = nil })
                    end)
                end,
            },
            {
                text = _("退出/合上书时自动静默同步"),
                checked_func = function()
                    return self:isAutoSyncEnabled()
                end,
                callback = function()
                    self.settings:saveSetting("auto_sync_on_close", not self:isAutoSyncEnabled())
                    self:saveSettings()
                end,
            },
            {
                text = _("静默同步完成后显示轻提示"),
                checked_func = function()
                    return self:isSilentToastEnabled()
                end,
                callback = function()
                    self.settings:saveSetting("silent_toast", not self:isSilentToastEnabled())
                    self:saveSettings()
                end,
            },
            {
                text = _("设置同步令牌 (Token)"),
                callback = function()
                    self:promptTokenDialog()
                end,
            },
            {
                text = _("查看同步状态"),
                callback = function()
                    self:showStatusDialog()
                end,
            },
        },
    }
end

return Wugufengdeng
