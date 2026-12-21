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

image("top", 0, 0, 192, 106)
image("bottom", 0, 386, 192, 104)

-- Decorative reaction thresholds; these do not generate alarms.
local cfg = { fast = 110, slow = 55, energy = 30, steps = 20, shake = true }
-- columns: tap, shake, walk, morning, scheduled alarm, fast, slow, vitality
local frames = {
    {4,7,6,2,1,5,3,1},
    {2,3,4,1,3,5,2,5},
    {1,2,3,4,5,6,7,8},
    {3,1,5,2,1,4,5,3},
    {2,4,1,5,3,3,5,4},
    {2,4,1,3,4,5,3,5},
    {2,3,5,1,3,4,5,4}
}
local day, ready, active = 1, false, true
local portrait = image("p1_0", 0, 106, 192, 280)
local weekday = image("label1", 36, 435, 120, 30)
local badge = image("e1_1", 10, 350, 172, 32)
badge:add_flag(lvgl.FLAG.HIDDEN)
local untilTime, current = 0, 0
local recent, priority = {}, {6,5,3,2,4,3,3,1}
local function normal()
    untilTime, current = 0, 0
    badge:add_flag(lvgl.FLAG.HIDDEN)
    portrait:set {src = source("p"..day.."_0")}
end
local displaySeconds = 10
local function react(event, cooldown)
    if not ready or not active then return false end
    local now = os.time()
    if recent[event] and now - recent[event] < cooldown then return false end
    -- A tap can refresh its own response once its five-second cooldown ends.
    if now < untilTime and current ~= event and priority[current] >= priority[event] then return false end
    recent[event], untilTime, current = now, now+displaySeconds, event
    portrait:set {src = source("p"..day.."_"..frames[day][event])}
    badge:set {src = source("e"..day.."_"..event)}
    badge:clear_flag(lvgl.FLAG.HIDDEN)
    return true
end
local steps, walkedAt, greeted, energyShown, alarmShown
local heartZone, energy = 0, nil
local alarmHour, alarmMinute, targetMinute
dataman.subscribe("dateWeek", weekday, function(obj, value)
    local d = math.floor(value / 256)
    if d == 0 then d = 7 end
    if d < 1 or d > 7 or (ready and d == day) then return end
    day, ready, recent = d, true, {}
    steps, walkedAt, greeted, energyShown, alarmShown = nil, nil, false, false, false
    heartZone, energy, targetMinute = 0, nil, nil
    obj:set {src = source("label"..day)}
    normal()
end)
portrait:add_flag(lvgl.FLAG.CLICKABLE)
portrait:add_flag(lvgl.FLAG.EVENT_BUBBLE)
portrait:onevent(lvgl.EVENT.SHORT_CLICKED, function() react(1, 5) end)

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
-- The two alarm channels describe a scheduled time, not an alarm-ringing event.
listen("AppAlarmHour",0,23,function(n) alarmHour=n end)
listen("AppAlarmMinute",0,59,function(n) alarmMinute=n end)
local function tick()
    if not active or not ready then return end
    local now=os.time()
    if current~=0 and now>=untilTime then normal() end
    local hour=tonumber(os.date("%H",now))
    local minute=hour*60+tonumber(os.date("%M",now))
    if not targetMinute or minute<targetMinute or minute>targetMinute+1 then
        if alarmHour and alarmMinute then targetMinute=alarmHour*60+alarmMinute end
    end
    if not alarmShown and targetMinute and minute>=targetMinute and minute<=targetMinute+1 then
        if react(5,120) then alarmShown,greeted=true,true end
    elseif not greeted and hour>=6 and hour<10 then
        if react(4,3600) then greeted=true end
    elseif not energyShown and energy and energy<cfg.energy and hour>=12 and hour<21 then
        if react(8,3600) then energyShown=true end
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
