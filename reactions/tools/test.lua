-- texlua reactions/tools/test.lua [--files]
-- Local LVGL / dataman stand-ins. --files also checks each RLE's LVGL dimensions.
local base = (arg[0]:match("^(.*[/\\])") or "") .. "../app/lua/"
SCRIPT_PATH = base
local items, subscriptions, seen = {}, {}, {}
local lv = {
    FLAG = { CLICKABLE = "tap", EVENT_BUBBLE = "bubble", SCROLLABLE = "scroll", HIDDEN = "hidden" },
    EVENT = { SHORT_CLICKED = "short" },
    OPA = function(v) return v end
}
local obj = {}
obj.__index = obj
function obj:set(props)
    for k, v in pairs(props) do self[k] = v end
    if self.src and self.w and not seen[self.src] then
        seen[self.src] = true
        if arg[1] == "--files" then
            local f = assert(io.open(self.src, "rb"))
            local header = string.unpack("<I4", f:read(4))
            f:close()
            assert((header >> 10) % 2048 == self.w and (header >> 21) == self.h, self.src)
        end
    end
end
function obj:add_flag(k) self.flags[k] = true end
function obj:clear_flag(k) self.flags[k] = nil end
function obj:onevent(event, fn) self.events[event] = fn end
function lv.Object(parent, props)
    local v = setmetatable({flags = {}, events = {}}, obj)
    v:set(props)
    return v
end
function obj:Image(props)
    local v = lv.Object(self, props)
    items[#items+1] = v
    return v
end
package.preload.lvgl = function() return lv end
package.preload.dataman = function()
    return {subscribe = function(topic, widget, fn)
        assert(not subscriptions[topic])
        subscriptions[topic] = function(n) fn(widget, n * 256.0) end
    end}
end
local now=os.time{year=2026,month=12,day=14,hour=11,min=0,sec=0}
os.time=function() return now end
local motion
package.preload.topic=function() return {subscribe=function(ch,_,fn)
 assert(ch=="sensor_accel")
 motion=fn
 return {frequency=function(_,n) assert(n==50) end, unsubscribe=function() motion=nil end}
end} end
dofile(base .. "main.lua")
local function at(x,y)
    for i = #items, 1, -1 do
        local v = items[i]
        if x >= v.x and x < v.x+v.w and y >= v.y and y < v.y+v.h then return v end
    end
end
local function expect(x,y,file)
    local actual = at(x,y).src
    assert(actual == base .. file .. ".rle", file .. " expected, got " .. actual)
end
local function tap(x,y,event)
    local v = at(x,y)
    if v.flags.tap and v.events[event] then v.events[event](v,event) end
end
local function advance(n)
 now=now+n
 subscriptions.timeSecond(now%60)
end
local function check(d,ev,n)
 expect(96,200,"p"..d.."_"..n)
 assert(at(96,360).flags.hidden==(ev==0 or nil))
 if ev~=0 then expect(96,360,"e"..d.."_"..ev) end
end
local expected={{4,7,6,2,1,5,3,1},{2,3,4,1,3,5,2,5},{1,2,3,4,5,6,7,8},{3,1,5,2,1,4,5,3},{2,4,1,5,3,3,5,4},{2,4,1,3,4,5,3,5},{2,3,5,1,3,4,5,4}}
local function shake()
 for _,n in ipairs({1,2.5,1,1,2.3,1}) do motion(nil,0,{{x=0,y=0,z=n}}) end
end
for d=1,7 do
 local function reaction(e) check(d,e,expected[d][e]) end
 local function lastsTen(e)
  reaction(e)
  advance(5);reaction(e)
  advance(4);reaction(e)
  advance(1);check(d,0,0)
 end
 now=now-now%86400+86400+((7-tonumber(os.date("%H",now-now%86400)))%24)*3600
 subscriptions.dateWeek(d%7)
 expect(96,450,"label"..d)
 check(d,0,0)
 advance(1);lastsTen(4)
 tap(96,60,"short");tap(96,245,"swipe");check(d,0,0)
 tap(96,200,"short");lastsTen(1)
 shake();lastsTen(2)
 subscriptions.healthStepCount(10);advance(10);subscriptions.healthStepCount(32);lastsTen(3)
 subscriptions.healthHeartRate(0);check(d,0,0)
 subscriptions.healthHeartRate(125);lastsTen(6)
 subscriptions.healthHeartRate(130);check(d,0,0)
 subscriptions.healthHeartRate(80);subscriptions.healthHeartRate(50);lastsTen(7)
 subscriptions.AppAlarmHour(7);subscriptions.AppAlarmMinute(2);advance(60-now%60);lastsTen(5)
 advance(6*3600)
 subscriptions.healthMiscSevenDaysVitalityValue(50);advance(1);check(d,0,0)
 subscriptions.healthMiscSevenDaysVitalityValue(10);advance(1);lastsTen(8)
 -- A tap after 4 s is ignored, a tap after 5 s restarts the entire response.
 tap(96,200,"short");advance(4);tap(96,200,"short");advance(6);check(d,0,0)
 tap(96,200,"short");advance(5);tap(96,200,"short");lastsTen(1)
 shake();lastsTen(2);advance(1);shake();check(d,0,0)
 advance(1);shake();reaction(2)
 tap(96,200,"short");reaction(1)
 ScreenStateChangedCB("ON","OFF");assert(not motion)
 check(d,0,0)
 ScreenStateChangedCB("OFF","ON");assert(motion);check(d,0,0)
 subscriptions.healthStepCount(100);advance(1);subscriptions.healthStepCount(120);lastsTen(3)
 advance(30);subscriptions.healthStepCount(130);advance(49);subscriptions.healthStepCount(150);check(d,0,0)
 advance(1);subscriptions.healthStepCount(170);lastsTen(3)
 for _,pair in ipairs({{125,6},{50,7}}) do
  subscriptions.healthHeartRate(80);subscriptions.healthHeartRate(pair[1]);lastsTen(pair[2])
  subscriptions.healthHeartRate(80);advance(289);subscriptions.healthHeartRate(pair[1]);check(d,0,0)
  advance(1);subscriptions.healthHeartRate(pair[1]);lastsTen(pair[2])
 end
end
for m = 0,1439 do
    local hh, mm = m//60, m%60
    subscriptions.timeHourHigh(hh//10)
    subscriptions.timeHourLow(hh%10)
    subscriptions.timeMinuteHigh(mm//10)
    subscriptions.timeMinuteLow(mm%10)
    expect(26,40,"hours"..(hh//10))
    expect(57,40,"hours"..(hh%10))
    expect(104,40,"hours"..(mm//10))
    expect(135,40,"hours"..(mm%10))
end
for d = 1,31 do
    local month = (d-1)%12+1
    subscriptions.dateMonth(month)
    subscriptions.dateDay(d)
    expect(45,394,"month"..(month//10))
    expect(65,394,"month"..(month%10))
    expect(107,394,"month"..(d//10))
    expect(127,394,"month"..(d%10))
end
local n = 0
for _ in pairs(seen) do n=n+1 end
assert(n==132,tostring(n))
print("PASS: 56 ten-second reactions, cooldowns, priority, display on/off, invalid HR, 1440 times, 31 days and 132 images")
