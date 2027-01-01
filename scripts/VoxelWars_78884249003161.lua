CFG={}
CFG.ESP=true
CFG.Aimbot=true
CFG.IncludeBots=true
CFG.TeamCheck=true
CFG.Fov=180
CFG.MaxDist=4000
CFG.Smooth=0.16
CFG.MaxStep=8
CFG.Prediction=true
CFG.LeadFlight=true
PN={"Head","UpperTorso","LowerTorso"}
ColP=Color3.fromRGB(255,70,70)
ColB=Color3.fromRGB(255,160,0)
CFG.Engage=0.05
CFG.RampTime=0.12
CFG.Key=Enum.KeyCode.Q
CFG.EspKey=Enum.KeyCode.RightShift
CFG.Mouse=Enum.UserInputType.MouseButton2
Players=game:GetService("Players")
RunService=game:GetService("RunService")
UIS=game:GetService("UserInputService")
Stats=game:GetService("Stats")
CS=game:GetService("CollectionService")
TNames={}
CoreGui=nil
pcall(function() CoreGui=game:GetService("CoreGui") end)
LP=Players.LocalPlayer
Cam=workspace.CurrentCamera
Locked=false
EspOn=true
Targets={}
Widgets={}
FovRing=nil
SavedCF=nil
Dbg=0
Sticky=nil
FirstSeen=0
Ramp=0
function alive(m)
 local h=m and m:FindFirstChildOfClass("Humanoid")
 return h and h.Health>0
end
function getPart(m)
 local h=m and m:FindFirstChild("Head")
 if h and h:IsA("BasePart") then return h end
 return m and m:FindFirstChild("UpperTorso")
end
function isEnemy(p)
 if p==LP then return false end
 if CFG.TeamCheck and (p.Team==nil or LP.Team==nil or p.Team==LP.Team) then return false end
 return p.Character
end
function addOne(t,p)
 local ch=isEnemy(p)
 if ch and alive(ch) then t[#t+1]={model=ch,name=p.Name} end
end
function addPlayers(t)
 for _,p in Players:GetPlayers() do addOne(t,p) end
end
function fillTeams()
 for _,t in ipairs(game:GetService("Teams"):GetChildren()) do TNames[t.Name]=true end
end
function colorTeam(v)
 local l=v.Name:lower()
 if l:find("red") then return "Reds" end
 if l:find("blue") then return "Blues" end
end
function attrVal(v,names)
 local s=tostring(v)
 if names[s] then return s end
 if typeof(v)=="BrickColor" then return colorTeam(v) end
end
function attrTeam(o,names)
 if not o then return end
 for k,v in pairs(o:GetAttributes()) do
  local r=attrVal(v,names)
  if r then return r end
 end
end
function tagVal(t,names)
 if names[t] then return t end
 local l=t:lower()
 if l:find("red") then return "Reds" end
 if l:find("blue") then return "Blues" end
end
function tagTeam(o,names)
 if not o then return end
 for _,t in ipairs(CS:GetTags(o)) do
  local r=tagVal(t,names)
  if r then return r end
 end
end
function objTeam(o)
 return attrTeam(o,TNames) or tagTeam(o,TNames)
end
function botTeam(m)
 local h=m:FindFirstChildOfClass("Humanoid")
 return objTeam(m) or objTeam(h)
end
function enemyTeam(bt)
 return bt and LP.Team and bt~=LP.Team.Name
end
function botEnemy(m)
 return m:IsA("Model") and alive(m) and enemyTeam(botTeam(m))
end
function addBotOne(t,m)
 if botEnemy(m) then t[#t+1]={model=m,name=m.Name,isBot=true} end
end
function addBots(t)
 local br=workspace:FindFirstChild("BotRigs")
 if not br then return end
 for _,m in br:GetChildren() do addBotOne(t,m) end
end
function collect()
 local t={}
 addPlayers(t)
 if CFG.IncludeBots then addBots(t) end
 return t
end
function newRP()
 local rp=RaycastParams.new()
 rp.FilterType=Enum.RaycastFilterType.Exclude
 return rp
end
function rayParams(model)
 local rp=newRP()
 rp.FilterDescendantsInstances={model,LP.Character,Cam}
 return rp
end
function rayHit(o,d,model)
 return workspace:Raycast(o,d.Unit*d.Magnitude,rayParams(model))
end
function visible(o,d,model)
 local dist=d.Magnitude
 if dist<1 then return true end
 local hit=rayHit(o,d,model)
 return not hit or hit.Distance>=dist-1
end
function los(part,model)
 local o=Cam.CFrame.Position
 return visible(o,part.Position-o,model)
end
function centerDist(sp)
 local vp=Cam.ViewportSize
 return (Vector2.new(sp.X,sp.Y)-Vector2.new(vp.X/2,vp.Y/2)).Magnitude
end
function screenDist(part)
 local sp,on=Cam:WorldToViewportPoint(part.Position)
 if not on or sp.Z<=0 then return nil end
 return centerDist(sp)
end
function fovOk(d,bd)
 return d and d<CFG.Fov and d<bd
end
function partList(m)
 local a={}
 for _,n in ipairs(PN) do
  local p=m:FindFirstChild(n)
  if p then a[#a+1]=p end
 end
 return a
end
function seated(m)
 local h=m and m:FindFirstChildOfClass("Humanoid")
 return h and h.Sit
end
function checkPart(m,p,bd)
 local d=screenDist(p)
 if not fovOk(d,bd) then return end
 if seated(m) or los(p,m) then return d end
end
function visPart(t,bd)
 for _,p in ipairs(partList(t.model)) do
  local d=checkPart(t.model,p,bd)
  if d then return p,d end
 end
end
function pickTarget()
 local best,bd=nil,math.huge
 for _,t in Targets do
  local p,d=visPart(t,bd)
  if p then best=t bd=d t.aimPart=p end
 end
 return best
end
function getAimPart(t)
 if t.aimPart and t.aimPart.Parent then return t.aimPart end
 return getPart(t.model)
end
function normPing(p)
 if p<=0 then return 0.05 end
 if p>1 then p=p/1000 end
 return math.min(p,0.25)
end
function getPing()
 local ok,p=pcall(LP.GetNetworkPing,LP)
 if ok and p then return normPing(p) end
 return 0.05
end
function aimPos(part)
 if not CFG.Prediction then return part.Position end
 return part.Position+part.AssemblyLinearVelocity*getPing()
end
function leadTime(p,o)
 local dt=getPing()+(p.Position-o).Magnitude/3250
 return math.min(dt,0.3)
end
function leadPos(p,o)
 if not CFG.Prediction then return p.Position end
 return p.Position+p.AssemblyLinearVelocity*leadTime(p,o)
end
function aimVec(part)
 return CFrame.lookAt(Cam.CFrame.Position,aimPos(part))
end
function aimFactor(ang)
 return CFG.Smooth
end
function aimAngle(want)
 local a=Cam.CFrame.LookVector
 local b=want.LookVector
 return math.acos(math.clamp(a:Dot(b),-1,1))
end
function applyAim(w)
 Cam.CFrame=Cam.CFrame:Lerp(w,aimFactor(aimAngle(w)))
end
function turnTo(part)
 local w=aimVec(part)
 if aimAngle(w)>0.003 then applyAim(w) end
end
function aiming()
 return Locked
end
function aimAt(t)
 local part=getPart(t.model)
 if part then turnTo(part) end
end
function aimStep(dt)
 if not aiming() then return end
 local t=pickTarget()
 if t then aimAt(t) end
end
function mkBox()
 local b=Instance.new("Frame")
 b.BackgroundTransparency=1
 b.BorderSizePixel=0
 b.Visible=false
 b.Parent=Gui
 return b
end
function mkStroke(b)
 local s=Instance.new("UIStroke")
 s.Color=Color3.fromRGB(255,70,70)
 s.Thickness=1.5
 s.Parent=b
 return s
end
function styleLabel(l)
 l.TextColor3=Color3.fromRGB(255,255,255)
 l.TextStrokeTransparency=0.4
end
function fontLabel(l)
 l.Font=Enum.Font.SourceSansBold
 l.TextSize=14
end
function mkLabel()
 local l=Instance.new("TextLabel")
 l.BackgroundTransparency=1
 l.Visible=false
 l.Parent=Gui
 return l
end
function newFrame()
 local f=Instance.new("Frame")
 f.BorderSizePixel=0
 f.Visible=false
 f.Parent=Gui
 return f
end
function mkHp()
 local g=newFrame()
 g.BackgroundColor3=Color3.fromRGB(25,25,25)
 g.BackgroundTransparency=0.25
 return g
end
function mkHpFill()
 local f=newFrame()
 f.BackgroundColor3=Color3.fromRGB(0,230,80)
 return f
end
function addBox(w)
 w.box=mkBox()
 w.stroke=mkStroke(w.box)
end
function addHp(w)
 w.hpBg=mkHp()
 w.hpFill=mkHpFill()
end
function addLabel(w)
 w.label=mkLabel()
 styleLabel(w.label)
 fontLabel(w.label)
end
function makeBox(k)
 local w={}
 addBox(w)
 addHp(w)
 addLabel(w)
 Widgets[k]=w
 return w
end
function hideW(t)
 local w=Widgets[t.name]
 if w then setVis(w,false) end
end
function headPos(part)
 local hd=part.Parent and part.Parent:FindFirstChild("Head")
 return hd and hd.Position or part.Position
end
function topPt(b)
 return Cam:WorldToViewportPoint(b+Vector3.new(0,0.5,0))
end
function botPt(b)
 return Cam:WorldToViewportPoint(b-Vector3.new(0,2.8,0))
end
function boxCoords(part)
 local b=headPos(part)
 local tp,b1=topPt(b)
 local bp,b2=botPt(b)
 if b1 and b2 and tp.Z>0 and bp.Z>0 then return tp,bp end
end
function onScreen(tp,wd,h)
 local vp=Cam.ViewportSize
 return tp.X>-wd and tp.X<vp.X+wd and tp.Y>-h and tp.Y<vp.Y+h
end
function setVis(w,vis)
 w.box.Visible=vis
 w.label.Visible=vis
 w.hpBg.Visible=vis
 w.hpFill.Visible=vis
end
function putPos(b,tp,wd)
 b.Position=UDim2.new(0,tp.X-wd/2,0,tp.Y)
end
function putSize(b,wd,h)
 b.Size=UDim2.new(0,wd,0,h)
end
function putBox(w,tp,wd,h)
 putPos(w.box,tp,wd)
 putSize(w.box,wd,h)
end
function putLPos(l,tp)
 l.Position=UDim2.new(0,tp.X-100,0,tp.Y-20)
end
function putLSize(l)
 l.Size=UDim2.new(0,200,0,18)
end
function putLabel(w,tp)
 putLPos(w.label,tp)
 putLSize(w.label)
end
function drawBox(w,tp,wd,h)
 putBox(w,tp,wd,h)
 putLabel(w,tp)
end
function placeBox(w,tp,wd,h)
 local v=onScreen(tp,wd,h)
 setVis(w,v)
 if v then drawBox(w,tp,wd,h) end
 return v
end
function distTo(p)
 return (p.Position-Cam.CFrame.Position).Magnitude
end
function labelText(t,hp,d)
 return t.name.." "..d.."m"
end
function setLabel(w,t,hp,part)
 local d=math.floor(distTo(part)+0.5)
 w.label.Text=labelText(t,hp,d)
end
function styleW(w,t)
 local c=ColP
 if t.isBot then c=ColB end
 w.stroke.Color=c
 w.label.TextColor3=c
end
function getWidget(t)
 local w=Widgets[t.name]
 if not w then w=makeBox(t.name) end
 styleW(w,t)
 return w
end
function boxH(tp,bp)
 return math.abs(bp.Y-tp.Y)
end
function boxW(h)
 return math.clamp(h*0.45,12,220)
end
function hpRatio(hp)
 return math.clamp(hp.Health/math.max(hp.MaxHealth,1),0,1)
end
function setBar(f,x,y,h)
 f.Position=UDim2.new(0,x,0,y)
 f.Size=UDim2.new(0,4,0,h)
end
function drawHpFill(w,x,tp,h,hp)
 local fh=h*hpRatio(hp)
 setBar(w.hpFill,x,tp.Y+h-fh,fh)
 w.hpFill.Visible=fh>0
end
function drawHp(w,tp,wd,h,hp)
 local x=tp.X-wd/2-8
 setBar(w.hpBg,x,tp.Y,h)
 drawHpFill(w,x,tp,h,hp)
end
function finishBox(w,t,hp,part,tp,wd,h)
 if placeBox(w,tp,wd,h) then
  setLabel(w,t,hp,part)
  drawHp(w,tp,wd,h,hp)
 end
end
function drawOn(t,hp,part,tp,bp)
 local w=getWidget(t)
 local h=boxH(tp,bp)
 finishBox(w,t,hp,part,tp,boxW(h),h)
end
function drawW(t,hp,part)
 local tp,bp=boxCoords(part)
 if tp then drawOn(t,hp,part,tp,bp) else hideW(t) end
end
function espHp(m)
 return m:FindFirstChildOfClass("Humanoid")
end
function espOne(t)
 local hp=espHp(t.model)
 local p=getPart(t.model)
 if hp and p then drawW(t,hp,p) end
end
function hideAll()
 for _,w in Widgets do setVis(w,false) end
end
function espUpdate()
 hideAll()
 for _,t in Targets do espOne(t) end
end
function onInput(i,gp)
 if gp then return end
 if i.KeyCode==CFG.Key then Locked=not Locked end
 if i.KeyCode==CFG.EspKey then EspOn=not EspOn end
end
function updateCam()
 if Cam~=workspace.CurrentCamera then Cam=workspace.CurrentCamera end
end
function espActive()
 return CFG.ESP and EspOn and Gui
end
function drawAll()
 Targets=collect()
 if espActive() then espUpdate() else hideAll() end
end
function ringShape()
 local c=Instance.new("UICorner")
 c.CornerRadius=UDim.new(0.5,0)
 c.Parent=FovRing
end
function styleStroke(s)
 s.Thickness=1.5
 s.Color=Color3.fromRGB(255,255,255)
end
function ringStroke()
 local s=Instance.new("UIStroke")
 styleStroke(s)
 s.Parent=FovRing
end
function newRing()
 FovRing=Instance.new("Frame")
 FovRing.BackgroundTransparency=1
 FovRing.Parent=Gui
end
function makeFov()
 newRing()
 ringShape()
 ringStroke()
end
function sizeFov()
 local d=CFG.Fov*2
 FovRing.Size=UDim2.fromOffset(d,d)
end
function posFov()
 FovRing.Position=UDim2.new(0.5,0,0.5,0)
 FovRing.AnchorPoint=Vector2.new(0.5,0.5)
end
function updateFov()
 if not FovRing then return end
 FovRing.Visible=Locked
 if Locked then sizeFov() posFov() end
end
function doAim(dt)
 if CFG.Aimbot then aimStep(dt) end
end
function stepFrame(dt)
 drawAll()
 updateFov()
 doAim(dt)
end
function onFrame(dt)
 updateCam()
 if not Cam then return end
 stepFrame(dt)
end
UIS.InputBegan:Connect(onInput)
Gui=Instance.new("ScreenGui")
Gui.Name="VW"
Gui.ResetOnSpawn=false
Gui.IgnoreGuiInset=true
GuiOK=false
if CoreGui then GuiOK=pcall(function() Gui.Parent=CoreGui end) end
if not GuiOK then local pg=LP:FindFirstChild("PlayerGui") if not pg then pg=LP:WaitForChild("PlayerGui",5) end if pg then Gui.Parent=pg end end
function aimCFrame(part)
 return CFrame.lookAt(Cam.CFrame.Position,part.Position)
end
function dbgVec(v)
 return math.floor(v.X*100)..","..math.floor(v.Y*100)..","..math.floor(v.Z*100)
end
function dbgPre(t,cf)
 if Dbg<4 then dbgPrint(t,cf) end
end
function dbgPrint(t,cf)
 Dbg=Dbg+1
 print("[DP]",t.name,dbgVec(SavedCF.LookVector),dbgVec(cf.LookVector))
end
function saveAndAim(t,p)
 SavedCF=Cam.CFrame
 local cf=aimCFrame(p)
 dbgPre(t,cf)
 Cam.CFrame=cf
end
function aimAtTarget(t)
 local p=getPart(t.model)
 if p then saveAndAim(t,p) end
end
function silentAim()
 local t=pickTarget()
 if t then aimAtTarget(t) end
end
function scanTargets()
 Targets=collect()
end
function firing()
 return UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
end
function doSilent()
 return
end
function preAim(dt)
 updateCam()
 if not Cam then return end
 scanTargets()
 doSilent()
end
function dbgRS()
 if Dbg>=4 then return end
 print("DR",dbgVec(Cam.CFrame.LookVector),dbgVec(SavedCF.LookVector))
end
function restoreRS()
 if not SavedCF then return end
 dbgRS()
 Cam.CFrame=SavedCF
 SavedCF=nil
end
function postAim(dt)
 drawAll()
 updateFov()
end
function bindPre()
 RunService:BindToRenderStep("vw_pre",200.5,preAim)
end
function bindPost()
 RunService:BindToRenderStep("vw_post",2000,postAim)
end
function bindFrame()
 bindPre()
 bindPost()
end
function startRS()
 RunService.RenderStepped:Connect(restoreRS)
end
function getTargetPart()
 if not (Locked and CFG.Aimbot) then return end
 local t=pickTarget()
 if t then return t,getAimPart(t) end
end
function partName(t)
 local p=t.aimPart
 if p then return p.Name end
 return "?"
end
function logAim(tag,t,b,w)
 Dbg=Dbg+1
 print(tag,t.name,partName(t),dbgVec(b),dbgVec(w))
end
function useDir(tag,o,b)
 local t,p=getTargetPart()
 if not p then return b end
 local w=(leadPos(p,o)-o).Unit
 logAim(tag,t,b,w)
 return w
end
function HPF(a,b,c,d,e,f,g)
 LastOrigin=a
 b=useDir("[HP]",a,b)
 return HPFLY(a,b,c,d,e,f,g)
end
function BTF(a,b,c,d,e,f)
 LastOrigin=a
 b=useDir("[BT]",a,b)
 return BTRACE(a,b,c,d,e,f)
end
function SDF(s,d,k,x)
 local r=SDORIG(s,d,k,x)
 local o=LastOrigin or Cam.CFrame.Position
 return useDir("[SD]",o,r)
end
function hcOn(...)
 if Dbg<200 then Dbg=Dbg+1 print("[HC]",...) end
end
function dumpAttr(tag,o)
 if not o then return end
 for k,v in pairs(o:GetAttributes()) do print("[AT]",tag,k,tostring(v)) end
end
function dbgTeam(m)
 print("[BOT]",m.Name,"team",tostring(botTeam(m)))
end
function dbgH(m)
 local h=m:FindFirstChildOfClass("Humanoid")
 if h then dumpAttr(m.Name.."H",h) end
end
function dbgOne(m)
 dbgTeam(m)
 dumpAttr(m.Name,m)
 dbgH(m)
end
function dbgBots()
 local br=workspace.BotRigs
 if br then for _,m in ipairs(br:GetChildren()) do dbgOne(m) end end
end
function fallbackRS()
 RunService.RenderStepped:Connect(onFrame)
end
function startLoop()
 if not pcall(bindFrame) then fallbackRS() end
 startRS()
end
startLoop()
makeFov()
fillTeams()
dbgBots()
V=game:GetService("ReplicatedStorage").Voxel
GR=require(V.GunRecoil)
BAL=require(V.Ballistics)
HP=require(V.HitPredict)
SDORIG=GR.spreadDir
BTRACE=BAL.trace
HPFLY=HP.fly
GR.spreadDir=SDF
BAL.trace=BTF
HP.fly=HPF
print("[VW] loaded silent aim+ESP; Q aim/FOV, RightShift ESP; ping",getPing())
wait(9e9)
