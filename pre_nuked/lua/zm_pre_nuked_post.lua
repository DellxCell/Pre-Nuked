-- Pre-Nuked uses the same catalogue and party-selection hooks as Blackwater Lake.
-- Lines go to poi_reg.log as "lua: pre_nuked: ..." (KRONOS.log).
do
local G=_G
local old=rawget(G,"PRE_NUKED_MOD")
if type(old)=="table" and old.installed then return end
local C=rawget(G,"CLUA")
local hash=type(C)=="table" and C.PushXHash or rawget(G,"xhash")
if type(hash)~="function" then return end

local A={version="1.2",installed=false,logged={},publishing=false,card_sources={},card_titles={}}
rawset(G,"PRE_NUKED_MOD",A)

local function log(message)
    local K=rawget(G,"KRONOS")
    if type(K)=="table" and type(K.log)=="function" and pcall(K.log,"pre_nuked: "..message) then return end
    local debug_print=rawget(G,"DebugPrint")
    if type(debug_print)=="function" then pcall(debug_print,"k1 pre_nuked: "..message) end
end
local function once(key,message)
    if A.logged[key]~=message then A.logged[key]=message;log(message) end
end
A.log=log

-- Borrow the Nuked card and party layout from the matching Survival list.
-- Launch the full-map record for each ruleset with the intact POI marker.
local ROWS = {
    {id = 1000000380, menu = 1000000012, source = 1000000000, asset = "sat_zm_rb"},
    {id = 1000000381, menu = 1000000013, source = 1000000001, asset = "sat_zm_rb"},
    {id = 1000000382, menu = 1000000072, source = 1000000019, asset = "zm_rb_r_mod"},
    {id = 1000000383, menu = 1000000073, source = 1000000020, asset = "zm_rb_r_mod"}
}
local ROW_BY_ID = {}
for _, spec in ipairs(ROWS) do ROW_BY_ID[spec.id] = spec end
local OWNER = "pre_nuked_mod"
local TITLE = "Pre-Nuked"
local DESC = "You’ve seen what’s left of this street. Now face what came before the blast."
local IMAGE = "pre_nuked_card"
local SAVE_ROW_IMAGE = "pre_nuked_save_row"
local SAVE_PREVIEW_IMAGE = "pre_nuked_save_preview"
local CARD_PREFIX = "pre_nuked_card_"
local MAP = "zm_sat_mantis"
local POI_KEY, POI = "0x2adc89ffac1de1a6", "past"
local BASE="frontEnd.playlists.category"
-- The launcher's playlist row fields (its data.fields).
local FIELDS={"name","desc","mapName","subCategoryName","image","index","minPlayerSize","maxPlayerSize",
    "minPartySize","maxPartySize","timeLimit","scoreLimit","numRounds","isNew","isFeatured","gamemodekey",
    "xpScale","weaponXpScale","battlePassXpScale","isLimitedTime","ID","playMenuRef","tags","missionName",
    "startTime","endTime","isTimerHidden","isOneParty","isRestrictF2P","isCasualQuickplay",
    "isZMSurvivalPlaylist","ZMCursedTierMin","ZMCursedTierMax","isOpen","isPersistentLobby","isExternal",
    "attestationPolicy"}

local unpack=rawget(G,"unpack") or table.unpack
local function slot(t,s)
    if type(t)~="table" then return end
    local v=rawget(t,s);if v~=nil then return v,s end
    local k=hash(s);v=rawget(t,k);if v~=nil then return v,k end
end
local function member(t,s)
    local v=slot(t,s);if v~=nil then return v end
    if type(t)~="table" and type(t)~="userdata" then return end
    local ok;ok,v=pcall(function() return t[s] end)
    if ok and v~=nil then return v end
    ok,v=pcall(function() return t[hash(s)] end);if ok then return v end
end
local function path(t,...)
    for i=1,select("#",...) do t=member(t,select(i,...));if t==nil then return end end
    return t
end
local function pack(...) return {n=select("#",...),...} end
local function copy(t)
    local out={};for k,v in pairs(t) do out[k]=v end;return out
end
local picture_assets={}
local function picture_asset(name)
    if picture_assets[name]~=nil then return picture_assets[name] end
    local asset=type(C)=="table" and C.PushXHashAsset
    local register=rawget(G,"RegisterMaterial")
    if type(asset)~="function" or type(register)~="function" then return end
    local ok,picture=pcall(function()
        local value=asset(name)
        if value~=nil then
            local material=register(value)
            if material~=nil then
                return value
            end
        end
    end)
    if ok then picture_assets[name]=picture;return picture end
end
local function put(t,name,value)
    local _,key=slot(t,name)
    rawset(t,key or hash(name),value)
end
local function pair(c,p) return tostring(c)..":"..tostring(p) end
local function hook(owner,name,make)
    local original,key=slot(owner,name)
    if type(original)~="function" then error("missing original hook: "..name) end
    local replacement=make(original)
    rawset(owner,key,replacement)
    if rawget(owner,key)~=replacement then error("original table rejected hook: "..name) end
end
local function mine(entry) return type(entry)=="table" and entry.category_ref==OWNER end

local function dvar_text(name)
    local dvars=rawget(G,"Dvar")
    local get=slot(dvars,"0x254084d7ca2317bb") or slot(dvars,"GetDvarString")
    local push=type(C)=="table" and C.PushXHashDvar
    if type(get)~="function" or type(push)~="function" then return nil end
    local ok,value=pcall(function() return get(push(name)) end)
    if ok and type(value)=="string" then return value end
end
A.dvar_text=dvar_text
local function in_frontend()
    local engine=rawget(G,"Engine")
    local f=slot(engine,"InFrontend") or slot(engine,"0x112586a3f4fb490e")
    if type(f)~="function" then return nil end
    local ok,value=pcall(f)
    if ok and type(value)=="boolean" then return value end
end
local function launcher_request()
    local launcher=rawget(G,"LUMEN_ZM_LOCAL_START")
    local request=type(launcher)=="table" and rawget(launcher,"request") or nil
    if type(request)=="table" then return request end
    local compatibility=rawget(G,"KRONOS_RETAIL_K1")
    if type(compatibility)=="table" then return compatibility.nativeResume end
end

local function pre_nuked_match()
    local request=launcher_request()
    if request and request.pre_nuked==true and (request.map==MAP or (request.record and request.record.map==MAP)) then
        return true
    end
    if in_frontend()==true or dvar_text(POI_KEY)~=POI then return false end
    return dvar_text("ui_mapname")==MAP or dvar_text("mapname")==MAP
end
A.is_match=pre_nuked_match

-- Apply display names while the UI resolves its localized strings, including
-- labels rebuilt after the countdown card or loading widget was created.
local function install_display_names()
    local engine=rawget(G,"Engine")
    local localize,key=slot(engine,"Localize")
    if type(localize)~="function" or localize==A.display_localize then return end
    local function localized(...)
        local text=localize(...)
        if type(text)~="string" then return text end
        local prefix,body=text:match("^(%c*)(.*)$")
        local upper=body:upper()
        local map=upper=="PARADOX JUNCTION"
        local mode=upper=="CURSED"
        local heading=upper:match("^PRE%-NUKED%s*|%s*CURSED%s*|")
        if not (map or mode or heading) or not pre_nuked_match() then return text end
        if map then return prefix..TITLE end
        local request=launcher_request()
        if request and request.mrp then return text end
        if not ((request and (request.asset=="zm_rb_r_mod" or request.gt=="zm_rb_r_mod"))
            or dvar_text("ui_gametype")=="zm_rb_r_mod"
            or dvar_text("0xe65e9a96eb2ff62b")=="zm_rb_r_mod") then return text end
        once("localized_cursed","localized Pre-Nuked Cursed Survival display name")
        if mode then return prefix.."CURSED SURVIVAL" end
        return prefix..upper:gsub("(|%s*)CURSED(%s*|)","%1CURSED SURVIVAL%2",1)
    end
    A.display_localize=localized
    rawset(engine,key,localized)
end
install_display_names()

-- The Survival countdown header has its own map label beside ROUND BASED.
local function countdown_label(element,anchor,alternate,source)
    local get=member(element,"getText")
    local ok,text=false,nil
    if type(get)=="function" then ok,text=pcall(get,element) end
    text=ok and type(text)=="string" and text:gsub("^%c+",""):upper() or ""
    local round=text==anchor or text==alternate
    local map=text==source and element or nil
    local first=member(element,"getFirstChild")
    local child=type(first)=="function" and first(element)
    while child do
        local found,child_round,child_map=countdown_label(child,anchor,alternate,source)
        if found then return found end
        round=round or child_round
        map=map or child_map
        local sibling=member(child,"getNextSibling")
        child=type(sibling)=="function" and sibling(child)
    end
    if round and map then return map end
    return nil,round,map
end

local countdown_labels={}
local countdown_request
local function update_label(root,anchor,alternate,source,replacement)
    local saved=countdown_labels[source]
    if saved then
        local ok,text=pcall(member(saved.element,"getText"),saved.element)
        if ok and text==replacement then return end
    end
    local element=countdown_label(root,anchor,alternate,source)
    if element then
        countdown_labels[source]={element=element,original=member(element,"getText")(element),replacement=replacement}
        member(element,"setText")(element,replacement)
        once("countdown_"..source,"countdown widget changed "..source.." to "..replacement)
    end
end

function A.update_squad_header(root)
    local request=launcher_request()
    local row=request and request.pre_nuked and ROW_BY_ID[request.pre_nuked_row]
    if countdown_request~=request or not row then
        for source,saved in pairs(countdown_labels) do
            pcall(function()
                if member(saved.element,"getText")(saved.element)==saved.replacement then
                    member(saved.element,"setText")(saved.element,saved.original)
                end
            end)
            countdown_labels[source]=nil
        end
        countdown_request=request
    end
    if not row or in_frontend()~=true then return end
    if row.asset=="zm_rb_r_mod" and request.mrp~=true then
        update_label(root,"PRE-NUKED",nil,"CURSED","CURSED SURVIVAL")
    end
    update_label(root,"ROUND BASED","ROUND-BASED","PARADOX JUNCTION","PRE-NUKED")
end

local OBJECTIVES={
    {asset="pre_nuked_objective_left",header="BRING IT DOWN",
        desc="Shoot the glowing knots above the street to bring Pack-a-Punch down into the neighborhood."},
    {asset="pre_nuked_objective_middle",header="PARTS INCLUDED",
        desc="Bring the Blundergat. The bench comes with three souls. Your Sundergat leaves with them."},
    {asset="pre_nuked_objective_right",header="TURN UP THE HEAT",
        desc="Activate the Rampage Inducer by the truck to speed up the rounds and make the horde more aggressive."},
}

local function objective_card(element)
    local title=member(element,"0x3a506cb501761960")
    local description=member(element,"0x0cc44970c8397929")
    local image=member(element,"0x2ab612888528489a")
    local set_title=member(title,"setText")
    local set_description=member(description,"setText")
    local set_image=member(image,"setImage")
    if type(set_title)=="function" and type(set_description)=="function" and type(set_image)=="function" then
        local get_title=member(title,"getText")
        local ok,text=false,nil
        if type(get_title)=="function" then ok,text=pcall(get_title,title) end
        return {element=element,title=title,description=description,image=image,text=ok and text or nil,
            set_title=set_title,set_description=set_description,set_image=set_image}
    end
end

-- Called only while scanning the Pre-Nuked loading screen.
local function update_cursed_loading_label(element)
    local get_text=member(element,"getText")
    if type(get_text)~="function" then return end
    local ok,text=pcall(get_text,element)
    if not ok or type(text)~="string" then return end
    text=text:gsub("^%c+","")
    local upper=text:upper()
    local label
    if upper=="CURSED" then
        label="CURSED SURVIVAL"
    elseif upper:match("^PRE%-NUKED%s*|%s*CURSED%s*|") then
        label=text:gsub("(|%s*)[Cc][Uu][Rr][Ss][Ee][Dd](%s*|)","%1CURSED SURVIVAL%2",1)
    end
    if label then
        local set_text=member(element,"setText")
        if type(set_text)=="function" then pcall(set_text,element,label) end
    end
end

local function find_objective_cards(root)
    local cards,queue,visited={},{root},{}
    local first=1
    while first<=#queue and first<=2048 do
        local element=queue[first]
        first=first+1
        if not visited[element] then
            visited[element]=true
            update_cursed_loading_label(element)
            local card=objective_card(element)
            if card then cards[#cards+1]=card end
            local first_child=member(element,"getFirstChild")
            local child=type(first_child)=="function" and first_child(element)
            while child and #queue<2048 do
                queue[#queue+1]=child
                local next_sibling=member(child,"getNextSibling")
                local next_child=type(next_sibling)=="function" and next_sibling(child)
                if next_child==child then break end
                child=next_child
            end
        end
    end
    return cards
end

local function apply_loading_objectives(screen,root)
    if not pre_nuked_match() then return false end
    local cards=find_objective_cards(screen)
    if #cards~=3 and root~=nil and root~=screen then cards=find_objective_cards(root) end
    if #cards~=3 then return false end

    -- Use visible stock titles when the widget exposes them. The tree order
    -- is the left-to-right order of the three cards otherwise.
    local positions={
        ["KILL ZOMBIES"]=1,UPGRADE=2,EXFIL=3,
        ["BRING IT DOWN"]=1,["PARTS INCLUDED"]=2,["TURN UP THE HEAT"]=3,
    }
    local ordered={}
    for _,card in ipairs(cards) do
        local position=type(card.text)=="string" and positions[card.text:upper()]
        if position then ordered[position]=card end
    end
    if ordered[1] and ordered[2] and ordered[3] then cards=ordered end

    local register=rawget(G,"RegisterMaterial")
    if type(register)~="function" then return false end
    local materials={}
    for index,objective in ipairs(OBJECTIVES) do
        local picture=picture_asset(objective.asset)
        if picture==nil then return false end
        materials[index]=register(picture)
        if materials[index]==nil then return false end
    end
    for index,card in ipairs(cards) do
        local objective=OBJECTIVES[index]
        card.set_image(card.image,materials[index],0)
        card.set_title(card.title,objective.header)
        card.set_description(card.description,objective.desc)
    end
    once("objective_cards","Pre-Nuked loading objective cards shown")
    return true
end
A.apply_loading_objectives=apply_loading_objectives

local function show_objectives(screen)
    local grid=member(screen,"HintGrid")
    local count=member(grid,"SetNumChildren")
    local refresh=member(grid,"SetRefreshChild")
    local content_index=member(grid,"GetContentIndex")
    if type(count)~="function" or type(refresh)~="function" or type(content_index)~="function" then
        return false
    end
    local cards={}
    for index,objective in ipairs(OBJECTIVES) do
        local picture=picture_asset(objective.asset)
        if picture==nil then return false end
        cards[index]={image=picture,header=objective.header,desc=objective.desc}
    end

    count(grid,#cards)
    refresh(grid,function(card,index,controller)
        local position=content_index(grid,index,controller)+1
        local data=cards[position]
        if not data then return end
        card._index=position
        local set_data=member(card,"SetData")
        local title=member(card,"0x3a506cb501761960")
        local description=member(card,"0x0cc44970c8397929")
        local set_title=member(title,"setText")
        local set_description=member(description,"setText")
        if type(set_title)=="function" and type(set_description)=="function" then
            -- The stock widget localizes its bundle text. Our strings are ready to display.
            set_data(card,{image=data.image})
            set_title(title,data.header)
            set_description(description,data.desc)
        else
            set_data(card,data)
        end
        once("objective_cards","Pre-Nuked loading objective cards shown")
    end)
    return true
end

local function hook_loading_objectives()
    local hints=rawget(G,"LOADING_SCREEN_HINTS")
    local original=slot(hints,"GetHintGridData")
    if type(original)~="function" or original==A.objectives_hook then return end
    hook(hints,"GetHintGridData",function(build)
        local replacement=function(screen,...)
            if pre_nuked_match() then
                local ok,shown=pcall(show_objectives,screen)
                if ok and shown then return end
                once("objective_fallback","loading objectives unavailable: "..tostring(shown))
            end
            return build(screen,...)
        end
        A.objectives_hook=replacement
        return replacement
    end)
end

-- Copy the launcher record before applying Pre-Nuked settings.
local function pre_nuked_record(record, asset)
    if type(record)~="table" or record.map~=MAP or record.asset~=(asset or "sat_zm_rb")
        or type(record.configuration)~="table" then
        error("unexpected round-based Paradox Junction record")
    end
    local result=copy(record);local configuration={}
    for i,entry in ipairs(record.configuration) do
        if type(entry)=="table" and entry.key==POI_KEY then error("round-based record already has a POI setting") end
        -- Disable stock main and side quests before the map initializes.
        if entry.key=="0xbb70729d568857dd" or entry.key=="0xbb9c6e9d56b8b577" then
            entry=copy(entry)
            entry.value=0
        end
        configuration[i]=entry
    end
    configuration[#configuration+1]={key=POI_KEY,console_key="#x32adc89ffac1de1a6",value=POI,
        kind="string",consumer_default="null",required=true}
    -- This native float is read immediately before the first-spawn fade.
    -- The launcher owns the setting and restores it outside this launch.
    configuration[#configuration+1]={key="0xc98adec3e0248fc9",console_key="#x3c98adec3e0248fc9",
        value=0.25,kind="float",required=false}
    result.configuration=configuration;result.poi=POI;result.pre_nuked=true
    return result
end
A.pre_nuked_record=pre_nuked_record

-- As Veytharion's Gauntlet: the launcher sets ui_mapname with a command for a
-- solo round-based start and with its native party_map step for shared ones.
-- Use the native step for ours too; keep every other step.
local function route_steps(request)
    if type(request.steps)~="table" then error("launcher steps unavailable") end
    -- Mayhem selects the map and relic ruleset as a pair. Keep the launcher's
    -- own ordering and map-selection method for both party sizes.
    if request.mrp==true then return request.steps,"original Mayhem sequence" end
    local steps=copy(request.steps)
    local found,method=0,nil
    for i,step in ipairs(request.steps) do
        if type(step)=="table" and step.command=="ui_mapname "..MAP then
            local replacement=copy(step)
            replacement.command=nil;replacement.kind="party_map"
            steps[i]=replacement;found=found+1;method="native setter"
        elseif type(step)=="table" and step.kind=="party_map" then
            found=found+1;method="existing native setter"
        end
    end
    if found~=1 then error("expected exactly one launcher map step, got "..found) end
    return steps,method
end
A.route_steps=route_steps
local function is_paradox_map(map)
    if map==MAP then return true end
    local push=type(C)=="table" and C.PushXHashAsset
    if type(push)~="function" then return false end
    local ok,map_asset=pcall(push,MAP)
    return ok and map_asset~=nil and map==map_asset
end

local function hook_loading_name()
    local mapinfo=rawget(G,"MapInfo")
    local original,key=slot(mapinfo,"0x615ea1db2da9249a")
    if original and original==A.loading_hook then return true end
    if type(original)~="function" then return false end
    local replacement=function(...)
        local result=pack(original(...))
        local yes=pre_nuked_match()
        if yes and type(result[1])=="string" and result[1]~="" then
            once("loadname","loading screen map name "..TITLE.." (was "..result[1]..")")
            result[1]=TITLE
        end
        return unpack(result,1,result.n)
    end
    rawset(mapinfo,key,replacement)
    A.loading_hooked=rawget(mapinfo,key)==replacement
    if A.loading_hooked then A.loading_hook=replacement end
    once("loadhook",A.loading_hooked and "loading screen name hook on" or "loading screen name hook rejected")
    return A.loading_hooked
end
local function hook_map_lookup()
    local mapinfo=rawget(G,"MapInfo")
    local original,key=slot(mapinfo,"0x5c034961620dbc3c")
    if original and original==A.map_lookup_hook then return true end
    if type(original)~="function" then return false end
    local replacement=function(map,...)
        local result=pack(original(map,...))
        if type(result[1])=="string" and result[1]~="" and is_paradox_map(map) then
            local yes=pre_nuked_match()
            if yes then
                once("lookup","map name lookup "..TITLE.." (was "..result[1]..")")
                result[1]=TITLE
            end
        end
        return unpack(result,1,result.n)
    end
    rawset(mapinfo,key,replacement)
    A.map_lookup_hooked=rawget(mapinfo,key)==replacement
    if A.map_lookup_hooked then A.map_lookup_hook=replacement end
    once("lookuphook",A.map_lookup_hooked and "map name lookup hook on" or "map name lookup hook rejected")
    return A.map_lookup_hooked
end
A.hook_loading_name=hook_loading_name
A.hook_map_lookup=hook_map_lookup
pcall(hook_loading_name)
pcall(hook_map_lookup)
local function install()
    if A.installed then return true end
    if rawget(G,"PRE_NUKED_MOD")~=A then return false end
    local state=rawget(G,"LUMEN_ZM_LOCAL_START")
    local catalogue=type(state)=="table" and rawget(state,"catalogue")
    if type(catalogue)~="table" or type(catalogue.by_id)~="table" or type(catalogue.by_pair)~="table"
        or type(catalogue.publish)~="function" then
        return false
    end
    local engine,lobby,playlist=rawget(G,"Engine"),rawget(G,"Lobby"),rawget(G,"Playlist")
    local play_menu=rawget(G,"PLAY_MENU")
    local constructor=member(member(rawget(G,"LUI"),"DataSourceInGlobalModel"),"new")
    local frontend=slot(engine,"InFrontend")
    local party_id=member(member(lobby,"PartyUIData"),"PLAYLIST_ID")
    local required={{lobby,"0x10ee58fa8f81e28a"},{playlist,"DoPlaylistId"},{playlist,"0x2d93afc74cfe7ce0"},
        {lobby,"0xbe6e03a0292da533"},{play_menu,"0x15b97d8cf426b333"},
        {play_menu,"0x9ae1e225e2dd2df4"},{play_menu,"0x2792b7f52ad7cc62"}}
    for _,item in ipairs(required) do
        if type((slot(item[1],item[2])))~="function" then
            once("install","not installed: "..item[2].." is unavailable");return false
        end
    end
    if type(constructor)~="function" or type(frontend)~="function" or party_id==nil then
        once("install","not installed: model, frontend or party ID is unavailable");return false
    end

    local function read(p)
        local ds=constructor(p);local get=member(ds,"GetValue")
        if type(get)~="function" then error("global model reader unavailable") end
        return get(ds,0)
    end
    local function write(p,value)
        if value==nil then return end
        local ds=constructor(p);local set=member(ds,"SetValue")
        if type(set)~="function" then error("global model writer unavailable") end
        set(ds,0,value)
    end

    local function publish(base)
        if base~=BASE or A.publishing or frontend()~=true then return end
        A.publishing=true
        local ok,why=pcall(function()
            local by_id,by_pair=catalogue.by_id,catalogue.by_pair
            for _,spec in ipairs(ROWS) do
                local source=by_id[spec.menu]
                local current=by_id[spec.id]
                if type(source)~="table" or mine(source) or type(source.row)~="table"
                    or type(source.metadata)~="table" then
                    if mine(current) then
                        by_id[spec.id]=nil
                        local key=pair(current.category,current.playlist_index)
                        if by_pair[key]==current then by_pair[key]=nil end
                    end
                    once("row"..spec.id,"row "..spec.id.." waiting for the launcher's "..spec.menu)
                elseif current~=nil and not mine(current) then
                    once("row"..spec.id,"row "..spec.id.." is taken by another entry; not added")
                else
                    local prefix=source.prefix
                    local n=read(prefix..".count")
                    if type(n)~="number" or n<0 or n>512 or n%1~=0 then error("invalid row count at "..tostring(prefix)) end
                    local at
                    for p=0,n-1 do
                        if read(prefix..".ID."..p)==spec.id then
                            if at~=nil then error("duplicate row "..spec.id) end
                            at=p
                        end
                    end
                    local card_ref=CARD_PREFIX..spec.id
                    local source_ref=source.row.playMenuRef
                    if source_ref==nil or source_ref==card_ref then error("source card unavailable") end
                    A.card_sources[card_ref]=source_ref
                    A.card_sources[hash(card_ref)]=source_ref
                    A.card_titles[card_ref]=TITLE
                    local fresh=at~=nil and current~=nil and current.prefix==prefix and current.playlist_index==at
                        and current.template_id==source.template_id and current.category==source.category
                        and read(prefix..".name."..at)==TITLE and read(prefix..".playMenuRef."..at)==card_ref
                        and read(prefix..".image."..at)==IMAGE
                    if not fresh then
                        local position=at or n
                        local row={}
                        for _,field in ipairs(FIELDS) do row[field]=source.row[field] end
                        row.ID=spec.id;row.index=position;row.name=TITLE;row.desc=DESC;row.playMenuRef=card_ref
                        row.image=IMAGE
                        local metadata=copy(source.metadata)
                        put(metadata,"ID",spec.id);put(metadata,"name",TITLE);put(metadata,"desc",DESC)
                        put(metadata,"playMenuRef",card_ref)
                        put(metadata,"image",IMAGE)
                        for _,field in ipairs(FIELDS) do
                            if field~="ID" then write(prefix.."."..field.."."..position,row[field]) end
                        end
                        write(prefix..".lumenLocalOwner."..position,OWNER)
                        write(prefix..".ID."..position,spec.id)
                        if position>=n then write(prefix..".count",position+1) end
                        if mine(current) then
                            local key=pair(current.category,current.playlist_index)
                            if by_pair[key]==current then by_pair[key]=nil end
                        end
                        local entry={id=spec.id,source_id=spec.menu,menu_id=spec.menu,template_id=source.template_id,
                            category=source.category,playlist_index=position,template_index=source.template_index,
                            source_category=source.source_category,prefix=prefix,row=row,metadata=metadata,
                            maps=source.maps,category_ref=OWNER}
                        by_id[spec.id]=entry
                        by_pair[pair(source.category,position)]=entry
                        if type(catalogue.unavailable_pairs)=="table" then
                            catalogue.unavailable_pairs[pair(source.category,position)]=nil
                        end
                        once("row"..spec.id,"row "..spec.id.." written at "..tostring(prefix).." #"..position
                            .." beside "..spec.menu.." (template "..tostring(source.template_id)..")")
                    end
                end
            end
        end)
        A.publishing=false
        if not ok then once("publish","publish failed: "..tostring(why)) else A.logged.publish=nil end
    end
    A.publish=publish

    -- The launcher's map queries read data.records[row.id], which holds only
    -- its own IDs. During those calls our entry is shown with the source ID.
    local function named_map_row(row,entry)
        local display=copy(row)
        put(display,"name",TITLE)
        for _,field in ipairs({"displayName","mapDisplayName"}) do
            if slot(row,field)~=nil then put(display,field,TITLE) end
        end
        if slot(row,"playMenuRef")~=nil then put(display,"playMenuRef",entry.row.playMenuRef) end
        if slot(row,"image")~=nil then put(display,"image",IMAGE) end
        return display
    end

    local function named_map_rows(rows,entry)
        if type(rows)~="table" then return rows end
        local named=copy(rows)
        for index,row in ipairs(rows) do
            if type(row)=="table" then named[index]=named_map_row(row,entry) end
        end
        return named
    end

    local function shielded_pair(original)
        return function(category,index,...)
            local by_pair=catalogue.by_pair;local key=pair(category,index);local entry=by_pair[key]
            if not mine(entry) then return original(category,index,...) end
            local proxy=copy(entry);proxy.id=entry.source_id;by_pair[key]=proxy
            local result=pack(pcall(original,category,index,...))
            if catalogue.by_pair[key]==proxy then catalogue.by_pair[key]=entry end
            if not result[1] then error(result[2],0) end
            result[2]=named_map_rows(result[2],entry)
            return unpack(result,2,result.n)
        end
    end
    local function shielded_id(original)
        return function(id,...)
            local by_id=catalogue.by_id;local entry=by_id[id]
            if not mine(entry) then return original(id,...) end
            local proxy=copy(entry);proxy.id=entry.source_id;by_id[id]=proxy
            local result=pack(pcall(original,id,...))
            if catalogue.by_id[id]==proxy then catalogue.by_id[id]=entry end
            if not result[1] then error(result[2],0) end
            result[2]=named_map_rows(result[2],entry)
            return unpack(result,2,result.n)
        end
    end

    local function select_playlist(controller,id)
        local ds=path(rawget(G,"_DataSources"),"0xf71428806887f67d","0x1ccae3b6ef72f533","0xe14ec899fcdc838f")
        local set=member(ds,"SetValue")
        if type(set)~="function" then error("playlist selection source unavailable") end
        local party_set=slot(lobby,"0xbe6e03a0292da533")
        party_set(party_id,id)
        set(ds,controller,id)
    end

    -- Use the Nuked card structure for our private Pre-Nuked card.
    hook(play_menu,"0x15b97d8cf426b333",function(original)
        return function(ref,...)
            local source_ref=A.card_sources[ref]
            if source_ref==nil then return original(ref,...) end
            local card=original(source_ref,...)
            if type(card)~="table" and type(card)~="userdata" then return card end
            return setmetatable({pre_nuked_card=true,pre_nuked_title=A.card_titles[ref]},
                {__index=function(_,key) return card[key] end})
        end
    end)
    hook(play_menu,"0x9ae1e225e2dd2df4",function(original)
        return function(card,...)
            if type(card)=="table" and rawget(card,"pre_nuked_card")==true then return rawget(card,"pre_nuked_title") or TITLE end
            return original(card,...)
        end
    end)
    hook(play_menu,"0x2792b7f52ad7cc62",function(original)
        return function(card,...)
            if type(card)=="table" and rawget(card,"pre_nuked_card")==true then return DESC end
            return original(card,...)
        end
    end)

    if type((slot(play_menu,"0x38eb2c388629179b"))) == "function" then
        hook(play_menu,"0x38eb2c388629179b",function(original)
            return function(controller,...)
                local request = state.request
                if request and request.pre_nuked_row then
                    local lookup = slot(play_menu,"0x15b97d8cf426b333")
                    local card = lookup(CARD_PREFIX..request.pre_nuked_row)
                    if card then return card end
                end
                return original(controller,...)
            end
        end)
    end

    -- Blackwater Lake uses this lobby query for the match-start artwork.
    if type((slot(lobby,"0xd09afe8ce7a0ee8a")))=="function" then
        hook(lobby,"0xd09afe8ce7a0ee8a",function(original)
            return function(...)
                local result=pack(original(...))
                local request=launcher_request()
                if request and request.pre_nuked==true and (result[1]==TITLE or result[2]~=nil) then
                    if type(result[1])=="string" and result[1]~="" then result[1]=TITLE end
                    local picture=picture_asset(IMAGE)
                    if picture~=nil then
                        result[2]=picture
                        result.n=math.max(2,result.n)
                        once("lobbypicture","lobby card picture "..IMAGE)
                    end
                end
                return unpack(result,1,result.n)
            end
        end)
    end

    local mp=rawget(G,"MP")
    if type((slot(mp,"0xa781132808ca573a")))=="function" then
        hook(mp,"0xa781132808ca573a",function(original)
            return function(controller,...)
                local result=pack(original(controller,...))
                local request=launcher_request()
                if request and request.pre_nuked==true and type(result[1])=="string" and result[1]~="" then
                    once("lobby_map_name","lobby map name "..TITLE.." (was "..result[1]..")")
                    result[1]=TITLE
                end
                return unpack(result,1,result.n)
            end
        end)
    end

    local compatibility=rawget(G,"KRONOS_RETAIL_K1")
    if type(compatibility)=="table" and type(compatibility.prepareSaveContext)=="function" then
        hook(compatibility,"prepareSaveContext",function(original)
            return function(...)
                local accepted=original(...)
                local request=state.request
                if accepted and request and request.pre_nuked_row==1000000381
                    and not request.resume and not request.rs1_shared_party and not request.bot_attempted then
                    request.bot_attempted=true
                    local ok,err=pcall(function()
                        local get=member(rawget(G,"Dvar"),"0x254084d7ca2317bb")
                        local count=tonumber(get(C.PushXHashDvar("0x09b8247922d2800f")))
                        if count==nil then error("bot setting unavailable") end
                        count=math.min(3,math.floor(count))
                        if count>0 then
                            local add=member(lobby,"0xf45add213e99c39e")
                            local result=add(request.controller,count,1)
                            log("requested "..count.." squad test bots, lobby returned "..tostring(result))
                        end
                    end)
                    if not ok then log("squad test bots: "..tostring(err)) end
                end
                return accepted
            end
        end)
    end
    hook(playlist,"DoPlaylistId",function(original)
        return function(id,...)
            local spec = ROW_BY_ID[id]
            if not spec or not mine(catalogue.by_id[id]) then return original(id,...) end
            if state.request then return end
            local source = spec.source
            local controller = state.scope or state.controller or 0
            select_playlist(controller,source)
            local result = pack(pcall(original,source,...))
            local request = state.request
            if result[1] and request and request.id == source then
                local changed,record = pcall(pre_nuked_record,request.record,spec.asset)
                local routed,steps,method = false,nil,nil
                if changed then routed,steps,method = pcall(route_steps,request) end
                if changed and routed then
                    request.steps = steps
                    request.record = record
                    request.pre_nuked = true
                    request.pre_nuked_row = id
                    -- The launcher can choose Mayhem from the Cursed record when the gold relic is equipped.
                    log("scheduled "..TITLE.." on "..request.asset.." row "..source.." with POI "..POI.."; map step "..method)
                else
                    log("start "..id.." left as stock Paradox Junction: "..tostring(changed and steps or record))
                end
            else
                select_playlist(controller,id)
            end
            if not result[1] then error(result[2],0) end
            return unpack(result,2,result.n)
        end
    end)
    local category_rows="0x01f8c84e462ab74a"
    if type((slot(playlist,category_rows)))=="function" then
        hook(playlist,category_rows,function(original)
            return function(category,...)
                local result=pack(original(category,...))
                if type(result[1])=="table" then
                    local rows=copy(result[1])
                    for index,row in pairs(result[1]) do
                        if type(row)=="table" then
                            local entry=catalogue.by_id[member(row,"playlistID")]
                            if mine(entry) then rows[index]=named_map_row(row,entry) end
                        end
                    end
                    result[1]=rows
                end
                return unpack(result,1,result.n)
            end
        end)
    end
    hook(playlist,"0x2d93afc74cfe7ce0",shielded_pair)
    -- The queue looks up the active source playlist. Give its presentation
    -- metadata the custom title without changing the party's selected ID.
    local metadata_key="0xcf9235692c85c724"
    if type((slot(playlist,metadata_key)))=="function" then
        hook(playlist,metadata_key,function(original)
            return function(id,...)
                local result=pack(original(id,...))
                local request=state.request
                if request and request.pre_nuked and id==request.id and type(result[1])=="table" then
                    local entry=catalogue.by_id[request.pre_nuked_row]
                    if mine(entry) then result[1]=named_map_row(result[1],entry) end
                end
                return unpack(result,1,result.n)
            end
        end)
    end
    for _,key in ipairs({"0x3ea93feae1aa4d9e","0xda449b9851cf679e"}) do
        if type((slot(playlist,key)))=="function" then hook(playlist,key,shielded_id) end
    end
    hook(lobby,"0x10ee58fa8f81e28a",function(original)
        return function(base,...)
            local result=pack(original(base,...))
            publish(base)
            return unpack(result,1,result.n)
        end
    end)
    local utils=rawget(G,"PlaylistUtils")
    if type((slot(utils,"0xeda10385e76d30fe")))=="function" then
        hook(utils,"0xeda10385e76d30fe",function(original)
            return function(...)
                local result=pack(original(...))
                publish(BASE)
                return unpack(result,1,result.n)
            end
        end)
    end
    -- Squad rows (Rex Arena 0.6.5): when the party setting changes, the
    -- launcher re-makes its own rows from another template just before the map
    -- list is built; ours are re-made before the list and, if the launcher's
    -- rows changed while it was built, the list is built again.
    local function menu_templates()
        local key=""
        for _,spec in ipairs(ROWS) do
            local source=catalogue.by_id[spec.menu]
            key=key..tostring(type(source)=="table" and source.template_id or "none")..";"
        end
        return key
    end
    if type((slot(lobby,"0x0abec982187838da")))=="function" then
        hook(lobby,"0x0abec982187838da",function(original)
            return function(...)
                local args=pack(...)
                publish(BASE)
                local before=menu_templates()
                local result=pack(original(unpack(args,1,args.n)))
                local after=menu_templates()
                if after~=before then
                    publish(BASE)
                    once("squadlist","map list built again: the launcher's rows changed template ("..before.." -> "..after..")")
                    result=pack(original(unpack(args,1,args.n)))
                end
                return unpack(result,1,result.n)
            end
        end)
    else
        once("squadlist","map list query unavailable; the squad rows follow the launcher on category refresh only")
    end
    A.installed=true
    log(A.version.." installed on launcher "..tostring(rawget(state,"version")))
    publish(BASE)
    return true
end
A.install=install

local function try_install()
    local ok,result=pcall(install)
    if not ok then once("install","install failed: "..tostring(result));return false end
    return result
end
A.try_install=try_install

-- [pre-nuked save begin]
-- 1.2: Save & Quit, in Pre-Nuked's own save file. Kronos keeps one save per
-- map, so Pre-Nuked, Nuketown and regular Paradox Junction used to replace each
-- other. Kronos writes and reads the file that its save slot setting names. For
-- a Pre-Nuked match that is "pre_nuked": kronos/saves/pre_nuked.json, next to
-- Paradox Junction's own zm_sat_mantis.json. Kronos' menus only know the stock
-- slots, so the Dvar readers answer with Paradox Junction's slot for ours, and
-- Kronos' save checks and saved-game start work as they are.
-- After a restart Kronos looks for stock saves only. Ours is remembered as
-- "pre_nuked=<game mode>" in kronos_bo6_var, which Kronos' own menu script
-- keeps in kronos/bo6/picks.json (the Gauntlet and Blackwater Lake do the same).
-- A save from 1.1 or older is still in Paradox Junction's file. It is listed and
-- resumed as before; saving that match again puts it in the new file.
local SAVE_LABELS={
    zm_rb="Survival",
    zm_rb_r_mod="Cursed Survival",
    zm_rb_rh_mod="Mr. Peeks Mayhem",
}
local ENGINE_MAP_KEY="0xef237da69bb64ef6"
local ENGINE_MODE_KEY="0xe65e9a96eb2ff62b"
local SAVE_CONTEXT_MODE_KEY="0xda1eb79d992f0e28"
-- The game mode of the save in Paradox Junction's file, empty without one.
local SAVE_SLOT_MODE_KEY="0x6181b008e01c0962"
local SAVE_SLOT_KEY="0xa29c4a22748b998f"
local SAVE_LIST_KEY="kronos_bo6_var"
local SAVE_SLOT="pre_nuked"
local SAVE_MODE_PREFIX="pre_nuked_"
local LEGACY_SAVE_MARKER_ID="pre_nuked_stock_save"
local save_mode_getters=setmetatable({},{__mode="k"})

local function shared_paradox_save(entry)
    return type(entry)=="table" and entry.own_save==nil and entry.map==MAP and SAVE_LABELS[entry.gt]~=nil
end

local function untag_save_mode(value)
    local mode=type(value)=="string" and value:match("^"..SAVE_MODE_PREFIX.."(.+)$")
    if SAVE_LABELS[mode] then return mode end
end

local function legacy_pre_nuked_save()
    if type(C)~="table" or type(C.GetMods)~="function" then return end
    local ok,mods=pcall(C.GetMods)
    if not ok or type(mods)~="string" then return end
    for line in mods:gmatch("[^\r\n]+") do
        local id,enabled=line:match("^([^\t]+)\t[^\t]*\t([01])$")
        if id==LEGACY_SAVE_MARKER_ID then return enabled=="0" end
    end
end

local function retire_legacy_save_marker()
    if legacy_pre_nuked_save() and type(C.SetModEnabled)=="function" then
        pcall(C.SetModEnabled,LEGACY_SAVE_MARKER_ID,"1")
    end
end

-- The game mode of our own save, or nil without one.
local function own_save_mode()
    for name,mode in string.gmatch(dvar_text(SAVE_LIST_KEY) or "","([^;=]+)=([^;]*)") do
        if name==SAVE_SLOT then return SAVE_LABELS[mode] and mode or nil end
    end
end
A.own_save_mode=own_save_mode
-- Kronos' list with our entry last (it is cut from the front when full);
-- every other entry stays as it is.
local function own_save_list(text,mode)
    local out={}
    for entry in string.gmatch(text or "","[^;]+") do
        if string.match(entry,"^([^=]*)=")~=SAVE_SLOT then out[#out+1]=entry end
    end
    out[#out+1]=SAVE_SLOT.."="..mode
    return table.concat(out,";")..";"
end

local function install_save_hooks()
    local compatibility=rawget(G,"KRONOS_RETAIL_K1")
    if type(compatibility)~="table" or A.save_owner==compatibility
        or type(compatibility.dispatchSave)~="function" or type(compatibility.resumeEntry)~="function"
        or type(compatibility.savedEntries)~="function" or type(compatibility.saveContextReady)~="function" then return end

    local dvars=rawget(G,"Dvar")
    local get,get_key=slot(dvars,"0x254084d7ca2317bb")
    if type(get)~="function" then get,get_key=slot(dvars,"GetDvarString") end
    local set=slot(dvars,"0x1e3cb005036e0c0f") or slot(dvars,"SetDvarString")
    local push=type(C)=="table" and C.PushXHashDvar
    if type(get)~="function" or type(set)~="function" or type(push)~="function" then return end

    local context_key=push(SAVE_CONTEXT_MODE_KEY)
    local slot_key=push(SAVE_SLOT_MODE_KEY)
    local file_key,list_key=push(SAVE_SLOT_KEY),push(SAVE_LIST_KEY)
    if context_key==nil or slot_key==nil or file_key==nil or list_key==nil then return end

    local native_get=save_mode_getters[get] or get
    local function read_save_mode(key)
        local ok,value=pcall(native_get,key)
        if ok and type(value)=="string" then return value end
    end
    local function write_raw(key,value)
        if type(value)~="string" then return false end
        pcall(set,key,value)
        return read_save_mode(key)==value
    end
    local function write_context_mode(value) return write_raw(context_key,value) end
    local function refuse(message)
        if type(compatibility.saveError)=="function" then return compatibility.saveError(message) end
        log(message)
        return false
    end
    local function saved_pre_nuked(entry,saved_mode)
        if not shared_paradox_save(entry) then return false end
        return untag_save_mode(saved_mode)==entry.gt
            or (saved_mode==entry.gt and legacy_pre_nuked_save()==true)
    end

    -- While our own save is resumed, Kronos checks that Paradox Junction's file
    -- holds its mode. It gets that answer whether there is such a save or not;
    -- its own list (listing) is still made from what is really there.
    local resuming,listing=nil,false
    local function expected_mode()
        if listing then return nil end
        if resuming then return resuming end
        local request=compatibility.nativeResume
        if type(request)=="table" and request.pre_nuked_own==true then return request.gt end
    end
    -- Nuketown up to 1.2 refuses any other save of this map while it knows one
    -- of its own in the shared file. It is not asked about that one here.
    local function without_nuketown_save(text)
        local out={}
        for entry in string.gmatch(text,"[^;]+") do
            local name=string.match(entry,"^([^=]*)=")
            if name~="nd_save" and name~="nd_drop_save" then out[#out+1]=entry end
        end
        return #out>0 and table.concat(out,";")..";" or ""
    end

    -- Kronos writes the raw context mode to disk with the checkpoint. Its Lua
    -- menus and save guards still use the underlying game mode.
    local function normalize_save_mode(key,original)
        if save_mode_getters[original] then return end
        local function normalized(dvar,...)
            if dvar==slot_key then
                local mode=expected_mode()
                if mode then return mode end
            end
            local value=original(dvar,...)
            if dvar==context_key or dvar==slot_key then return untag_save_mode(value) or value end
            if dvar==file_key and value==SAVE_SLOT then return MAP end
            if resuming and dvar==list_key and type(value)=="string" then return without_nuketown_save(value) end
            return value
        end
        save_mode_getters[normalized]=original
        rawset(dvars,key,normalized)
    end
    normalize_save_mode(get_key,get)
    local alias=rawget(dvars,"GetDvarString")
    if get_key~="GetDvarString" and type(alias)=="function" then
        normalize_save_mode("GetDvarString",alias)
    end

    hook(compatibility,"dispatchSave",function(original)
        return function(...)
            local map=dvar_text(ENGINE_MAP_KEY) or dvar_text("ui_mapname")
            if map~=MAP or compatibility.savePending or compatibility.saveDispatch then return original(...) end
            local mode=dvar_text(ENGINE_MODE_KEY) or dvar_text("ui_gametype")
            local pre_nuked=SAVE_LABELS[mode]~=nil and pre_nuked_match()
            local file_before=read_save_mode(file_key)
            if not pre_nuked then
                -- Every start sets Paradox Junction's own slot. If ours is set
                -- here, it is not certain whose match this is: neither save may
                -- be written over.
                if file_before==SAVE_SLOT then
                    return refuse("The Paradox Junction save could not be prepared. The match has not been ended.")
                end
                if SAVE_LABELS[mode]==nil then return original(...) end
                local previous=read_save_mode(context_key)
                if untag_save_mode(previous)==mode and not write_context_mode(mode) then
                    return refuse("The Paradox Junction save identity could not be prepared.")
                end
                local result=pack(original(...))
                if result[1]==true then
                    retire_legacy_save_marker()
                    log("requested Paradox Junction save as stock")
                end
                return unpack(result,1,result.n)
            end
            -- Not ready: Kronos refuses it with its own message.
            if not compatibility.saveContextReady() then return original(...) end
            -- The game fills its save when a round ends. Before that it would
            -- write an empty one over a good one.
            if dvar_text("pre_nuked_save_ready")=="0" then
                return refuse("Pre-Nuked saves at the end of each round. Finish this round first.")
            end
            local context_before,list_before=read_save_mode(context_key),read_save_mode(list_key)
            local function undo()
                write_raw(file_key,file_before);write_raw(list_key,list_before);write_raw(context_key,context_before)
            end
            if (context_before~=mode and untag_save_mode(context_before)~=mode) or not (write_context_mode(mode)
                and write_raw(file_key,SAVE_SLOT) and write_raw(list_key,own_save_list(list_before,mode))) then
                undo()
                return refuse("The Pre-Nuked save could not be prepared. The match has not been ended.")
            end
            local result=pack(pcall(original,...))
            local accepted=(result[1] and result[2]==true) or compatibility.savePending
            if not accepted then undo() end
            if not result[1] then error(result[2],0) end
            if accepted then log("requested the Pre-Nuked save, slot "..SAVE_SLOT..", mode "..mode) end
            return unpack(result,2,result.n)
        end
    end)

    -- Kronos writes both pictures after it fetches the save rows.
    local function keep_pictures(row,mode_of)
        local pictures={
            icon=picture_asset(SAVE_ROW_IMAGE),
            background=picture_asset(SAVE_PREVIEW_IMAGE),
        }
        for key in pairs(pictures) do row[key]=nil end
        return setmetatable(row,{
            __index=function(_,key)
                if key=="gt" and mode_of then return mode_of() end
                return pictures[key]
            end,
            __newindex=function(entry,key,value)
                if pictures[key]==nil then rawset(entry,key,value) end
            end,
        })
    end
    -- Our own row. Kronos checks a row's mode against Paradox Junction's file
    -- before it selects or starts it; ours always says what that check reads.
    local own_row
    local function own_save_row(mode)
        if own_row and own_row.own_mode==mode then return own_row end
        local launcher=rawget(G,"LUMEN_ZM_LOCAL_START")
        local resolve=type(launcher)=="table" and launcher.resolveSavedGame
        if type(resolve)~="function" then return nil end
        local ok,record=pcall(resolve,MAP,mode)
        if not ok or type(record)~="table" then return nil end
        record=copy(record);record.label=SAVE_LABELS[mode]
        own_row=keep_pictures({map=MAP,record=record,label=TITLE.." - "..record.label,own_save=SAVE_SLOT,own_mode=mode},
            function()
                local read,value=pcall(rawget(dvars,get_key),slot_key)
                return read and tostring(value) or mode
            end)
        return own_row
    end
    hook(compatibility,"savedEntries",function(original)
        return function(...)
            listing=true
            local result=pack(pcall(original,...))
            listing=false
            if not result[1] then error(result[2],0) end
            local rows=result[2]
            local saved_mode=read_save_mode(slot_key)
            if in_frontend()==true and (saved_mode=="" or saved_mode=="nil" or untag_save_mode(saved_mode)) then
                retire_legacy_save_marker()
            end
            local mode=type(rows)=="table" and compatibility.enabled and in_frontend()==true and own_save_mode()
            local own=mode and own_save_row(mode)
            local at=1
            for index,entry in ipairs(rows) do
                if entry.map==MAP then at=index+1 end
                if saved_pre_nuked(entry,saved_mode) then
                    local named=copy(entry)
                    local label=SAVE_LABELS[entry.gt]
                    named.label=TITLE.." - "..label..(own and " (old save)" or "")
                    named.record=copy(entry.record)
                    named.record.label=label
                    rows[index]=keep_pictures(named)
                end
            end
            if own then
                table.insert(rows,at,own)
                if not A.save_listed then
                    A.save_listed=true
                    local text=read_save_mode(list_key)
                    local moved=own_save_list(text,mode)
                    if moved~=text then write_raw(list_key,moved) end
                    log("the Pre-Nuked save is listed, mode "..mode)
                end
            end
            return unpack(result,2,result.n)
        end
    end)
    -- Older versions of the other Paradox Junction mods rename every row of
    -- this map. The menu gets ours back as it is.
    if type(compatibility.prepareRetailSaves)=="function" then
        hook(compatibility,"prepareRetailSaves",function(original)
            return function(...)
                local list=compatibility.savedEntries
                compatibility.savedEntries=function(...)
                    local rows=list(...)
                    for index,entry in ipairs(rows) do
                        if entry.own_save==SAVE_SLOT and own_row then rows[index]=own_row end
                    end
                    return rows
                end
                local result=pack(pcall(original,...))
                compatibility.savedEntries=list
                if not result[1] then error(result[2],0) end
                return unpack(result,2,result.n)
            end
        end)
    end
    -- When Kronos fills the list again it looks for the row that was selected
    -- by map and mode, which the saves of this map share.
    if type(compatibility.selectRetailSave)=="function" then
        local selected={}
        hook(compatibility,"selectRetailSave",function(original)
            return function(controller,index,...)
                local screen=compatibility.retailSaveHooks
                local rows=type(screen)=="table" and type(screen.rows)=="table" and screen.rows[controller]
                local row=type(rows)=="table" and rows[index]
                if row and row.map==MAP and screen.preparing and selected[controller]~=nil then
                    for other,entry in ipairs(rows) do
                        if entry.map==MAP and (entry.own_save or false)==selected[controller] then index=other;row=entry end
                    end
                end
                local result=pack(original(controller,index,...))
                if result[1]==true and row then
                    if row.map==MAP then selected[controller]=row.own_save or false else selected[controller]=nil end
                end
                return unpack(result,1,result.n)
            end
        end)
    end

    hook(compatibility,"resumeEntry",function(original)
        return function(entry,...)
            if type(entry)~="table" or entry.map~=MAP or (entry.own_save~=nil and entry.own_save~=SAVE_SLOT) then
                return original(entry,...)
            end
            local own=entry.own_save==SAVE_SLOT and entry.own_mode
            if own and own_save_mode()~=own then
                return refuse("This saved-game entry changed. Open Continue Saved Game again.")
            end
            local marked=own or saved_pre_nuked(entry,read_save_mode(slot_key))

            -- Kronos adds configured test bots during this synchronous call.
            -- Guard the shared slot so older saves without a marker stay solo too.
            local bot_flag=rawget(G,"__kronosBotsAdded")
            local solo=own or SAVE_LABELS[entry.gt]~=nil
            if solo then rawset(G,"__kronosBotsAdded",true) end
            if own then
                entry={map=MAP,gt=own,record=entry.record,label=entry.label}
                resuming=own
            end
            local result=pack(pcall(original,entry,...))
            resuming=nil
            if solo then rawset(G,"__kronosBotsAdded",bot_flag) end
            if not result[1] then error(result[2],0) end
            if result[2]==true and solo then log("resuming a Paradox Junction save with no test bots") end

            local request=compatibility.nativeResume
            if result[2]==true and request and request.map==entry.map and request.gt==entry.gt then
                local prefix=type(request.command)=="string" and request.command:match("^(.-)xpartygo$")
                if marked then
                    if own then request.pre_nuked_own=true end
                    -- The match reads the slot when it loads, so ours goes in now.
                    if not prefix or (own and not write_raw(file_key,SAVE_SLOT)) then
                        compatibility.cancelNativeResume(request,"The Pre-Nuked saved launch command is unavailable.",true)
                        return false
                    end
                    -- Apply these after the stock resume commands and before the engine loads the map.
                    request.command=prefix.."set #x32adc89ffac1de1a6 past;set #x3bb70729d568857dd 0;set #x3bb9c6e9d56b8b577 0;xpartygo"
                    request.pre_nuked=true
                    log("restoring the intact timeline for a saved "..entry.gt.." match, slot "..(own and SAVE_SLOT or MAP))
                elseif dvar_text(POI_KEY)==POI then
                    -- A Pre-Nuked match earlier in this session left its marker
                    -- on, and Kronos' resume never clears it.
                    if not prefix then
                        compatibility.cancelNativeResume(request,"The Paradox Junction saved launch command is unavailable.",true)
                        return false
                    end
                    local place=string.find(entry.gt,"_survival$") and "future" or "null"
                    request.command=prefix.."set #x32adc89ffac1de1a6 "..place..";xpartygo"
                    log("resuming a stock Paradox Junction save, Pre-Nuked marker cleared")
                end
            end
            return unpack(result,2,result.n)
        end
    end)
    A.save_owner=compatibility
end
-- [pre-nuked save end]

local K=rawget(G,"KRONOS")
if type(K)=="table" and type(K.onRequire)=="function" then
    K.onRequire(function()
        pcall(install_display_names)
        pcall(hook_loading_name)
        pcall(hook_map_lookup)
        pcall(hook_loading_objectives)
        pcall(install_save_hooks)
        if not A.installed then try_install() end
    end)
end
pcall(install_save_hooks)
pcall(hook_loading_objectives)
if not try_install() then once("wait","waiting for the Kronos launcher") end
end
