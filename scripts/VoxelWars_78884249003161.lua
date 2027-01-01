-- Voblox VoxelWars cheat (placeId 78884249003161)
-- Port of the Rocore rage cheat: ESP + nearest-target aimbot + silent aim + no-spread + wall check + TEAM/FFA auto
-- Keys: RightShift = ESP, Q = aimbot toggle, V (hold) = aimbot, F = FOV circle

local CFG = {
    ESP = true,
    ESPKey = Enum.KeyCode.RightShift,
    Aimbot = true,
    AimKey = Enum.KeyCode.Q,
    HoldAimKey = Enum.KeyCode.V,
    UseRmb = false,
    Fov = 180,
    Smooth = 1.0,
    MaxDist = 4000,
    TeamCheck = true,
    Prediction = true,
    BulletSpeed = 3250,
    WallCheck = true,
    SilentAim = true,
    NoSpread = true,
    ShowFov = true,
    AimPart = "Head",
    ForceFfa = false,
    IncludeBots = true,
    FovKey = Enum.KeyCode.F,
}

local Genv = (type(getgenv) == "function" and getgenv()) or _G
if Genv.__VobloxVWStop then pcall(Genv.__VobloxVWStop) end
local Stopped = false
Genv.__VobloxVWStop = function() Stopped = true end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CS = game:GetService("CollectionService")
local Teams = game:GetService("Teams")
local LP = Players.LocalPlayer
local Cam = workspace.CurrentCamera

for _, container in ipairs({ game:GetService("CoreGui"), LP:FindFirstChild("PlayerGui") }) do
    for _, name in ipairs({ "VobloxVW", "VW" }) do
        local old = container and container:FindFirstChild(name)
        if old then pcall(function() old:Destroy() end) end
    end
end

local ESPOn = CFG.ESP
local AimToggle = false
local ShowFov = CFG.ShowFov
local Targets = {}
local Widgets = {}
local FovRing = nil
local Gui = nil
local StatusLabel = nil
local LastOrigin = nil
local SilentLogged = false
local CurrentTarget = nil
local Ffa = false
local MyTeam = nil

local PN = { "Head", "UpperTorso", "LowerTorso" }
local ColEnemy = Color3.fromRGB(255, 70, 70)
local ColBot = Color3.fromRGB(255, 160, 0)
local ColLine = Color3.fromRGB(255, 90, 90)

local function log(...)
    print("[VW]", ...)
end

local function alive(model)
    local h = model and model:FindFirstChildOfClass("Humanoid")
    return h ~= nil and h.Health > 0
end

local function getPart(model)
    for _, name in ipairs(PN) do
        local p = model and model:FindFirstChild(name)
        if p and p:IsA("BasePart") then return p end
    end
    return nil
end

local function normTeam(v)
    if v == nil then return nil end
    local s = tostring(v):lower()
    if s:find("red") then return "red" end
    if s:find("blue") then return "blue" end
    return s
end

local function teamFromValue(v)
    if typeof(v) == "BrickColor" then return normTeam(v.Name) end
    if type(v) == "string" then
        local n = normTeam(v)
        if n == "red" or n == "blue" then return n end
    end
    return nil
end

local function objTeam(o)
    if not o then return nil end
    local ok, attrs = pcall(function() return o:GetAttributes() end)
    if ok and attrs then
        for _, v in pairs(attrs) do
            local t = teamFromValue(v)
            if t then return t end
        end
    end
    local ok2, tags = pcall(function() return CS:GetTags(o) end)
    if ok2 and tags then
        for _, t in ipairs(tags) do
            local r = teamFromValue(t)
            if r then return r end
        end
    end
    return nil
end

local function playerTeam(p)
    return normTeam(p.Team and p.Team.Name) or normTeam(p.TeamColor)
end

local function botTeam(m)
    local h = m:FindFirstChildOfClass("Humanoid")
    return objTeam(m) or objTeam(h)
end

local function getPing()
    local ok, p = pcall(LP.GetNetworkPing, LP)
    if not ok or not p then return 0.05 end
    if p <= 0 then return 0.05 end
    if p > 1 then p = p / 1000 end
    return math.min(p, 0.25)
end

local function blocksSight(inst)
    if not inst then return false end
    if CS:HasTag(inst, "NoCollide") then return false end
    if CS:HasTag(inst, "Solid") then
        return not CS:HasTag(inst, "Pierce")
    end
    if inst.Name == "HumanoidRootPart" then return false end
    local parent = inst.Parent
    if parent ~= nil and parent:IsA("Accoutrement") then return false end
    if inst.Transparency >= 1 then return false end
    -- VoxelWars map geometry can be CanCollide=false; opaque map parts still block sight.
    return true
end

local function visible(origin, part, model)
    if not CFG.WallCheck then return true end
    local dir = part.Position - origin
    local dist = dir.Magnitude
    if dist < 1 then return true end
    local unit = dir / dist
    local rp = RaycastParams.new()
    rp.FilterType = Enum.RaycastFilterType.Exclude
    rp.IgnoreWater = true
    rp.FilterDescendantsInstances = { model, LP.Character, Cam }
    local pos = origin
    local remaining = dist
    for _ = 1, 16 do
        local hit = workspace:Raycast(pos, unit * remaining, rp)
        if not hit or not hit.Instance then return true end
        if blocksSight(hit.Instance) then
            return (hit.Distance or remaining) >= remaining - 0.75
        end
        local filt = rp.FilterDescendantsInstances
        table.insert(filt, hit.Instance)
        rp.FilterDescendantsInstances = filt
        local step = ((hit.Position or pos) - pos).Magnitude + 0.05
        if step >= remaining then return true end
        pos = (hit.Position or pos) + unit * 0.05
        remaining -= step
    end
    return true
end

local function getVisiblePart(model, origin)
    for _, name in ipairs(PN) do
        local p = model:FindFirstChild(name)
        if p and p:IsA("BasePart") then
            if visible(origin, p, model) then return p end
        end
    end
    return nil
end

local function updateTeamState()
    local seen = {}
    local function note(t)
        if t then seen[t] = true end
    end
    for _, p in ipairs(Players:GetPlayers()) do note(playerTeam(p)) end
    if CFG.IncludeBots then
        local br = workspace:FindFirstChild("BotRigs")
        if br then
            for _, m in ipairs(br:GetChildren()) do
                if m:IsA("Model") and alive(m) then note(botTeam(m)) end
            end
        end
    end
    local distinct = 0
    for _ in pairs(seen) do distinct += 1 end
    MyTeam = (LP.Team and not LP.Neutral) and normTeam(LP.Team.Name) or normTeam(LP.TeamColor)
    Ffa = CFG.ForceFfa or distinct < 2 or MyTeam == nil
end

local function isEnemyPlayer(p)
    if p == LP then return false end
    local ch = p.Character
    if ch and (ch:GetAttribute("Protected") == true or ch:GetAttribute("DownBody") == true) then return false end
    if Ffa then return true end
    if not CFG.TeamCheck then return true end
    local tm = playerTeam(p)
    if not tm or not MyTeam then return false end
    return tm ~= MyTeam
end

local function isEnemyBot(m)
    if not (CFG.IncludeBots and m:IsA("Model") and alive(m)) then return false end
    if m:GetAttribute("Protected") == true or m:GetAttribute("DownBody") == true or m:GetAttribute("Alive") == false then return false end
    if Ffa then return true end
    if not CFG.TeamCheck then return true end
    local bt = botTeam(m)
    if not bt or not MyTeam then return false end
    return bt ~= MyTeam
end

local function buildTargets()
    local origin = Cam and Cam.CFrame.Position or Vector3.zero
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if isEnemyPlayer(p) and p.Character and alive(p.Character) then
            local part = getPart(p.Character)
            if part then
                list[#list + 1] = {
                    model = p.Character,
                    part = part,
                    name = (p.DisplayName ~= "" and p.DisplayName) or p.Name,
                    isBot = false,
                    dist = (part.Position - origin).Magnitude,
                }
            end
        end
    end
    if CFG.IncludeBots then
        local br = workspace:FindFirstChild("BotRigs")
        if br then
            for _, m in ipairs(br:GetChildren()) do
                if isEnemyBot(m) then
                    local part = getPart(m)
                    if part then
                        list[#list + 1] = {
                            model = m,
                            part = part,
                            name = m.Name,
                            isBot = true,
                            dist = (part.Position - origin).Magnitude,
                        }
                    end
                end
            end
        end
    end
    return list
end

local function aimPointOf(t, origin)
    local part = t.part
    local p = part.Position
    if CFG.Prediction then
        local vel = part.AssemblyLinearVelocity
        if vel.Magnitude < 0.01 then
            local root = t.model:FindFirstChild("HumanoidRootPart")
            if root then vel = root.AssemblyLinearVelocity end
        end
        local dist = (p - origin).Magnitude
        local lead = math.min(getPing() + dist / math.max(CFG.BulletSpeed, 100), 0.3)
        p = p + vel * lead
    end
    return p
end

-- Always choose the nearest visible target by 3D distance.
local function pickNearestTarget(origin)
    if not Cam then return nil end
    origin = origin or Cam.CFrame.Position
    if #Targets == 0 then Targets = buildTargets() end
    local best, bestD = nil, math.huge
    for _, t in ipairs(Targets) do
        if t.model and t.model.Parent and alive(t.model) then
            local parts = t.isBot and t.part or getPart(t.model)
            if parts then
                local d = (parts.Position - origin).Magnitude
                if d <= CFG.MaxDist and d < bestD then
                    local vp = getVisiblePart(t.model, origin)
                    if vp then
                        best, bestD = t, d
                        t.part = vp
                    end
                end
            end
        end
    end
    return best
end

-- ---------------- ESP / GUI ----------------
local function mkBox()
    local b = Instance.new("Frame")
    b.BackgroundTransparency = 1
    b.BorderSizePixel = 0
    b.Visible = false
    b.Parent = Gui
    return b
end

local function mkLabel()
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Visible = false
    l.Font = Enum.Font.SourceSansBold
    l.TextSize = 14
    l.TextColor3 = Color3.fromRGB(255, 255, 255)
    l.TextStrokeTransparency = 0.4
    l.Parent = Gui
    return l
end

local function mkRect()
    local f = Instance.new("Frame")
    f.BorderSizePixel = 0
    f.Visible = false
    f.Parent = Gui
    return f
end

local function addWidget(model)
    local w = {}
    w.box = mkBox()
    w.stroke = Instance.new("UIStroke")
    w.stroke.Thickness = 1.5
    w.stroke.Parent = w.box
    w.hpBg = mkRect()
    w.hpBg.BackgroundColor3 = Color3.fromRGB(25, 25, 25)
    w.hpBg.BackgroundTransparency = 0.25
    w.hpFill = mkRect()
    w.hpFill.BackgroundColor3 = Color3.fromRGB(0, 230, 80)
    w.label = mkLabel()
    w.head = mkRect()
    w.head.Size = UDim2.fromOffset(4, 4)
    w.head.BackgroundColor3 = Color3.fromRGB(255, 70, 70)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0.5, 0)
    c.Parent = w.head
    w.line = mkRect()
    w.line.BackgroundColor3 = ColLine
    w.line.BackgroundTransparency = 0.35
    Widgets[model] = w
    return w
end

local function setWidgetVisible(w, vis)
    w.box.Visible = vis
    w.label.Visible = vis
    w.hpBg.Visible = vis
    w.hpFill.Visible = vis
    w.head.Visible = vis
    w.line.Visible = vis
end

local function boxTopBottom(model)
    local head = model:FindFirstChild("Head")
    local torso = model:FindFirstChild("UpperTorso") or model:FindFirstChild("LowerTorso") or model:FindFirstChild("HumanoidRootPart")
    if not head or not torso then return nil end
    local top = head.Position + Vector3.new(0, 0.5, 0)
    local bottom = torso.Position - Vector3.new(0, 2.8, 0)
    local tp, tOn = Cam:WorldToViewportPoint(top)
    local bp, bOn = Cam:WorldToViewportPoint(bottom)
    if not tOn or not bOn or tp.Z <= 0 or bp.Z <= 0 then return nil end
    return tp, bp
end

local function updateEsp()
    if not (CFG.ESP and ESPOn) then
        for _, w in pairs(Widgets) do setWidgetVisible(w, false) end
        return
    end
    local vp = Cam.ViewportSize
    local active = {}
    for _, t in ipairs(Targets) do
        if t.model and t.model.Parent and alive(t.model) then
            local tp, bp = boxTopBottom(t.model)
            if tp and bp then
                local w = Widgets[t.model] or addWidget(t.model)
                active[w] = true
                local h = math.abs(bp.Y - tp.Y)
                local wd = math.clamp(h * 0.45, 12, 220)
                local c = t.isBot and ColBot or ColEnemy
                w.stroke.Color = c
                w.label.TextColor3 = c
                w.head.BackgroundColor3 = c
                w.line.BackgroundColor3 = c
                w.box.Position = UDim2.new(0, tp.X - wd / 2, 0, tp.Y)
                w.box.Size = UDim2.new(0, wd, 0, h)
                local hd = t.model:FindFirstChildOfClass("Humanoid")
                local ratio = 1
                if hd then ratio = math.clamp(hd.Health / math.max(hd.MaxHealth, 1), 0, 1) end
                local bx = tp.X - wd / 2 - 8
                w.hpBg.Position = UDim2.new(0, bx, 0, tp.Y)
                w.hpBg.Size = UDim2.new(0, 4, 0, h)
                w.hpFill.Position = UDim2.new(0, bx, 0, tp.Y + h - h * ratio)
                w.hpFill.Size = UDim2.new(0, 4, 0, math.max(h * ratio, 0))
                local hp = hd and hd.Health or 0
                w.label.Text = string.format("%s [%d]", t.name, math.floor(t.dist + 0.5))
                w.label.Position = UDim2.new(0, tp.X - 100, 0, tp.Y - 20)
                w.label.Size = UDim2.new(0, 200, 0, 18)
                -- head dot
                local hpPos = t.model:FindFirstChild("Head")
                if hpPos then
                    local sp, on = Cam:WorldToViewportPoint(hpPos.Position)
                    if on and sp.Z > 0 then
                        w.head.Position = UDim2.new(0, sp.X - 2, 0, sp.Y - 2)
                        w.head.Visible = true
                    else
                        w.head.Visible = false
                    end
                end
                -- line from bottom-center of screen to target box bottom
                local sx, sy = vp.X * 0.5, vp.Y
                local tx, ty = tp.X, bp.Y
                local dx, dy = tx - sx, ty - sy
                local len = math.sqrt(dx * dx + dy * dy)
                if len > 4 then
                    w.line.Position = UDim2.new(0, (sx + tx) / 2, 0, (sy + ty) / 2)
                    w.line.AnchorPoint = Vector2.new(0.5, 0.5)
                    w.line.Size = UDim2.new(0, len, 0, 1)
                    w.line.Rotation = math.deg(math.atan2(dy, dx))
                    w.line.Visible = true
                else
                    w.line.Visible = false
                end
                w.box.Visible = true
                w.label.Visible = true
                w.hpBg.Visible = true
                w.hpFill.Visible = true
            else
                local w = Widgets[t.model]
                if w then setWidgetVisible(w, false) end
            end
        end
    end
    for model, w in pairs(Widgets) do
        if not active[w] then setWidgetVisible(w, false) end
    end
end

local function aimActive()
    if Genv.__VobloxVWForceAim == true then return true end
    return AimToggle or UIS:IsKeyDown(CFG.HoldAimKey) or (CFG.UseRmb and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2))
end

local function updateFov()
    if not FovRing then return end
    local aimOn = aimActive()
    FovRing.Visible = ShowFov and (aimOn or CFG.ESP)
    if FovRing.Visible then
        local d = CFG.Fov * 2
        FovRing.Size = UDim2.fromOffset(d, d)
        FovRing.Position = UDim2.new(0.5, 0, 0.5, 0)
        FovRing.AnchorPoint = Vector2.new(0.5, 0.5)
    end
end

local function updateStatus()
    if not StatusLabel then return end
    local aimOn = aimActive()
    StatusLabel.Text = string.format(
        "Voblox VW | %s | ESP %s | AIM %s | targets %d | %s",
        CFG.SilentAim and "SILENT" or "normal",
        (CFG.ESP and ESPOn) and "ON" or "OFF",
        aimOn and "ON" or "OFF",
        #Targets,
        Ffa and "FFA" or "TEAM"
    )
end

local function onInput(input, gameProcessed)
    if gameProcessed then return end
    if input.KeyCode == CFG.ESPKey then
        ESPOn = not ESPOn
    elseif input.KeyCode == CFG.AimKey then
        AimToggle = not AimToggle
    elseif input.KeyCode == CFG.FovKey then
        ShowFov = not ShowFov
    end
end

local function onRender(dt)
    if Stopped then return end
    if Cam ~= workspace.CurrentCamera then Cam = workspace.CurrentCamera end
    if not Cam then return end
    updateTeamState()
    Targets = buildTargets()
    updateEsp()
    updateFov()
    updateStatus()
    local aimOn = aimActive()
    if CFG.Aimbot and aimOn then
        local t = pickNearestTarget(Cam.CFrame.Position)
        CurrentTarget = t
        if t then
            local goal = CFrame.lookAt(Cam.CFrame.Position, aimPointOf(t, Cam.CFrame.Position))
            local smooth = math.clamp(CFG.Smooth, 0, 1)
            if smooth >= 0.999 then
                Cam.CFrame = goal
            else
                local alpha = math.clamp(smooth * dt * 60, 0.02, 1)
                Cam.CFrame = Cam.CFrame:Lerp(goal, alpha)
            end
        end
    else
        CurrentTarget = nil
    end
end

-- ---------------- VoxelWars hooks ----------------
local function firing()
    return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
end


local function redirectActive()
    return CFG.SilentAim and (firing() or aimActive())
end

local function redirectDir(origin, fallbackDir)
    if not redirectActive() then return fallbackDir, nil end
    local t = pickNearestTarget(origin)
    if not t then return fallbackDir, nil end
    local aim = aimPointOf(t, origin)
    local d = aim - origin
    if d.Magnitude < 0.01 then return fallbackDir, nil end
    if not SilentLogged then
        SilentLogged = true
        log("silent aim active on", t.name)
    end
    return d.Unit, t
end

local function installHooks()
    local RS = game:GetService("ReplicatedStorage")
    local voxel = RS:FindFirstChild("Voxel")
    local waited = 0
    while not voxel and waited < 300 and not Stopped do
        task.wait(0.1)
        waited += 1
        voxel = RS:FindFirstChild("Voxel")
    end
    if not voxel then
        log("Voxel folder not found, hooks not installed")
        return
    end
    local names = { "GunRecoil", "Ballistics", "HitPredict" }
    local mods = {}
    for _, name in ipairs(names) do
        local m = voxel:FindFirstChild(name)
        waitSkip = 0
        while not m and waitSkip < 100 and not Stopped do
            task.wait(0.1)
            waitSkip += 1
            m = voxel:FindFirstChild(name)
        end
        if m then
            local ok, res = pcall(require, m)
            if ok then mods[name] = res end
        end
    end
    local GR, BAL, HP = mods.GunRecoil, mods.Ballistics, mods.HitPredict
    if GR and type(GR.spreadDir) == "function" then
        local origSpread = GR.spreadDir
        GR.spreadDir = function(s, d, k, x)
            local r = origSpread(s, d, k, x)
            local origin = Cam.CFrame.Position
            local nr, t = redirectDir(origin, r)
            return t and nr or r
        end
        if CFG.NoSpread then log("spread hook installed") end
    end
    if BAL and type(BAL.trace) == "function" then
        local origTrace = BAL.trace
        BAL.trace = function(a, b, c, d, e, f)
            LastOrigin = a
            if redirectActive() then
                local nr, t = redirectDir(a, b)
                if t then b = nr end
            end
            return origTrace(a, b, c, d, e, f)
        end
        log("trace hook installed")
    end
    if HP and type(HP.fly) == "function" then
        local origFly = HP.fly
        HP.fly = function(a, b, c, d, e, f, g)
            LastOrigin = a
            if redirectActive() then
                local nr, t = redirectDir(a, b)
                if t then b = nr end
            end
            return origFly(a, b, c, d, e, f, g)
        end
        log("fly hook installed")
    end
    log("hooks ready")
end

-- ---------------- start ----------------
UIS.InputBegan:Connect(onInput)

Gui = Instance.new("ScreenGui")
Gui.Name = "VobloxVW"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true
local guiOk = pcall(function() Gui.Parent = game:GetService("CoreGui") end)
if not guiOk then
    local pg = LP:FindFirstChild("PlayerGui")
    if pg then
        pcall(function() Gui.Parent = pg end)
    end
end

StatusLabel = Instance.new("TextLabel")
StatusLabel.BackgroundTransparency = 1
StatusLabel.Font = Enum.Font.SourceSansBold
StatusLabel.TextSize = 15
StatusLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
StatusLabel.TextStrokeTransparency = 0.4
StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
StatusLabel.Size = UDim2.new(0, 760, 0, 20)
StatusLabel.Position = UDim2.new(0, 12, 0, 72)
StatusLabel.Parent = Gui

FovRing = Instance.new("Frame")
FovRing.BackgroundTransparency = 1
FovRing.Parent = Gui
local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0.5, 0)
corner.Parent = FovRing
local stroke = Instance.new("UIStroke")
stroke.Thickness = 1.5
stroke.Color = Color3.fromRGB(255, 255, 255)
stroke.Parent = FovRing

RunService:BindToRenderStep("VobloxVW", Enum.RenderPriority.Camera.Value + 1, onRender)
task.spawn(function()
    local ok, err = pcall(installHooks)
    if not ok then log("hook install error:", tostring(err)) end
end)
log("loaded: RightShift=ESP, Q=aim toggle, V=hold aim, F=FOV, silent aim=" .. tostring(CFG.SilentAim) .. ", no-spread=" .. tostring(CFG.NoSpread) .. ", wallcheck=" .. tostring(CFG.WallCheck) .. ", nearest target, TEAM/FFA auto")
