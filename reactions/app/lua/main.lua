-- Rewrite / Xiaomi Smart Band 9 / 192 x 490
local lvgl = require("lvgl")
local dataman = require("dataman")
local path = SCRIPT_PATH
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
-- lunch, nap, home, bedtime, late tap, triple, quintuple, battery, wish, 10k
local frames = {
    {4,7,6,2,1,5,3,1,6,5,3,2,1,4,7,5,2,6},
    {2,3,4,1,3,5,2,5,4,2,1,2,5,3,5,4,1,2},
    {1,2,3,4,5,6,7,8,8,7,3,4,1,6,2,5,7,4},
    {3,1,5,2,1,4,5,3,2,5,3,5,4,4,1,1,3,5},
    {2,4,1,5,3,3,5,4,1,5,1,5,4,4,2,5,1,3},
    {2,4,1,3,4,5,3,5,3,5,1,2,5,4,5,4,3,2},
    {{2,"A01","A05"},3,"W03","W10",3,4,5,{"W02","A02"},"B08","W07","W09","B01",{"P13","A03"},"R04",{"R05","S05"},"A06",1,{"R06","D06"}}
}
local day, ready, active = 1, false, true
local portrait = image("p1_0", 0, 106, 192, 280)
local weekday = image("label1", 36, 435, 120, 30)
local badge = image("e1_1", 10, 350, 172, 32)
badge:add_flag(lvgl.FLAG.HIDDEN)
local untilTime, current = 0, 0
local recent, priority = {}, {6,5,3,2,4,3,3,1,2,2,2,2,6,6,6,2,3,3,7}
local shown, taps, logoTaps = {}, 0, 0
local tapStart, logoStart = 0, 0
local function normal()
    untilTime, current = 0, 0
    badge:add_flag(lvgl.FLAG.HIDDEN)
    portrait:set {src = source("p"..day.."_0")}
end
local displaySeconds = 10
local seeded = false
local function chooseFrame(event, now)
    local frame = frames[day][event]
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
    if not ready or not active then return false end
    local now = os.time()
    -- All tap variants share the original five-second gate. Only the third
    -- and fifth clicks of an accepted gesture may upgrade it in place.
    local key = (event>=13 and event<=15) and 1 or event
    if not upgrade and recent[key] and now - recent[key] < cooldown then return false end
    if now < untilTime and current ~= event and
        (priority[current] > priority[event] or (key~=1 and priority[current]==priority[event])) then return false end
    if not upgrade then recent[key]=now end
    untilTime, current = now+displaySeconds, event
    local frame = chooseFrame(event, now)
    -- The first pose uses the event line. Alternatives use their own pose ID.
    local pool = frames[day][event]
    local suffix = (type(pool)=="table" and frame~=pool[1]) and "_"..frame or ""
    portrait:set {src = source("p"..day.."_"..frame)}
    badge:set {src = source("e"..day.."_"..event..suffix)}
    badge:clear_flag(lvgl.FLAG.HIDDEN)
    return true
end
local steps, walkedAt, battery, milestone
local heartZone, energy = 0, nil
local alarmHour, alarmMinute, targetMinute
dataman.subscribe("dateWeek", weekday, function(obj, value)
    local d = math.floor(value / 256)
    if d == 0 then d = 7 end
    if d < 1 or d > 7 or (ready and d == day) then return end
    day, ready, recent = d, true, {}
    steps, walkedAt, shown, milestone, taps, logoTaps = nil, nil, {}, false, 0, 0
    heartZone, energy, targetMinute = 0, nil, nil
    obj:set {src = source("label"..day)}
    normal()
end)
portrait:add_flag(lvgl.FLAG.CLICKABLE)
portrait:add_flag(lvgl.FLAG.EVENT_BUBBLE)
portrait:onevent(lvgl.EVENT.SHORT_CLICKED, function()
    if not active or not ready then return end
    logoTaps=0
    local now=os.time()
    if taps==0 or now<tapStart or now-tapStart>=3 then
        taps=0
        if react(tonumber(os.date("%H",now))<6 and 13 or 1,5) then
            taps,tapStart=1,now
        end
    else
        taps=taps+1
        if taps==3 then react(14,5,true) end
        if taps==5 then react(15,5,true); taps=0 end
    end
end)

-- Opt-in, local-only persistence check. No filesystem access at startup.
-- An existing marker is never rewritten. A fresh Lua instance must read it
-- before we report a reload. No activity or health values are stored.
local wroteMarker=false
local function probe()
    if not io or type(io.open)~="function" or not path or path=="" then return 4 end
    local file,token=path.."rw_probe_v1.txt","RW1"
    local function read()
        local f,_,errno=io.open(file,"r")
        if not f then
            if errno and errno~=2 then return 4 end -- only ENOENT means missing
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
    wroteMarker=true
    local ok,result=pcall(function() return f:write(token) end)
    local closed=f:close()
    if not ok or not result or not closed or read()~=2 then return 4 end
    return 1
end
logo:add_flag(lvgl.FLAG.CLICKABLE)
logo:add_flag(lvgl.FLAG.EVENT_BUBBLE)
logo:onevent(lvgl.EVENT.SHORT_CLICKED,function()
    if not active or not ready then return end
    local now=os.time()
    taps=0
    if logoTaps==0 or now<logoStart or now-logoStart>=3 then logoStart,logoTaps=now,0 end
    logoTaps=logoTaps+1
    if logoTaps~=5 then return end
    logoTaps=0
    local ok,status=pcall(probe)
    normal()
    current,untilTime=19,now+displaySeconds
    badge:set {src=source("probe"..(ok and status or 4))}
    badge:clear_flag(lvgl.FLAG.HIDDEN)
end)

-- Missing optional channels should leave the clock and touch handler intact.
local function listen(channel, lo, hi, handle)
    pcall(dataman.subscribe, channel, root, function(_, raw)
        if type(raw) ~= "number" or not ready then return end
        local n = raw // 256
        if n >= lo and n <= hi then handle(n) end
    end)
end
listen("healthStepCount",0,99999,function(n)
    local now=os.time()
    if n>=10000 and not shown[18] then
        milestone=true
        steps,walkedAt=n,now
        return
    end
    if not steps or n<steps or now-walkedAt>60 then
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
    if current~=0 and now>=untilTime then normal() end
    local hour=tonumber(os.date("%H",now))
    local minute=hour*60+tonumber(os.date("%M",now))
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
    for _,slot in ipairs(schedule) do
        if minute>=slot[1] and minute<slot[2] and once(slot[3],3600) then return end
    end
    if energy and energy<cfg.energy and hour>=12 and hour<21 then
        once(8,3600)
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
        if pulse>=2 then pulse=0; react(2,12) end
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
        enable()
        tick()
    else
        taps,logoTaps=0,0
        if sensor then pcall(function() sensor:unsubscribe() end); sensor=nil end
        if current~=0 then normal() end
    end
end
enable()

local function clockDigit(topic, x)
    local digit = image("hours0", x, 40, 31, 58)
    dataman.subscribe(topic, digit, function(obj, value)
        local n = value // 256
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
        local n = value // 256
        if n < 1 or n > max then return end
        obj:set { src = source(string.format("month%d", n // 10)) }
        ones:set { src = source(string.format("month%d", n % 10)) }
    end)
end
calendarPair("dateMonth", 45, 12)
calendarPair("dateDay", 107, 31)
