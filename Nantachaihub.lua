--[[ 2K | Anime Pixel Legends - Auto Play & Stage / Summon / Config ]]
if getgenv().TwoK then pcall(getgenv().TwoK.Stop) end

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local TS = game:GetService("TeleportService")
local VU = game:GetService("VirtualUser")
local LP = Players.LocalPlayer

local Hub = {
    Running = true,
    Flags = {},
    Cfg = { Chapter = 1, Stage = 1, Diff = 1, Delay = 3, ModeDelay = 3, Pulls = 1, SummonDelay = 2, ClaimDelay = 20 },
    Conns = {},
    PerChapter = 5,
    MaxChapter = 9,
}
getgenv().TwoK = Hub

------------------------------------------------------------------
-- REMOTE RESOLVER
------------------------------------------------------------------
local Remotes = RS:WaitForChild("Remotes", 25)

local function getRemote(...)
    if not Remotes then return nil end
    local names = { ... }
    for _, n in ipairs(names) do
        local r = Remotes:FindFirstChild(n)
        if r then return r end
    end
    for _, n in ipairs(names) do
        for _, c in ipairs(Remotes:GetChildren()) do
            if c.Name:lower():find(n:lower(), 1, true) then return c end
        end
    end
    return nil
end

local R = {
    Story    = getRemote("Story"),
    Dungeon  = getRemote("Dungeon"),
    Raid     = getRemote("Raid"),
    Rush     = getRemote("Rush", "BossRush"),
    Elem     = getRemote("Elem", "ElemRush"),
    WorldBoss= getRemote("WorldBoss"),
    Dummy    = getRemote("Dummy"),
    Roll     = getRemote("Roll", "Summon"),
    Reward   = getRemote("reward", "Reward", "Claim"),
    World    = getRemote("World"),
}

local function invoke(remote, ...)
    if not remote then return { ok = false, msg = "remote missing" } end
    local args = table.pack(...)
    local ok, res = pcall(function()
        return remote:InvokeServer(table.unpack(args, 1, args.n))
    end)
    if not ok then return { ok = false, msg = tostring(res) } end
    return res
end

-- shared modules (constants)
local StoryMod = RS:FindFirstChild("Shared") and RS.Shared:FindFirstChild("Story")
local okS, Story = pcall(function() return require(StoryMod) end)
if okS and type(Story) == "table" then
    Hub.PerChapter = Story.PerChapter or 5
    Hub.MaxChapter = Story.Chapters1 or 9
end

local BossRushKey, ElemKey = nil, nil
do
    local m = RS.Shared:FindFirstChild("BossRush")
    local ok, t = pcall(function() return require(m) end)
    if ok and type(t) == "table" and type(t.Rushes) == "table" and t.Rushes[1] then
        BossRushKey = t.Rushes[1].id or t.Rushes[1].key
    end
    local m2 = RS.Shared:FindFirstChild("ElemRush")
    local ok2, t2 = pcall(function() return require(m2) end)
    if ok2 and type(t2) == "table" and type(t2.List) == "table" and t2.List[1] then
        local e = t2.List[1]
        ElemKey = (type(e) == "table" and (e.id or e.key or e.name)) or e
    end
end

------------------------------------------------------------------
-- CONFIG (save / load)
------------------------------------------------------------------
local CFG_FILE = "2k_animepixel_cfg.json"

function Hub.SaveCfg()
    if not writefile then return false end
    local ok = pcall(function()
        writefile(CFG_FILE, HttpService:JSONEncode({ Flags = Hub.Flags, Cfg = Hub.Cfg }))
    end)
    return ok
end

function Hub.LoadCfg()
    if not (isfile and readfile) then return false end
    if not isfile(CFG_FILE) then return false end
    local ok, data = pcall(function() return HttpService:JSONDecode(readfile(CFG_FILE)) end)
    if ok and type(data) == "table" then
        for k, v in pairs(data.Flags or {}) do Hub.Flags[k] = v end
        for k, v in pairs(data.Cfg or {}) do Hub.Cfg[k] = v end
        return true
    end
    return false
end

function Hub.Rejoin()
    pcall(function()
        if queue_on_teleport then
            queue_on_teleport([[
task.wait(4)
local ok, f = pcall(function() return readfile("2k_animepixel_hub.lua") end)
if ok and f then pcall(function() loadstring(f)() end) end
]])
        end
    end)
    pcall(function() TS:Teleport(game.PlaceId, LP) end)
end

------------------------------------------------------------------
-- UI
------------------------------------------------------------------
local UI = loadstring(game:HttpGet("https://ai.zeinstore.xyz/prism.luau"))()
Hub.UI = UI
UI:SetTitle("2K | Anime Pixel Legends")

function Hub.SetStatus(txt)
    if Hub.StatusLabel then pcall(function() Hub.StatusLabel:Set(txt) end) end
end

function Hub.Stop()
    Hub.Running = false
    for _, c in ipairs(Hub.Conns) do pcall(function() c:Disconnect() end) end
    Hub.Conns = {}
    pcall(function() UI:Destroy() end)
end

-- ANTI AFK
table.insert(Hub.Conns, LP.Idled:Connect(function()
    pcall(function()
        VU:CaptureController()
        VU:Button2Down(Vector2.new(0, 0))
        task.wait(0.1)
        VU:Button2Up(Vector2.new(0, 0))
    end)
end))

------------------------------------------------------------------
-- STORY / STAGE
------------------------------------------------------------------
local DIFF = { Normal = 1, Hard = 2, Nightmare = 3, Abyss = 4 }

task.spawn(function()
    while Hub.Running do
        if Hub.Flags.Story then
            local per = Hub.PerChapter
            local ch = math.clamp(Hub.Cfg.Chapter or 1, 1, Hub.MaxChapter)
            local st = math.clamp(Hub.Cfg.Stage or 1, 1, per)
            local stage = (ch - 1) * per + st
            local res = invoke(R.Story, "start", stage, Hub.Cfg.Diff or 1)
            Hub.SetStatus(("STORY Ch%d-%d (stage %d) diff %d"):format(ch, st, stage, Hub.Cfg.Diff or 1))
            if type(res) == "table" and res.ok == false then
                Hub.SetStatus("STORY: " .. tostring(res.msg))
            end
            task.wait(Hub.Cfg.Delay or 3)
            if Hub.Flags.NextStage then
                st = st + 1
                if st > per then
                    st = 1
                    if Hub.Flags.AllStages then
                        ch = ch + 1
                        if ch > Hub.MaxChapter then ch = 1 end
                    end
                end
                Hub.Cfg.Stage, Hub.Cfg.Chapter = st, ch
            end
        else
            task.wait(0.4)
        end
    end
end)

------------------------------------------------------------------
-- GENERIC MODE LOOP
------------------------------------------------------------------
local function modeLoop(flag, fn, intervalKey)
    task.spawn(function()
        while Hub.Running do
            if Hub.Flags[flag] then
                local ok, err = pcall(fn)
                if not ok then Hub.SetStatus(flag .. ": " .. tostring(err)) end
                task.wait(Hub.Cfg[intervalKey] or Hub.Cfg.ModeDelay or 3)
            else
                task.wait(0.4)
            end
        end
    end)
end

-- Dungeon (solo run, all waves)
modeLoop("Dungeon", function()
    local res = invoke(R.Dungeon, "solo", nil)
    Hub.SetStatus("DUNGEON: " .. tostring(type(res) == "table" and (res.msg or res.ok) or res))
end, "ModeDelay")

-- Infinite (World activity)
modeLoop("Infinite", function()
    local res = invoke(R.World, "fight", "infinite")
    if type(res) == "table" and res.ok == false then
        res = invoke(R.World, "open", "infinite")
    end
    if type(res) == "table" and res.ok == false then
        res = invoke(R.World, "infinite")
    end
    Hub.SetStatus("INFINITE: " .. tostring(type(res) == "table" and (res.msg or res.ok) or res))
end, "ModeDelay")

-- Raid
modeLoop("Raid", function()
    local res = invoke(R.Raid, "start")
    Hub.SetStatus("RAID: " .. tostring(type(res) == "table" and (res.msg or res.ok) or res))
end, "ModeDelay")

-- Boss Rush
modeLoop("BossRush", function()
    local res = invoke(R.Rush, "start", BossRushKey)
    Hub.SetStatus("BOSS RUSH: " .. tostring(type(res) == "table" and (res.msg or res.ok) or res))
end, "ModeDelay")

-- Elemental Rush
modeLoop("ElemRush", function()
    local res = invoke(R.Elem, "start", ElemKey)
    Hub.SetStatus("ELEM RUSH: " .. tostring(type(res) == "table" and (res.msg or res.ok) or res))
end, "ModeDelay")

-- World Boss
modeLoop("WorldBoss", function()
    local res = invoke(R.WorldBoss, "fight")
    Hub.SetStatus("WORLD BOSS: " .. tostring(type(res) == "table" and (res.msg or res.ok) or res))
end, "ModeDelay")

-- DPS Dummy
modeLoop("Dummy", function()
    local res = invoke(R.Dummy, "start", 1)
    Hub.SetStatus("DUMMY: " .. tostring(type(res) == "table" and (res.msg or res.ok) or res))
end, "ModeDelay")

-- Auto Summon
modeLoop("Summon", function()
    local n = Hub.Cfg.Pulls or 1
    local res = invoke(R.Roll, n)
    if type(res) == "table" and res.ok == false then
        res = invoke(R.Roll, n, nil)
    end
    Hub.SetStatus("SUMMON x" .. n .. ": " .. tostring(type(res) == "table" and (res.msg or res.ok) or res))
end, "SummonDelay")

-- Auto Claim All Rewards
modeLoop("ClaimAll", function()
    local res = invoke(R.Reward, "Claim", "all")
    Hub.SetStatus("CLAIM ALL: " .. tostring(type(res) == "table" and (res.msg or res.ok) or res))
end, "ClaimDelay")

-- Auto Claim Daily Missions
modeLoop("ClaimDaily", function()
    local res = invoke(R.Reward, "Claim", "daily")
    Hub.SetStatus("CLAIM DAILY: " .. tostring(type(res) == "table" and (res.msg or res.ok) or res))
end, "ClaimDelay")

-- Auto Save
task.spawn(function()
    while Hub.Running do
        if Hub.Flags.AutoSave then Hub.SaveCfg() end
        task.wait(10)
    end
end)

-- Auto Rejoin (on death, cooldown 60s)
task.spawn(function()
    local last = 0
    while Hub.Running do
        if Hub.Flags.AutoRejoin and os.clock() - last > 60 then
            local char = LP.Character
            local hum = char and char:FindFirstChildOfClass("Humanoid")
            if hum and hum.Health <= 0 then
                last = os.clock()
                task.wait(8)
                Hub.Rejoin()
            end
        end
        task.wait(2)
    end
end)

------------------------------------------------------------------
-- TABS
------------------------------------------------------------------
local TabStory = UI:Tab("STAGE")
local S1 = TabStory:Section("AUTO PLAY STORY / DUNGEONS")
S1:Toggle({ Name = "Auto Play Story (all waves)", Default = false, Callback = function(v) Hub.Flags.Story = v end })
S1:Dropdown({ Name = "Chapter", Options = { "1","2","3","4","5","6","7","8","9" }, Default = "1", Callback = function(v) Hub.Cfg.Chapter = tonumber(v) or 1 end })
S1:Dropdown({ Name = "Stage in chapter", Options = { "1","2","3","4","5" }, Default = "1", Callback = function(v) Hub.Cfg.Stage = tonumber(v) or 1 end })
S1:Dropdown({ Name = "Difficulty", Options = { "Normal","Hard","Nightmare","Abyss" }, Default = "Normal", Callback = function(v) Hub.Cfg.Diff = DIFF[v] or 1 end })
S1:Toggle({ Name = "Auto Next Stage", Default = false, Callback = function(v) Hub.Flags.NextStage = v end })
S1:Toggle({ Name = "Auto All Stages (Ch1 -> Ch9)", Default = false, Callback = function(v) Hub.Flags.AllStages = v end })
S1:Slider({ Name = "Stage delay (s)", Min = 1, Max = 20, Step = 1, Default = 3, Callback = function(v) Hub.Cfg.Delay = v end })

local S2 = TabStory:Section("OTHER MODES")
S2:Toggle({ Name = "Auto Play Dungeon (solo)", Default = false, Callback = function(v) Hub.Flags.Dungeon = v end })
S2:Toggle({ Name = "Auto Play Infinite", Default = false, Callback = function(v) Hub.Flags.Infinite = v end })
S2:Toggle({ Name = "Auto Play Raids", Default = false, Callback = function(v) Hub.Flags.Raid = v end })
S2:Toggle({ Name = "Auto Play Boss Rush", Default = false, Callback = function(v) Hub.Flags.BossRush = v end })
S2:Toggle({ Name = "Auto Play Elemental Rush", Default = false, Callback = function(v) Hub.Flags.ElemRush = v end })
S2:Toggle({ Name = "Auto Play World Boss", Default = false, Callback = function(v) Hub.Flags.WorldBoss = v end })
S2:Toggle({ Name = "Auto Play DPS Dummy", Default = false, Callback = function(v) Hub.Flags.Dummy = v end })
S2:Slider({ Name = "Mode delay (s)", Min = 1, Max = 30, Step = 1, Default = 3, Callback = function(v) Hub.Cfg.ModeDelay = v end })

local TabSummon = UI:Tab("SUMMON")
local S3 = TabSummon:Section("SUMMON & REWARDS")
S3:Toggle({ Name = "Auto Summon Hero", Default = false, Callback = function(v) Hub.Flags.Summon = v end })
S3:Dropdown({ Name = "Pulls", Options = { "1","10" }, Default = "1", Callback = function(v) Hub.Cfg.Pulls = tonumber(v) or 1 end })
S3:Slider({ Name = "Summon delay (s)", Min = 1, Max = 30, Step = 1, Default = 2, Callback = function(v) Hub.Cfg.SummonDelay = v end })
S3:Toggle({ Name = "Auto Claim All Rewards", Default = false, Callback = function(v) Hub.Flags.ClaimAll = v end })
S3:Toggle({ Name = "Auto Claim All Daily Missions", Default = false, Callback = function(v) Hub.Flags.ClaimDaily = v end })
S3:Slider({ Name = "Claim delay (s)", Min = 5, Max = 120, Step = 5, Default = 20, Callback = function(v) Hub.Cfg.ClaimDelay = v end })

local TabCfg = UI:Tab("CONFIG")
local S4 = TabCfg:Section("CONFIG & REJOIN")
S4:Button({ Name = "Save Config", Callback = function()
    if Hub.SaveCfg() then Hub.SetStatus("CONFIG SAVED") else Hub.SetStatus("SAVE FAILED (no writefile)") end
end })
S4:Button({ Name = "Load Config", Callback = function()
    if Hub.LoadCfg() then Hub.SetStatus("CONFIG LOADED") else Hub.SetStatus("NO CONFIG FOUND") end
end })
S4:Toggle({ Name = "Auto Save Config", Default = true, Callback = function(v) Hub.Flags.AutoSave = v end })
S4:Toggle({ Name = "Auto Load Config on start", Default = true, Callback = function(v) Hub.Flags.AutoLoad = v end })
S4:Toggle({ Name = "Auto Rejoin Server", Default = false, Callback = function(v) Hub.Flags.AutoRejoin = v end })
S4:Button({ Name = "Rejoin Now", Callback = function() Hub.Rejoin() end })
Hub.StatusLabel = S4:Label("READY")

-- auto load saved settings
if Hub.Flags.AutoLoad ~= false then Hub.LoadCfg() end

UI:AddSettingsTab()
UI:Toggle(true)

print("[2K] remotes:", "Story="..tostring(R.Story), "Dungeon="..tostring(R.Dungeon), "Raid="..tostring(R.Raid),
    "Rush="..tostring(R.Rush), "Elem="..tostring(R.Elem), "WorldBoss="..tostring(R.WorldBoss),
    "Dummy="..tostring(R.Dummy), "Roll="..tostring(R.Roll), "Reward="..tostring(R.Reward), "World="..tostring(R.World))
print("[2K] keys:", "BossRush="..tostring(BossRushKey), "Elem="..tostring(ElemKey), "PerChapter="..Hub.PerChapter)
