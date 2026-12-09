-- Full-scan phase log. Records which phase each full scan reached, so a
-- disconnect can be traced afterwards. Observes only: never queries the
-- auction house, sends packets or changes scan timing.
-- WoW writes SavedVariables when the UI unloads, which also happens when a
-- disconnect returns you to the login screen. A client crash loses the log.
local R=AuctionatorRemastered
local S=R.FullScan
local L={maxRuns=10,maxEvents=60,sampleEvery=2}
R.ScanLog=L
local names={[0]="idle","waiting_for_server","slow_query_sent","slow_query_needed","reading_rows","saving_prices","cleaning_up"}
local function phaseName(state) return names[state] or ("state_"..tostring(state)) end
local function root()
    if type(AUCTIONATOR_SCAN_LOG)~="table" then AUCTIONATOR_SCAN_LOG={} end
    if type(AUCTIONATOR_SCAN_LOG.runs)~="table" then AUCTIONATOR_SCAN_LOG.runs={} end
    return AUCTIONATOR_SCAN_LOG
end
local run,lastState,lastSample,lastFrame,worstGap
local function add(kind,extra)
    if not run then return end
    local events=run.events
    if #events>=L.maxEvents then table.remove(events,2) end -- keep the first event
    local _,_,latency=GetNetStats()
    local row={k=kind,t=math.floor((GetTime()-run.clock)*10+.5)/10,rows=S.scanned,total=S.total,ms=latency,fps=math.floor(GetFramerate()+.5)}
    for key,value in pairs(extra or {}) do row[key]=value end
    events[#events+1]=row
    run.lastPhase=kind
end
local function begin()
    if not S.running then return end
    local log=root()
    run={started=time(),date=date("%Y-%m-%d %H:%M:%S"),clock=GetTime(),mode=S.slow and "slow" or "fast",events={},outcome="unfinished"}
    table.insert(log.runs,run)
    while #log.runs>L.maxRuns do table.remove(log.runs,1) end
    lastState,lastSample,lastFrame,worstGap=gAtr_FullScanState,GetTime(),GetTime(),0
    add(S.slow and "start" or "request_sent")
end
local function close(outcome,reason)
    if not run then return end
    add(outcome,{reason=reason,worstGap=worstGap})
    run.outcome=outcome;run.reason=reason;run.seconds=time()-run.started
    run=nil
end
-- Atr_FullScanStart only reaches a running scan once its query was issued.
R.Legacy.Hook("Atr_FullScanStart",begin)
R.Legacy.Hook("Atr_FullScanCancel",function(reason)
    if run and not S.running then close("cancelled",S.error or reason) end
end)
R.Legacy.Hook("Atr_Broadcast_DBupdated",function(_,kind)
    if kind~="fullscan" or not run then return end
    local result=S.result
    close(result and result.complete and "complete" or "partial",nil)
end)
local watcher=CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_LOGOUT")
watcher:RegisterEvent("ADDON_LOADED")
watcher:SetScript("OnEvent",function(_,event,addon)
    if event=="PLAYER_LOGOUT" then if run then add("logout") end
    elseif addon=="AuctionatorRemastered" then L.ReportInterrupted() end
end)
watcher:SetScript("OnUpdate",function()
    if not run then return end
    local now=GetTime()
    local gap=now-lastFrame;lastFrame=now
    if gap>worstGap then worstGap=math.floor(gap*1000+.5)/1000 end
    -- A frame longer than one second means the client stalled.
    if gap>=1 then add("client_stall",{gap=math.floor(gap*10+.5)/10}) end
    local state=gAtr_FullScanState
    if state~=lastState then
        lastState=state
        if state~=ATR_FS_NULL then add(phaseName(state)) end
        lastSample=now
    elseif now-lastSample>=L.sampleEvery then
        lastSample=now
        add(phaseName(state))
    end
end)
local function describe(entry)
    local last=entry.events[#entry.events] or {}
    return string.format("%s %s scan: %s, last phase %s at %ss, %s/%s rows, %sms latency%s",
        entry.date or "?",entry.mode or "?",entry.outcome or "?",entry.lastPhase or "?",tostring(last.t or "?"),
        tostring(last.rows or 0),tostring(last.total or "?"),tostring(last.ms or "?"),
        entry.reason and (" ("..entry.reason..")") or "")
end
function L.Describe(entry) return describe(entry) end
-- Report a scan that never reached an outcome, which is what a disconnect leaves.
function L.ReportInterrupted()
    local runs=root().runs
    local entry=runs[#runs]
    if entry and entry.outcome=="unfinished" and not entry.reported then
        entry.reported=true
        entry.outcome="interrupted"
        print("|cffffd100Auctionator Remastered:|r the last full scan was interrupted (disconnect?). "..describe(entry)..". Type /atrscanlog for details.")
    end
end
function L.Print(count)
    local runs=root().runs
    if #runs==0 then print("Auctionator Remastered: no full scans logged yet.");return end
    local first=math.max(1,#runs-(count or 3)+1)
    for i=first,#runs do
        local entry=runs[i]
        print("|cffffd100"..describe(entry).."|r")
        if i==#runs then
            for _,row in ipairs(entry.events) do
                print(string.format("  %6.1fs  %-20s rows %s/%s  %sms  %sfps%s",row.t or 0,row.k or "?",tostring(row.rows or 0),
                    tostring(row.total or "?"),tostring(row.ms or "?"),tostring(row.fps or "?"),row.gap and ("  stall "..row.gap.."s") or ""))
            end
        end
    end
end
SLASH_AtrScanLog1="/atrscanlog"
SlashCmdList.AtrScanLog=function(text)
    if text and text:lower():match("^%s*clear") then root().runs={};print("Auctionator Remastered: full-scan log cleared.");return end
    L.Print(tonumber(text))
end
