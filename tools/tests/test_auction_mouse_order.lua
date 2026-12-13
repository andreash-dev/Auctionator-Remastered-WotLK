-- Reproduce the live lock: AuctionFrame 112, panel/search field 111.
local hooks,driver={},nil
local function frame(level)
    local f={level=level,shown=true,scripts={},writes=0}
    function f:IsShown() return self.shown end
    function f:GetFrameLevel() return self.level end
    function f:SetFrameLevel(value)
        local delta=value-self.level
        self.level=value;self.writes=self.writes+1
        for _,child in ipairs(self.children or {}) do child:SetFrameLevel(child.level+delta) end
    end
    function f:Show() self.shown=true end
    function f:Hide() self.shown=false end
    function f:SetScript(event,fn) self.scripts[event]=fn end
    function f:HookScript(event,fn) self.scripts[event]=fn end
    return f
end
function CreateFrame() driver=frame(0);return driver end
local noop=function() end
AuctionatorRemastered={UI={ElvUI={SkinTabs=noop,SkinButtons=noop,FixLayout=noop,
    FixDropTarget=noop,RestoreMoney=noop},AuctionLayout={FixSell=noop,StyleSidebar=noop,
    Apply=noop,Restore=noop,SyncHeadings=noop},AuctionDialogs={StyleAdvancedButton=noop}},
    Legacy={Hook=function(name,fn) hooks[name]=fn end}}
AuctionFrame=frame(112);Atr_Main_Panel=frame(111)
Atr_Search_Box=frame(111);Atr_Main_Panel.children={Atr_Search_Box}
dofile('AuctionatorRemastered/Remastered/Integration/AuctionUI.lua')
hooks.Atr_Init();driver.scripts.OnUpdate(driver)
assert(Atr_Main_Panel.level==113 and Atr_Search_Box.level==113,'deferred init repairs panel and inherited controls')
local writes=Atr_Main_Panel.writes
for i=1,20 do hooks.Atr_UpdateUI() end
assert(Atr_Main_Panel.writes==writes,'stable levels are never repeatedly raised')
AuctionFrame.level=120
hooks.Atr_UpdateUI()
assert(Atr_Main_Panel.level==121 and Atr_Search_Box.level==121,'ordinary updates recover a later parent raise')
Atr_Main_Panel.level=150;hooks.Atr_UpdateUI()
assert(Atr_Main_Panel.level==150,'already higher panel is retained')
Atr_Main_Panel.shown=false;AuctionFrame.level=160;hooks.Atr_UpdateUI()
assert(Atr_Main_Panel.level==150,'hidden panel is untouched')
Atr_Main_Panel.shown=true;AuctionFrame.shown=false;hooks.Atr_UpdateUI()
assert(Atr_Main_Panel.level==150,'hidden AH is untouched')
AuctionFrame.shown=true;AuctionFrame.scripts.OnShow();driver.scripts.OnUpdate(driver)
assert(Atr_Main_Panel.level==161,'AH reopening schedules ordering repair')
-- Skin selection does not gate the fix; real dialogs keep their own strata.
ElvUI={};AuctionFrame.level=170;hooks.Atr_UpdateUI()
assert(Atr_Main_Panel.level==171,'same ordering repair applies with ElvUI installed')
print('PASS: auction mouse ordering, inherited controls, repeated updates, reopen, hidden frames and both UI styles')
