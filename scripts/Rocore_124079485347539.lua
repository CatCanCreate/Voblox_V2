-- Voblox Rocore cheat: ESP + aimbot for Rocore (placeId 124079485347539)
-- Works in normal Roblox Luau context and in executor contexts.
-- Keys: RightShift = ESP toggle, Q (hold) = aimbot, F = FOV circle toggle

local CFG = {
    ESP = true,
    ESPKey = Enum.KeyCode.RightShift,
    Aimbot = true,
    AimKey = Enum.KeyCode.V,
    UseRmb = true,
    Fov = 110,
    Smooth = 1.0,
    MaxDist = 2500,
    TeamCheck = true,
    Prediction = true,
    BulletSpeed = 1200,
    WallCheck = true,
    SilentAim = true,
    SilentAimFov = 360,
    NoSpread = true,
    ShowFov = true,
    AimPart = "Head",
    ForceFfa = false,
}

local Genv = (type(getgenv) == "function" and getgenv()) or _G
if Genv.__VobloxRxStop then pcall(Genv.__VobloxRxStop) end
local Stopped = false
Genv.__VobloxRxStop = function() Stopped = true end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local LP = Players.LocalPlayer
local Cam = workspace.CurrentCamera
for _, container in ipairs({ game:GetService("CoreGui"), LP:FindFirstChild("PlayerGui") }) do
    local old = container and container:FindFirstChild("VobloxRX")
    if old then pcall(function() old:Destroy() end) end
end

local espOn = CFG.ESP
local aimHeld = false
local showFov = CFG.ShowFov
local silentLogged = false
local Widgets = {}
local TargetMap = {}
local NameMap = {}
local AimTarget = nil
local AimTargetPart = nil
local Gui = nil
local Stat = nil
local FovRing = nil
local MyTeam = nil
local Ffa = false
local MyName = LP.Name
local MyDisplay = tostring(LP.DisplayName or LP.Name)

local ColEnemy = Color3.fromRGB(255, 70, 70)
local ColEnemyAlt = Color3.fromRGB(255, 160, 40)
local ColFriend = Color3.fromRGB(80, 170, 255)
local ColLock = Color3.fromRGB(255, 235, 80)

local function log(...)
    local p = {}
    for i = 1, select("#", ...) do p[#p + 1] = tostring(select(i, ...)) end
    print("[RX]", table.concat(p, " "))
end

local function alive(m)
    local h = m and m:FindFirstChildOfClass("Humanoid")
    return h and h.Health > 0 and m.Parent ~= nil
end

local function humanoid(m)
    return m and m:FindFirstChildOfClass("Humanoid")
end

local function aimPartOf(m)
    if not m then return nil end
    for _, name in ipairs({ "Head", "Torso", "UpperTorso", "HumanoidRootPart" }) do
        local p = m:FindFirstChild(name)
        if p and p:IsA("BasePart") then return p end
    end
    return nil
end

local function rootPartOf(m)
    if not m then return nil end
    for _, name in ipairs({ "HumanoidRootPart", "Torso", "UpperTorso" }) do
        local p = m:FindFirstChild(name)
        if p and p:IsA("BasePart") then return p end
    end
    return aimPartOf(m)
end

local function refreshPlayers()
    TargetMap = {}
    NameMap = {}
    local myTeamObj = (LP.Team and not LP.Neutral) and LP.Team or nil
    MyTeam = myTeamObj and myTeamObj.Name or nil
    MyName = LP.Name
    MyDisplay = tostring(LP.DisplayName or LP.Name)
    local gameNode = game:GetService("ReplicatedStorage"):FindFirstChild("Game")
    local gunGame = gameNode ~= nil and gameNode:GetAttribute("GunGame") == true
    local teams = {}
    local teamCount = 0
    for _, p in ipairs(Players:GetPlayers()) do
        local teamObj = (p.Team and not p.Neutral) and p.Team or nil
        local tm = teamObj and teamObj.Name or nil
        if tm and not teams[tm] then
            teams[tm] = true
            teamCount = teamCount + 1
        end
        local info = { player = p, team = tm, name = p.Name }
        local keys = { p.Name, p.DisplayName, tostring(p.UserId) }
        for _, k in ipairs(keys) do
            if k and k ~= "" then
                TargetMap[tostring(k)] = info
                NameMap[tostring(k)] = p.Name
            end
        end
    end
    -- Rocore logic: Neutral / no Team / GunGame => FFA (everyone is an enemy).
    Ffa = CFG.ForceFfa or MyTeam == nil or gunGame or teamCount < 2
end

local function resolveInfo(m, h)
    local keys = {}
    if h then
        if h.DisplayName and h.DisplayName ~= "" then keys[#keys + 1] = tostring(h.DisplayName) end
        if h.Name and h.Name ~= "" then keys[#keys + 1] = tostring(h.Name) end
    end
    local pilot = m:GetAttribute("RagdollPilot")
    if pilot then keys[#keys + 1] = tostring(pilot) end
    if m.Name then keys[#keys + 1] = tostring(m.Name) end
    for _, k in ipairs(keys) do
        local info = TargetMap[k]
        if info then return info end
    end
    return { name = (h and h.DisplayName ~= "" and h.DisplayName) or m.Name, team = nil, player = nil }
end

local function isSelf(m, h)
    if m == LP.Character then return true end
    if m.Name == MyName then return true end
    if h and h.DisplayName == MyDisplay then return true end
    return false
end

local function getTargets()
    refreshPlayers()
    local t = {}
    local seen = {}
    local function addModel(m)
        if seen[m] then return end
        local h = humanoid(m)
        if not h or not alive(m) then return end
        if isSelf(m, h) then return end
        local info = resolveInfo(m, h)
        if CFG.TeamCheck and not Ffa and MyTeam and info.team and info.team == MyTeam then
            return
        end
        local part = aimPartOf(m)
        local root = rootPartOf(m)
        if not part or not root then return end
        seen[m] = true
        t[#t + 1] = {
            model = m,
            humanoid = h,
            part = part,
            root = root,
            info = info,
            name = info.name or m.Name,
            team = info.team,
            dist = (part.Position - Cam.CFrame.Position).Magnitude,
        }
    end
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character and p ~= LP then addModel(p.Character) end
    end
    for _, m in ipairs(workspace:GetChildren()) do
        if m:IsA("Model") then addModel(m) end
    end
    return t
end

local function getGui()
    if Gui and Gui.Parent then return Gui end
    Gui = Instance.new("ScreenGui")
    Gui.Name = "VobloxRX"
    Gui.ResetOnSpawn = false
    Gui.IgnoreGuiInset = true
    local ok = pcall(function()
        local cg = game:GetService("CoreGui")
        Gui.Parent = cg or LP:FindFirstChild("PlayerGui")
    end)
    if not ok then
        Gui.Parent = LP:FindFirstChild("PlayerGui")
    end
    return Gui
end

local function makeWidget()
    local w = {}
    local function part(cls)
        local f = Instance.new(cls)
        f.BorderSizePixel = 0
        f.BackgroundTransparency = 1
        f.Visible = false
        f.Parent = getGui()
        return f
    end
    w.box = part("Frame")
    w.stroke = Instance.new("UIStroke")
    w.stroke.Thickness = 1.6
    w.stroke.Parent = w.box
    w.head = part("Frame")
    w.head.Size = UDim2.fromOffset(4, 4)
    w.head.BackgroundTransparency = 0
    local hc = Instance.new("UICorner"); hc.CornerRadius = UDim.new(1, 0); hc.Parent = w.head
    w.hpBg = part("Frame")
    w.hpBg.BackgroundTransparency = 0.2
    w.hpBg.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
    w.hpFill = part("Frame")
    w.hpFill.BackgroundTransparency = 0
    w.label = part("TextLabel")
    w.label.Size = UDim2.fromOffset(240, 18)
    w.label.Font = Enum.Font.SourceSansBold
    w.label.TextSize = 14
    w.label.TextStrokeTransparency = 0.35
    w.label.TextColor3 = ColEnemy
    w.line = part("Frame")
    w.line.AnchorPoint = Vector2.new(0, 0.5)
    w.line.Size = UDim2.fromOffset(10, 1)
    w.line.BackgroundTransparency = 0.55
    w.line.BackgroundColor3 = ColEnemy
    return w
end

local function hideWidget(w)
    w.box.Visible = false
    w.head.Visible = false
    w.hpBg.Visible = false
    w.hpFill.Visible = false
    w.label.Visible = false
    w.line.Visible = false
end

local function drawTarget(w, t, isAim)
    local vp = Cam.ViewportSize
    local hpPos = t.part.Position + Vector3.new(0, t.part.Name == "Head" and 0.6 or 0.9, 0)
    local footPos = t.root.Position - Vector3.new(0, 2.8, 0)
    local ht, on = Cam:WorldToViewportPoint(hpPos)
    local hb, onb = Cam:WorldToViewportPoint(footPos)
    if not (ht.Z > 0 and hb.Z > 0) then hideWidget(w) return end
    local height = math.abs(hb.Y - ht.Y)
    if height < 8 then hideWidget(w) return end
    height = math.min(height, 600)
    local width = math.clamp(height * 0.48, 12, 260)
    local x = ht.X - width / 2
    local y = ht.Y
    if ht.X < -width or ht.X > vp.X + width or ht.Y < -100 or ht.Y > vp.Y + 100 then
        hideWidget(w)
        return
    end
    local col = isAim and ColLock or ((Ffa or not t.team or t.team ~= MyTeam) and ColEnemy or ColEnemyAlt)
    w.box.Visible = true
    w.box.Position = UDim2.fromOffset(x, y)
    w.box.Size = UDim2.fromOffset(width, height)
    w.stroke.Color = col
    w.head.Visible = true
    w.head.Position = UDim2.fromOffset(ht.X - 2, ht.Y - 2)
    w.head.BackgroundColor3 = col
    local ratio = math.clamp(t.humanoid.Health / math.max(t.humanoid.MaxHealth, 1), 0, 1)
    local bx = x - 7
    w.hpBg.Visible = true
    w.hpBg.Position = UDim2.fromOffset(bx, y)
    w.hpBg.Size = UDim2.fromOffset(4, height)
    w.hpFill.Visible = ratio > 0
    w.hpFill.Position = UDim2.fromOffset(bx, y + height * (1 - ratio))
    w.hpFill.Size = UDim2.fromOffset(4, math.max(height * ratio, 1))
    w.hpFill.BackgroundColor3 = Color3.fromRGB(0, 230, 90):Lerp(Color3.fromRGB(255, 50, 50), 1 - ratio)
    w.label.Visible = true
    w.label.Position = UDim2.fromOffset(ht.X - 120, y - 20)
    w.label.Text = string.format("%s  [%d]", t.name, math.floor(t.dist + 0.5))
    w.label.TextColor3 = col
    w.line.Visible = true
    local x1, y1 = vp.X / 2, vp.Y
    local x2, y2 = hb.X, hb.Y
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    w.line.Position = UDim2.fromOffset(x1, y1)
    w.line.Size = UDim2.fromOffset(len, 1)
    w.line.Rotation = math.deg(math.atan2(dy, dx))
    w.line.BackgroundColor3 = col
end

local function makeUi()
    getGui()
    Stat = Instance.new("TextLabel")
    Stat.Name = "RXStat"
    Stat.BackgroundTransparency = 1
    Stat.Position = UDim2.fromOffset(12, 44)
    Stat.Size = UDim2.fromOffset(460, 22)
    Stat.Font = Enum.Font.SourceSansBold
    Stat.TextSize = 15
    Stat.TextColor3 = Color3.fromRGB(255, 220, 80)
    Stat.TextStrokeTransparency = 0.4
    Stat.Text = "Voblox RX"
    Stat.Parent = getGui()
    FovRing = Instance.new("Frame")
    FovRing.Name = "RXFov"
    FovRing.BackgroundTransparency = 1
    FovRing.AnchorPoint = Vector2.new(0.5, 0.5)
    FovRing.Visible = showFov
    FovRing.Parent = getGui()
    local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = FovRing
    local s = Instance.new("UIStroke")
    s.Thickness = 1.3
    s.Color = Color3.fromRGB(255, 255, 255)
    s.Transparency = 0.55
    s.Parent = FovRing
end

local function fovRadiusPx()
    local vp = Cam.ViewportSize
    local fov = math.clamp(Cam.FieldOfView, 1, 120)
    local half = math.rad(math.clamp(CFG.Fov, 1, 179) * 0.5)
    return math.tan(half) / math.tan(math.rad(fov) * 0.5) * (vp.Y * 0.5)
end

local function updateFov()
    if not FovRing then return end
    local r = fovRadiusPx()
    local vp = Cam.ViewportSize
    FovRing.Position = UDim2.new(0.5, 0, 0.5, 0)
    FovRing.Size = UDim2.fromOffset(r * 2, r * 2)
    FovRing.Visible = showFov and espOn
end

local function screenDist(part)
    local p, on = Cam:WorldToViewportPoint(part.Position)
    if p.Z <= 0 then return nil, p end
    local vp = Cam.ViewportSize
    local dx, dy = p.X - vp.X * 0.5, p.Y - vp.Y * 0.5
    return math.sqrt(dx * dx + dy * dy), p
end

local function isBodyPart(inst)
    local parent = inst and inst.Parent
    return parent ~= nil and parent:FindFirstChildOfClass("Humanoid") ~= nil
end

local function blocksSight(inst)
    if not inst then return false end
    if CollectionService:HasTag(inst, "NoCollide") then return false end
    if CollectionService:HasTag(inst, "Solid") then
        return not CollectionService:HasTag(inst, "Pierce")
    end
    if inst.Name == "HumanoidRootPart" then return false end
    local parent = inst.Parent
    if parent ~= nil and parent:IsA("Accoutrement") then return false end
    if inst.Transparency >= 1 then return false end
    if not inst.CanCollide and not isBodyPart(inst) then return false end
    return true
end

local function visibleTarget(part, model, origin)
    if not CFG.WallCheck then return true end
    origin = origin or Cam.CFrame.Position
    local targetPos = part.Position
    local dir = targetPos - origin
    local dist = dir.Magnitude
    if dist < 1 then return true end
    local unit = dir / dist
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.IgnoreWater = true
    params.FilterDescendantsInstances = { LP.Character, model, Cam }
    local pos = origin
    local remaining = dist
    for _ = 1, 16 do
        local hit = workspace:Raycast(pos, unit * remaining, params)
        if not hit or not hit.Instance then return true end
        if hit.Instance == part then return true end
        if blocksSight(hit.Instance) then
            local d = hit.Distance or remaining
            return d >= remaining - 0.75
        end
        local filt = params.FilterDescendantsInstances
        table.insert(filt, hit.Instance)
        params.FilterDescendantsInstances = filt
        local step = ((hit.Position or pos) - pos).Magnitude + 0.05
        if step >= remaining then return true end
        pos = (hit.Position or pos) + unit * 0.05
        remaining -= step
    end
    return true
end

local function aimPointOf(t, camPos)
    local part = t.part
    local p = part.Position + Vector3.new(0, part.Name == "Head" and 0.1 or 0.6, 0)
    if CFG.Prediction then
        local vel = part.AssemblyLinearVelocity
        if vel.Magnitude < 0.01 and t.root then vel = t.root.AssemblyLinearVelocity end
        local dist = (p - camPos).Magnitude
        p = p + vel * (dist / math.max(CFG.BulletSpeed, 100))
    end
    return p
end

local function pickSilentTarget(targets, origin)
    if not Cam then return nil end
    local best, bestD = nil, math.huge
    for _, t in ipairs(targets) do
        if t.dist <= CFG.MaxDist and visibleTarget(t.part, t.model, origin) then
            if t.dist < bestD then best, bestD = t, t.dist end
        end
    end
    return best
end

-- Always pick the nearest visible enemy by 3D distance (no sticky/FOV lock).
local function pickTarget(targets, vp, fovPx)
    local best, bestD = nil, math.huge
    for _, t in ipairs(targets) do
        if t.dist <= CFG.MaxDist and visibleTarget(t.part, t.model) then
            if t.dist < bestD then best, bestD = t, t.dist end
        end
    end
    return best
end

local function aimAt(t, dt)
    if not t then
        AimTarget = nil
        return
    end
    AimTarget = t
    AimTargetPart = t.part
    local camPos = Cam.CFrame.Position
    local targetPos = aimPointOf(t, camPos)
    local goal = CFrame.lookAt(camPos, targetPos)
    local smooth = math.clamp(CFG.Smooth, 0, 1)
    if smooth >= 0.999 then
        Cam.CFrame = goal
    else
        local alpha = math.clamp(smooth * dt * 60, 0.02, 1)
        Cam.CFrame = Cam.CFrame:Lerp(goal, alpha)
    end
end

local function onRender(dt)
    if Stopped then return end
    if Cam ~= workspace.CurrentCamera then Cam = workspace.CurrentCamera end
    if not Cam or not Stat then return end
    local targets = getTargets()
    local vp = Cam.ViewportSize
    local fovPx = fovRadiusPx()
    local aimT = nil
    aimHeld = CFG.Aimbot and (UIS:IsKeyDown(CFG.AimKey) or (CFG.UseRmb and UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)))
    if aimHeld then
        aimT = pickTarget(targets, vp, fovPx)
        aimAt(aimT, dt)
    else
        AimTarget = nil
    end
    local used = {}
    if espOn then
        for _, t in ipairs(targets) do
            local w = Widgets[t.model]
            if not w then
                w = makeWidget()
                Widgets[t.model] = w
            end
            used[t.model] = true
            drawTarget(w, t, aimT ~= nil and aimT.model == t.model)
        end
    end
    for model, w in pairs(Widgets) do
        if not used[model] then hideWidget(w) end
    end
    updateFov()
    Stat.Text = string.format("Voblox RX | %s | ESP %s | AIM %s/RMB | targets %d | FOV %.0f",
        Ffa and "FFA" or "TEAM", espOn and "ON" or "OFF", CFG.AimKey.Name, #targets, CFG.Fov)
end

local function onInput(input, gp)
    if gp then return end
    if input.KeyCode == CFG.ESPKey then
        espOn = not espOn
        if not espOn then
            for _, w in pairs(Widgets) do hideWidget(w) end
        end
    elseif input.KeyCode == Enum.KeyCode.F then
        showFov = not showFov
    end
end

UIS.InputBegan:Connect(onInput)
UIS.InputEnded:Connect(function(input, gp)
    if input.KeyCode == CFG.AimKey then aimHeld = false end
end)

local function installSilentAim()
    if not CFG.SilentAim then return false end
    if type(hookfunction) ~= "function" then
        log("silent aim: hookfunction unavailable")
        return false
    end
    local ok, err = pcall(function()
        local RS = game:GetService("ReplicatedStorage")
        local node = RS:FindFirstChild("RocoreRuntime")
        for part in string.gmatch("Features.Weapon.Client.WeaponControlService", "[^%.]+") do
            node = node and node:FindFirstChild(part)
        end
        local WCS = node and require(node)
        if not WCS or type(WCS.muzzleCFrame) ~= "function" then
            error("WeaponControlService.muzzleCFrame not found")
        end
        local origFn = nil
        local wrapper = function(session)
            local cf = origFn(session)
            if not cf then return cf end
            if not CFG.SilentAim or not Cam then return cf end
            if not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return cf end
            local targets = getTargets()
            local t = pickSilentTarget(targets, cf.Position)
            if not t then return cf end
            local pos = aimPointOf(t, cf.Position)
            if not silentLogged then
                silentLogged = true
                log("silent aim active on", t.name)
            end
            return CFrame.lookAt(cf.Position, pos)
        end
        origFn = hookfunction(WCS.muzzleCFrame, wrapper)
        if type(origFn) ~= "function" then error("hookfunction returned nil") end
        log("silent aim hook installed (muzzleCFrame -> target)")
        local balNode = RS:FindFirstChild("RocoreRuntime")
        for part in string.gmatch("Features.Weapon.Shared.Ballistics", "[^%.]+") do
            balNode = balNode and balNode:FindFirstChild(part)
        end
        local ballistics = balNode and require(balNode)
        if CFG.NoSpread and ballistics and type(ballistics.spread) == "function" then
            local origSpread
            origSpread = hookfunction(ballistics.spread, function(cframe, max, rng)
                if CFG.NoSpread or CFG.SilentAim then
                    return cframe.LookVector
                end
                return origSpread(cframe, max, rng)
            end)
            if type(origSpread) == "function" then
                log("no-spread hook installed (Ballistics.spread -> LookVector)")
            end
        end
        if ballistics and type(ballistics.passthrough) == "function" then
            -- Restore original wall-blocking passthrough (also removes any old wallbang hook on reload).
            ballistics.passthrough = function(options)
                local ancestors = options or {}
                return function(raycastResult)
                    local inst = raycastResult and raycastResult.Instance
                    if not inst then return true end
                    for _, ancestor in ipairs(ancestors) do
                        if ancestor ~= nil and inst:IsDescendantOf(ancestor) then return true end
                    end
                    if CollectionService:HasTag(inst, "Solid") then return false end
                    if CollectionService:HasTag(inst, "NoCollide") then return true end
                    if inst.Name == "HumanoidRootPart" then return true end
                    local parent = inst.Parent
                    if parent and parent:IsA("Accoutrement") then return true end
                    if inst.Transparency >= 1 then return true end
                    local isBody = parent ~= nil and parent:FindFirstChildOfClass("Humanoid") ~= nil
                    if not inst.CanCollide and not isBody then return true end
                    return false
                end
            end
            log("passthrough restored (walls block bullets, no wallbang)")
        end
    end)
    if not ok then log("silent aim install failed:", tostring(err)) end
    return ok
end

installSilentAim()

GameLoaded = true
makeUi()
refreshPlayers()
RunService:BindToRenderStep("VobloxRocore", Enum.RenderPriority.Camera.Value + 1, onRender)
log("loaded: RightShift=ESP, V/RMB=aimbot, F=FOV, silent aim=" .. tostring(CFG.SilentAim) .. ", no-spread=" .. tostring(CFG.NoSpread) .. ", wallcheck=" .. tostring(CFG.WallCheck) .. ", TEAM/FFA auto")
