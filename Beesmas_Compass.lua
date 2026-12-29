-- Beesmas Compass 1.0 | Original Roblox client-side Luau helper.
-- Designed for 2026 Beesmas; game-specific object names are runtime probes,
-- not a verified API. Use only where automation is permitted.
-- No external downloads, HTTP, credential collection, remote calls, or teleports.
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local player = Players.LocalPlayer
if not player then error("Compass needs a Roblox client LocalScript context.") end
local pg = player:WaitForChild("PlayerGui", 10)
if not pg then error("PlayerGui unavailable") end
local previous = pg:FindFirstChild("BeesmasCompass")
if previous then previous:Destroy() end

local S = {
    running=false, field=nil, tokens=true, gather=false, returnFull=false,
    radius=65, step=0.35, maxPollen=95, tokenFilter="", hive=nil,
    logs={}, tasks={}, timers={}, honeyStart=nil, timeStart=os.clock(),
    status="Idle", action="farm", alive=true
}
local C = {bg=Color3.fromRGB(20,26,36), panel=Color3.fromRGB(31,40,54),
    card=Color3.fromRGB(42,53,69), text=Color3.fromRGB(237,244,251),
    muted=Color3.fromRGB(158,176,194), accent=Color3.fromRGB(76,222,183),
    warn=Color3.fromRGB(255,189,93)}
local connections={}
local function connect(signal,fn)
    local c=signal:Connect(fn); table.insert(connections,c); return c
end
local function create(class, parent, props)
    local o=Instance.new(class)
    for k,v in pairs(props or {}) do o[k]=v end
    o.Parent=parent
    return o
end
local function round(o, n) create("UICorner",o,{CornerRadius=UDim.new(0,n or 8)}) end
local function pad(o,n)
    create("UIPadding",o,{PaddingTop=UDim.new(0,n),PaddingBottom=UDim.new(0,n),
        PaddingLeft=UDim.new(0,n),PaddingRight=UDim.new(0,n)})
end
local function stack(o,n)
    return create("UIListLayout",o,{Padding=UDim.new(0,n or 8),SortOrder=Enum.SortOrder.LayoutOrder})
end
local function label(o, txt, h, color, size)
    return create("TextLabel",o,{BackgroundTransparency=1,Size=UDim2.new(1,0,0,h or 26),
        Text=txt,TextColor3=color or C.text,Font=Enum.Font.Gotham,TextSize=size or 14,
        TextWrapped=true,TextXAlignment=Enum.TextXAlignment.Left})
end
local function button(o,txt,fn)
    local b=create("TextButton",o,{Size=UDim2.new(1,0,0,34),BackgroundColor3=C.card,
        Text=txt,TextColor3=C.text,Font=Enum.Font.GothamMedium,TextSize=14,
        AutoButtonColor=true})
    round(b); connect(b.Activated,function()
        local ok,err=pcall(fn,b)
        if not ok then S.status=tostring(err) end
    end); return b
end
local function input(o,placeholder,default)
    local b=create("TextBox",o,{Size=UDim2.new(1,0,0,34),BackgroundColor3=C.card,
        Text=default or "",PlaceholderText=placeholder,PlaceholderColor3=C.muted,
        TextColor3=C.text,Font=Enum.Font.Gotham,TextSize=14,ClearTextOnFocus=false})
    round(b); return b
end
local function toggle(o,name,key)
    local function title() return name.."  :  "..(S[key] and "ON" or "OFF") end
    local b=button(o,title(),function(x)
        S[key]=not S[key]; x.Text=title(); x.TextColor3=S[key] and C.accent or C.text
    end)
    b.TextColor3=S[key] and C.accent or C.text; return b
end
local function log(msg)
    table.insert(S.logs,1,os.date("%H:%M:%S").."  "..tostring(msg))
    if #S.logs>45 then table.remove(S.logs) end
end
local function findFolder(names)
    for _,n in ipairs(names) do
        local f=workspace:FindFirstChild(n)
        if f then return f end
    end
    return nil
end
local function fieldFolder() return findFolder({"FlowerZones","Fields","FieldZones"}) end
local function tokenFolder() return findFolder({"Collectibles","Tokens"}) end
local function partOf(o)
    if not o then return nil end
    if o:IsA("BasePart") then return o end
    if o:IsA("Model") and o.PrimaryPart then return o.PrimaryPart end
    return o:FindFirstChildWhichIsA("BasePart",true)
end
local function character()
    local ch=player.Character
    if not ch then return nil,nil end
    local h=ch:FindFirstChildOfClass("Humanoid")
    local root=ch:FindFirstChild("HumanoidRootPart")
    if h and root and h.Health>0 then return h,root end
    return nil,nil
end
local function stat(name)
    for _,folderName in ipairs({"CoreStats","leaderstats","Stats"}) do
        local folder=player:FindFirstChild(folderName)
        local v=folder and folder:FindFirstChild(name)
        if v and (v:IsA("NumberValue") or v:IsA("IntValue")) then return v.Value end
    end
    return nil
end
local function fmt(n)
    if not n then return "unavailable" end
    for _,x in ipairs({{1e15,"Q"},{1e12,"T"},{1e9,"B"},{1e6,"M"},{1e3,"K"}}) do
        if math.abs(n)>=x[1] then return string.format("%.2f%s",n/x[1],x[2]) end
    end
    return tostring(math.floor(n))
end
local function stop(reason)
    local wasRunning=S.running
    S.running=false; S.action="farm"; S.status=reason or "Stopped"
    local h,r=character()
    if wasRunning and h and r then h:MoveTo(r.Position) end
end
local function listFields()
    local names={}
    local folder=fieldFolder()
    if folder then
        for _,f in ipairs(folder:GetChildren()) do
            if partOf(f) then table.insert(names,f.Name) end
        end
    end
    table.sort(names); return names
end
local function fieldPart()
    local folder=fieldFolder()
    return partOf(folder and S.field and folder:FindFirstChild(S.field))
end
local function textureMatch(token)
    local filter=S.tokenFilter:lower():gsub("%s+","")
    if filter=="" then return true end
    local all=token.Name:lower()
    for _,v in ipairs(token:GetDescendants()) do
        if v:IsA("Decal") or v:IsA("Texture") then all=all.." "..v.Texture:lower()
        elseif v:IsA("ImageLabel") then all=all.." "..v.Image:lower() end
    end
    for term in string.gmatch(filter,"[^,]+") do
        if all:find(term,1,true) then return true end
    end
    return false
end
local function insideField(field,p)
    local rel=field.CFrame:PointToObjectSpace(p)
    local edge=4
    return math.abs(rel.X)<=field.Size.X/2+edge and math.abs(rel.Z)<=field.Size.Z/2+edge
        and math.abs(rel.Y)<30
end
local function tokenVisible(token,p)
    if p.Transparency<1 then return true end
    for _,v in ipairs(token:GetDescendants()) do
        if (v:IsA("Decal") or v:IsA("Texture")) and v.Transparency<1 then return true end
        if v:IsA("ImageLabel") and v.Visible and v.ImageTransparency<1 then return true end
    end
    return false
end
local function nearestToken(root,field)
    local folder=tokenFolder(); if not folder then return nil end
    local chosen,best=nil,S.radius
    for _,token in ipairs(folder:GetChildren()) do
        local p=partOf(token)
        if p and insideField(field,p.Position) and textureMatch(token) and tokenVisible(token,p) then
            local d=(root.Position-p.Position).Magnitude
            if d<best then chosen,best=p,d end
        end
    end
    return chosen
end
local function randomPoint(field)
    local x=(math.random()-0.5)*math.max(0,field.Size.X-7)
    local z=(math.random()-0.5)*math.max(0,field.Size.Z-7)
    return field.CFrame:PointToWorldSpace(Vector3.new(x,field.Size.Y/2,z))
end

local gui=create("ScreenGui",pg,{Name="BeesmasCompass",ResetOnSpawn=false,IgnoreGuiInset=false,
    DisplayOrder=50,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
local window=create("Frame",gui,{Size=UDim2.new(0,640,0,500),Position=UDim2.new(.5,-320,.5,-250),
    BackgroundColor3=C.bg,ClipsDescendants=true})
round(window,14)
local scale=create("UIScale",window,{Scale=1})
local function resize()
    local camera=workspace.CurrentCamera
    if camera then
        local v=camera.ViewportSize
        scale.Scale=math.min(1,(v.X-20)/640,(v.Y-55)/500)
    end
end
resize()
local top=create("Frame",window,{Size=UDim2.new(1,0,0,62),BackgroundColor3=C.panel})
local title=create("TextLabel",top,{Position=UDim2.fromOffset(16,6),Size=UDim2.fromOffset(480,28),
    BackgroundTransparency=1,Text="BEESMAS  /  COMPASS",TextColor3=C.accent,
    Font=Enum.Font.GothamBold,TextSize=22,TextXAlignment=Enum.TextXAlignment.Left})
create("TextLabel",top,{Position=UDim2.fromOffset(16,34),Size=UDim2.fromOffset(480,20),
    BackgroundTransparency=1,Text="Client helper  •  v1.0",TextColor3=C.muted,
    Font=Enum.Font.Gotham,TextSize=13,TextXAlignment=Enum.TextXAlignment.Left})
local close=create("TextButton",top,{Position=UDim2.new(1,-45,0,12),Size=UDim2.fromOffset(32,32),
    Text="X",BackgroundColor3=C.card,TextColor3=C.text,Font=Enum.Font.GothamBold,TextSize=14})
round(close)
connect(close.Activated,function() gui:Destroy() end)
local dragging,dragStart,original=false,nil,nil
connect(top.InputBegan,function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 then
        dragging=true; dragStart=i.Position; original=window.Position
    end
end)
connect(UIS.InputEnded,function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end
end)
connect(UIS.InputChanged,function(i)
    if dragging and i.UserInputType==Enum.UserInputType.MouseMovement then
        local d=i.Position-dragStart
        window.Position=UDim2.new(original.X.Scale,original.X.Offset+d.X,original.Y.Scale,original.Y.Offset+d.Y)
    end
end)
local nav=create("Frame",window,{Position=UDim2.fromOffset(10,72),Size=UDim2.fromOffset(146,380),
    BackgroundColor3=C.panel})
round(nav); pad(nav,8); stack(nav,6)
local content=create("Frame",window,{Position=UDim2.fromOffset(166,72),Size=UDim2.fromOffset(464,380),
    BackgroundColor3=C.panel})
round(content)
local bottom=create("TextLabel",window,{Position=UDim2.fromOffset(16,460),Size=UDim2.fromOffset(608,32),
    Text="Idle",BackgroundTransparency=1,TextColor3=C.muted,Font=Enum.Font.Gotham,
    TextSize=12,TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd})
local pages,navButtons={},{}
local function page(name)
    local p=create("ScrollingFrame",content,{Size=UDim2.fromScale(1,1),BackgroundTransparency=1,
        ScrollBarThickness=5,CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,
        Visible=false,BorderSizePixel=0})
    pad(p,12); stack(p,8); pages[name]=p
    navButtons[name]=button(nav,name,function()
        for k,v in pairs(pages) do v.Visible=(k==name) end
        for k,v in pairs(navButtons) do v.TextColor3=k==name and C.accent or C.text end
    end)
    return p
end
local home=page("Overview")
local farm=page("Farming")
local quests=page("Beesmas")
local timers=page("Timers")
local diag=page("Diagnostics")
pages.Overview.Visible=true; navButtons.Overview.TextColor3=C.accent
label(home,"Session dashboard",32,C.accent,19)
local statsLabel=label(home,"Waiting for visible player stats...",92,C.text,15)
local farmLabel=label(home,"Idle",54,C.muted)
button(home,"EMERGENCY STOP",function() stop("Stopped by user"); log("Emergency stop") end).TextColor3=C.warn
button(home,"Reset session statistics",function()
    S.honeyStart=stat("Honey"); S.timeStart=os.clock(); log("Session reset")
end)
label(home,"RightShift: show / hide panel. F8: stop movement and gathering.",42,C.muted,12)

label(farm,"Field routine",30,C.accent,19)
local selection=label(farm,"Selected field: none",30)
local fieldNames,fieldIndex={},0
local function refreshFields()
    fieldNames=listFields()
    fieldIndex=0; S.field=nil
    if #fieldNames>0 then fieldIndex=1; S.field=fieldNames[1] end
    selection.Text="Selected field: "..(S.field or "none detected")
    log("Fields detected: "..#fieldNames)
end
button(farm,"Refresh detected fields",refreshFields)
button(farm,"Next field",function()
    if #fieldNames==0 then refreshFields(); return end
    fieldIndex=fieldIndex%#fieldNames+1; S.field=fieldNames[fieldIndex]
    selection.Text="Selected field: "..S.field
end)
local manualField=input(farm,"Exact field name (optional)")
button(farm,"Select typed field",function()
    local folder=fieldFolder()
    local f=folder and folder:FindFirstChild(manualField.Text)
    if not partOf(f) then log("Field not found"); S.status="Field not found"; return end
    S.field=f.Name; selection.Text="Selected field: "..S.field
end)
toggle(farm,"Collect nearby visible tokens","tokens")
toggle(farm,"Activate equipped tool","gather")
toggle(farm,"Stop farming / return when full","returnFull")
local radiusInput=input(farm,"Token search radius (studs)","65")
local pollenInput=input(farm,"Return at pollen percentage","95")
local tokenInput=input(farm,"Optional token names or texture IDs, comma separated")
button(farm,"Apply settings",function()
    S.radius=math.clamp(tonumber(radiusInput.Text) or 65,10,150)
    S.maxPollen=math.clamp(tonumber(pollenInput.Text) or 95,10,100)
    S.tokenFilter=tokenInput.Text
    log("Farming settings updated")
end)
button(farm,"Mark current position as hive return point",function()
    local _,r=character()
    if r then S.hive=r.Position; log("Return point saved") end
end)
button(farm,"Start selected field",function()
    if not fieldPart() then S.status="Select a detected field first"; return end
    S.running=true; S.action="farm"; S.status="Starting "..S.field; log(S.status)
end).TextColor3=C.accent
button(farm,"Stop farming",function() stop(); log("Farming stopped") end)
label(farm,"Return-to-hive is walking only. Convert manually, then restart. Token collection is best-effort and depends on visible objects.",56,C.muted,12)

label(quests,"Beesmas progress",32,C.accent,19)
label(quests,"Manual checklist + visible quest-text scan. No server quest changes.",38,C.muted,12)
local questBody=label(quests,"No visible quest text captured.",100)
local function scanQuests()
    local lines,seen={},{}
    for _,v in ipairs(pg:GetDescendants()) do
        if (v:IsA("TextLabel") or v:IsA("TextButton")) and not v:IsDescendantOf(gui) then
            local ancestor=v; local visible=true; local questLike=false
            while ancestor and ancestor~=pg do
                if ancestor.Name:lower():find("quest",1,true) then questLike=true end
                if ancestor:IsA("GuiObject") and not ancestor.Visible then visible=false end
                if ancestor:IsA("ScreenGui") and not ancestor.Enabled then visible=false end
                ancestor=ancestor.Parent
            end
            local t=v.Text
            if questLike and visible and #t>3 and not seen[t] then
                seen[t]=true; table.insert(lines,t)
                if #lines>=35 then break end
            end
        end
    end
    questBody.Text=#lines>0 and table.concat(lines,"\n") or "No quest text detected. Open the quest panel, or use manual tracking."
    questBody.Size=UDim2.new(1,0,0,math.max(65,#lines*36))
    log("Quest scan: "..#lines.." visible text items")
end
button(quests,"Scan visible quest panel",scanQuests)
local taskName=input(quests,"Objective name")
local goalInput=input(quests,"Target count","999")
local progressInput=input(quests,"Current progress","0")
local taskList=label(quests,"No tracked objectives.",60)
local function updateTasks()
    local a={}
    for i,t in ipairs(S.tasks) do
        a[#a+1]=string.format("%d. %s  %s / %s%s",i,t.name,t.current,t.goal,
            t.current>=t.goal and "  DONE" or "")
    end
    taskList.Text=#a>0 and table.concat(a,"\n") or "No tracked objectives."
    taskList.Size=UDim2.new(1,0,0,math.max(60,#a*38))
end
button(quests,"Add objective",function()
    local goal=tonumber(goalInput.Text)
    if taskName.Text=="" or not goal or goal<1 then S.status="Enter an objective and positive target"; return end
    table.insert(S.tasks,{name=taskName.Text,goal=math.floor(goal),
        current=math.clamp(math.floor(tonumber(progressInput.Text) or 0),0,math.floor(goal))})
    updateTasks()
end)
local taskIndex=input(quests,"Objective number","1")
button(quests,"Set objective progress from current progress box",function()
    local t=S.tasks[math.floor(tonumber(taskIndex.Text) or 0)]
    if t then t.current=math.clamp(math.floor(tonumber(progressInput.Text) or 0),0,t.goal); updateTasks() end
end)
button(quests,"Remove objective by number",function()
    local i=math.floor(tonumber(taskIndex.Text) or 0)
    if S.tasks[i] then table.remove(S.tasks,i); updateTasks() end
end)
button(quests,"Add example Beesmas objectives",function()
    local known={{"Honey Gift Lobs",999},{"Bubblegum Grenade Lobs",500},{"Lob bounces",400}}
    for _,k in ipairs(known) do
        local exists=false
        for _,t in ipairs(S.tasks) do if t.name==k[1] then exists=true end end
        if not exists then table.insert(S.tasks,{name=k[1],goal=k[2],current=0}) end
    end
    updateTasks()
end)
label(quests,"Tracked objectives",26,C.accent)
-- Put tracker after controls, while preserving the label made above.
taskList.Parent=nil; taskList.Parent=quests

label(timers,"Custom reminders",32,C.accent,19)
label(timers,"Use for monsters, planters, boosts or event tasks. Enter the cooldown yourself.",40,C.muted,12)
local timerName=input(timers,"Timer name")
local timerMinutes=input(timers,"Minutes","15")
local timerLabel=label(timers,"No timers.",70)
button(timers,"Start / replace named timer",function()
    local mins=tonumber(timerMinutes.Text)
    if timerName.Text=="" or not mins or mins<=0 then S.status="Enter timer name and positive minutes";return end
    S.timers[timerName.Text]={finish=os.clock()+mins*60,notified=false}
    log("Timer started: "..timerName.Text)
end)
button(timers,"Remove named timer",function() S.timers[timerName.Text]=nil end)
button(timers,"Clear all timers",function() S.timers={} end)

label(diag,"Runtime diagnostics",32,C.accent,19)
local diagnostic=label(diag,"",100,C.text,13)
local logsLabel=label(diag,"No events yet.",100,C.muted,12)
local function refreshDiag()
    local ff,tf=fieldFolder(),tokenFolder()
    diagnostic.Text="Fields: "..(ff and ff.Name or "not found").."\nTokens: "..(tf and tf.Name or "not found")
        .."\nHoney stat: "..(stat("Honey")~=nil and "visible" or "not found")
        .."\nPollen / capacity: "..(stat("Pollen")~=nil and "pollen visible" or "pollen unavailable")
        .." / "..(stat("Capacity")~=nil and "capacity visible" or "capacity unavailable")
    logsLabel.Text=#S.logs>0 and table.concat(S.logs,"\n") or "No events yet."
    logsLabel.Size=UDim2.new(1,0,0,math.max(100,#S.logs*30))
end
button(diag,"Refresh probes",refreshDiag)
button(diag,"Clear logs",function() S.logs={}; refreshDiag() end)

connect(UIS.InputBegan,function(i,processed)
    if processed then return end
    if i.KeyCode==Enum.KeyCode.RightShift then window.Visible=not window.Visible
    elseif i.KeyCode==Enum.KeyCode.F8 then stop("Stopped by F8"); log("Emergency key") end
end)
connect(gui.Destroying,function()
    stop("Closed"); S.alive=false
    for _,c in ipairs(connections) do c:Disconnect() end
end)
connect(player.CharacterAdded,function() stop("Respawned; restart manually"); log("Character respawn") end)

refreshFields()
S.honeyStart=stat("Honey")
local lastWander,lastGather=0,0
local target,lastField=nil,nil
local function farmTick()
    if not S.running then return end
    local h,r=character()
    if not h then stop("Character unavailable"); return end
    local field=fieldPart()
    if not field then stop("Field object disappeared"); return end
    if lastField~=field then target=nil; lastField=field end
    if S.action=="return" then
        if not S.hive then stop("Full; no hive return point"); return end
        if (S.hive-r.Position).Magnitude<7 then stop("At return point; convert manually"); return end
        h:MoveTo(S.hive); S.status="Returning to marked point"; return
    end
    if S.returnFull then
        local p,c=stat("Pollen"),stat("Capacity")
        if not p or not c or c<=0 then
            stop("Cannot read capacity; return control disabled"); return
        elseif p/c*100>=S.maxPollen then
            if S.hive then S.action="return"; return else stop("Pollen limit reached"); return end
        end
    end
    if not insideField(field,r.Position) then
        h:MoveTo(field.Position); S.status="Walking to "..S.field; return
    end
    local token=S.tokens and nearestToken(r,field)
    if token then
        h:MoveTo(token.Position); S.status="Moving toward visible token"
    else
        if not target or os.clock()-lastWander>=2.6 or (target-r.Position).Magnitude<4 then
            target=randomPoint(field); lastWander=os.clock()
        end
        h:MoveTo(target); S.status="Walking pattern in "..S.field
    end
    if S.gather and os.clock()-lastGather>=0.7 then
        local tool=player.Character and player.Character:FindFirstChildOfClass("Tool")
        if tool then tool:Activate(); lastGather=os.clock() end
    end
end
task.spawn(function()
    while S.alive do
        local ok,err=pcall(farmTick)
        if not ok then stop("Routine error"); log(err) end
        task.wait(S.step)
    end
end)
task.spawn(function()
    while S.alive do
        local elapsed=math.max(1,os.clock()-S.timeStart)
        local honey=stat("Honey")
        if honey and S.honeyStart==nil then S.honeyStart=honey; S.timeStart=os.clock() end
        local rate=honey and S.honeyStart and (honey-S.honeyStart)/elapsed*3600 or nil
        local p,c=stat("Pollen"),stat("Capacity")
        statsLabel.Text="Honey: "..fmt(honey).."\nNet honey / hour: "..fmt(rate)
            .."\nPollen: "..fmt(p).." / "..fmt(c)
            .."\nSession: "..math.floor(elapsed/60).." min"
        farmLabel.Text="Field: "..(S.field or "none").."\nRoutine: "..(S.running and "running" or "paused")
        bottom.Text=S.status
        local lines={}
        for name,t in pairs(S.timers) do
            local secs=math.max(0,math.ceil(t.finish-os.clock()))
            if secs==0 and not t.notified then log("Timer complete: "..name); t.notified=true end
            lines[#lines+1]=name.."  "..(secs==0 and "READY" or string.format("%02d:%02d",math.floor(secs/60),secs%60))
        end
        table.sort(lines)
        timerLabel.Text=#lines>0 and table.concat(lines,"\n") or "No timers."
        timerLabel.Size=UDim2.new(1,0,0,math.max(70,#lines*30))
        if pages.Diagnostics.Visible then refreshDiag() end
        resize()
        task.wait(1)
    end
end)
log("Compass started. No game-specific server APIs invoked.")
