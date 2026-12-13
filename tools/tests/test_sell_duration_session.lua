-- Exercise real Sell callbacks and repeated engine resets with session-local state.
local f=assert(io.open('AuctionatorRemastered/Legacy/Auctionator.lua'))
local source=f:read('*a'):gsub('\r\n','\n');f:close()
local function definition(name)return assert(source:match('(function '..name..'%s*%b().-\nend)'),name)end
local start=assert(source:find('local sessionSellDuration;',1,true))
local finish=assert(source:find('\nend',start,true))+4
local chunk=source:sub(start,finish)..'\n'..definition('Atr_Duration_OnShow')..'\n'..definition('Atr_Duration_Initialize')..'\n'..definition('Atr_Duration_OnClick')
AUCTION_DURATION_ONE='12 Hours';AUCTION_DURATION_TWO='24 Hours';AUCTION_DURATION_THREE='48 Hours'
local deposits=0
function Atr_SetDepositText()deposits=deposits+1 end
function UIDropDownMenu_Initialize(menu,fn)menu.entries={};fn(menu)end
function Atr_Dropdown_AddPick(menu,text,value,callback)menu.entries[value]={owner=menu,text=text,value=value,callback=callback}end
function UIDropDownMenu_SetSelectedValue(menu,value)menu.selected=value end
function UIDropDownMenu_SetText(menu,text)menu.text=text end
local function boot(default)
 AUCTIONATOR_DEF_DURATION=default;Atr_Duration={}
 assert(loadstring(chunk))();Atr_Duration_OnShow(Atr_Duration)
end
boot('S');assert(Atr_Duration.selected==1 and Atr_Duration.text=='12 Hours')
local choice=Atr_Duration.entries[2];choice.callback(choice)
assert(Atr_Duration.selected==2 and Atr_Duration.text=='24 Hours' and deposits==1)
-- The engine invokes these after posting, item switches, stack changes and AH reopen.
for _=1,5 do Atr_ResetDuration();assert(Atr_Duration.selected==2 and Atr_Duration.text=='24 Hours')end
Atr_Duration.selected=nil;Atr_Duration_OnShow(Atr_Duration)
assert(Atr_Duration.selected==2 and AUCTIONATOR_DEF_DURATION=='S','reopen retains session choice, saved default untouched')
choice=Atr_Duration.entries[3];choice.callback(choice);Atr_ResetDuration()
assert(Atr_Duration.selected==3 and deposits==2)
Atr_Duration_OnClick({owner=Atr_Duration,value=99});Atr_ResetDuration()
assert(Atr_Duration.selected==3 and deposits==2,'invalid menu values ignored')
boot('S');assert(Atr_Duration.selected==1,'new UI session returns to saved default')
boot('M');assert(Atr_Duration.selected==2)
boot('L');assert(Atr_Duration.selected==3)
print('PASS: Sell manual duration survives post/item/stack/reopen resets; saved defaults, deposits, invalid values and new sessions')
