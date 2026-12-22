-- The loading image layer follows the Blackwater Lake intro format.
do
    if rawget(_G, "PRE_NUKED_IMAGE_INTRO") ~= nil then return end
    local clua, engine, lui = rawget(_G,"CLUA"), rawget(_G,"Engine"), rawget(_G,"LUI")
    if type(clua)~="table" or type(clua.PushXHash)~="function" or
        type(clua.PushXHashAsset)~="function" or type(engine)~="table" or type(lui)~="table" then return end
    local state={lines=0}
    rawset(_G,"PRE_NUKED_IMAGE_INTRO",state)
    local SCENES={
        {"pre_nuked_intro_01",0,0.04},
        {"pre_nuked_intro_02",0.04,0},
        {"pre_nuked_intro_03",0,0.04},
        {"pre_nuked_intro_04",0.04,0},
    }
    local SCENE_MS=15000/#SCENES
    local VIEWPORT=0.96
    local MAX_HANDOFF_MS=20000
    local function member(owner,name)
        if owner==nil then return nil end
        local ok,value=pcall(function() return owner[name] end)
        if ok and value~=nil then return value end
        ok,value=pcall(function() return owner[clua.PushXHash(name)] end)
        if ok then return value end
    end
    local function call(owner,name,...)
        local f=member(owner,name)
        if type(f)~="function" then error("missing "..name,0) end
        return f(owner,...)
    end
    local function log(message)
        if state.lines>=24 then return end
        state.lines=state.lines+1
        local print=rawget(_G,"DebugPrint")
        if type(print)=="function" then pcall(print,"k1 pre_nuked intro: "..tostring(message)) end
    end
    local function in_frontend()
        local f=member(engine,"InFrontend") or member(engine,"0x112586a3f4fb490e")
        if type(f)~="function" then return nil end
        local ok,value=pcall(f)
        if ok and type(value)=="boolean" then return value end
    end
    local function screen()
        if in_frontend()~=false then return nil end
        local mod=rawget(_G,"PRE_NUKED_MOD")
        if type(mod)~="table" or type(mod.is_match)~="function" or not mod.is_match() then return nil end
        local class=member(lui,"LoadingScreenManager")
        local instance=member(class,"0x862bc1029dcfe464")
        if type(instance)~="function" then return nil end
        local ok,manager=pcall(instance)
        if not ok or manager==nil then return nil end
        local widget=member(manager,"_loadingScreen")
        if widget~=nil then return widget,member(widget,"0x4bb93bee689a4d0e") end
    end
    local function clock()
        -- Same millisecond clock used by Kronos and the native game UI.
        local f=member(engine,"0x06991337ae950f99")
        if type(f)~="function" then return nil end
        local ok,value=pcall(f)
        if ok and type(value)=="number" then return value end
    end

    local EXFIL_CLIP_FRAMES,EXFIL_CLIP_FPS=360,24
    local EXFIL_LOOP_COLS,EXFIL_LOOP_ROWS=5,6
    local EXFIL_FRAME_WIDTH,EXFIL_FRAME_HEIGHT=768,432

    local function close_exfil_loop(loop)
        if not loop then return end
        for _,plane in ipairs({loop.back,loop.front}) do
            for _,layer in ipairs(plane) do pcall(call,layer.image,"closeTree") end
        end
        if loop.samples>0 then
            log(string.format("exfil loop pacing: %d updates, %d gaps over 34ms, peak %dms",
                loop.samples,loop.long_gaps,loop.max_gap))
        end
    end

    local function clear_exfil_results_frame()
        local image=state.exfil_results_image
        close_exfil_loop(state.exfil_results_loop)
        close_exfil_loop(state.exfil_pending_loop)
        state.exfil_results_image,state.exfil_results_loop,state.exfil_pending_loop=nil,nil,nil
        if image then pcall(call,image,"closeTree") end
    end

    local function set_exfil_dvar(name,value)
        local dvar=rawget(_G,"Dvar")
        local set=member(dvar,"0x1e3cb005036e0c0f") or member(dvar,"SetDvarString")
        if type(set)~="function" or type(clua.PushXHashDvar)~="function" then return false end
        local ok,result=pcall(set,clua.PushXHashDvar(name),value)
        return ok and result~=false
    end

    local function load_exfil_results_loop()
        if state.exfil_loop_materials~=nil then return state.exfil_loop_materials end
        local register=rawget(_G,"RegisterMaterial")
        local ok,materials=pcall(function()
            local atlases={}
            for i=1,EXFIL_CLIP_FRAMES/(EXFIL_LOOP_COLS*EXFIL_LOOP_ROWS) do
                local name=string.format("pre_nuked_exfil_cloud_outro_%02d",i)
                local material=register(clua.PushXHashAsset(name))
                if not material then error(name.." unavailable",0) end
                atlases[i]=material
            end
            return atlases
        end)
        state.exfil_loop_materials=ok and materials or false
        if not ok then log("results loop unavailable: "..tostring(materials)) end
        return state.exfil_loop_materials
    end

    local function attach_exfil_results_image(new,priority)
        local image=new()
        call(image,"SetAnchorsAndPosition",0,0,0,0,0,0,0,0)
        pcall(call,image,"SetHandleMouse",false)
        pcall(call,image,"setFocusable",false)
        call(image,"setPriority",priority)
        call(image,"SetAlpha",0,0)
        call(state.root,"addElement",image)
        return image
    end

    local function prepare_exfil_results_loop(new)
        if state.exfil_pending_loop then return state.exfil_pending_loop end
        local materials=load_exfil_results_loop()
        if not materials then return end
        local loop={back={},front={},samples=0,long_gaps=0,max_gap=0}
        local ok,err=pcall(function()
            for sheet,material in ipairs(materials) do
                for priority,plane in pairs({[-1000]=loop.back,[-999]=loop.front}) do
                    local image=attach_exfil_results_image(new,priority)
                    plane[sheet]={image=image}
                    call(image,"setImage",material,0)
                end
            end
        end)
        if not ok then
            close_exfil_loop(loop)
            state.exfil_loop_materials=false
            log("results loop unavailable: "..tostring(err))
            return
        end
        state.exfil_pending_loop=loop
        return loop
    end

    local function show_exfil_loop_frame(plane,frame,alpha)
        local tiles=EXFIL_LOOP_COLS*EXFIL_LOOP_ROWS
        local sheet=math.floor(frame/tiles)+1
        local layer=plane[sheet]
        local previous=plane.visible
        if previous and previous~=layer then call(previous.image,"SetAlpha",0,0) end
        plane.visible=layer
        if layer.frame~=frame then
            local tile=frame%tiles
            local col,row=tile%EXFIL_LOOP_COLS,math.floor(tile/EXFIL_LOOP_COLS)
            local image=layer.image
            local pad_u,pad_v=0.5/EXFIL_FRAME_WIDTH,0.5/EXFIL_FRAME_HEIGHT
            call(image,"SetUMin",(col+pad_u)/EXFIL_LOOP_COLS,0)
            call(image,"SetUMax",(col+1-pad_u)/EXFIL_LOOP_COLS,0)
            call(image,"SetVMin",(row+pad_v)/EXFIL_LOOP_ROWS,0)
            call(image,"SetVMax",(row+1-pad_v)/EXFIL_LOOP_ROWS,0)
            layer.frame=frame
        end
        if previous~=layer or layer.alpha~=alpha then call(layer.image,"SetAlpha",alpha,0) end
        layer.alpha=alpha
    end

    local function draw_exfil_results_loop(loop,now)
        if loop.last_tick and now>loop.start then
            local gap=math.max(0,now-loop.last_tick)
            loop.samples=loop.samples+1
            loop.max_gap=math.max(loop.max_gap,gap)
            if gap>34 then loop.long_gaps=loop.long_gaps+1 end
        end
        loop.last_tick=now
        local last=EXFIL_CLIP_FRAMES-1
        local cursor=math.min(math.max(0,now-loop.start)*EXFIL_CLIP_FPS/1000,last)
        local frame=math.floor(cursor)
        show_exfil_loop_frame(loop.back,frame,1)
        show_exfil_loop_frame(loop.front,math.min(frame+1,last),cursor-frame)
        -- Keep the background dark after the fade if results are still open.
        loop.finished=frame==last
    end

    local function retain_exfil_results_still()
        close_exfil_loop(state.exfil_results_loop)
        state.exfil_results_loop=nil
        call(state.exfil_results_image,"SetAlpha",1,0)
    end

    local function tick_exfil_results_loop(now)
        local loop=state.exfil_results_loop
        if not loop or loop.finished or not now then return end
        local ok,err=pcall(draw_exfil_results_loop,loop,now)
        if not ok then
            retain_exfil_results_still()
            log("results loop stopped: "..tostring(err))
        end
    end

    local function update_exfil_results_frame(widget,now)
        local mod=rawget(_G,"PRE_NUKED_MOD")
        if widget~=nil or in_frontend()~=false or type(mod)~="table" or
            type(mod.is_match)~="function" or not mod.is_match() then
            state.exfil_results_cue=nil
            state.exfil_results_failed=nil
            clear_exfil_results_frame()
            return
        end
        local dvar_text=mod.dvar_text
        local phase=type(dvar_text)=="function" and dvar_text("pre_nuked_exfil_results_frame")
        if phase~="1" and not state.exfil_results_cue then
            if phase=="prepare" then
                local new=member(member(lui,"UIImage"),"new")
                if type(new)=="function" then prepare_exfil_results_loop(new) end
            else
                clear_exfil_results_frame()
            end
            return
        end
        if state.exfil_results_image then
            tick_exfil_results_loop(now)
            return
        end
        if state.exfil_results_failed then return end

        local new=member(member(lui,"UIImage"),"new")
        local register=rawget(_G,"RegisterMaterial")
        if type(new)~="function" or type(register)~="function" then error("image interface unavailable",0) end
        local material=register(clua.PushXHashAsset("pre_nuked_exfil_results"))
        if not material then error("exfil results still unavailable",0) end
        local image=attach_exfil_results_image(new,-1000)
        state.exfil_results_image=image
        call(image,"setImage",material,0)
        local loop=now and prepare_exfil_results_loop(new)
        if loop then
            state.exfil_pending_loop=nil
            state.exfil_results_loop=loop
            loop.start,loop.check_at=now+180,now+100
            tick_exfil_results_loop(now)
            if state.exfil_results_loop then
                set_exfil_dvar("pre_nuked_exfil_results_loop_ack","1")
                log("started single-pass killstreak scoreboard clip")
            end
        else
            retain_exfil_results_still()
        end
        set_exfil_dvar("pre_nuked_exfil_results_frame_ack","1")
    end

    local function on_exfil_results_cue(_,event)
        local value=event and tonumber(event.value)
        if value==1 or value==0 then state.exfil_results_cue=value==1 end
    end

    local function world_fade()
        if state.fade_source==nil then
            local new=member(member(lui,"DataSourceInControllerModel"),"new")
            if type(new)~="function" then return end
            local ok,source=pcall(new,"cg.screen.worldfadeweight")
            if not ok then return end
            state.fade_source=source
        end
        local get=member(state.fade_source,"GetValue")
        if type(get)~="function" then return end
        local ok,weight=pcall(get,state.fade_source,0)
        if ok and type(weight)=="number" then return weight end
    end
    local function fade_manager()
        return member(member(rawget(_G,"DataSources"),"alwaysLoaded"),"fadeManager")
    end
    local function fade_model_value(manager,key)
        local source=member(manager,key)
        local get=member(source,"GetValue")
        if type(get)~="function" then return end
        local ok,value=pcall(get,source,0)
        if ok and type(value)=="number" then return value end
    end
    local function stop_startup_fade_release(reason)
        local release=state.fade_release
        if release==nil then return end
        state.fade_release=nil
        for _,binding in ipairs(release) do
            if member(binding.source,"_aggregateFunction")==binding.replacement then
                pcall(function() binding.source._aggregateFunction=binding.original end)
                local ok,value=pcall(binding.original,0)
                if ok and type(value)=="number" then pcall(binding.set,binding.source,0,value) end
            end
        end
        log("startup fade release ended: "..reason)
    end
    local function release_startup_fade(widget,now)
        local closed=state.loading_closed
        if closed==nil or now==nil then return end
        local mod=rawget(_G,"PRE_NUKED_MOD")
        local manager=fade_manager()
        local total=fade_model_value(manager,"totalFade")
        local world=fade_model_value(manager,"worldFade")
        local screen_world=fade_model_value(manager,"screenWorldFade")
        local screen_hud=fade_model_value(manager,"screenHudFade")
        local clear_world=world==0 and screen_world==0 and screen_hud==0
        local active=widget==nil and in_frontend()==false and type(mod)=="table" and mod.is_match()
        if state.fade_release~=nil then
            if not active or not clear_world or total==nil or total<=0.05 or now-closed>=MAX_HANDOFF_MS then
                stop_startup_fade_release("native fade changed")
            end
            return
        end
        if not active or state.fade_release_attempted or state.spawn_observed==nil or
            now-closed>1500 or not clear_world or total==nil or total<0.95 then return end

        state.fade_release_attempted=true
        local bindings={}
        for _,key in ipairs({"inGameFade","uiInGameFade"}) do
            local source=member(manager,key)
            local original=member(source,"_aggregateFunction")
            local set=member(source,"SetValue")
            if type(original)~="function" or type(set)~="function" then
                log("startup fade release unavailable for "..key)
                return
            end
            local binding={source=source,original=original,set=set}
            binding.replacement=function(controller,...)
                if controller==0 then return 0 end
                return original(controller,...)
            end
            bindings[#bindings+1]=binding
        end
        state.fade_release=bindings
        for _,binding in ipairs(bindings) do
            local ok=pcall(function() binding.source._aggregateFunction=binding.replacement end)
            if not ok or member(binding.source,"_aggregateFunction")~=binding.replacement then
                stop_startup_fade_release("fade model rejected hook")
                return
            end
            local wrote,result=pcall(binding.set,binding.source,0,0)
            if not wrote or result==false then
                stop_startup_fade_release("fade model rejected update")
                return
            end
        end
        log("cleared post-load startup overlay after server spawn")
    end
    local function probe_post_load(now)
        local closed=state.loading_closed
        if closed==nil or now==nil or now-closed>20000 then return end
        local manager=fade_manager()
        local function describe(value)
            if type(value)=="number" then return string.format("%.1f",value) end
            return tostring(value)
        end
        local function model(key)
            local source=member(manager,key)
            local get=member(source,"GetValue")
            if type(get)~="function" then return "unavailable" end
            local ok,value=pcall(get,source,0)
            return ok and describe(value) or "unavailable"
        end
        local game_loading=member(rawget(_G,"Game"),"IsGameLoading")
        local loading="unavailable"
        if type(game_loading)=="function" then
            local ok,value=pcall(game_loading)
            if ok then loading=describe(value) end
        end
        local signature=" game_loading="..loading..
            " world_model="..describe(world_fade()).." world="..model("worldFade")..
            " screen_world="..model("screenWorldFade").." screen_hud="..model("screenHudFade")..
            " total="..model("totalFade").." in_game="..model("inGameFade")..
            " ui_in_game="..model("uiInGameFade")
        if signature~=state.fade_signature and (state.fade_samples or 0)<12 then
            state.fade_signature=signature
            state.fade_samples=(state.fade_samples or 0)+1
            log("post-load probe at +"..math.floor(now-closed).." ms:"..signature)
        end
    end
    local function sample_spawn(now)
        local mod=rawget(_G,"PRE_NUKED_MOD")
        if now==nil or type(mod)~="table" or type(mod.dvar_text)~="function" then return end
        local value=mod.dvar_text("pre_nuked_spawn_trace")
        if type(value)~="string" then return end
        local trace,phase=value:match("^(%d+):([%w-]+)$")
        if not trace then return end
        if phase=="waiting" then
            state.spawn_trace=trace
            return
        end
        local server_ms=tonumber(phase)
        if state.spawn_trace==trace and server_ms~=nil and state.spawn_observed==nil then
            state.spawn_observed=now
            local offset=state.loading_closed and ", "..math.floor(now-state.loading_closed).." ms after loading closed" or ", before loading closed"
            log("first server spawn observed at client ms "..math.floor(now)..offset..
                " (server setup to spawn "..server_ms.." ms)")
        end
    end
    local function finish_handoff(reason,now)
        local handoff=state.handoff
        if handoff==nil then return end
        state.handoff=nil
        if handoff.image~=nil then pcall(call,handoff.image,"closeTree") end
        if now~=nil then
            log("post-load fade "..reason.." at client ms "..math.floor(now)..
                " ("..math.floor(now-handoff.start).." ms after loading closed)")
        end
    end
    local function update_handoff(widget,now)
        local handoff=state.handoff
        if handoff==nil or now==nil then return end
        local mod=rawget(_G,"PRE_NUKED_MOD")
        if widget~=nil or in_frontend()~=false or type(mod)~="table" or not mod.is_match() then
            finish_handoff("cancelled",now)
            return
        end
        if now-handoff.start>=MAX_HANDOFF_MS then
            finish_handoff("timed out",now)
            return
        end
        local weight=world_fade()
        if handoff.image==nil and weight and weight>=0.9 then
            local get_root=member(lui,"GetRoot")
            local new=member(member(lui,"UIImage"),"new")
            if type(get_root)~="function" or type(new)~="function" then
                finish_handoff("unavailable",now)
                return
            end
            local root=get_root()
            if root==nil then return end
            local image=new()
            handoff.image=image
            call(image,"SetAnchorsAndPosition",0,0,0,0,0,0,0,0)
            pcall(call,image,"SetHandleMouse",false)
            pcall(call,image,"setFocusable",false)
            call(image,"setImage",handoff.material,0)
            call(image,"SetAlpha",1,0)
            call(root,"addElement",image)
            log("covering post-load black fade at weight "..tostring(weight))
        elseif handoff.image~=nil and weight and weight<0.9 then
            finish_handoff("cleared",now)
        elseif handoff.image==nil and now-handoff.start>=1000 then
            finish_handoff(weight==nil and "world model unavailable" or "below cover threshold",now)
        end
    end
    local function clear()
        local image=state.image
        state.image=nil;state.screen=nil;state.scene=nil
        state.objective_scan_at=nil;state.objective_scan_screen=nil
        if image~=nil then pcall(call,image,"closeTree") end
    end
    local function attach(widget,background)
        local new=member(member(lui,"UIImage"),"new")
        local register=rawget(_G,"RegisterMaterial")
        if type(new)~="function" or type(register)~="function" then error("image interface unavailable",0) end
        local materials={}
        for i,scene in ipairs(SCENES) do
            local asset=clua.PushXHashAsset(scene[1])
            if asset==nil then error("asset hash unavailable",0) end
            materials[i]=register(asset)
            if materials[i]==nil then error("material unavailable",0) end
        end
        local image=new()
        state.image=image
        call(image,"SetAnchorsAndPosition",0,0,0,0,0,0,0,0)
        pcall(call,image,"SetHandleMouse",false)
        pcall(call,image,"setFocusable",false)
        call(image,"setImage",materials[1],0)
        call(image,"SetUMin",0,0);call(image,"SetUMax",VIEWPORT,0)
        call(image,"SetVMin",0.02,0);call(image,"SetVMax",0.98,0)
        call(image,"SetAlpha",1,0)
        -- The movie can be absent during the handoff. Its background is the
        -- first child, beneath the artwork and the native loading overlays.
        call(image,"addElementAfter",background)
        state.screen=widget;state.materials=materials;state.scene=1
        state.start=clock();state.elapsed=0
        log("image layer attached to native loading widget")
    end
    local function render(waited)
        local now=clock()
        if state.start~=nil and now~=nil and now>=state.start then
            state.elapsed=now-state.start
        else
            state.elapsed=state.elapsed+waited
        end
        local t=state.elapsed%15000
        local index=math.floor(t/SCENE_MS)+1
        local progress=(t%SCENE_MS)/SCENE_MS
        local scene=SCENES[index]
        if state.scene~=index then
            call(state.image,"setImage",state.materials[index],0)
            state.scene=index
        end
        local x=scene[2]+(scene[3]-scene[2])*progress
        call(state.image,"SetUMin",x,0)
        call(state.image,"SetUMax",x+VIEWPORT,0)
    end
    local tick
    local function schedule_tick(delay)
        local animation=call(state.host,"Wait",delay)
        if animation==nil then error("timer unavailable",0) end
        animation.onComplete=function()
            local ok,err=pcall(tick,delay)
            if not ok then
                clear()
                clear_exfil_results_frame()
                finish_handoff("failed",clock())
                stop_startup_fade_release("loading timer failed")
                log("disabled: "..tostring(err))
            end
        end
    end
    tick=function(waited)
        local now=clock()
        local loop=state.exfil_results_loop
        if loop and not loop.finished and now then
            if now<loop.check_at then
                tick_exfil_results_loop(now)
                schedule_tick(state.exfil_results_loop and not loop.finished and 8 or 100)
                return
            end
            loop.check_at=now+100
        end
        local widget,video=screen()
        if widget==nil and now and now>=(state.header_scan_at or 0) then
            state.header_scan_at=now+250
            local mod=rawget(_G,"PRE_NUKED_MOD")
            if mod and mod.update_squad_header then
                local ok,err=pcall(mod.update_squad_header,state.root)
                if not ok and not state.header_error then
                    state.header_error=true
                    log("countdown widget update failed: "..tostring(err))
                end
            end
        end
        if state.screen~=widget then
            if state.image~=nil then
                log("loading artwork released after "..math.floor(state.elapsed).." ms")
                if widget==nil and now~=nil and state.materials[state.scene]~=nil then
                    state.loading_closed=now
                    log("loading screen closed at client ms "..math.floor(now))
                    state.handoff={start=now,material=state.materials[state.scene]}
                end
            end
            clear()
            if widget~=state.failedScreen then state.failedScreen=nil end
            if widget~=nil and state.failedScreen~=widget then
                stop_startup_fade_release("loading screen changed")
                state.loading_closed=nil
                state.spawn_observed=nil
                state.spawn_trace=nil
                state.fade_samples=0
                state.fade_signature=nil
                state.fade_release_attempted=nil
                local first_child=member(widget,"getFirstChild")
                local background=video or (type(first_child)=="function" and first_child(widget))
                if background then
                    local ok,err=pcall(attach,widget,background)
                    if ok and video==nil then log("loading artwork attached without the movie widget") end
                    if not ok then clear();state.failedScreen=widget;log("native movie retained: "..tostring(err)) end
                end
            end
        end
        if widget~=nil or (state.loading_closed~=nil and now~=nil and now-state.loading_closed<30000) then
            sample_spawn(now)
        elseif state.loading_closed~=nil and now~=nil then
            if state.spawn_observed==nil then
                log("first server spawn signal was not observed within 30000 ms of loading close")
            end
            state.loading_closed=nil
        end
        release_startup_fade(widget,now)
        update_handoff(widget,now)
        probe_post_load(now)
        local exfil_ok,exfil_error=pcall(update_exfil_results_frame,widget,now)
        if not exfil_ok then
            clear_exfil_results_frame()
            state.exfil_results_failed=true
            log("exfil results frame unavailable: "..tostring(exfil_error))
        end
        if widget~=nil then
            local now=clock() or 0
            if state.objective_scan_screen~=widget or now>=state.objective_scan_at then
                state.objective_scan_screen=widget
                state.objective_scan_at=now+250
                local mod=rawget(_G,"PRE_NUKED_MOD")
                if type(mod.apply_loading_objectives)=="function" then
                    local ok,applied=pcall(mod.apply_loading_objectives,widget,state.root)
                    if ok and applied then state.objective_scan_at=now+1000 end
                    if not ok and not state.objective_error_logged then
                        state.objective_error_logged=true
                        log("objective card update failed: "..tostring(applied))
                    end
                end
            end
        end
        if state.image~=nil then render(waited) end
        local delay=100
        if state.exfil_results_loop and not state.exfil_results_loop.finished then delay=8
        elseif state.image~=nil then delay=16 end
        schedule_tick(delay)
    end
    local ok,err=pcall(function()
        local root=member(lui,"GetRoot")
        local new=member(member(lui,"UIElement"),"new")
        if type(root)~="function" or type(new)~="function" then error("UI root unavailable",0) end
        root=root()
        if root==nil then error("UI root unavailable",0) end
        state.root=root
        state.host=new()
        pcall(call,state.host,"SetHandleMouse",false)
        pcall(call,state.host,"setFocusable",false)
        call(root,"addElement",state.host)
        pcall(call,state.host,"registerOmnvarHandler","ui_nuke_end_milliseconds",on_exfil_results_cue)
        tick(0)
    end)
    if not ok then clear();log("disabled; native movie retained: "..tostring(err)) end
end
