-- The full-scan phase log observes scans and survives into the next session.
local now,printed,frame=0,{},nil
local function check(ok,msg) if not ok then error(msg,2) end end
function GetTime() return now end
function time() return 1700000000+math.floor(now) end
function date() return '2026-12-09 03:00:00' end
function GetNetStats() return 1,2,120 end
function GetFramerate() return 60 end
function print(text) printed[#printed+1]=text end
SlashCmdList={}
function hooksecurefunc(name,fn)
    local original=_G[name]
    _G[name]=function(...) local r={original(...)};fn(...);return unpack(r) end
end
function CreateFrame()
    frame={scripts={},events={}}
    function frame:RegisterEvent(e) self.events[e]=true end
    function frame:SetScript(k,f) self.scripts[k]=f end
    return frame
end
ATR_FS_NULL=0;ATR_FS_STARTED=1;ATR_FS_ANALYZING=4;ATR_FS_UPDATING_DB=5
gAtr_FullScanState=ATR_FS_NULL
local S={running=false,scanned=0}
AuctionatorRemastered={FullScan=S,Legacy={Hook=hooksecurefunc}}
local queries=0
function QueryAuctionItems() queries=queries+1 end
function Atr_FullScanStart() S.running=true;S.slow=false;S.scanned=0;S.total=nil;gAtr_FullScanState=ATR_FS_STARTED end
function Atr_FullScanCancel(reason) if not S.running then return end S.running=false;gAtr_FullScanState=ATR_FS_NULL;S.error=reason or 'Scan cancelled.' end
function Atr_Broadcast_DBupdated() end
assert(loadfile('AuctionatorRemastered/Remastered/Integration/ScanLog.lua'))()
local tick=function() frame.scripts.OnUpdate(frame,0) end
-- SavedVariables arrive before ADDON_LOADED; nothing to report on a fresh log.
AUCTIONATOR_SCAN_LOG=nil
frame.scripts.OnEvent(frame,'ADDON_LOADED','AuctionatorRemastered')
check(#printed==0,'empty log reports nothing')
-- A completed scan records each phase, a client stall and its outcome.
Atr_FullScanStart();queries=queries
now=.1;tick()
now=3;gAtr_FullScanState=ATR_FS_ANALYZING;S.total=40000;tick()
now=3.1;S.scanned=150;tick()
now=6;S.scanned=40000;gAtr_FullScanState=ATR_FS_UPDATING_DB;tick()
S.running=false;gAtr_FullScanState=ATR_FS_NULL;S.result={complete=true}
Atr_Broadcast_DBupdated(10,'fullscan')
local runs=AUCTIONATOR_SCAN_LOG.runs
local kinds={}
for _,e in ipairs(runs[1].events) do kinds[#kinds+1]=e.k end
local joined=table.concat(kinds,',')
check(runs[1].outcome=='complete','complete outcome recorded')
check(joined:find('request_sent',1,true) and joined:find('client_stall',1,true) and joined:find('reading_rows',1,true)
    and joined:find('saving_prices',1,true) and joined:find('complete',1,true),'phases and stall recorded: '..joined)
check(runs[1].events[1].ms==120,'latency recorded')
check(queries==0,'log never queries the auction house')
-- A cancelled scan records its reason.
Atr_FullScanStart();now=7;tick()
Atr_FullScanCancel('No auction response after 30 seconds.')
check(runs[2].outcome=='cancelled' and runs[2].reason:find('30 seconds',1,true),'cancel reason recorded')
-- A disconnect leaves an unfinished run; the next load reports it once.
Atr_FullScanStart();now=8;tick();now=9;gAtr_FullScanState=ATR_FS_ANALYZING;S.scanned=900;S.total=40000;tick()
check(runs[3].outcome=='unfinished','active scan stays unfinished')
frame.scripts.OnEvent(frame,'ADDON_LOADED','AuctionatorRemastered')
check(#printed==1 and printed[1]:find('interrupted',1,true) and printed[1]:find('reading_rows',1,true),'interrupted scan reported with its phase')
frame.scripts.OnEvent(frame,'ADDON_LOADED','AuctionatorRemastered')
check(#printed==1 and runs[3].outcome=='interrupted','reported only once')
-- The log stays bounded.
for i=1,15 do S.running=false;Atr_FullScanStart();Atr_FullScanCancel() end
check(#AUCTIONATOR_SCAN_LOG.runs==10,'at most ten runs kept')
SlashCmdList.AtrScanLog('')
check(#printed>2,'slash command prints the log')
SlashCmdList.AtrScanLog('clear')
check(#AUCTIONATOR_SCAN_LOG.runs==0,'log can be cleared')
print=_G.print
io.write('PASS: 11 full-scan phase log, stall, cancel, interrupted-report and bounds checks\n')
