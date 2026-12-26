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
local makeTime=os.time
local now=makeTime{year=2026,month=12,day=14,hour=11,min=0,sec=0}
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
 assert(at(96,360).flags.hidden==(d~=7 or ev==0 or nil))
 if d==7 and ev~=0 then
  local suffix=({A01="_A01",A05="_A05",A02="_A02",A03="_A03",S05="_S05",D06="_D06"})[n] or ""
  expect(96,360,"e"..d.."_"..ev..suffix)
 end
end
local sunday={2,3,"W03","W10",3,4,5,"W02","B08","W07","W09","B01","P13","R04","R05","A06",1,"R06"}
local function expected(d,e) return d==7 and sunday[e] or e end
-- First run with the first choice, then force the other six Sunday poses.
local random, choice = math.random, 1
math.random=function(n) assert((n==2 or n==3) and choice<=n); return choice end
local function shake()
 for _,n in ipairs({1,2.5,1,1,2.3,1}) do motion(nil,0,{{x=0,y=0,z=n}}) end
end
for d=1,7 do
 local function reaction(e) check(d,e,expected(d,e)) end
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
local function clicks(n,y)
 for _=1,n do tap(96,y or 200,"short") end
end
-- Optional host test. Run twice, in separate processes in a temporary
-- directory. Only the probe uses this directory, never the build input.
if arg[1]=="--probe" then
 assert(arg[2]=="1" or arg[2]=="3")
 SCRIPT_PATH="./"
 items,subscriptions={},{}
 dofile(base.."main.lua")
 subscriptions.dateWeek(1)
 clicks(5,22)
 assert(at(96,360).src=="./probe"..arg[2]..".rle",at(96,360).src)
 clicks(5,22)
 assert(at(96,360).src=="./probe"..(arg[2]=="1" and "2" or "3")..".rle")
 print("PASS: host persistence status "..arg[2])
 return
end
local function timeAt(d,h,m,s)
 now=makeTime{year=2026,month=12,day=13+d,hour=h,min=m,sec=s or 0}
end
for d=1,7 do
 local function checkEvent(e) check(d,e,expected(d,e)) end
 local function idle() check(d,0,0) end
 local function ten(e)
  checkEvent(e);advance(9);checkEvent(e);advance(1);idle()
 end
 timeAt(d,0,0)
 subscriptions.dateWeek(d%7)
 subscriptions.AppAlarmHour(20);subscriptions.AppAlarmMinute(5)
 advance(1);idle();clicks(1);ten(13)
 timeAt(d,5,59,59);advance(0);idle()
 advance(1);ten(4)
 -- Retry after waking must not repeat a completed greeting.
 ScreenStateChangedCB("ON","OFF");ScreenStateChangedCB("OFF","ON");idle()
 timeAt(d,10,0);clicks(3);ten(14)
 clicks(2);advance(1);clicks(1);checkEvent(14)
 advance(1);clicks(2);ten(15)
 clicks(2);advance(3);clicks(3);checkEvent(1)
 advance(2);clicks(1);ten(1)
 clicks(2);ScreenStateChangedCB("ON","OFF");clicks(3);idle()
 ScreenStateChangedCB("OFF","ON");clicks(1);idle();advance(5)
 clicks(1);ten(1)
 subscriptions.systemStatusBattery(0);advance(1);idle()
 subscriptions.systemStatusBattery(20);advance(1);idle()
 subscriptions.systemStatusBattery(255);advance(1);idle()
 clicks(1);subscriptions.systemStatusBattery(19);advance(9);checkEvent(1)
 advance(1);ten(16)
 subscriptions.systemStatusBattery(18);advance(1);idle()
 subscriptions.systemStatusBattery(9);advance(1);idle()
 subscriptions.systemStatusBattery(80)
 for _,slot in ipairs({{11,11,17},{11,30,9},{14,0,10},{17,0,11},{21,0,12}}) do
  timeAt(d,slot[1],slot[2]);advance(-1);idle()
  advance(1);ten(slot[3]);advance(1);idle()
 end
 subscriptions.healthStepCount(9980);advance(1);subscriptions.healthStepCount(10000)
 advance(1);ten(18);subscriptions.healthStepCount(10001);advance(1);idle()
 timeAt(d,23,59,59);clicks(2);checkEvent(1)
end
choice=2
subscriptions.dateWeek(1)
subscriptions.dateWeek(0)
local function alternate(event,id)
 check(7,event,id)
 choice=1
 advance(9);check(7,event,id)
 advance(1);check(7,0,0)
 choice=2
end
timeAt(7,2,0);clicks(1);alternate(13,"A03")
timeAt(7,10,0);clicks(1);alternate(1,"A01")
choice=3;clicks(1);alternate(1,"A05")
clicks(5);alternate(15,"S05")
subscriptions.healthStepCount(10000);advance(1);alternate(18,"D06")
timeAt(7,13,0);subscriptions.healthMiscSevenDaysVitalityValue(10);advance(1);alternate(8,"A02")
math.random=random
-- Fresh Lua instances simulate relaunch without ever writing to the project.
local realOpen,marker,writes,mode=io.open,nil,0,"ok"
io.open=function(name,action)
 if name~=base.."rw_probe_v1.txt" then return realOpen(name,action) end
 if mode=="error" then error("unavailable") end
 if mode=="denied" then return nil,"permission denied",13 end
 if action=="r" and not marker then return nil,"not found",2 end
 assert(action=="r" or action=="a")
 return {
   read=function(_,n) return marker:sub(1,n) end,
   write=function(self,data)
    writes=writes+1
    if mode=="full" then return nil end
    marker=(marker or "")..data
    return self
   end,
   close=function() return true end
 }
end
local function reload(d)
 d=d or 1
 items,subscriptions={},{}
 timeAt(d,10,15)
 dofile(base.."main.lua")
 subscriptions.dateWeek(d%7)
end
local function probe(id)
 clicks(5,22);expect(96,360,"probe"..id)
 advance(9);assert(not at(96,360).flags.hidden);advance(1);check(1,0,0)
end
reload();clicks(4,22);advance(3);clicks(1,22);assert(writes==0)
advance(3);probe(1);probe(2);assert(writes==1 and marker=="RW1")
reload();probe(3);assert(writes==1)
marker="bad";probe(5);assert(writes==1)
marker=nil
for _,failure in ipairs({"denied","error","full"}) do
 mode=failure;reload();probe(4);clicks(1);check(1,1,1)
end
io.open=realOpen
reload()
local hostIO=io
io=nil
clicks(5,22)
io=hostIO
expect(96,360,"probe4")
-- Cold start on Saturday, then wake and cross into the Sunday caption path.
reload(6)
expect(96,20,"top");expect(96,450,"label6");check(6,0,0)
clicks(1);check(6,1,1)
clicks(2);check(6,14,14)
clicks(2);check(6,15,15)
advance(10);check(6,0,0)
ScreenStateChangedCB("ON","OFF");ScreenStateChangedCB("OFF","ON")
expect(96,20,"top");expect(96,450,"label6");check(6,0,0)
subscriptions.systemStatusBattery(19);advance(1);check(6,16,16)
subscriptions.dateWeek(0);check(7,0,0)
shake();check(7,2,3)
subscriptions.dateWeek(1);check(1,0,0)
-- No delayed greeting after the end of a time window. A blocked greeting
-- can still play during its window once the higher-priority reply finishes.
for _,ending in ipairs({{10,0},{11,12},{13,0},{15,0},{19,0}}) do
 reload();timeAt(1,ending[1],ending[2]);advance(0);check(1,0,0)
end
reload();timeAt(1,11,29,58);clicks(1);advance(2);check(1,1,1)
advance(8);check(1,9,9)
reload()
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
assert(n==196,tostring(n))
print("PASS: 126 reactions + 6 alternative captions, 10s expiry, gestures, time windows, cooldowns, sleep, battery, 10k, simulated storage, 1440 times, 31 days, 196 images")
