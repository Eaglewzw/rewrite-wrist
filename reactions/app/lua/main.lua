-- Rewrite / Xiaomi Smart Band 9 / 192 x 490
local lvgl = require("lvgl")
local dataman = require("dataman")
local path = SCRIPT_PATH or ""
local root = lvgl.Object(nil, {
    w = 192, h = 490, pad_all = 0, border_width = 0,
    bg_color = 0, bg_opa = lvgl.OPA(100)
})
root:clear_flag(lvgl.FLAG.SCROLLABLE)
root:add_flag(lvgl.FLAG.EVENT_BUBBLE)

local function source(name)
    return path .. name .. ".rle"
end

local function image(name, x, y, w, h)
    local obj = root:Image { src = source(name) }
    obj:set { x = x, y = y, w = w, h = h }
    obj:clear_flag(lvgl.FLAG.CLICKABLE)
    return obj
end

local logo = image("top", 0, 0, 192, 106)
image("bottom", 0, 386, 192, 104)

-- Decorative reaction thresholds; these do not generate alarms.
local cfg = { fast = 110, slow = 55, energy = 30, steps = 20, shake = true, battery = 20 }
-- columns: tap, shake, walk, morning, scheduled alarm, fast, slow, vitality
-- lunch, nap, home, bedtime, late tap, combo A/B, battery, wish, 10k
-- Keep both art IDs for the same gesture. Sunday has a third variation.
local sundayFrames = {{2,"A01","A05"},3,"W03","W10","alarm",4,5,{"W02","A02"},"B08","W07","W09","B01",{"P13","A03"},"R04",{"R05","S05"},"A06",1,{"R06","D06"}}
local comboFrames = {14,15}
local sundayCombo = {sundayFrames[14],sundayFrames[15][1],sundayFrames[15][2]}
local day, ready, active = 1, false, true
local portrait = image("p1_0", 0, 106, 192, 280)
local weekday = image("label1", 36, 435, 120, 30)
local badge = image("probe1", 10, 350, 172, 32)
badge:add_flag(lvgl.FLAG.HIDDEN)
local dots = {}
for i=1,7 do dots[i] = image("dot0",55+12*(i-1),468,10,10) end

-- Two alternating snapshots. Only the local Monday and seven completion
-- bits are saved. The small check value detects partial or damaged writes.
local week, memories, retry = nil, 0, false
local marks={1,2,4,8,16,32,64}
local function marked(bits,i)
    return math.floor(bits/marks[i])%2
end
local function merge(record)
    if record and record.week==week then
        for i=1,7 do
            if marked(record.bits,i)==1 and marked(memories,i)==0 then memories=memories+marks[i] end
        end
    end
end
local function encode(w, bits)
    return string.format("M1%s%03d%03d",w,bits,(tonumber(w)%997*128+bits)%997)
end
local function readSlot(name)
    local f,_,err = io.open(name,"r")
    if not f then
        -- Never truncate an unconfirmed path. Some firmwares omit errno.
        if not err or err==2 then return {name=name, mode="a", week="", bits=0, uncertain=not err} end
        return nil
    end
    local ok,data,reason = pcall(function() return f:read(17) end)
    if not f:close() or not ok or reason then return nil end
    local w,bits = (data or ""):match("^M1(%d%d%d%d%d%d%d%d)(%d%d%d)%d%d%d$")
    bits = tonumber(bits)
    if not bits or bits>127 or data~=encode(w,bits) then w,bits="",0 end
    return {name=name, mode="w", week=w, bits=bits}
end
local function slot(name)
    local ok,record = pcall(readSlot,path..name)
    if ok then return record end
end
local function safeToAppend(f,uncertain)
    -- A failed read without errno could be a permissions error. Confirm
    -- that the file is empty before appending either a snapshot or a probe.
    if not uncertain then return true end
    local ok,size=pcall(function() return f:seek("end",0) end)
    return ok and size==0
end
local function syncMemory(commit)
    if not week or path=="" or not io or type(io.open)~="function" then return end
    local a,b = slot("rw_memory_a.txt"),slot("rw_memory_b.txt")
    merge(a)
    merge(b)
    -- Keep the newest valid copy intact, even if the clock went backwards.
    if not a or not b then return end
    if not commit then return not (a.uncertain or b.uncertain) end
    if a.week>week or b.week>week then return end
    if a.week>b.week or (a.week==b.week and a.bits>b.bits) then a,b=b,a end
    if b.week==week and b.bits==memories then return true end
    local f = io.open(a.name,a.mode)
    if not f then return end
    if not safeToAppend(f,a.uncertain) then f:close(); return end
    local ok,written = pcall(function() return f:write(encode(week,memories)) end)
    if not f:close() or not ok or not written then return end
    local check = readSlot(a.name)
    return check and check.week==week and check.bits==memories
end
local retryDelay={0,60,300}
local function refreshMemory(commit,attempt)
    local ok,saved = pcall(syncMemory,commit)
    retry=nil
    attempt=attempt or 1
    if (not ok or not saved) and retryDelay[attempt] then
        retry={commit=commit,at=os.time()+retryDelay[attempt],attempt=attempt+1}
    end
    for i,dot in ipairs(dots) do dot:set {src=source("dot"..marked(memories,i))} end
end
local function remember()
    if marked(memories,day)==1 then return false end
    memories = memories+marks[day]
    refreshMemory(true)
    return true
end
local untilTime, current = 0, 0
-- Event 22 is a quiet hydration reminder. Gestures and alarms can interrupt it.
local recent, priority = {}, {6,5,3,2,4,3,3,1,2,2,2,2,6,6,6,2,3,3,7,5,8,1}
local shown, taps, logoTaps = {}, 0, 0
local tapStart, logoStart, logoLast = 0, 0, 0
local fridayTap, pendingEnding, previewWeather
local diagnostics = {}
local function normal()
    if current==21 then
        for _,item in ipairs(diagnostics) do item.obj:add_flag(lvgl.FLAG.HIDDEN) end
        diagnostics.key=nil
    end
    untilTime, current = 0, 0
    badge:add_flag(lvgl.FLAG.HIDDEN)
    portrait:set {src = source("p"..day.."_0")}
end
local displaySeconds = 10
-- 19 is the storage check. 20 is a temporary hint, ending or seasonal card.
local function card(name,overlay,isProbe)
    current,untilTime = isProbe and 19 or 20, os.time()+displaySeconds
    if overlay then
        portrait:set {src=source("p"..day.."_0")}
        -- The root clips the six padded goal labels to one 192 px column.
        if isProbe then
            badge:set {src=source(name), x=10, w=172}
        else
            badge:set {src=source(name), x=(1-day)*192, w=6*192}
        end
        badge:clear_flag(lvgl.FLAG.HIDDEN)
    else
        badge:add_flag(lvgl.FLAG.HIDDEN)
        portrait:set {src=source(name)}
    end
end
local function ending()
    pendingEnding=false
    local count=0
    for i=1,7 do count=count+marked(memories,i) end
    card("end"..(count<3 and 1 or count<6 and 2 or count==6 and 3 or 4))
end
local seeded = false
local function chooseFrame(frame, now)
    if type(frame) ~= "table" then return frame end
    -- Some firmware builds expose only a subset of the math library.
    if not math.random then return frame[1 + now % #frame] end
    if not seeded and math.randomseed then
        math.randomseed(now)
        seeded = true
    end
    return frame[math.random(#frame)]
end
local function react(event, cooldown, upgrade)
    if not ready or not active or current==21 or logoTaps>0 then return false end
    local now = os.time()
    -- Only the first tap starts the five-second gate. A burst upgrades once.
    local key = (event==13 or event==14) and 1 or event
    if not upgrade and recent[key] and now>=recent[key] and now - recent[key] < cooldown then return false end
    if now < untilTime and current ~= event and
        (priority[current] > priority[event] or (key~=1 and priority[current]==priority[event])) then return false end
    if not upgrade then recent[key]=now end
    untilTime, current = now+displaySeconds, event
    -- All reaction frames include their own captions. The Sunday alarm has
    -- the same pose as a shake but a separate, precomposited asset.
    local options = day==7 and sundayFrames[event] or event
    if event==14 then options = day==7 and sundayCombo or comboFrames end
    local frame = chooseFrame(options,now)
    badge:add_flag(lvgl.FLAG.HIDDEN)
    portrait:set {src = source("p"..day.."_"..frame)}
    return true
end
local steps, walkedAt, battery, milestone
local heartZone, energy = 0, nil
local alarmHour, alarmMinute, targetMinute
local hasStepProgress, fallbackAt
local today, lastTick, lastMinute, birthday, holiday, springWeekend
local holidayAt
local connected, weather, temperature, unit, weatherDelay
local weatherAt,temperatureAt
local function clearWeather()
    weather,temperature,weatherAt,temperatureAt,weatherDelay=nil,nil,nil,nil,nil
end
-- No observation timestamp is exposed. Bound the age of each local reading
-- independently, even when the other channel keeps sending notifications.
local function fresh(at,now)
    return at and now>=at and now-at<3600
end
local birthdays={["0502"]=1,["0726"]=2,["0824"]=3,["0217"]=4,["0618"]=5,["1223"]=6}
-- Lunar New Year, 2025 through 2040 inclusive. No recurrence guess beyond it.
local newYear={129,217,206,126,213,203,123,211,131,219,208,128,215,204,124,212}
local function showHoliday(now)
    card("s"..day.."_"..holiday)
    holidayAt=now
end
local function dateKey(now)
    local ok,key=pcall(os.date,"%Y%m%d",now)
    if ok and type(key)=="string" and #key==8 and key:match("^%d+$") then return key end
    local valid,t=pcall(os.date,"*t",now)
    if valid and type(t)=="table" and type(t.year)=="number" and
        type(t.month)=="number" and type(t.day)=="number" then
        return string.format("%04d%02d%02d",t.year,t.month,t.day)
    end
end
local function changeDay(d,now,date,conflict)
    if ready and d==day and date==today then return end
    -- Use local noon, away from midnight and DST transitions. This works
    -- across New Year without assuming a week number or a 365-day year.
    local hour=tonumber(os.date("%H",now))
    local monday=date and dateKey(now+(12-hour)*3600-(d-1)*86400)
    if not ready or monday~=week or (not monday and d<day) then
        week,memories=monday,0
        refreshMemory(false)
    end
    today=date
    local md=date and date:sub(5)
    birthday=birthdays[md]
    local spring=date and newYear[tonumber(date:sub(1,4))-2024]==tonumber(md)
    springWeekend=spring and (d==6 or d==7)
    holiday=md=="1225" and 5 or spring and 6 or md=="0214" and 7 or nil
    holidayAt=nil
    clearWeather()
    day, ready, recent = d, true, {}
    steps, walkedAt, shown, milestone, taps, logoTaps = nil, nil, {}, false, 0, 0
    heartZone, energy, targetMinute = 0, nil, nil
    hasStepProgress, fallbackAt, fridayTap, pendingEnding = false, nil, nil, false
    previewWeather = 0
    weekday:set {src = source("label"..day)}
    normal()
    if not conflict and day==1 and active and hour>=6 and hour<10 then remember() end
end
-- A sensor or touch may precede both the wake and the weekday callbacks.
-- Share one local date snapshot across the entire burst of notifications.
local checkedAt,localDay,localDate
local function checkDate(now,hint)
    if hint==0 then hint=7 end
    if checkedAt~=now then
        checkedAt=now
        local ok,d=pcall(os.date,"%w",now)
        localDay=ok and tonumber(d) or nil
        if not localDay then
            local ok,t=pcall(os.date,"*t",now)
            if ok and type(t)=="table" and type(t.wday)=="number" then localDay=t.wday-1 end
        end
        if localDay==0 then localDay=7 end
        if localDay and (localDay<1 or localDay>7) then localDay=nil end
        localDate=dateKey(now)
        if localDay then changeDay(localDay,now,localDate,hint and hint~=localDay) end
    end
    if not localDay then
        if hint and hint>=1 and hint<=7 then changeDay(hint,now,localDate) end
        -- Without a local weekday, wait for dateWeek before crediting goals.
        if localDate~=today then return false end
    end
    return ready
end
dataman.subscribe("dateWeek", weekday, function(_,value)
    if type(value)=="number" then checkDate(os.time(),math.floor(value/256)) end
end)
-- Some builds notify a health or weather subscriber before the initial
-- weekday arrives. Initialize from local time if the runtime supports it.
if not ready then checkDate(os.time()) end
portrait:add_flag(lvgl.FLAG.CLICKABLE)
portrait:add_flag(lvgl.FLAG.EVENT_BUBBLE)
portrait:onevent(lvgl.EVENT.SHORT_CLICKED, function()
    local now=os.time()
    if not active or not checkDate(now) then return end
    logoTaps,fridayTap=0,nil
    if current==21 then normal(); return end
    if taps==0 or now<tapStart or now-tapStart>=3 then
        taps=0
        if react(tonumber(os.date("%H",now))<6 and 13 or 1,5) then
            taps,tapStart=1,now
            if day==4 or day==7 then
                if remember() and day==7 then pendingEnding=true end
            end
        end
    elseif taps<3 then
        taps=taps+1
        if taps==2 then
            if springWeekend or holiday==7 then showHoliday(now) end
        end
        if taps==3 then react(14,5,true) end
    end
end)

weekday:add_flag(lvgl.FLAG.CLICKABLE)
weekday:add_flag(lvgl.FLAG.EVENT_BUBBLE)
weekday:onevent(lvgl.EVENT.SHORT_CLICKED,function()
    local now=os.time()
    if not active or not checkDate(now) then return end
    taps,logoTaps=0,0
    if current==21 then normal(); return end
    if day==7 then ending(); return end
    if day==5 then
        if fridayTap and now>=fridayTap and now-fridayTap<3 then
            remember()
            fridayTap=nil
        else fridayTap=now end
    end
    card("goals",true)
end)

-- Opt-in, local-only persistence check, separate from the weekly snapshots.
-- An existing marker is never rewritten. A fresh Lua instance must read it
-- before we report a reload. No activity or health values are stored.
local wroteMarker=false
local function probe()
    if not io or type(io.open)~="function" or not path or path=="" then return 4 end
    local file,token=path.."rw_probe_v1.txt","RW1"
    local uncertain
    local function read()
        local f,_,errno=io.open(file,"r")
        if not f then
            if errno and errno~=2 then return 4 end -- only ENOENT means missing
            uncertain=not errno
            return nil
        end
        local ok,data=pcall(function() return f:read(4) end)
        f:close()
        if not ok or data~=token then return 5 end
        return wroteMarker and 2 or 3
    end
    local status=read()
    if status then return status end
    -- Append mode avoids truncating anything if a read was denied.
    if wroteMarker then return 4 end
    local f=io.open(file,"a")
    if not f then return 4 end
    if not safeToAppend(f,uncertain) then f:close(); return 4 end
    wroteMarker=true
    local ok,result=pcall(function() return f:write(token) end)
    local closed=f:close()
    if not ok or not result or not closed or read()~=2 then return 4 end
    return 1
end
-- Diagnostics use the same tiny bitmap font as the preview, without a
-- dependency on firmware text widgets. Reuse this pool on subsequent visits.
local function drawDiagnostics(now)
    local codeOK,tempOK=fresh(weatherAt,now),fresh(temperatureAt,now)
    local bt=connected==true and "On" or connected==false and "Off" or "NA"
    local code=codeOK and string.format("%d",weather) or weatherAt and "old" or "--"
    local degrees="--"
    if tempOK then
        local t=unit==1 and temperature*1.8+32 or temperature
        degrees=string.format("%d",math.floor(t+0.5))
    elseif temperatureAt then degrees="old" end
    local key=bt.."/"..code.."/"..degrees.."/"..(unit or "-").."/"..(weatherAt or "-")
    if diagnostics.key==key then return end
    local count=0
    local function put(name,x,y,w,h)
        count=count+1
        local item=diagnostics[count]
        if not item then
            item={obj=image(name,x,y+106,w,h)}
            diagnostics[count]=item
        else
            item.obj:set {src=source(name),x=x,y=y+106,w=w,h=h}
            item.obj:clear_flag(lvgl.FLAG.HIDDEN)
        end
    end
    local function digits(s,right,y)
        if s=="old" then put("diagOld",right-66,y,66,22); return end
        for i=1,#s do
            local ch=s:sub(i,i)
            put(ch=="-" and "diagDash" or "diag"..ch,right-(#s-i+1)*11,y,11,22)
        end
    end
    local d=today or "--------"
    digits(d:sub(1,4).."-"..d:sub(5,6).."-"..d:sub(7),173,43)
    put("diag"..bt,107,74,66,22)
    digits(code,173,105)
    if degrees=="old" or (not tempOK and unit==nil) then
        digits(degrees,173,136)
    else
        digits(degrees,149,136)
        if unit~=nil then put(unit==0 and "diagC" or "diagF",149,136,24,22)
        else digits("--",173,136) end
    end
    digits(weatherAt and os.date("%H",weatherAt) or "--",145,167)
    digits(weatherAt and os.date("%M",weatherAt) or "--",173,167)
    for i=0,3 do
        local lit=(i==0 and today and birthdays[today:sub(5)]) or holiday==4+i
        put(lit and "dot1" or "dot0",22+i%2*76,211+math.floor(i/2)*28,10,10)
    end
    for i=count+1,#diagnostics do diagnostics[i].obj:add_flag(lvgl.FLAG.HIDDEN) end
    diagnostics.key=key
end
-- Shorter gestures are prefixes of the seven-tap diagnostic. Only commit
-- them once the window closes. Whole-second clocks can reach the boundary
-- early, so don't split a continuous burst while taps are still arriving.
local function finishLogo(now)
    if logoTaps==0 then return end
    if now<logoLast then logoTaps=0; return end
    if now-logoStart<3 or now-logoLast<2 then return end
    local count=logoTaps
    logoTaps=0
    if current==21 then
        if count==1 then normal() end
    elseif count==1 then
        previewWeather=previewWeather%3+1
        card("s"..day.."_"..previewWeather)
    elseif day==7 and count==4 then
        -- Manual anniversary only. Kagari has no published birthday.
        card("s7_4")
    elseif count==5 then
        local ok,status=pcall(probe)
        card("probe"..(ok and status or 4),true,true)
    end
end
logo:add_flag(lvgl.FLAG.CLICKABLE)
logo:add_flag(lvgl.FLAG.EVENT_BUBBLE)
logo:onevent(lvgl.EVENT.SHORT_CLICKED,function()
    local now=os.time()
    if not active or not checkDate(now) then return end
    taps,fridayTap=0,nil
    -- Ignore extra taps in the original burst. A new burst on the
    -- diagnostic itself must also wait before treating one tap as exit.
    if current==21 and logoTaps==0 and now>=logoLast and now-logoLast<2 then
        logoLast=now
        return
    end
    finishLogo(now)
    if logoTaps==0 then logoStart=now end
    logoLast=now
    logoTaps=logoTaps+1
    if logoTaps==7 then
        logoTaps=0
        card("diag")
        current=21
        drawDiagnostics(now)
    end
end)

-- Missing optional channels should leave the clock and touch handler intact.
local function listen(channel, lo, hi, handle, exact)
    pcall(dataman.subscribe, channel, root, function(_, raw)
        local now=os.time()
        if not checkDate(now) then return end
        local n = type(raw)=="number" and raw/256
        if n and not exact then n=math.floor(n) end
        if n and n >= lo and n <= hi then handle(n,now)
        elseif exact then handle(nil) end
    end)
end
-- Let the optional progress subscription initialize before falling back to
-- 10,000 steps. A valid progress value, including zero, is authoritative.
listen("healthStepProgress",0,1000,function(n)
    if day==3 then
        hasStepProgress,fallbackAt=true,nil
        if n>=100 then remember() end
    end
end)
listen("healthExerciseDuration",0,1440,function(n)
    if day==5 and n>=10 then remember() end
end)
listen("healthStandCount",0,24,function(n)
    if day==6 and n>=6 then remember() end
end)
listen("healthStepCount",0,99999,function(n,now)
    local walked = steps and now>walkedAt and now-walkedAt<=60 and n-steps>=cfg.steps
    if day==2 and walked then remember() end
    if day==3 and not hasStepProgress and marked(memories,3)==0 then
        if n<10000 then fallbackAt=nil
        elseif not fallbackAt then fallbackAt=now+10 end
    end
    if day==6 and n>=3000 then remember() end
    if n>=10000 and not shown[18] then
        milestone=true
        steps,walkedAt=n,now
        return
    end
    if not steps or n<steps or now<walkedAt or now-walkedAt>60 then
        steps, walkedAt=n,now
    elseif n-steps>=cfg.steps then
        if now>walkedAt then react(3,90) end
        steps, walkedAt=n,now
    end
end)
listen("healthHeartRate",20,250,function(n)
    local zone = n>=cfg.fast and 6 or n<=cfg.slow and 7 or 0
    if zone==0 then
        if n>cfg.slow+4 and n<cfg.fast-4 then heartZone=0 end
    elseif zone~=heartZone and react(zone,300) then heartZone=zone end
end)
listen("healthMiscSevenDaysVitalityValue",0,1000,function(n) energy=n end)
listen("systemStatusBattery",0,100,function(n) battery=n end)
-- nil means the initial Bluetooth notification is pending. A confirmed
-- disconnect invalidates both readings until new data arrives after reconnect.
listen("systemStatusBluetooth",0,1,function(n)
    if n==1 then connected=true; return end
    if n==0 then connected=false else connected="invalid" end
    clearWeather()
end,true)
listen("weatherCurrentWeather",0,999,function(n,now)
    if connected==nil or connected==true then
        if n and n~=math.floor(n) then n=nil end
        weather,weatherAt,weatherDelay=n,n and now,nil
    end
end,true)
listen("weatherCurrentTemperature",-70,60,function(n,now)
    if connected==nil or connected==true then temperature,temperatureAt=n,n and now end
end,true)
listen("weatherTemperatureUnit",0,1,function(n)
    unit=(n==0 or n==1) and n or nil
end,true)
local mildCodes={[0]=true,[1]=true,[2]=true,[18]=true,[20]=true,[29]=true,[30]=true,[53]=true}
local function weatherEvent(now)
    local n=weather
    if connected~=true or not fresh(weatherAt,now) or (weatherDelay and now<weatherDelay) then return end
    if n==3 or n==4 or (n>=7 and n<=10) or n==19 or n==301 then return 1 end
    if n==6 or (n>=13 and n<=17) or n==33 then return 2 end
    if mildCodes[n] and unit==0 and fresh(temperatureAt,now) and temperature>=35 then return 3 end
end
-- The two alarm channels describe a scheduled time, not an alarm-ringing event.
listen("AppAlarmHour",0,23,function(n) alarmHour=n end)
listen("AppAlarmMinute",0,59,function(n) alarmMinute=n end)
-- Half-open local-time windows. The midnight response requires a tap.
local schedule={{360,600,4},{690,780,9},{840,900,10},{1020,1140,11},{1260,1440,12}}
local function once(event,cooldown)
    if not shown[event] and react(event,cooldown or 0) then
        shown[event]=true
        return true
    end
end
local function tick()
    if not active or not ready then return end
    local now=os.time()
    local hour=tonumber(os.date("%H",now))
    local minute=hour*60+tonumber(os.date("%M",now))
    -- A week can pass while this face is suspended, with no change in weekday.
    if not lastTick or now<lastTick or now-lastTick>60 or minute<lastMinute then
        if not checkDate(now) then return end
    end
    if (weatherAt and now<weatherAt) or (temperatureAt and now<temperatureAt)
        or (lastTick and now<lastTick) then clearWeather() end
    lastTick,lastMinute=now,minute
    if day==1 and hour>=6 and hour<10 then remember() end
    if day==3 and fallbackAt and now>=fallbackAt then
        fallbackAt=nil
        remember()
    end
    finishLogo(now)
    -- Keep the visible card stable even if a scheduled event, a weather
    -- callback or the previous card's timeout falls inside the gesture.
    if logoTaps>0 then return end
    if current==21 and now<untilTime then drawDiagnostics(now); return end
    if current~=0 and now>=untilTime then normal() end
    if current==0 and pendingEnding then ending(); return end
    if not targetMinute or minute<targetMinute or minute>targetMinute+1 then
        if alarmHour and alarmMinute then targetMinute=alarmHour*60+alarmMinute end
    end
    if not shown[5] and targetMinute and minute>=targetMinute and minute<=targetMinute+1 then
        if once(5,120) then shown[4]=true end
        return
    end
    if current~=0 then return end
    if minute==11*60+11 and once(17) then return end
    if battery and battery>0 and battery<cfg.battery and once(16) then return end
    if milestone and once(18) then milestone=false; return end
    if birthday then
        card("s"..birthday.."_4")
        birthday=nil
        return
    end
    if holiday and (not holidayAt or now-holidayAt>=7200) then
        showHoliday(now)
        return
    end
    local scene=weatherEvent(now)
    if scene and not shown[20+scene] then
        shown[20+scene]=true
        card("s"..day.."_"..scene)
        return
    end
    for _,slot in ipairs(schedule) do
        if minute>=slot[1] and minute<slot[2] and once(slot[3],3600) then return end
    end
    if energy and energy<cfg.energy and hour>=12 and hour<21 and once(8,3600) then return end
    -- One per visible half-hour window. Never catch up missed slots or wake
    -- the screen. The daily shown table also survives a screen off/on cycle.
    if hour>=9 and hour<=19 and hour%2==1 and minute%60<30 and not shown[30+hour] then
        shown[30+hour]=true
        card("drink"..day)
        current=22
    end
end
dataman.subscribe("timeSecond", root, tick)

-- Optional accelerometer, enabled only while the face is visible. Normalize
-- against gravity so devices reporting g and m/s^2 use the same thresholds.
local ok,topic=pcall(require,"topic")
local sensor, gravity, last, pulse, age, quiet
local function accel(_,status,v)
    if not active or status~=0 or not v then return end
    local a=v[1]
    if not a or not a.x or not a.y or not a.z then return end
    local m=math.sqrt(a.x*a.x+a.y*a.y+a.z*a.z)
    if not gravity then
        if m>0 then gravity,last,pulse,age,quiet=m,m,0,0,0 end
        return
    end
    age=age+1
    if age>10 then pulse=0 end
    local jump=math.abs(m-last)/gravity
    last=m
    if jump<0.15 then gravity=0.96*gravity+0.04*m end
    if quiet>0 then quiet=quiet-1; return end
    if jump>0.85 then
        pulse,age,quiet=pulse+1,0,2
        if pulse>=2 then
            pulse=0
            if checkDate(os.time()) then react(2,12) end
        end
    end
end
local function enable()
    if not cfg.shake or not ok or not topic or sensor then return end
    gravity=nil
    pcall(function()
        sensor=topic.subscribe("sensor_accel",0,accel)
        if sensor then sensor:frequency(50) end
    end)
end
function ScreenStateChangedCB(pre,now,reason)
    active=now=="ON"
    if active then
        local resumed=os.time()
        if checkDate(resumed) then
            -- Let the next batch of progress and Bluetooth notifications
            -- arrive before using an expired fallback or pre-sleep weather.
            if fallbackAt and fallbackAt<=resumed then fallbackAt=resumed+1 end
            if weatherDelay then weatherDelay=resumed+1 end
            if retry and resumed>=retry.at then refreshMemory(retry.commit,retry.attempt) end
        end
        enable()
        tick()
    else
        taps,logoTaps,fridayTap=0,0,nil
        weatherDelay=weather and 0 or nil
        if sensor then pcall(function() sensor:unsubscribe() end); sensor=nil end
        if current~=0 then normal() end
    end
end
enable()

local function clockDigit(topic, x)
    local digit = image("hours0", x, 40, 31, 58)
    dataman.subscribe(topic, digit, function(obj, value)
        local n = math.floor(value/256)
        if n >= 0 and n <= 9 then obj:set { src = source(string.format("hours%d", n)) } end
    end)
end
clockDigit("timeHourHigh", 26)
clockDigit("timeHourLow", 57)
clockDigit("timeMinuteHigh", 104)
clockDigit("timeMinuteLow", 135)

local function calendarPair(topic, x, max)
    local tens = image("month0", x, 394, 20, 34)
    local ones = image("month1", x + 20, 394, 20, 34)
    dataman.subscribe(topic, tens, function(obj, value)
        local n = math.floor(value/256)
        if n < 1 or n > max then return end
        obj:set { src = source(string.format("month%d", math.floor(n/10))) }
        ones:set { src = source(string.format("month%d", n % 10)) }
    end)
end
calendarPair("dateMonth", 45, 12)
calendarPair("dateDay", 107, 31)
