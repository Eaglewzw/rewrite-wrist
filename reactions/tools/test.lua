-- texlua reactions/tools/test.lua [--files]
-- Local LVGL / dataman stand-ins. --files also checks each RLE's LVGL dimensions.
-- In an empty scratch directory, launch this script twice with --memory 1
-- then --memory 3 to test real filesystem snapshots across Lua processes.
local base = (arg[0]:match("^(.*[/\\])") or "") .. "../app/lua/"
SCRIPT_PATH = base
-- Virtual local storage must be installed BEFORE the first face is loaded.
-- Never let a goal or a simulated read failure write to the build directory.
local hostIO,realOpen=io,io.open
local unpackList=table.unpack or unpack
local A,B,probeName="rw_memory_a.txt","rw_memory_b.txt","rw_probe_v1.txt"
local files,writes,mode,faultPath={},0,nil,nil
local function resetDisk()
    files,writes,mode,faultPath={},0,nil,nil
end
local function mockOpen(name,action)
    local key=name:sub(#base+1)
    assert(name==base..key and (key==A or key==B or key==probeName),name)
    local fault=(not faultPath or key==faultPath) and mode
    if fault=="error" then error("unavailable") end
    if fault=="denied" then return nil,"permission denied",13 end
    if fault=="uncertain" and action=="r" then return nil,"unknown" end
    if action=="r" and not files[key] then return nil,"missing",2 end
    assert(action=="r" or action=="a" or action=="w")
    if action=="w" then files[key]="" end
    return {
        read=function(_,n)
            if fault=="read" then error("read failure") end
            return files[key]:sub(1,n)
        end,
        write=function(self,data)
            writes=writes+1
            if fault=="full" then return nil end
            if fault=="partial" then data=data:sub(1,5) end
            files[key]=(files[key] or "")..data
            return self
        end,
        seek=function() return #(files[key] or "") end,
        close=function() return fault~="close" end
    }
end
io.open=mockOpen
local items, subscriptions, seen = {}, {}, {}
local hiddenChannels,initial={},{}
local lv = {
    FLAG = { CLICKABLE = "tap", EVENT_BUBBLE = "bubble", SCROLLABLE = "scroll", HIDDEN = "hidden" },
    EVENT = { SHORT_CLICKED = "short" },
    OPA = function(v) return v end
}
local obj = {}
obj.__index = obj
local function checkImage(src,w,h)
    if arg[1]=="--files" then
        local f = assert(realOpen(src, "rb"))
        local _,a,b,c = f:read(4):byte(1,4)
        f:close()
        -- Width and height are consecutive 11-bit fields, starting at bit 10.
        assert(math.floor(a/4)+(b%32)*64==w and math.floor(b/32)+c*8==h,src)
    end
end
function obj:set(props)
    for k, v in pairs(props) do self[k] = v end
    if self.src and self.w and not seen[self.src] then
        seen[self.src] = true
        checkImage(self.src,self.w,self.h)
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
        if hiddenChannels[topic] then error("unsupported") end
        assert(not subscriptions[topic])
        subscriptions[topic] = function(n) fn(widget, n * 256.0) end
        if initial[topic]~=nil then subscriptions[topic](initial[topic]) end
    end}
end
local makeTime,hostDate=os.time,os.date
local function moment(y,m,d,h,min,s)
    return makeTime{year=y,month=m,day=d,hour=h or 10,min=min or 15,sec=s or 0}
end
local now=moment(2026,12,14)
os.time=function() return now end
local motion
package.preload.topic=function() return {subscribe=function(ch,_,fn)
 assert(ch=="sensor_accel")
 motion=fn
 return {frequency=function(_,n) assert(n==50) end, unsubscribe=function() motion=nil end}
end} end
local function timeAt(d,h,m,s)
    now=moment(2026,12,13+d,h,m,s)
end
local function start()
    items,subscriptions={},{}
    dofile(base.."main.lua")
    subscriptions.dateWeek(tonumber(hostDate("%w",now)))
end
local function reload(d,h,m)
    timeAt(d or 1,h,m)
    start()
end
local function at(x,y)
    for i = #items, 1, -1 do
        local v = items[i]
        if x >= v.x and x < v.x+v.w and y >= v.y and y < v.y+v.h then return v end
    end
end
local function expect(x,y,file)
    local actual = at(x,y).src
    assert(actual == SCRIPT_PATH .. file .. ".rle", file .. " expected, got " .. actual)
end
local function tap(x,y,event)
    for i=#items,1,-1 do
        local v=items[i]
        if v.flags.tap and not v.flags.hidden and x>=v.x and x<v.x+v.w and y>=v.y and y<v.y+v.h then
            if v.events[event] then v.events[event](v,event) end
            return
        end
    end
end
local function advance(n)
 now=now+n
 subscriptions.timeSecond(now%60)
end
local function check(d,ev,n)
 expect(96,200,"p"..d.."_"..n)
 assert(at(96,360).flags.hidden)
end
local function frame(name)
 expect(96,200,name)
 assert(at(96,360).flags.hidden)
end
local function overlay(name)
 local goal=tonumber(name:match("^goal(%d)$"))
 local label=at(96,360)
 expect(96,360,goal and "goals" or name)
 assert(not label.flags.hidden)
 assert(label.x==(goal and (1-goal)*192 or 10) and label.w==(goal and 1152 or 172))
end
local function progress(bits)
 for i=1,7 do
    local x=55+12*(i-1)
    expect(x,468,"dot"..(math.floor(bits/2^(i-1))%2))
    local dot=at(x,468)
    assert(dot.x==x and dot.y==468 and dot.w==10 and dot.h==10 and not dot.flags.tap)
 end
end
local sunday={2,3,"W03","W10","alarm",4,5,"W02","B08","W07","W09","B01","P13","R04","R05","A06",1,"R06"}
local function expected(d,e) return d==7 and sunday[e] or e end
-- Exercise all variants deterministically, including the single combo gesture.
local random, choice = math.random, 1
math.random=function(n) assert((n==2 or n==3) and choice<=n); return choice end
local function shake()
 for _,n in ipairs({1,2.5,1,1,2.3,1}) do motion(nil,0,{{x=0,y=0,z=n}}) end
end
local function clicks(n,y)
 for _=1,n do tap(96,y or 200,"short") end
end
-- Opt in to real file IO only from a scratch directory.
if arg[1]=="--memory" then
 assert(arg[2]=="1" or arg[2]=="3")
 SCRIPT_PATH="./"
 io.open=realOpen
 if arg[2]=="1" then
    for _,name in ipairs({A,B}) do
        local f=realOpen(name,"r")
        if f then f:close();error("Use a fresh scratch directory; found "..name) end
    end
    reload(1,7,0);progress(1)
    timeAt(2);subscriptions.dateWeek(2)
    subscriptions.healthStepCount(10);advance(30);subscriptions.healthStepCount(30);progress(3)
    timeAt(3);subscriptions.dateWeek(3);subscriptions.healthStepProgress(100);progress(7)
 else
    reload(7);progress(7);clicks(1,450);frame("end2");progress(7)
 end
 for name,bits in pairs({[A]="007",[B]="003"}) do
    local f=assert(realOpen(name,"rb"))
    local record=f:read(17)
    f:close()
    assert(#record==16 and record:sub(1,13)=="M120261214"..bits,name)
 end
 print("PASS: host weekly memory "..(arg[2]=="1" and "written" or "restored").." (3 marks, 2 snapshots)")
 return
end
if arg[1]=="--probe" then
 assert(arg[2]=="1" or arg[2]=="3")
 SCRIPT_PATH="./"
 io.open=realOpen
 start()
 clicks(5,22);advance(3)
 assert(at(96,360).src=="./probe"..arg[2]..".rle",at(96,360).src)
 clicks(5,22);advance(3)
 assert(at(96,360).src=="./probe"..(arg[2]=="1" and "2" or "3")..".rle")
 print("PASS: host persistence status "..arg[2])
 return
end
start()
local firstSunday=true
for d=1,7 do
 local function reaction(e) check(d,e,expected(d,e)) end
 local function lastsTen(e)
  reaction(e)
  advance(5);reaction(e)
  advance(4);reaction(e)
  advance(1)
  if d==7 and e==1 and firstSunday then
   firstSunday=false
   frame("end2");advance(9);frame("end2");advance(1)
  end
  check(d,0,0)
 end
 timeAt(d,7,0)
 subscriptions.dateWeek(d%7)
 expect(96,450,"label"..d)
 check(d,0,0)
 advance(1);lastsTen(4)
 tap(96,60,"short");tap(96,245,"swipe");advance(3);frame("s"..d.."_1");advance(10);check(d,0,0)
 tap(96,200,"short");lastsTen(1)
 shake();lastsTen(2)
 subscriptions.healthStepCount(10);advance(10);subscriptions.healthStepCount(32);lastsTen(3)
 subscriptions.healthHeartRate(0);check(d,0,0)
 subscriptions.healthHeartRate(125);lastsTen(6)
 subscriptions.healthHeartRate(130);check(d,0,0)
 subscriptions.healthHeartRate(80);subscriptions.healthHeartRate(50);lastsTen(7)
 subscriptions.AppAlarmHour(7);subscriptions.AppAlarmMinute(2);advance(60-now%60);lastsTen(5)
 advance(6*3600);frame("drink"..d);advance(10)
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
 for variant=1,(d==7 and 3 or 2) do
  choice=1
  clicks(2);advance(1)
  choice=variant
  local pose=d==7 and ({"R04","R05","S05"})[variant] or 13+variant
  clicks(1);check(d,14,pose)
  -- Changing the RNG must not affect an already selected frame or its expiry.
  choice=variant==1 and 2 or 1
  advance(1);clicks(5);check(d,14,pose)
  advance(8);check(d,14,pose)
  advance(1);idle()
 end
 choice=1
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
 timeAt(d,11,0);advance(0);frame("drink"..d);advance(10);idle()
 for _,slot in ipairs({{11,11,17},{11,30,9},{14,0,10},{17,0,11},{21,0,12}}) do
  timeAt(d,slot[1],slot[2]);advance(-1);idle()
  advance(1)
  if slot[1]==17 then
   checkEvent(11);advance(9);checkEvent(11);advance(1);frame("drink"..d);advance(10)
  else ten(slot[3]) end
  advance(1);idle()
 end
 subscriptions.healthStepCount(9980);advance(1);subscriptions.healthStepCount(10000)
 advance(1);ten(18);subscriptions.healthStepCount(10001);advance(1);idle()
 timeAt(d,23,59,59);clicks(2);checkEvent(1)
end
choice=2
reload(7,2,0)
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
choice=3;clicks(3);alternate(14,"S05")
subscriptions.healthStepCount(10000);advance(1);alternate(18,"D06")
timeAt(7,13,30);subscriptions.healthMiscSevenDaysVitalityValue(10);advance(1);alternate(8,"A02")
math.random=random
-- Fresh Lua instances simulate relaunch without ever writing to the project.
resetDisk()
local function probe(id)
 clicks(5,22);advance(3);overlay("probe"..id)
 advance(9);assert(not at(96,360).flags.hidden);advance(1);check(1,0,0)
end
reload();clicks(4,22);advance(3);clicks(1,22);assert(writes==0)
advance(3);probe(1);probe(2);assert(writes==1 and files[probeName]=="RW1")
reload();probe(3);assert(writes==1)
files[probeName]="bad";probe(5);assert(writes==1)
files[probeName]=nil
for _,failure in ipairs({"denied","error","full"}) do
 mode=failure;reload();probe(4);clicks(1);check(1,1,1)
end
resetDisk();reload();probe(1);reload()
mode,faultPath="uncertain",probeName
probe(4);assert(writes==1 and files[probeName]=="RW1")
resetDisk()
reload()
io=nil
clicks(5,22);advance(3)
io=hostIO
expect(96,360,"probe4")
-- Cold start on Saturday, then wake and cross into the Sunday caption path.
reload(6)
expect(96,20,"top");expect(96,450,"label6");check(6,0,0)
clicks(1);check(6,1,1)
math.random=function() return 1 end
clicks(2);check(6,14,14)
clicks(2);check(6,14,14)
math.random=random
advance(10);check(6,0,0)
ScreenStateChangedCB("ON","OFF");ScreenStateChangedCB("OFF","ON")
expect(96,20,"top");expect(96,450,"label6");check(6,0,0)
subscriptions.systemStatusBattery(19);advance(1);check(6,16,16)
timeAt(7);subscriptions.dateWeek(0);check(7,0,0)
shake();check(7,2,3)
timeAt(8);subscriptions.dateWeek(1);check(1,0,0)
-- No delayed greeting after the end of a time window. A blocked greeting
-- can still play during its window once the higher-priority reply finishes.
for _,ending in ipairs({{10,0},{11,12},{13,0},{15,0},{19,0}}) do
 reload();timeAt(1,ending[1],ending[2]);advance(0)
 if ending[1]==10 then check(1,0,0) else frame("drink1") end
end
reload();timeAt(1,11,29,58);clicks(1);advance(2);check(1,1,1)
advance(8);check(1,9,9)
reload()
for m = 0,1439 do
    local hh, mm = math.floor(m/60), m%60
    subscriptions.timeHourHigh(math.floor(hh/10))
    subscriptions.timeHourLow(hh%10)
    subscriptions.timeMinuteHigh(math.floor(mm/10))
    subscriptions.timeMinuteLow(mm%10)
    expect(26,40,"hours"..math.floor(hh/10))
    expect(57,40,"hours"..(hh%10))
    expect(104,40,"hours"..math.floor(mm/10))
    expect(135,40,"hours"..(mm%10))
end
for d = 1,31 do
    local month = (d-1)%12+1
    subscriptions.dateMonth(month)
    subscriptions.dateDay(d)
    expect(45,394,"month"..math.floor(month/10))
    expect(65,394,"month"..(month%10))
    expect(107,394,"month"..math.floor(d/10))
    expect(127,394,"month"..(d%10))
end

-- Earn one new goal per day, starting a new Lua instance on every day.
-- Reading a hint never grants that day's mark.
local function goal(d)
    reload(d)
    if d==1 then
        timeAt(1,7,0);advance(0)
    elseif d==2 then
        subscriptions.healthStepCount(100);advance(60);subscriptions.healthStepCount(120)
    elseif d==3 then subscriptions.healthStepProgress(100)
    elseif d==4 then clicks(1)
    elseif d==5 then clicks(2,450);overlay("goal5")
    elseif d==6 then subscriptions.healthStandCount(6)
    else clicks(1) end
end
local function cycle()
    ScreenStateChangedCB("ON","OFF")
    ScreenStateChangedCB("OFF","ON")
end
-- Normal operation shows at most one card per slot, across standby and
-- repeated ticks. Timed greetings win at 09:00 and 17:00.
resetDisk();reload(2,8,59)
for _,hour in ipairs({9,11,13,15,17,19}) do
    timeAt(2,hour,0);advance(0)
    if hour==9 then check(2,4,4);advance(10) end
    if hour==17 then check(2,11,11);advance(10) end
    frame("drink2");advance(9);frame("drink2");advance(1);check(2,0,0)
    cycle();advance(60);check(2,0,0)
end
timeAt(2,20,0);advance(0);check(2,0,0)
timeAt(3,15,0);advance(0);frame("drink3");cycle();check(3,0,0)
reload(3,14,59);ScreenStateChangedCB("ON","OFF")
timeAt(3,15,0);advance(0);check(3,0,0)
timeAt(3,15,30);ScreenStateChangedCB("OFF","ON");check(3,0,0)
reload(3,15,29);cycle();frame("drink3");clicks(1);check(3,1,1)
reload(3,15,0);subscriptions.AppAlarmHour(15);subscriptions.AppAlarmMinute(0)
advance(0);check(3,5,5);advance(10);frame("drink3")
reload(3,11,11);advance(0);check(3,17,17);advance(10);frame("drink3")
reload(3,15,29);timeAt(3,15,29,54);clicks(1);advance(10);check(3,0,0)
for d=1,6 do
    resetDisk();reload(d)
    clicks(1,450);overlay("goal"..d);progress(0)
    advance(9);overlay("goal"..d)
    advance(1);check(d,0,0);progress(0)
    assert(writes==0)
end
local endings={1,1,1,2,2,2,3,4}
math.random=function() return 1 end
for count=0,6 do
    resetDisk()
    for d=1,count do
        goal(d);progress(2^d-1);assert(writes==d)
    end
    local before=2^count-1
    reload(7);progress(before)
    clicks(1,450);frame("end"..endings[count+1]);progress(before)
    advance(10);check(7,0,0)
    clicks(1);check(7,1,2);progress(before+64)
    advance(1);clicks(2);check(7,14,"R04")
    advance(1);clicks(2);check(7,14,"R04")
    advance(8);check(7,14,"R04")
    advance(1);frame("end"..endings[count+2])
    advance(9);frame("end"..endings[count+2]);advance(1);check(7,0,0)
    -- Later taps (including after relaunch) do not replay automatically.
    reload(7);progress(before+64)
    clicks(1);check(7,1,2);advance(10);check(7,0,0)
    clicks(1,450);frame("end"..endings[count+2])
    assert(writes==count+1)
    for name,contents in pairs(files) do
        assert((name==A or name==B) and #contents==16 and contents:match("^M120261214%d%d%d%d%d%d$"))
    end
end
for i=1,60 do advance(1) end
assert(writes==7 and files[A] and files[B])

-- Time windows include the lower boundary and exclude the upper one.
resetDisk();reload(1,5,59);advance(59);progress(0)
clicks(1);advance(1);check(1,13,13);progress(1)
cycle();progress(1);assert(writes==1)
resetDisk();reload(1,9,59);progress(1)
resetDisk();reload(1,5,59);ScreenStateChangedCB("ON","OFF")
advance(120);progress(0)
timeAt(1,10,0);ScreenStateChangedCB("OFF","ON");progress(0)

-- A blocked or superseded walk still counts. Same-second bursts and stale
-- baselines do not. Ten thousand steps still get the original milestone.
resetDisk();reload(2)
subscriptions.healthStepCount(0);subscriptions.healthStepCount(20);progress(0)
advance(61);subscriptions.healthStepCount(9961);progress(0)
advance(1);subscriptions.healthStepCount(9980);progress(0)
clicks(1);advance(1);subscriptions.healthStepCount(10000);progress(2)
check(2,1,1);advance(9);check(2,18,18)
subscriptions.healthStepCount(10020);progress(2);assert(writes==1)

-- Progress can arrive before or after the step count. A late valid zero
-- cancels fallback just like any other reading below the actual goal.
for _,value in ipairs({0,75,99}) do
    resetDisk();reload(3)
    subscriptions.healthStepCount(10000);advance(9);progress(0)
    subscriptions.healthStepProgress(value);advance(11);progress(0)
    subscriptions.healthStepCount(12000);advance(11);progress(0)
    subscriptions.healthStepProgress(100);progress(4)
    subscriptions.healthStepProgress(110);assert(writes==1)
end
resetDisk();reload(3)
subscriptions.healthStepProgress(101);progress(4)
resetDisk();hiddenChannels.healthStepProgress=true;reload(3)
assert(not subscriptions.healthStepProgress)
subscriptions.healthStepCount(9999);advance(10);progress(0)
subscriptions.healthStepCount(10000);advance(9);progress(0)
subscriptions.healthStepCount(10001);advance(1);progress(4)
hiddenChannels={}
for _,hasReading in ipairs({true,false}) do
    resetDisk();reload(3);subscriptions.healthStepCount(10000)
    ScreenStateChangedCB("ON","OFF");advance(15);ScreenStateChangedCB("OFF","ON")
    progress(0);advance(0);progress(0)
    if hasReading then subscriptions.healthStepProgress(55) end
    advance(1);progress(hasReading and 0 or 4)
end

resetDisk();reload(4);shake();progress(0)
clicks(5);progress(8);assert(writes==1)
resetDisk();reload(5)
subscriptions.healthExerciseDuration(9);progress(0)
subscriptions.healthExerciseDuration(10);progress(16)
clicks(2,450);assert(writes==1)
resetDisk();reload(5)
clicks(1,450);advance(3);clicks(1,450);progress(0)
cycle();clicks(1,450);progress(0)
clicks(1);clicks(1,450);progress(0)
advance(2);clicks(1,450);progress(16);overlay("goal5")
resetDisk();reload(6)
subscriptions.healthStandCount(5);subscriptions.healthStepCount(2999);progress(0)
subscriptions.healthStepCount(3000);progress(32)
subscriptions.healthStandCount(6);assert(writes==1)
resetDisk();reload(7);clicks(1);cycle();frame("end1");advance(10);check(7,0,0)

-- A local Monday, including one in December, owns the full following week.
resetDisk();now=moment(2026,12,28,7,0);start();progress(1)
now=moment(2027,1,1);start();progress(1);clicks(2,450);progress(17)
now=moment(2027,1,3);start();progress(17);clicks(1);progress(81)
now=moment(2027,1,3,23,59,59);advance(0)
advance(1);progress(0);expect(96,450,"label1");check(1,0,0);assert(writes==3)
advance(6*3600);progress(1);assert(writes==4)
assert(files[B]:sub(1,10)=="M120270104")
ScreenStateChangedCB("ON","OFF")
now=moment(2027,1,11);ScreenStateChangedCB("OFF","ON");progress(0)
subscriptions.dateWeek(1);progress(0);assert(writes==4)

-- A sensor or a tap can arrive before the first tick / weekday notification
-- after midnight. Use its local date, including after a full week asleep.
resetDisk();reload(6,11,1);advance(1);ScreenStateChangedCB("ON","OFF")
timeAt(7,11,1);subscriptions.healthStepCount(3001)
ScreenStateChangedCB("OFF","ON");progress(0);assert(writes==0)
resetDisk();reload(4);ScreenStateChangedCB("ON","OFF")
timeAt(5);subscriptions.healthExerciseDuration(10)
subscriptions.systemStatusBluetooth(1);subscriptions.weatherCurrentWeather(8)
ScreenStateChangedCB("OFF","ON");progress(16);frame("s5_1");assert(writes==1)
resetDisk();reload(4);ScreenStateChangedCB("ON","OFF")
timeAt(5);subscriptions.weatherCurrentWeather(8);subscriptions.systemStatusBluetooth(1)
ScreenStateChangedCB("OFF","ON");frame("s5_1")
resetDisk();goal(1);reload(3);ScreenStateChangedCB("ON","OFF")
timeAt(10);subscriptions.healthStepProgress(100);ScreenStateChangedCB("OFF","ON")
progress(4);assert(writes==2 and files[B]:sub(1,10)=="M120261221")
resetDisk();reload(3);timeAt(4);clicks(1);progress(8);check(4,1,1)
timeAt(5);clicks(2,450);progress(24);overlay("goal5")
timeAt(6);clicks(1,22);advance(3);frame("s6_1")
timeAt(7);clicks(1);progress(88);check(7,1,2)
timeAt(8);shake();check(1,2,2);progress(0)

-- Stale weekday data cannot create a future, non-Monday archive.
resetDisk();reload(7,7,0);advance(1);subscriptions.dateWeek(1);advance(1)
progress(0);expect(96,450,"label7");assert(writes==0)
subscriptions.dateWeek(0);clicks(1);progress(64)
assert(writes==1 and files[A]:sub(1,10)=="M120261214")
resetDisk();initial={dateWeek=1};reload(7,7,0);initial={}
expect(96,450,"label7");progress(0);assert(writes==0)
-- A burst of sensor callbacks does not repeat calendar formatting.
resetDisk();reload(4)
local dateCalls=0
os.date=function(fmt,t)
    if fmt=="%w" or fmt=="%Y%m%d" then dateCalls=dateCalls+1 end
    return hostDate(fmt,t)
end
now=now+1
for i=1,20 do
    subscriptions.healthStepCount(20+i);subscriptions.healthHeartRate(80)
    subscriptions.systemStatusBluetooth(1);subscriptions.weatherCurrentWeather(0)
end
clicks(1);progress(8);assert(dateCalls==2)
os.date=hostDate

-- Corruption, a partial replacement, and unavailable storage must leave
-- the prior valid snapshot and the rest of the face usable.
resetDisk();goal(1);goal(2);goal(3);progress(7)
files[A]=files[A]:sub(1,15).."X"
reload(4);progress(3);clicks(1);progress(11)
reload(4);progress(11)
for _,fault in ipairs({"full","partial","denied","error","close","read"}) do
    resetDisk();goal(1);goal(2)
    local good=files[B]
    mode,faultPath=fault,A
    goal(3);progress(7);assert(files[B]==good)
    mode,faultPath=nil,nil
    reload(3);progress(3)
    subscriptions.healthStepProgress(100);progress(7)
    reload(3);progress(7)
end
resetDisk();goal(1);goal(2)
mode,faultPath="partial",A
goal(3);progress(7)
for i=1,30 do advance(1) end
assert(writes==3)
mode=nil;cycle();cycle();assert(writes==4);reload(3);progress(7)
mode,faultPath="error",A
reload(4);progress(3);mode=nil;cycle();progress(7);assert(writes==4)
local intact=files[A]
mode,faultPath="uncertain",A
reload(4);clicks(1);assert(files[A]==intact and writes==4)
mode=nil;cycle();progress(15);assert(writes==5)
resetDisk();goal(1);goal(2);mode,faultPath="uncertain",B
reload(3);progress(1);mode=nil;cycle();progress(3);assert(writes==2)
-- Retry only on wakes, with backoff and a strict per-update cap.
for _,recovers in ipairs({true,false}) do
    resetDisk();reload(4);mode,faultPath="full",A
    clicks(1);cycle();cycle();progress(8);assert(writes==2)
    advance(59);cycle();assert(writes==2)
    advance(1);cycle();assert(writes==3)
    if recovers then mode=nil end
    advance(299);cycle();assert(writes==3)
    advance(1);cycle();advance(600);cycle();assert(writes==4)
    if recovers then reload(4);progress(8) end
end
resetDisk();initial={healthStepCount=3000}
reload(6);progress(32);initial={}
-- Limited date formatting must leave same-session play and the clock intact.
resetDisk();initial={healthStepCount=3200}
os.date=function(fmt,t)
    if fmt=="%w" then error("unsupported weekday") end
    return hostDate(fmt,t)
end
reload(6);progress(32);initial={}
resetDisk()
os.date=function(fmt,t)
    if fmt=="%w" or fmt=="%Y%m%d" or fmt=="*t" then error("unsupported format") end
    return hostDate(fmt,t)
end
reload(4);clicks(1);progress(8)
timeAt(5);subscriptions.dateWeek(5);clicks(2,450);progress(24)
timeAt(8);subscriptions.dateWeek(1);progress(0);assert(writes==0)
os.date=hostDate
resetDisk();io=nil
reload(4);clicks(1);progress(8);cycle();progress(8)
timeAt(5);subscriptions.dateWeek(5);clicks(2,450);progress(24)
timeAt(6);subscriptions.dateWeek(6);subscriptions.healthStepCount(3000);progress(56)
timeAt(7);subscriptions.dateWeek(0);clicks(1);progress(120)
advance(10);frame("end2");assert(writes==0)
reload(7);progress(0)
io=hostIO

-- The Key logo previews all three weather scenes independently of weather
-- data. Four Sunday taps are a manual-only anniversary, five stay the probe.
resetDisk()
for d=1,7 do
    reload(d)
    for i=1,3 do
        clicks(1,22);advance(2);check(d,0,0)
        advance(1);frame("s"..d.."_"..i);advance(10)
    end
    clicks(4,22);advance(2);check(d,0,0);advance(1)
    if d==7 then frame("s7_4");advance(10) else check(d,0,0) end
    clicks(5,22);advance(2);check(d,0,0)
    advance(1);overlay(d==1 and "probe1" or "probe3");progress(0)
end
assert(writes==1 and files[probeName]=="RW1")
local function conditions(code,celsius,unit,connected)
    if connected then subscriptions.systemStatusBluetooth(connected) end
    if code then subscriptions.weatherCurrentWeather(code) end
    if celsius then subscriptions.weatherCurrentTemperature(celsius) end
    if unit then subscriptions.weatherTemperatureUnit(unit) end
    advance(1)
end
for scene,codes in ipairs({{3,4,7,8,9,10,19,301},{6,13,14,15,16,17,33},{0,1,2,18,20,29,30,53}}) do
    for _,code in ipairs(codes) do
        reload();conditions(code,35,0,1);frame("s1_"..scene)
        advance(9);frame("s1_"..scene);advance(1);check(1,0,0)
        cycle();advance(10);check(1,0,0)
    end
end
for _,values in ipairs({
    {3,30,0,0},{3,30,0,2},{13,30,0},{99,40,0,1},{123,37,0,1},
    {5,38,0,1},{0,61,0,1},{0,34,0,1},{0,38,1,1},{0,38,2,1},
    {3,30,0,1.5},{7.5,35,0,1},{0,35,0.5,1}
}) do
    reload();conditions(unpackList(values));check(1,0,0)
end
reload();conditions(0,35,nil,1);check(1,0,0)
subscriptions.weatherTemperatureUnit(0);advance(1);frame("s1_3")
reload();clicks(1);conditions(8,nil,nil,1);check(1,1,1)
advance(9);frame("s1_1")
subscriptions.weatherCurrentWeather(13);advance(10);frame("s1_2")
subscriptions.weatherCurrentWeather(10);advance(10);check(1,0,0)
-- A first weather snapshot may precede the initial Bluetooth status. An
-- explicit disconnect or invalid state discards it and blocks stale pushes.
reload();conditions(8,25,0);check(1,0,0)
subscriptions.systemStatusBluetooth(1);advance(1);frame("s1_1")
reload(1,10,5);clicks(1);conditions(8,36,0,1)
ScreenStateChangedCB("ON","OFF");advance(1800);ScreenStateChangedCB("OFF","ON")
subscriptions.systemStatusBluetooth(0);advance(1);check(1,0,0)
for _,offline in ipairs({0,2,1.5}) do
    reload(1,10,5);clicks(1);conditions(8,36,0,1)
    subscriptions.systemStatusBluetooth(offline);advance(600)
    subscriptions.systemStatusBluetooth(1);advance(1);check(1,0,0)
    subscriptions.weatherCurrentWeather(0);advance(1);check(1,0,0)
    subscriptions.weatherCurrentTemperature(35);advance(1);frame("s1_3")
    reload();conditions(8,37,0,offline);advance(600)
    subscriptions.systemStatusBluetooth(1);advance(1);check(1,0,0)
    subscriptions.weatherCurrentWeather(0);advance(1);check(1,0,0)
    subscriptions.weatherCurrentWeather(13);advance(1);frame("s1_2")
end
hiddenChannels={weatherCurrentWeather=true,weatherCurrentTemperature=true,weatherTemperatureUnit=true,
                systemStatusBluetooth=true,healthExerciseDuration=true,healthStandCount=true}
resetDisk();reload(5);advance(1);check(5,0,0)
clicks(1,22);advance(3);frame("s5_1");clicks(2,450);progress(16)
reload(6);subscriptions.healthStepCount(3000);progress(48)
hiddenChannels={}

-- Birthdays use the birthday character, while holidays use the weekday.
local function localDay(y,m,d)
    now=moment(y,m,d)
    start()
    local w=tonumber(os.date("%w",now))
    return w==0 and 7 or w
end
local function finalCard(day,name)
    frame(name);advance(9);frame(name);advance(1);check(day,0,0)
    cycle();advance(1);check(day,0,0)
end
for i,md in ipairs({502,726,824,217,618,1223}) do
    local d=localDay(2027,math.floor(md/100),md%100)
    advance(1);finalCard(d,"s"..i.."_4")
end
for y=2025,2040 do
    local d=localDay(y,12,25)
    advance(1);finalCard(d,"s"..d.."_5")
    d=localDay(y,2,14)
    advance(1);finalCard(d,"s"..d.."_7")
end
for i,md in ipairs({129,217,206,126,213,203,123,211,131,219,208,128,215,204,124,212}) do
    local d=localDay(2024+i,math.floor(md/100),md%100)
    if i==2 then
        clicks(1);advance(9);check(2,1,1)
        advance(1);frame("s4_4");advance(9);frame("s4_4");advance(1)
    else advance(1) end
    finalCard(d,"s"..d.."_6")
end
local beyond=localDay(2041,2,12);advance(1);check(beyond,0,0)
-- The cooldown is measured from a real display, not a fixed wall-clock
-- slot. Sleep skips missed intervals. An explicit replay is always allowed.
for _,date in ipairs({{12,25,5},{2,6,6},{2,14,7}}) do
    now=moment(2027,date[1],date[2],1,15)
    start()
    local d=tonumber(hostDate("%w",now));if d==0 then d=7 end
    local name="s"..d.."_"..date[3]
    advance(0);frame(name);advance(7199);check(d,0,0)
    advance(1);frame(name);advance(10);check(d,0,0)
    ScreenStateChangedCB("ON","OFF");advance(12*3600)
    ScreenStateChangedCB("OFF","ON");frame(name)
    advance(10);frame("drink"..d);advance(10);check(d,0,0)
    advance(24*3600);frame("drink"..(d%7+1));advance(10);check(d%7+1,0,0)
end
now=moment(2027,2,14,1,1);start();advance(0);frame("s7_7")
advance(7100);clicks(2);frame("s7_7");advance(100);frame("end1")
advance(10);check(7,0,0)
advance(7090);frame("s7_7")
-- Calendar fallback for firmware without the combined date format.
os.date=function(fmt,t)
    if fmt=="%Y%m%d" then error("unsupported format") end
    return hostDate(fmt,t)
end
localDay(2027,2,6);advance(1);frame("s6_6")
os.date=hostDate
-- Both the first display and subsequent replays must use the same card,
-- regardless of how the underlying tap reactions are randomized.
for _,date in ipairs({{2027,2,6,6},{2034,2,19,7}}) do
    resetDisk()
    local d=date[4]
    local key="s"..d.."_6"
    math.random=function() error("Unexpected random draw in a holiday card") end
    assert(localDay(date[1],date[2],date[3])==d)
    advance(1);frame(key);advance(9);frame(key)
    advance(1);check(d,0,0);cycle();check(d,0,0)
    math.random=function() return 1 end
    clicks(2);frame(key);advance(9);frame(key);advance(1)
    if d==7 then frame("end1");progress(64);advance(10) end
    check(d,0,0)
    math.random=function() return 2 end
    clicks(2);frame(key);clicks(1);check(d,14,d==7 and "R05" or 15)
    clicks(2);check(d,14,d==7 and "R05" or 15);advance(10);check(d,0,0)
end
math.random=function() return 1 end
assert(localDay(2027,2,13)==6);clicks(2);check(6,1,1)
-- Valentine's double tap still allows a single combo on the third tap. On a
-- Sunday, the ending still follows the final reaction exactly once.
resetDisk();assert(localDay(2028,2,14)==1)
advance(1);frame("s1_7");advance(10);check(1,0,0)
clicks(2);frame("s1_7");advance(9);frame("s1_7");advance(1);check(1,0,0)
resetDisk();assert(localDay(2027,2,14)==7)
clicks(1);check(7,1,2);progress(64)
clicks(1);frame("s7_7");clicks(1);check(7,14,"R04")
clicks(2);check(7,14,"R04")
advance(10);frame("end1");advance(10);check(7,0,0)
clicks(2);frame("s7_7");advance(10);check(7,0,0)
assert(writes==1)
resetDisk();assert(localDay(2030,2,14)==4)
advance(1);frame("s4_7");advance(10);clicks(2);frame("s4_7");progress(8)
resetDisk();reload(4);clicks(2);check(4,1,1)
-- A valid reading arrives before sleep but has not yet been shown. An
-- unchanged connection must not allow it to trigger two hours later.
reload(6,1,1);subscriptions.systemStatusBluetooth(1);subscriptions.weatherCurrentWeather(8)
ScreenStateChangedCB("ON","OFF");advance(7200);ScreenStateChangedCB("OFF","ON")
advance(1);check(6,0,0);advance(10);check(6,0,0)
clicks(7,22);frame("diag");expect(108,212,"diagOld");clicks(1)
subscriptions.weatherCurrentWeather(8);advance(1);frame("s6_1")
-- A reading may also arrive during sleep. Refreshing just one of the two
-- channels must never extend the other one's lifetime.
for _,age in ipairs({3599,3600,7200}) do
    reload(6,1,1);subscriptions.systemStatusBluetooth(1)
    ScreenStateChangedCB("ON","OFF");subscriptions.weatherCurrentWeather(8)
    advance(age);ScreenStateChangedCB("OFF","ON")
    if age<3600 then frame("s6_1") else
        check(6,0,0);subscriptions.weatherCurrentWeather(8);advance(1);frame("s6_1")
    end
end
for _,renew in ipairs({true,false}) do
    reload(6,1,1);subscriptions.systemStatusBluetooth(1);subscriptions.weatherTemperatureUnit(0)
    subscriptions.weatherCurrentWeather(0);subscriptions.weatherCurrentTemperature(38)
    now=now+3600
    if renew then subscriptions.weatherCurrentWeather(0) else subscriptions.weatherCurrentTemperature(37) end
    advance(0);check(6,0,0)
    if renew then subscriptions.weatherCurrentTemperature(35) else subscriptions.weatherCurrentWeather(2) end
    advance(1);frame("s6_3")
end
reload(6);subscriptions.systemStatusBluetooth(1);subscriptions.weatherCurrentWeather(7)
advance(-30);advance(31);check(6,0,0)
-- Seven Key taps never write to disk. Dynamic sprites are passive, reusable
-- and hidden on exit. Check every readout, including overlapping holidays.
-- Test each prefix, not just the final frame. A queued automatic reaction,
-- shake or timeout must not change the portrait before the diagnostic.
local function directDiagnostic()
    local pic=at(96,200).src
    local caption=at(96,360)
    local src,hidden=caption.src,caption.flags.hidden
    local before=writes
    for i=1,6 do
        clicks(1,22)
        if i==2 or i==5 then advance(1) end
        if i==3 then
            subscriptions.systemStatusBluetooth(1)
            subscriptions.weatherCurrentWeather(8)
            subscriptions.healthHeartRate(120)
            shake()
        end
        assert(at(96,200).src==pic and caption.flags.hidden==hidden and caption.src==src,
            "Key prefix "..i.." interrupted "..pic)
    end
    clicks(1,22);frame("diag");clicks(4,22);advance(4);frame("diag")
    assert(writes==before and not files[probeName])
    clicks(1);check(tonumber(hostDate("%w",now))==0 and 7 or tonumber(hostDate("%w",now)),0,0)
end
resetDisk()
for d=1,7 do
    reload(d);directDiagnostic()
    -- The seven taps must leave the first weather preview untouched.
    clicks(1,22);advance(3);frame("s"..d.."_1")
    advance(9);directDiagnostic()
    reload(d);clicks(1,450);advance(9);directDiagnostic()
    reload(d);clicks(1);advance(9);directDiagnostic()
    reload(d,15,0);advance(0);frame("drink"..d);advance(9);directDiagnostic()
end
localDay(2027,2,14);advance(1);frame("s7_7");directDiagnostic()
-- All storage badges, including failed probes, can lead straight to the
-- diagnostic. No extra write or intermediate frame is allowed.
for id=1,5 do
    resetDisk();reload(7)
    if id==2 then clicks(5,22);advance(3)
    elseif id==3 then files[probeName]="RW1"
    elseif id==4 then mode="denied"
    elseif id==5 then files[probeName]="bad" end
    clicks(5,22);advance(3);overlay("probe"..id)
    local n=writes
    for i=1,6 do clicks(1,22);overlay("probe"..id) end
    clicks(1,22);frame("diag");advance(3)
    for i=1,7 do clicks(1,22);frame("diag") end
    advance(8);frame("diag");assert(writes==n)
end
resetDisk()
reload(7)
for _,n in ipairs({2,3,6}) do clicks(n,22);advance(4);check(7,0,0) end
clicks(1,22);cycle();advance(4);check(7,0,0)
clicks(1,22);clicks(1,450);advance(4);frame("end1")
reload(7)
-- A tick on a whole-second boundary must not commit a partial probe.
clicks(2,22);advance(1);clicks(2,22);advance(1);clicks(1,22);advance(1)
check(7,0,0);clicks(2,22);frame("diag");assert(not files[probeName])
resetDisk();reload(6);clicks(5,22);advance(2);assert(writes==0)
clicks(2,22);frame("diag");expect(108,181,"diagNA");assert(writes==0)
local function visible(x,y,name)
    local obj=at(x,y+106)
    assert(not obj.flags.hidden and not obj.flags.tap)
    expect(x,y+106,name)
end
local function number(right,y,s)
    for i=1,#s do
        local ch=s:sub(i,i)
        visible(right-11*(#s-i+1),y,ch=="-" and "diagDash" or "diag"..ch)
    end
end
number(173,43,"2026-12-19");number(173,105,"--")
conditions(301,-12,0,1);visible(107,74,"diagOn")
number(173,105,"301");number(149,136,"-12");visible(149,136,"diagC")
number(145,167,"10");number(173,167,"15")
conditions(8,-48,0,1);number(173,105,"8");number(149,136,"-48")
conditions(99,38,1,1);number(173,105,"99");number(149,136,"100");visible(149,136,"diagF")
subscriptions.systemStatusBluetooth(0);advance(1)
visible(107,74,"diagOff");number(173,105,"--");number(149,136,"--")
advance(5);frame("diag");advance(1);check(6,0,0);assert(writes==0)
for _,v in ipairs(items) do if v.src:find("diag") then assert(v.flags.hidden) end end
local widgets=#items
for _,y in ipairs({22,200,450}) do
    clicks(7,22);frame("diag")
    if y==22 then clicks(3,22);frame("diag");advance(2) end
    clicks(1,y)
    if y==22 then advance(3) end
    check(6,0,0)
end
assert(#items==widgets and writes==0)
clicks(6,22);advance(3);assert(writes==0)
clicks(5,22);cycle();advance(3);assert(writes==0)
clicks(7,22);cycle();check(6,0,0)
subscriptions.systemStatusBluetooth(1);subscriptions.weatherCurrentWeather(8);subscriptions.weatherCurrentTemperature(4)
advance(3600);clicks(7,22);visible(107,105,"diagOld");visible(107,136,"diagOld")
subscriptions.weatherCurrentWeather(6);advance(1);number(173,105,"6");visible(107,136,"diagOld")
for _,date in ipairs({{2,17,5},{12,25,2},{2,14,8},{10,3,0}}) do
    localDay(2026,date[1],date[2]);advance(1);advance(10);clicks(7,22)
    for i=0,3 do visible(22+i%2*76,211+math.floor(i/2)*28,"dot"..math.floor(date[3]/2^i)%2) end
end
io.open=realOpen
math.random=random
local n = 0
for _ in pairs(seen) do n=n+1 end
-- No Friday falls on Lunar New Year during 2025–2040. Check the reserved
-- Friday frame explicitly, without simulating an impossible weekday.
assert(n==253,tostring(n))
checkImage(base.."s5_6.rle",192,280)
print("PASS: 18 events per day, 139 pairs, 15 combo variants, no reroll or extension after tap 3")
print("PASS: 6 hydration windows, priority, screen off/on, expiry, rollover and missed reminders")
print("PASS: 10s expiry, gestures, schedules, cooldowns, sleep, battery, 10k, 1440 times, 31 days")
print("PASS: 7 weekly goals, 0–7 marks, 4 endings, local week rollover, storage failures, birthdays, holidays, weather, Valentine's replay")
print("PASS: fixed weekend Lunar New Year cards, double tap, 10s hold and Sunday ending")
print("PASS: 60-minute expiry, 2-hour holidays, 7-tap diagnostics, isolated 5-tap storage probe")
print("PASS: direct diagnostics on all 7 days, no intermediate weather, anniversary, probe or sensor card")
if arg[1]=="--files" then print("PASS: 254 RLE dimensions (253 triggered + 1 reserved)") end
