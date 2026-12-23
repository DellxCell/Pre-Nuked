// Paradox Junction, past timeline.
// 0.3.0: started as standard round-based Paradox Junction (as Veytharion's
// Gauntlet on Rex) with the Survival POI dvar set to "past"; no standard script
// reads it, it only selects this script. Standard mode loads the whole map's
// quest assets. The Survival path below is kept for the old menu start.
#using script_4ccf8f7e270f2426;
#using script_c1369b1abe9a0d1;
#using script_35efc59124dbb5db;
#using script_5d265b4fca61f070;
#using script_640075fcb077c6bc;
#using script_7c8eac47648e6881;
#using script_7c5632db7555b4f5;
#using script_692b19b8e5f8f9e8;
#using script_70a710e9c0b2022d;
#using script_6fed2c217e2e21e7;
#using script_7b92812967b04687;
#using script_4f24ca7a470a5fa8;
#using script_1da5e5086386a243;
#using script_4b576523c81e6ee3;
#using script_44cd18225e55c2ac;
#using scripts\common\callbacks;

autoexec register_pre_nuked()
{
    if ( level.script != "zm_sat_mantis" && getdvar( "mapname" ) != "zm_sat_mantis" &&
         getdvar( "ui_mapname" ) != "zm_sat_mantis" )
        return;

    level callback::add( #"player_spawned", &observe_standard_spawn );

    // At map load the local launcher's UI dvars can be ready before the server ones.
    level thread await_pre_nuked_selection();
}

// Observe the solo host in a standard round-based match. Measurements
// use player view angles in engine coordinates, as consumed by setplayerangles.
function observe_standard_spawn()
{
    if ( getdvar( "g_gametype", "" ) != "zm_rb" || self getentitynumber() != 0 ||
         isdefined( level.pre_nuked_reference_started ) )
        return;
    level.pre_nuked_reference_started = 1;
    self thread capture_timeline_transition();
}

function capture_timeline_transition()
{
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self endon( #"death" );
    nengine_store_set( "pre_nuked_reference", "status", "waiting_for_destroyed_neighborhood" );
    nengine_store_set( "pre_nuked_reference", "spawn_callback_origin", self.origin );
    nengine_store_set( "pre_nuked_reference", "spawn_callback_angles", self getplayerangles() );
    nengine_store_save( "pre_nuked_reference", "transition" );
    while ( true )
    {
        pos = self.origin;
        if ( pos[ 0 ] > 51000 && pos[ 0 ] < 59000 && pos[ 1 ] > -35000 && pos[ 1 ] < -28000 )
        {
            if ( !isdefined( self.pre_nuked_departure ) )
            {
                nengine_store_set( "pre_nuked_reference", "first_destroyed_origin", pos );
                nengine_store_set( "pre_nuked_reference", "first_destroyed_angles", self getplayerangles() );
                nengine_store_set( "pre_nuked_reference", "status", "waiting_for_intact_neighborhood" );
                nengine_store_save( "pre_nuked_reference", "transition" );
            }
            self.pre_nuked_departure = pos;
            self.pre_nuked_departure_angles = self getplayerangles();
            self.pre_nuked_departure_round = level.round_number ?? -1;
        }
        else if ( isdefined( self.pre_nuked_departure ) && pos[ 0 ] > 73528 && pos[ 0 ] < 81528 &&
                  pos[ 1 ] > -35000 && pos[ 1 ] < -28000 )
        {
            nengine_store_set( "pre_nuked_reference", "departure_origin", self.pre_nuked_departure );
            nengine_store_set( "pre_nuked_reference", "departure_angles", self.pre_nuked_departure_angles );
            nengine_store_set( "pre_nuked_reference", "departure_round", self.pre_nuked_departure_round );
            nengine_store_set( "pre_nuked_reference", "arrival_origin", pos );
            nengine_store_set( "pre_nuked_reference", "arrival_angles", self getplayerangles() );
            nengine_store_set( "pre_nuked_reference", "arrival_round", level.round_number ?? -1 );
            nengine_store_set( "pre_nuked_reference", "status", "arrival_captured" );
            nengine_store_save( "pre_nuked_reference", "transition" );
            wait 1;
            nengine_store_set( "pre_nuked_reference", "settled_origin", self.origin );
            nengine_store_set( "pre_nuked_reference", "settled_angles", self getplayerangles() );
            nengine_store_set( "pre_nuked_reference", "status", "complete" );
            nengine_store_save( "pre_nuked_reference", "transition" );
            return;
        }
        waitframe();
    }
}

function await_pre_nuked_selection()
{
    level endon( #"game_ended" );
    for ( frame = 0; frame < 120; frame++ )
    {
        poi = getdvar( @"hash_2adc89ffac1de1a6", "null" );
        server_mode = getdvar( "g_gametype", "" );
        ui_mode = getdvar( "ui_gametype", "" );
        if ( poi == "past" && ( server_mode == "zm_rb_survival" || ui_mode == "zm_rb_survival" ) )
        {
            level thread remove_temporal_conduits();
            level thread suppress_mantis_announcer_dialogue();
            level thread remove_round_mimics();
            register_pre_nuked_exfil_finale();
            setup_pre_nuked();
            return;
        }
        mayhem = server_mode == "zm_rb_rh_mod" || ui_mode == "zm_rb_rh_mod";
        cursed = server_mode == "zm_rb_r_mod" || ui_mode == "zm_rb_r_mod";
        if ( poi == "past" && ( mayhem || cursed || server_mode == "zm_rb" || ui_mode == "zm_rb" ) )
        {
            level thread remove_temporal_conduits();
            level thread suppress_mantis_announcer_dialogue();
            level thread remove_round_mimics();
            register_pre_nuked_exfil_finale();
            mode = mayhem ? "mayhem" : ( cursed ? "cursed" : "standard" );
            setup_standard( mode );
            return;
        }
        waitframe();
    }
    nengine_store_set( "pre_nuked", "observed_poi", poi );
    nengine_store_set( "pre_nuked", "server_mode", server_mode );
    nengine_store_set( "pre_nuked", "ui_mode", ui_mode );
    nengine_store_save( "pre_nuked", "selection" );
}

function register_pre_nuked_exfil_finale()
{
    level.pre_nuked_extracted_players = [];
    setdvar( @"pre_nuked_exfil_results_frame", "0" );
    setdvar( @"pre_nuked_exfil_results_frame_ack", "0" );
    setdvar( @"pre_nuked_exfil_results_loop_ack", "0" );
    level callback::add( "zm_exfil_success", &record_pre_nuked_extracted_players );
    level callback::add( #"hash_d08e8fedeb7ed0e5", &prepare_pre_nuked_exfil_results );
    level thread watch_pre_nuked_native_squad_exfil();
    level thread record_pre_nuked_exfil_step( "listening" );
}

function record_pre_nuked_extracted_players( params )
{
    if ( !isdefined( params ) || !isdefined( params.var_957e9d25e3f9e03 ) )
        return;

    foreach ( player in params.var_957e9d25e3f9e03 )
    {
        if ( isdefined( player ) && istrue( player.var_1a98782093ca2c08 ) && istrue( player.var_472e2d036e427d3b ) )
            level.pre_nuked_extracted_players[ player getentitynumber() ] = player;
    }
    level thread record_pre_nuked_exfil_step( "success_event" );
}

function watch_pre_nuked_native_squad_exfil()
{
    level endon( #"hash_8ae9b61daf6f8f94" );
    level waittill( #"hash_c3feb4193eacaf44" );

    // The full-squad branch in script_789c50e394f0bf40 sends both notifications.
    // Snapshot the active exfil site before its stock cleanup clears it.
    exfil = level.var_d59cf14644e9665e;
    if ( !isdefined( exfil ) || !isdefined( exfil.var_d867cc41c15a2fd1 ) || !istrue( exfil.var_ec79a780dfbb2ad7 ) )
        return;

    level waittill( #"hash_7109281757c16cb3" );
    level.pre_nuked_native_squad_exfil = true;
    level thread record_pre_nuked_exfil_step( "native_squad_extracted" );
}

function prepare_pre_nuked_exfil_results( ignored )
{
    if ( istrue( level.pre_nuked_exfil_end_pending ) || istrue( level.pre_nuked_exfil_hook_set ) )
        return;

    // The stock dispatcher sends this callback before reading its end-game override.
    // Leave the slot free until then so Kronos' separate Solo handler can request results.
    if ( !istrue( level.pre_nuked_native_squad_exfil ) )
    {
        if ( level.players.size == 0 )
            return;
        foreach ( player in level.players )
        {
            if ( !isdefined( player ) || !isdefined( level.pre_nuked_extracted_players[ player getentitynumber() ] ) ||
                 level.pre_nuked_extracted_players[ player getentitynumber() ] != player )
                return;
        }
    }

    level.pre_nuked_previous_end = level.var_61515efa4249e355;
    level.pre_nuked_exfil_hook_set = true;
    level.var_61515efa4249e355 = &finish_pre_nuked_exfil;
    level thread record_pre_nuked_exfil_step( "results_dispatch" );
}

function record_pre_nuked_exfil_step( step )
{
    nengine_store_set( "pre_nuked", "exfil_finale_hook", step );
    nengine_store_set( "pre_nuked", "exfil_finale_extracted", level.pre_nuked_extracted_players.size );
    nengine_store_save( "pre_nuked", "exfil_finale" );
}

function finish_pre_nuked_exfil( winner, reason )
{
    if ( istrue( level.pre_nuked_exfil_end_pending ) )
        return;
    level.pre_nuked_exfil_end_pending = true;

    if ( istrue( level.pre_nuked_native_squad_exfil ) || reason == game[ "end_reason" ][ "objective_completed" ] )
    {
        level.pre_nuked_exfil_stage = "confirmed";
        level.pre_nuked_exfil_movie_requests = 0;
        level.pre_nuked_exfil_warheads = 0;
        level thread play_pre_nuked_exfil_finale();

        // Keep native results independent of any camera, asset or playback error.
        deadline = gettime() + 18000;
        while ( !istrue( level.pre_nuked_exfil_finished ) && gettime() < deadline )
            waitframe();
        level notify( #"pre_nuked_finale_stop" );
        level thread clean_pre_nuked_exfil_finale();
        level thread record_pre_nuked_exfil_finale();
        waitframe();
    }
    else
        level thread record_pre_nuked_exfil_step( "stock_non_exfil_result" );

    previous_end = level.pre_nuked_previous_end;
    level.var_61515efa4249e355 = previous_end;
    if ( isdefined( previous_end ) )
        [[ previous_end ]]( winner, reason );
    else
        namespace_2c0a06b7d96890b6::function_69158b38d82c9d9f( winner, reason );
}

function record_pre_nuked_exfil_finale()
{
    nengine_store_set( "pre_nuked", "exfil_finale", level.pre_nuked_exfil_stage );
    nengine_store_set( "pre_nuked", "exfil_finale_movie_requests", level.pre_nuked_exfil_movie_requests );
    nengine_store_set( "pre_nuked", "exfil_finale_warheads", level.pre_nuked_exfil_warheads );
    nengine_store_set( "pre_nuked", "exfil_finale_rocket_trail", level.pre_nuked_exfil_trail ?? "not_started" );
    nengine_store_set( "pre_nuked", "exfil_finale_smoke_bursts", level.pre_nuked_smoke_bursts ?? 0 );
    nengine_store_set( "pre_nuked", "exfil_finale_rocket_motion", level.pre_nuked_exfil_motion ?? "not_started" );
    nengine_store_set( "pre_nuked", "exfil_finale_still_ack", getdvarint( @"pre_nuked_exfil_results_frame_ack", 0 ) );
    nengine_store_set( "pre_nuked", "exfil_finale_results_loop_ack", getdvarint( @"pre_nuked_exfil_results_loop_ack", 0 ) );
    nengine_store_set( "pre_nuked", "exfil_finale_results", istrue( level.pre_nuked_exfil_finished ) ? "stock" : "stock_timeout" );
    nengine_store_save( "pre_nuked", "exfil_finale" );
}

function play_pre_nuked_exfil_finale()
{
    level endon( #"pre_nuked_finale_stop", #"hash_8ae9b61daf6f8f94" );
    movie = "mp_nuke_multi_sequence";

    level.pre_nuked_exfil_viewers = level.players;
    foreach ( player in level.pre_nuked_exfil_viewers )
    {
        if ( isdefined( player ) )
            player thread preload_pre_nuked_exfil_movie( movie );
    }

    // Use a shared view over the intact street without moving the players.
    level thread stage_pre_nuked_warheads();
    wait 3.5;

    foreach ( player in level.pre_nuked_exfil_viewers )
    {
        if ( isdefined( player ) )
            player thread play_pre_nuked_exfil_movie( movie );
    }

    // Stock per-player movie playback sends a presentation request. The fixed
    // window also releases results for any client that cannot play the asset.
    wait 0.25;
    if ( level.pre_nuked_exfil_movie_requests > 0 )
    {
        setdvar( @"pre_nuked_exfil_results_frame", "prepare" );
        wait 11.82;
        // Arm the loop before stopping the movie and opening results.
        setdvar( @"pre_nuked_exfil_results_frame", "1" );
        setomnvar( "ui_nuke_end_milliseconds", 1 );
        wait 0.18;
    }
    else
        level.pre_nuked_exfil_stage = "movie_not_requested";
    level.pre_nuked_exfil_finished = true;
}

function stage_pre_nuked_warheads()
{
    level endon( #"pre_nuked_finale_stop", #"hash_8ae9b61daf6f8f94" );
    bundle = undefined;
    if ( isdefined( level.streakglobals ) && isdefined( level.streakglobals.streakbundles ) )
        bundle = level.streakglobals.streakbundles[ "nuke_multi" ] ?? level.streakglobals.streakbundles[ "nuke" ];
    if ( !isdefined( bundle ) )
    {
        asset = getxhashasset( "killstreak:killstreak_nuke_sat_wz" );
        if ( isdefined( asset ) )
            bundle = getscriptbundle( asset );
    }
    model = "veh_sat_mil_air_missile_mirv_warhead_rig";
    if ( isdefined( bundle ) && isdefined( bundle.var_2356c80b9bf9fc5c ) )
        model = bundle.var_2356c80b9bf9fc5c;

    camera_origin = ( 77200, -32680, 410 );
    camera = spawn( "script_model", camera_origin );
    // Without a camera the players keep their own view.
    if ( !isdefined( camera ) )
        return;
    level.pre_nuked_exfil_camera = camera;
    camera setmodel( "tag_origin" );
    camera.angles = vectortoangles( ( 78100, -30850, 480 ) - camera_origin );
    foreach ( player in level.pre_nuked_exfil_viewers )
    {
        if ( isdefined( player ) )
        {
            player cameralinkto( camera, "tag_origin", 1, 1 );
            player.pre_nuked_exfil_camera = true;
            level thread namespace_60b3bdcc70f79fc6::function_2d7d63e0a26cf67d( player, 0, 0.35 );
        }
    }

    // Keep the same bearing, but land farther into the desert beyond the pylon.
    level thread drop_pre_nuked_warhead( camera_origin, model, ( 80455, -29410, 3150 ), ( 80896, -26296, -130 ), 3.2 );
    wait 0.4;
}

function drop_pre_nuked_warhead( camera_origin, model, start, landing, duration )
{
    level endon( #"hash_8ae9b61daf6f8f94" );
    warhead = spawn( "script_model", start );
    if ( !isdefined( warhead ) )
        return;

    level.pre_nuked_exfil_motion = "spawned";
    warhead notsolid();
    // Retain a readable silhouette as the rocket recedes into the desert.
    warhead setscale( 4.5 );
    warhead setmodel( model );
    level.pre_nuked_exfil_warheads++;
    warhead.angles = vectortoangles( landing - start );

    accel = duration * 0.55;
    warhead moveto( landing, duration, accel, 0 );
    level.pre_nuked_exfil_motion = "move_requested";
    tail = vectornormalize( start - landing ) * 110;
    level thread move_pre_nuked_trail( camera_origin, start + tail, landing + tail, duration, accel );
    warhead thread leave_pre_nuked_smoke( camera_origin, tail, duration );
    wait duration;
    // Allow the final movement update to settle before measuring the endpoint.
    waitframe();
    if ( !isdefined( warhead ) )
    {
        level.pre_nuked_exfil_motion = "removed_early";
        return;
    }
    level.pre_nuked_exfil_motion = distance( warhead.origin, landing ) < 32 ? "arrived" : "short";
    warhead delete();
}

// A fixed camera lets us bring the FX closer along each sight line without
// moving the rocket. The flame emitter has a 600-unit draw limit.
function move_pre_nuked_trail( eye, start, landing, duration, accel )
{
    depth = 0.077;
    level.pre_nuked_exfil_trail = "creating_anchor";
    exhaust = spawn( "script_model", eye + ( start - eye ) * depth );
    if ( !isdefined( exhaust ) )
        return;

    exhaust setmodel( "tag_origin" );
    exhaust notsolid();
    exhaust.angles = vectortoangles( landing - start );
    exhaust moveto( eye + ( landing - eye ) * depth, duration, accel, 0 );
    exhaust thread attach_pre_nuked_flame();
    // Stop the flame just before impact.
    wait ( duration - 0.12 );
    if ( isdefined( exhaust ) )
        exhaust delete();
}

function attach_pre_nuked_flame()
{
    level.pre_nuked_exfil_trail = "loading_flame";
    flame = loadfxasset( "vfx_sat_gameplay_zm_weapons_fld_wf_wild_fire_ball_trail" );
    if ( !isdefined( flame ) )
    {
        level.pre_nuked_exfil_trail = "flame_unavailable";
        return;
    }
    // Give the client a snapshot containing the moving tag before binding FX.
    waitframe();
    level.pre_nuked_exfil_trail = "attaching_flame";
    playfxontag( flame, self, "tag_origin" );
    level.pre_nuked_exfil_trail = "flame_requested";
}

function leave_pre_nuked_smoke( eye, tail, duration )
{
    level.pre_nuked_smoke_bursts = 0;
    smoke = loadfxasset( "vfx_sat_ins_mtx_ar_eagle_milspace_thruster_01_smoke" );
    if ( !isdefined( smoke ) )
        return;

    // Leave short-lived puffs at actual points along the flight. Space them
    // by distance so the slow start never builds a stationary ball of smoke.
    last = self.origin;
    stop = gettime() + int( ( duration - 0.12 ) * 1000 );
    while ( gettime() < stop )
    {
        waitframe();
        pos = self.origin;
        if ( distance( pos, last ) < 58 )
            continue;
        last = pos;
        playfx( smoke, eye + ( pos + tail * 1.8 - eye ) * 0.068 );
        level.pre_nuked_smoke_bursts++;
    }
}

function preload_pre_nuked_exfil_movie( movie )
{
    self preloadcinematicforplayer( movie );
}

function play_pre_nuked_exfil_movie( movie )
{
    // Matches the engine's scripted per-player movie dispatch, including co-op clients.
    self playcinematicforplayer( movie, 1 );
    self.pre_nuked_exfil_movie_requested = true;
    level.pre_nuked_exfil_movie_requests++;
    level.pre_nuked_exfil_stage = "movie_requested";
}

function clean_pre_nuked_exfil_finale()
{
    foreach ( player in level.pre_nuked_exfil_viewers ?? [] )
    {
        if ( !isdefined( player ) )
            continue;
        if ( istrue( player.pre_nuked_exfil_movie_requested ) )
            player stopcinematicforplayer( 0, 1 );
        if ( istrue( player.pre_nuked_exfil_camera ) )
            player cameraunlink();
    }
    if ( isdefined( level.pre_nuked_exfil_camera ) )
        level.pre_nuked_exfil_camera delete();
}

function remove_round_mimics()
{
    level endon( #"game_ended" );

    // The round scheduler publishes its spawn lists after the launcher selects the map.
    for ( frame = 0; frame < 600; frame++ )
    {
        spawning = level.var_a009ab14ee0d3223;
        if ( isdefined( spawning.var_9ae086885e903c0c ) )
            break;
        waitframe();
    }
    if ( frame == 600 )
        return;

    // Check every category. The round config determines which pool owns each spawn list.
    removed = spawning.var_48700cdf9eaa7f9.size + spawning.var_8eb34c1c71c1333f.size + spawning.var_589c7ca7401c3f6b.size;
    spawning.var_48700cdf9eaa7f9 = filter_mimic_spawn_pool( spawning.var_48700cdf9eaa7f9, true );
    spawning.var_8eb34c1c71c1333f = filter_mimic_spawn_pool( spawning.var_8eb34c1c71c1333f, true );
    spawning.var_589c7ca7401c3f6b = filter_mimic_spawn_pool( spawning.var_589c7ca7401c3f6b, true );
    removed -= spawning.var_48700cdf9eaa7f9.size + spawning.var_8eb34c1c71c1333f.size + spawning.var_589c7ca7401c3f6b.size;

    // The scheduler also tracks guaranteed introductions by round number.
    first_spawns = [];
    foreach ( round, entry in spawning.var_9ae086885e903c0c )
    {
        if ( !is_round_mimic_list( entry.var_1024b930aa2cc8a2 ) )
            first_spawns[ round ] = entry;
    }
    spawning.var_9ae086885e903c0c = first_spawns;
    spawning.var_4fcb67d418d85735 = filter_mimic_spawn_pool( spawning.var_4fcb67d418d85735, false );

    if ( !removed )
    {
        lists = "";
        foreach ( entry in spawning.var_8e4eef575346a47d.var_f3d9d5522b89c6e2 )
            lists += ( entry.var_1024b930aa2cc8a2 ?? "<unnamed>" ) + " ";
        nengine_store_set( "pre_nuked", "round_spawn_lists", lists );
    }

    nengine_store_set( "pre_nuked", "mimic_spawn_lists_removed", removed );
    nengine_store_save( "pre_nuked", "runtime" );
}

function filter_mimic_spawn_pool( entries, update_index )
{
    kept = [];
    foreach ( entry in entries )
    {
        if ( is_round_mimic_list( entry.var_1024b930aa2cc8a2 ) )
            continue;
        if ( update_index )
            entry.var_8ad19e0baa8daade = kept.size;
        kept[ kept.size ] = entry;
    }
    return kept;
}

function is_round_mimic_list( name )
{
    return isdefined( name ) && ( name == "zm_sat_mantis_special_round_aispawnlist_mimic_emp" ||
        name == #"zm_sat_mantis_special_round_aispawnlist_mimic_emp" );
}

function suppress_mantis_announcer_dialogue()
{
    level endon( #"game_ended" );

    // These IDs are from the Mantis dialogue bundle 619fd6ef6ab84b19.
    // Music and enemy effects use separate sound events.
    announcer_events = [
        #"hash_5829e8903bcdae7a", #"hash_ec14f0d6fe0fb6a3",
        #"hash_24f5c697922acd72", #"hash_2178169451fb3a2a",
        #"hash_90e87ce4145b5ee3", #"hash_9ab977a28ab11c9b",
        #"hash_a2204a054fdf1ff0", #"hash_a2204d054fdf2509",
        #"hash_91ea5b2a5cfa956", #"hash_94617c3abb70226b", #"hash_94617d3abb70241e"
    ];
    early_round_conversations = [
        #"hash_630f87f25882aa9",
        #"hash_8686c59aa5a7d204", #"hash_8686c89aa5a7d71d",
        #"hash_8686c79aa5a7d56a", #"hash_8686c29aa5a7cceb",
        #"hash_71771a749b594023", #"hash_71771b749b5941d6",
        #"hash_71771c749b594389", #"hash_71771d749b59453c"
    ];

    // The stock system fills both registries after creating the manager.
    for ( frame = 0; frame < 180; frame++ )
    {
        dialogue = level.var_41044c6b0d0f963;
        if ( isdefined( dialogue.var_3f2bd2864b51ae47 ) && dialogue.var_3f2bd2864b51ae47.size &&
             isdefined( dialogue.var_c80f40c27cdfc9c2 ) && dialogue.var_c80f40c27cdfc9c2.size )
        {
            removed = 0;
            foreach ( id in announcer_events )
            {
                if ( isdefined( dialogue.var_3f2bd2864b51ae47[ id ] ) )
                {
                    dialogue.var_3f2bd2864b51ae47[ id ] = undefined;
                    removed++;
                }
            }
            foreach ( id in early_round_conversations )
            {
                if ( isdefined( dialogue.var_c80f40c27cdfc9c2[ id ] ) )
                {
                    dialogue.var_c80f40c27cdfc9c2[ id ] = undefined;
                    removed++;
                }
            }
            nengine_store_set( "pre_nuked", "announcer_dialogue_removed", removed );
            nengine_store_save( "pre_nuked", "runtime" );
            return;
        }
        waitframe();
    }
}

function setup_pre_nuked()
{
    begin_spawn_timing();
    level thread guard_host_opening();
    level thread prepare_opening_spawn();
    // These authored cinematic alignments are separate from the player slots.
    level thread prepare_cinematic_anchor( "tag_align_cinematic_bus", ( 55440, -31004, -124 ) );
    level thread prepare_cinematic_anchor( "tag_align_culdesac_cinematic", ( 55576, -31160, -112 ) );
    level thread prepare_initial_slots();
    level thread redirect_opening_trinity_slots();
    nengine_store_set( "pre_nuked", "version", "1.2" );
    nengine_store_set( "pre_nuked", "status", "waiting_for_spawn_markers" );
    nengine_store_save( "pre_nuked", "runtime" );
    // Survival adds the shipped "future" record to this dictionary during main().
    if ( !isdefined( level.var_3df01ce9403c6868 ) )
        level.var_3df01ce9403c6868 = spawnstruct();

    info = spawnstruct();
    info.poiname = "past";
    info.var_dd74fdd3de3644d3 = "pre_nuked_opening"; // Initial spawn group
    info.var_2de8c99103d83ad0 = "pre_nuked_opening"; // Respawn group
    info.var_326c1d770b75aa66 = "pre_nuked_box";
    // The quest assigns the native PaP marker only after the machine lands.
    info.var_8eea21bd6e32ebf9 = "pre_nuked_rampage";

    power = spawnstruct();
    power.var_1395ff2ff4783844 = "power_on";
    info.var_756e8dcc2cfa67b4 = [ power ];

    zones = [ "zone_culdesac_1", "zone_culdesac_2", "zone_culdesac_3", "zone_culdesac_4",
              "zone_house1_downstairs", "zone_house1_upstairs", "zone_house1_garage",
              "zone_house2_downstairs", "zone_house2_upstairs", "zone_house2_garage",
              "zone_backyard1_a", "zone_backyard1_b", "zone_backyard2_a", "zone_backyard2_b",
              "zone_bus_top", "zone_truck", "zone_truck_top", "zone_deck1", "zone_deck2",
              "zone_street_1", "zone_street_2", "zone_street_3", "zone_street_4",
              "zone_street_5", "zone_street_6", "zone_street_7" ];
    info.var_ddac443620d59614 = []; // Enabled zombie zones
    info.var_54f08a00e162bbf8 = []; // Disabled zombie zones
    foreach ( i, name in zones )
    {
        past = spawnstruct();
        past.var_a7f03c100acaf3ac = name + "_p";
        info.var_ddac443620d59614[ i ] = past;
        future = spawnstruct();
        future.var_a7f03c100acaf3ac = name + "_f";
        info.var_54f08a00e162bbf8[ i ] = future;
    }

    level.var_3df01ce9403c6868.var_8017a55ec0f64d22[ "past" ] = info;
    level callback::add( #"player_spawned", &on_player_spawn );
    level thread prepare_markers();
}

function begin_spawn_timing()
{
    // A native fast-start mode uses this short first-spawn readiness window.
    level.var_a4cfd83be97ed632 = 0.1;
    nengine_store_set( "pre_nuked", "native_intro_delay", getdvar( @"hash_c98adec3e0248fc9", "unavailable" ) );
    nengine_store_set( "pre_nuked", "native_handoff_after_spawn_ms", -1 );
    nengine_store_set( "pre_nuked", "first_movement_after_spawn_ms", -1 );
    level.pre_nuked_spawn_started_ms = gettime();
    level.pre_nuked_spawn_trace = "" + randomint( 1000000000 );
    setdvar( @"pre_nuked_spawn_trace", level.pre_nuked_spawn_trace + ":waiting" );
}

function record_first_spawn_timing()
{
    elapsed = gettime() - level.pre_nuked_spawn_started_ms;
    setdvar( @"pre_nuked_spawn_trace", level.pre_nuked_spawn_trace + ":" + elapsed );
    nengine_store_set( "pre_nuked", "first_spawn_after_setup_ms", elapsed );
    self thread record_opening_handoff();
}

function record_opening_handoff( prefix = "" )
{
    self endon( #"disconnect" );
    self endon( #"death" );
    level endon( #"game_ended" );
    started = gettime();
    anchor = self.origin;
    initial_angles = self getplayerangles();
    saw_turn = false;
    saw_use = false;
    nengine_store_set( "pre_nuked", prefix + "first_turn_after_spawn_ms", -1 );
    nengine_store_set( "pre_nuked", prefix + "first_use_after_spawn_ms", -1 );
    native_handoff = false;
    moved = false;
    opening_mode = isdefined( level.pre_nuked_opening_mode );
    release_checked = !opening_mode;
    handoff_release_checked = !opening_mode;
    nengine_store_set( "pre_nuked", prefix + "opening_controls_release_ms", -1 );
    nengine_store_set( "pre_nuked", prefix + "opening_controls_check", "waiting" );

    while ( gettime() - started < 20000 && ( !native_handoff || !moved || !handoff_release_checked ) )
    {
        if ( !saw_use && self usebuttonpressed() )
        {
            saw_use = true;
            nengine_store_set( "pre_nuked", prefix + "first_use_after_spawn_ms", gettime() - started );
            nengine_store_save( "pre_nuked", "runtime" );
        }
        if ( !saw_turn )
        {
            angles = self getplayerangles();
            if ( abs( angles[ 0 ] - initial_angles[ 0 ] ) > 5 || abs( angles[ 1 ] - initial_angles[ 1 ] ) > 5 )
            {
                saw_turn = true;
                nengine_store_set( "pre_nuked", prefix + "first_turn_after_spawn_ms", gettime() - started );
                nengine_store_save( "pre_nuked", "runtime" );
            }
        }
        if ( !native_handoff && namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "zm_fade_from_black_start" ) )
        {
            native_handoff = true;
            nengine_store_set( "pre_nuked", prefix + "native_handoff_after_spawn_ms", gettime() - started );
            nengine_store_save( "pre_nuked", "runtime" );
        }

        if ( !moved && isalive( self ) )
        {
            delta_x = self.origin[ 0 ] - anchor[ 0 ];
            delta_y = self.origin[ 1 ] - anchor[ 1 ];
            distance_sq = delta_x * delta_x + delta_y * delta_y;
            // Discard spawn corrections and floor settling.
            if ( distance_sq > 256 * 256 )
                anchor = self.origin;
            else if ( distance_sq >= 16 * 16 )
            {
                moved = true;
                nengine_store_set( "pre_nuked", prefix + "first_movement_after_spawn_ms", gettime() - started );
                nengine_store_save( "pre_nuked", "runtime" );
            }
        }

        // The engine can move a stationary player during the opening cinematic.
        // Release controls at the fallback time and when the native opening hands off.
        fallback_due = !release_checked && gettime() - started >= 5000;
        handoff_due = !handoff_release_checked && native_handoff;
        if ( ( fallback_due || handoff_due ) && isalive( self ) && in_past( self.origin ) )
        {
            self freezecontrols( false );
            release_checked = true;
            reason = "released_at_fallback";
            if ( handoff_due )
            {
                handoff_release_checked = true;
                reason = "released_at_handoff";
            }
            nengine_store_set( "pre_nuked", prefix + "opening_controls_release_ms", gettime() - started );
            nengine_store_set( "pre_nuked", prefix + "opening_controls_check", reason );
            nengine_store_save( "pre_nuked", "runtime" );
        }
        wait 0.05;
    }
}

// Begin at POI selection so bots connecting later cannot skip the host check.
function guard_host_opening()
{
    level endon( #"game_ended" );
    after_spawn = 0;
    recorded = 0;
    for ( frame = 0; frame < 1800; frame++ )
    {
        if ( isdefined( level.players ) )
        {
            foreach ( player in level.players )
            {
                if ( !isdefined( player ) || player getentitynumber() != 0 || !isdefined( player.origin ) )
                    continue;
                pos = player.origin;
                if ( !recorded )
                {
                    recorded = 1;
                    nengine_store_set( "pre_nuked", "host_first_observed_origin", pos );
                }
                if ( pos[ 0 ] > 51000 && pos[ 0 ] < 59000 && pos[ 1 ] > -35000 && pos[ 1 ] < -28000 )
                {
                    nengine_store_set( "pre_nuked", "host_ruined_opening_origin", pos );
                    player setorigin( ( 78006, -31319, -132 ) );
                    nengine_store_set( "pre_nuked", "host_opening_origin", player.origin );
                    nengine_store_save( "pre_nuked", "runtime" );
                    return;
                }
            }
        }
        if ( isdefined( level.pre_nuked_host_spawned ) )
        {
            after_spawn++;
            if ( after_spawn > 120 )
                return;
        }
        waitframe();
    }
}

function on_player_spawn()
{
    self thread use_past_music_context();
    if ( !isdefined( level.pre_nuked_first_spawn ) )
    {
        record_first_spawn_timing();
        level.pre_nuked_first_spawn = self.origin;
        level.pre_nuked_transfers = 0;
        level thread record_round_startup();
        level thread watch_enemy_timeline();
        nengine_store_set( "pre_nuked", "first_spawn_callback_origin", self.origin );
        nengine_store_save( "pre_nuked", "runtime" );
    }
    if ( self getentitynumber() == 0 )
        level.pre_nuked_host_spawned = 1;
    self thread record_spawn();
}

function use_past_music_context()
{
    self endon( #"disconnect" );
    level endon( #"game_ended" );
    // A normal timeline shift switches the round-music lookup to this context.
    // Pre-Nuked starts at the destination and skips the shift callback.
    waitframe();
    self namespace_c2d5a0c24b02142c::function_386364349468bbb3( #"hash_be486e4583aee70d" ); // zm_sat_mantis_past
    if ( !isdefined( level.pre_nuked_music_context ) )
    {
        level.pre_nuked_music_context = "past";
        nengine_store_set( "pre_nuked", "music_context", level.pre_nuked_music_context );
        nengine_store_save( "pre_nuked", "runtime" );
    }
}

// Capture the native state even if round one never sends a start event.
function record_round_startup()
{
    level endon( #"game_ended" );
    wait 2;
    sample_round( 2 );
    wait 8;
    sample_round( 10 );
    wait 20;
    sample_round( 30 );
}

function sample_round( seconds )
{
    if ( isdefined( level.players[ 0 ].origin ) )
        nengine_store_set( "pre_nuked", "player_origin_at_" + seconds, level.players[ 0 ].origin );
    round = -1;
    if ( isdefined( level.var_6781718da4f78d1c.roundnumber ) )
        round = level.var_6781718da4f78d1c.roundnumber;
    else if ( isdefined( level.round_number ) )
        round = level.round_number;
    nengine_store_set( "pre_nuked", "native_round_at_" + seconds, round );
    nengine_store_set( "pre_nuked", "native_poi", level.poiname ?? "missing" );
    nengine_store_set( "pre_nuked", "survival_setup_poi", level.var_3df01ce9403c6868.var_e4e84f6eeb50ec46 ?? "missing" );
    enemies = round_enemies();
    count = -1;
    if ( isdefined( enemies ) )
    {
        count = enemies.size;
        foreach ( enemy in enemies )
        {
            if ( !isdefined( enemy.origin ) )
                continue;
            nengine_store_set( "pre_nuked", "enemy_origin_at_" + seconds, enemy.origin );
            break;
        }
    }
    nengine_store_set( "pre_nuked", "round_enemies_at_" + seconds, count );
    nengine_store_set( "pre_nuked", "seconds_after_first_spawn", seconds );
    nengine_store_set( "pre_nuked", "enemies_transferred", level.pre_nuked_transfers );
    nengine_store_save( "pre_nuked", "runtime" );
}

function round_enemies()
{
    if ( isdefined( level.var_9e5c1a9e0a29d3ce[ #"zombie" ][ #"get_round_enemies" ] ) )
        return level namespace_60b3bdcc70f79fc6::function_81557bcd4ddf6a05( #"zombie", #"get_round_enemies" );
    return undefined;
}

function watch_enemy_timeline()
{
    level endon( #"game_ended" );
    // Plain outdoor zombie_base entries in the four past cul-de-sac zones.
    level.pre_nuked_entries = [ ( 78400, -30074.5, -126.22 ), ( 79360.9, -30992.2, -128.778 ),
        ( 78162.4, -31745.4, -125.069 ), ( 77494, -31157.7, -124.752 ) ];
    while ( true )
    {
        wait 2;
        if ( isdefined( level.pre_nuked_standard ) || level.poiname == "past" )
            recover_future_enemies();
    }
}

function recover_future_enemies()
{
    enemies = round_enemies();
    if ( !isdefined( enemies ) )
        return;
    previous_transfers = level.pre_nuked_transfers;
    foreach ( enemy in enemies )
    {
        if ( !isdefined( enemy.origin ) || !isalive( enemy ) )
            continue;
        pos = enemy.origin;
        // Only the ruined neighborhood's ground-level combat area.
        if ( pos[ 0 ] < 52500 || pos[ 0 ] > 58000 || pos[ 1 ] < -34000 || pos[ 1 ] > -28800 ||
             pos[ 2 ] < -300 || pos[ 2 ] > 400 )
            continue;
        entry = level.pre_nuked_entries[ level.pre_nuked_transfers % 4 ];
        enemy dontinterpolate();
        enemy setorigin( entry );
        level.pre_nuked_transfers++;
        nengine_store_set( "pre_nuked", "last_transfer_from", pos );
        nengine_store_set( "pre_nuked", "last_transfer_to", entry );
    }
    if ( level.pre_nuked_transfers != previous_transfers )
    {
        nengine_store_set( "pre_nuked", "enemies_transferred", level.pre_nuked_transfers );
        nengine_store_save( "pre_nuked", "runtime" );
    }
}

function record_spawn()
{
    self endon( #"disconnect" );
    self endon( #"death" );
    wait 2;
    nengine_store_set( "pre_nuked", "player_spawn_origin", self.origin );
    nengine_store_save( "pre_nuked", "runtime" );
}

function prepare_markers()
{
    level endon( #"game_ended" );
    // Map entity 339 links these four player positions in zone_culdesac_2_p.
    spawn_target = "pf6774f3baf6092bcb_auto11632339141208079783";
    for ( frame = 0; frame < 1200; frame++ )
    {
        points = namespace_60b3bdcc70f79fc6::function_4129ebc30c6186ec( spawn_target, "targetname" );
        if ( points.size >= 4 )
            break;
        waitframe();
    }
    if ( points.size < 4 )
    {
        nengine_store_set( "pre_nuked", "status", "missing_culdesac_spawn_group" );
        nengine_store_save( "pre_nuked", "runtime" );
        return;
    }

    opening = [];
    for ( slot = 0; slot < 4; slot++ )
    {
        point = structcopy( points[ slot ] );
        point.targetname = "pre_nuked_opening_slots";
        point.origin = bus_lane_spawn( slot );
        point.angles = ( 0, 60, 0 );
        opening[ slot ] = point;
    }
    start = spawnstruct();
    start.targetname = "pre_nuked_opening";
    start.target = "pre_nuked_opening_slots";
    level.var_7619345e0810ba9b[ "targetname" ][ start.target ] = opening;
    level.var_7619345e0810ba9b[ "targetname" ][ start.targetname ] = [ start ];

    level thread redirect_stock_opening();

    boxes = namespace_60b3bdcc70f79fc6::function_4129ebc30c6186ec( "zm_sat_mantis_magicbox_instance", "target" );
    past_boxes = [];
    foreach ( box in boxes )
    {
        if ( !isdefined( box.origin ) || box.origin[ 0 ] < 75000 )
            continue;
        box.script_noteworthy = "pre_nuked_box";
        past_boxes[ past_boxes.size ] = box;
    }
    // Survival can instantiate only its tagged future markers. Reuse those
    // structs at authored past positions when the past set is absent.
    if ( past_boxes.size == 0 )
    {
        stock = namespace_60b3bdcc70f79fc6::function_4129ebc30c6186ec( "survival_future_magicbox", "script_noteworthy" );
        locations = [ ( 77861.2, -31148.4, -119 ), ( 77128.8, -30043.2, -111.282 ), ( 79803.4, -31869.9, -112.597 ) ];
        yaws = [ 59.6494, -63.422, 61.9072 ];
        foreach ( box in stock )
        {
            i = past_boxes.size;
            if ( i == locations.size )
                break;
            box.origin = locations[ i ];
            box.angles = ( 0, yaws[ i ], 0 );
            box.script_noteworthy = "pre_nuked_box";
            past_boxes[ i ] = box;
        }
    }
    level.var_7619345e0810ba9b[ "script_noteworthy" ][ "pre_nuked_box" ] = past_boxes;

    // Groups 5 through 10 and their linked perk-machine models are in the past.
    perks = [];
    for ( i = 5; i <= 10; i++ )
    {
        group = namespace_60b3bdcc70f79fc6::function_6141deaf935abd8f( "perk_machine_random_instance_" + i, "targetname" );
        if ( !isdefined( group ) )
            continue;
        group.script_noteworthy = "variant_survival_past";
        perks[ perks.size ] = group;
    }
    level.var_7619345e0810ba9b[ "script_noteworthy" ][ "variant_survival_past" ] = perks;

    // The authored timeline anchors (entities 508 and 985) differ by 22528 on X.
    // Use that translation for services which ship only in the future.
    offset = ( 22528, 0, 0 );
    rampage = namespace_60b3bdcc70f79fc6::function_6141deaf935abd8f( "round_accelerant", "targetname" );
    if ( isdefined( rampage ) )
        register_service( rampage, "pre_nuked_rampage", offset );

    machines = namespace_60b3bdcc70f79fc6::function_4129ebc30c6186ec( "zm_sat_mantis_pap_instance", "target" );
    foreach ( machine in machines )
    {
        if ( machine.var_3cbf6c5143aaacef == "pap_spawn" || machine.model == "sat_zm_pap_clean_fxanim" )
        {
            register_service( machine, "pre_nuked_pap", offset );
            level thread past_pap_quest( machine.origin + offset, machine.angles, offset );
            break;
        }
    }
    nengine_store_set( "pre_nuked", "status", "markers_registered" );
    nengine_store_set( "pre_nuked", "spawn_points", points.size );
    nengine_store_set( "pre_nuked", "box_locations", past_boxes.size );
    nengine_store_set( "pre_nuked", "perk_groups", perks.size );
    nengine_store_save( "pre_nuked", "runtime" );
}

// Survival stages its first player at the map's intermission entity before
// applying the POI position. Move the map starts while the level is loading.
// Squad staging can consult the stock record before the past POI takes over.
function redirect_stock_opening()
{
    level endon( #"game_ended" );
    for ( frame = 0; frame < 1200; frame++ )
    {
        record = level.var_3df01ce9403c6868.var_8017a55ec0f64d22[ "future" ];
        if ( isdefined( record ) && isdefined( record.var_dd74fdd3de3644d3 ) )
        {
            group = namespace_60b3bdcc70f79fc6::function_6141deaf935abd8f( record.var_dd74fdd3de3644d3, "targetname" );
            if ( isdefined( group ) && isdefined( group.target ) )
            {
                points = namespace_60b3bdcc70f79fc6::function_4129ebc30c6186ec( group.target, "targetname" );
                foreach ( i, point in points )
                {
                    point.origin = bus_lane_spawn( i % 4 );
                    point.angles = ( 0, 60, 0 );
                }
                nengine_store_set( "pre_nuked", "stock_opening_points_redirected", points.size );
            }
            record.var_dd74fdd3de3644d3 = "pre_nuked_opening";
            return;
        }
        waitframe();
    }
}

function prepare_opening_spawn()
{
    level endon( #"game_ended" );
    // Start probing as soon as the past Survival selection is confirmed.
    // Some builds expose only one of these two staging entities.
    for ( frame = 0; frame < 1200; frame++ )
    {
        if ( !isdefined( level.pre_nuked_camera_ready ) || !level.pre_nuked_camera_ready )
            level.pre_nuked_camera_ready = move_opening_entities( "mp_global_intermission", "intermission_markers_moved" );
        if ( !isdefined( level.pre_nuked_start_ready ) || !level.pre_nuked_start_ready )
            level.pre_nuked_start_ready = move_opening_entities( "info_player_start", "player_start_markers_moved" );
        if ( level.pre_nuked_camera_ready && level.pre_nuked_start_ready )
            return;
        waitframe();
    }
}

function move_opening_entities( classname, key )
{
    markers = getentarray( classname, "classname" );
    if ( !markers.size )
        return 0;
    foreach ( marker in markers )
    {
        marker.origin = bus_lane_spawn( 0 );
        marker.angles = ( 0, 60, 0 );
    }
    nengine_store_set( "pre_nuked", key, markers.size );
    nengine_store_save( "pre_nuked", "runtime" );
    return markers.size;
}

function prepare_cinematic_anchor( name, stock_origin )
{
    level endon( #"game_ended" );
    for ( frame = 0; frame < 1200; frame++ )
    {
        marker = namespace_60b3bdcc70f79fc6::function_6141deaf935abd8f( name, "targetname" );
        if ( isdefined( marker ) )
        {
            if ( distancesquared( marker.origin, stock_origin ) < 1 )
                marker.origin = stock_origin + ( 22528, 0, 0 );
            nengine_store_set( "pre_nuked", name, marker.origin );
            nengine_store_save( "pre_nuked", "runtime" );
            return;
        }
        waitframe();
    }
}

// The school bus and semi share a 60-degree longitudinal axis. Approach
// their gap from the southwest so the bus is on the player's left.
function bus_lane_spawn( slot )
{
    positions = [ ( 77974, -31375, -128 ), ( 78015, -31399, -128 ),
                  ( 77950, -31417, -128 ), ( 77991, -31441, -128 ) ];
    return positions[ slot ];
}

// This zone_street_3_p group contains the observed second landing.
function redirect_opening_trinity_slots()
{
    level endon( #"game_ended" );
    for ( frame = 0; frame < 1200; frame++ )
    {
        markers = namespace_60b3bdcc70f79fc6::function_4129ebc30c6186ec( "pf6774f3baf6092bcb_auto14285815886205854754", "targetname" );
        if ( markers.size == 4 )
        {
            foreach ( marker in markers )
            {
                // Assign by authored Y, independent of the runtime array order.
                slot = 0;
                if ( marker.origin[ 1 ] > -31670 )
                    slot = 1;
                if ( marker.origin[ 1 ] > -31620 )
                    slot = 2;
                if ( marker.origin[ 1 ] > -31565 )
                    slot = 3;
                marker thread temporarily_use_opening_slot( slot );
            }
            nengine_store_set( "pre_nuked", "trinity_opening_slots", markers.size );
            nengine_store_save( "pre_nuked", "runtime" );
            return;
        }
        waitframe();
    }
}

function temporarily_use_opening_slot( slot )
{
    level endon( #"game_ended" );
    self.pre_nuked_original_origin = self.origin;
    self.pre_nuked_original_angles = self.angles;
    self.origin = bus_lane_spawn( slot );
    self.angles = ( 0, 60, 0 );
    while ( !isdefined( level.pre_nuked_first_spawn ) )
        waitframe();
    wait 30;
    self.origin = self.pre_nuked_original_origin;
    self.angles = self.pre_nuked_original_angles;
}

function prepare_initial_slots()
{
    level endon( #"game_ended" );
    for ( frame = 0; frame < 1200; frame++ )
    {
        initial = namespace_60b3bdcc70f79fc6::function_4129ebc30c6186ec( "initial_spawn_points", "targetname" );
        if ( initial.size == 4 )
        {
            // The native fallback can run before the POI spawn group exists.
            // Assign the same numbered positions used by Survival.
            moved = 0;
            foreach ( i, marker in initial )
            {
                slot = marker.var_5479a569b6dacec7;
                if ( !isdefined( slot ) || int( slot ) < 0 || int( slot ) >= 4 )
                    slot = i;
                marker.origin = bus_lane_spawn( int( slot ) );
                moved++;
                marker.angles = ( 0, 60, 0 );
            }
            nengine_store_set( "pre_nuked", "initial_spawn_slots_moved", moved );
            nengine_store_save( "pre_nuked", "runtime" );
            return;
        }
        waitframe();
    }
}

function register_service( source, name, offset )
{
    marker = structcopy( source );
    marker.targetname = name;
    marker.origin = source.origin + offset;
    marker.target = undefined;
    marker.a = undefined;
    marker.var_dc6c7b2795de1a08 = undefined;
    marker.var_370acb837a3a86c3 = undefined;
    level.var_7619345e0810ba9b[ "targetname" ][ name ] = [ marker ];
    nengine_store_set( "pre_nuked", name, marker.origin );
}

function pap_stage( stage )
{
    nengine_store_set( "pre_nuked", "pap_quest_stage", stage );
    nengine_store_save( "pre_nuked", "runtime" );
}

function wait_for_key_use( origin )
{
    while ( true )
    {
        foreach ( player in level.players )
        {
            if ( isalive( player ) && distancesquared( player.origin, origin ) <= 10000 && player usebuttonpressed() )
                return;
        }
        wait 0.05;
    }
}

function past_pap_quest( landing, angles, offset )
{
    level endon( #"game_ended" );
    // The truck and its spare key belong to the intact neighborhood.
    truck = getent( "pap_quest_step_2_spawn_node_truck_past", "script_noteworthy" );
    if ( !isdefined( truck ) )
    {
        truck = spawn( "script_model", ( 77495, -31567, -128 ) );
        if ( !isdefined( truck ) )
        {
            pap_stage( "truck_missing" );
            return;
        }
        truck setmodel( "veh_sat_zm_truck_mil_us_truck_large_fxanim" );
        truck.angles = ( 2.88, -49.456, 0 );
    }
    truck show();
    cab = ( 77579, -31590, -58 );

    if ( isdefined( level.pre_nuked_standard ) )
    {
        // 0.3.3: with the match in the intact timeline the stock storm step
        // and Pack-a-Punch landing run there by themselves (0.3.2 added a
        // second storm and a second machine), so this script stops here.
        if ( standard_keys_and_truck( truck ) )
            pap_stage( "stock_storm" );
        return;
    }
    else
        survival_keys_and_truck( truck, cab );

    knots = namespace_60b3bdcc70f79fc6::function_4129ebc30c6186ec( "zm_sat_mantis_papq_storm_knot", "targetname" );
    if ( knots.size != 4 )
    {
        pap_stage( "missing_storm_knots" );
        return;
    }
    suspended = spawn( "script_model", ( 53696.1, -33060.3, 300 ) + offset );
    if ( isdefined( suspended ) )
    {
        suspended setmodel( "sat_zm_pap_clean_fxanim" );
        suspended.angles = angles;
        suspended notsolid();
    }
    level.pre_nuked_knots = knots.size;
    namespace_6434f4d7be44b03d::function_2b996342b152b257( &pap_knot_damage );
    foreach ( knot in knots )
        level thread shoot_pap_knot( knot.origin + offset );
    pap_stage( "shoot_knots" );
    while ( level.pre_nuked_knots > 0 )
        waitframe();
    if ( isdefined( suspended ) )
        suspended function_76f2d24725300b2a( landing, 1.5 );
    wait 1.5;
    if ( isdefined( suspended ) )
        suspended delete();
    if ( isdefined( level.pre_nuked_standard ) )
    {
        // What Survival's landing call does with its POI record: the marker
        // joins the machine list through the shared Pack-a-Punch setup.
        pap = namespace_60b3bdcc70f79fc6::function_6141deaf935abd8f( "pre_nuked_pap", "targetname" );
        if ( !isdefined( pap ) )
        {
            pap_stage( "standard_pap_marker_missing" );
            return;
        }
        pap thread namespace_167cc53cd3a6c3cc::init_pap_machine();
    }
    else
    {
        level.var_3df01ce9403c6868.var_8017a55ec0f64d22[ "past" ].var_db4885da79b211a8 = "pre_nuked_pap";
        namespace_5a5804f117f6c87b::function_5a62bcbbab318ca4();
    }
    pap_stage( "landed" );
}

function shoot_pap_knot( origin )
{
    level endon( #"game_ended" );
    // Stock storm-knot entity, part, and active visual state from the map script.
    knot = namespace_60b3bdcc70f79fc6::function_6eda3c3ebfd99e03( "sat_zm_mantis_papq_knot", origin, ( 0, 45, 0 ) );
    knot function_7555d0f6ef1562a9( "body", "locked" );
    knot.pre_nuked_knot = 1;
    knot setcandamage( 1 );
    knot thread forward_knot_hit();
    knot waittill( #"pre_nuked_knot_hit" );
    // Knots are scriptables: freed as the stock storm frees its own (0.3.2 left them in the sky).
    knot freescriptable();
    level.pre_nuked_knots--;
    nengine_store_set( "pre_nuked", "pap_knots_remaining", level.pre_nuked_knots );
}

// Scriptable damage is also dispatched through this map-wide callback.
function pap_knot_damage( inflictor, attacker, instance, amount )
{
    if ( isdefined( instance ) && isdefined( instance.pre_nuked_knot ) &&
         isdefined( attacker ) && isplayer( attacker ) && amount > 0 )
        instance notify( #"pre_nuked_knot_hit", amount, attacker );
}

function forward_knot_hit()
{
    self endon( #"pre_nuked_knot_hit" );
    while ( true )
    {
        self waittill( #"damage", amount, attacker );
        if ( isdefined( attacker ) && isplayer( attacker ) && amount > 0 )
            self notify( #"pre_nuked_knot_hit", amount, attacker );
    }
}

function register_spare_pickup()
{
    if ( isdefined( level.pre_nuked_keys_collected ) )
        namespace_74b2d1dbce2fe39a::function_b57dfe9625966b0b( #"hash_865fc72d18f751e0", 0, #"hash_930ea5d07f2e64b", 1, 1, self );
    self callback::add( "quest_item_used", &spare_picked_up );
}

function spare_picked_up( pickup )
{
    if ( isdefined( level.pre_nuked_keys_collected ) || !isdefined( level.pre_nuked_spare_key ) ||
         pickup.var_6434f4d7be44b03d != level.pre_nuked_spare_key )
        return;
    level.pre_nuked_keys_collected = 1;
    keys_note( "collected_by", "native" );
    spare_feedback( pickup.var_5b53f19c893758d7 );
}

// Stock pickup sound, squad HUD update and collector voice line.
function spare_feedback( collector )
{
    foreach ( player in level.players )
    {
        player function_a4c8b0f6cf33e203( "evt_quest_pap_turck_key_pickup", player );
        namespace_74b2d1dbce2fe39a::function_55fa563df88a2834( #"hash_865fc72d18f751e0", #"hash_930ea5d07f2e64b", 1, player );
    }
    while ( namespace_234d465c333e27bc::function_364375dbc0613c64() )
        wait 1;
    if ( isdefined( collector ) )
        collector thread namespace_c0b4f2882c9d100f::function_8c1a12974bd11f01( #"hash_5db21f5065eba2db", #"hash_5212ed7ec42f115a" );
}

function keys_note( name, value )
{
    nengine_store_set( "pre_nuked_keys", name, value );
    nengine_store_save( "pre_nuked_keys", "keys" );
}

function try_spare( item, source )
{
    level thread spawn_native_spare( item, source );
    tries = 0;
    while ( tries < 20 && !isdefined( level.pre_nuked_spare_key ) )
    {
        tries++;
        wait 0.1;
    }
    keys_note( source, isdefined( level.pre_nuked_spare_key ) ? 1 : 0 );
}

function spawn_native_spare( item, source )
{
    spare = namespace_74b2d1dbce2fe39a::function_ad467a9e3a104c8e( level.pre_nuked_spare_spot, ( 3, -23, -84 ), item );
    // Missing from the log when the helper hit a script error.
    keys_note( source + "_returned", isdefined( spare ) ? 1 : 0 );
    if ( !isdefined( spare ) || isdefined( level.pre_nuked_spare_key ) )
        return;
    level.pre_nuked_spare_key = spare;
    keys_note( "source", source );
    if ( isdefined( spare.var_78ed774afe1cc998 ) )
        keys_note( "spare_origin", spare.var_78ed774afe1cc998 );
}

// Survival may not load the stock loot item. Place the stock key model with a Use pickup.
function fallback_spare()
{
    spot = level.pre_nuked_spare_spot;
    keys_note( "source", "fallback_model" );
    keys_note( "fallback_spot_defined", isdefined( spot ) ? 1 : 0 );
    prop = spawn( "script_model", spot );
    keys_note( "fallback_spawned", isdefined( prop ) ? 1 : 0 );
    // Without the model the spot still works, and its marker shows where it is.
    if ( isdefined( prop ) )
    {
        prop.angles = ( 3, -23, -84 );
        prop setmodel( %"sat_zm_quest_mantis_papq_truck_keys" );
        prop notsolid();
        keys_note( "fallback_origin", prop.origin );
    }
    collector = undefined;
    while ( !isdefined( collector ) && !isdefined( level.pre_nuked_keys_collected ) )
    {
        foreach ( player in level.players )
        {
            if ( isalive( player ) && distancesquared( player.origin, spot ) <= 10000 && player usebuttonpressed() )
                collector = player;
        }
        wait 0.05;
    }
    if ( isdefined( prop ) )
        prop delete();
    if ( isdefined( level.pre_nuked_keys_collected ) )
        return;
    level.pre_nuked_keys_collected = 1;
    keys_note( "collected_by", "fallback" );
    spare_feedback( collector );
}

// Stock quest objective marker over the keys.
function mark_spare()
{
    if ( level namespace_d5969231c92a9d8d::function_80daf2f20b4e6e6d() )
    {
        keys_note( "objective", 0 );
        return;
    }
    icons = spawnstruct();
    icons.var_4edec2d02aeec1 = #"hash_a580f6b981b231ff";
    icons.var_4f2935bd196ff386 = #"hash_f71e6b42189a1a3c";
    style = spawnstruct();
    style.var_b8acd07eb7e38c4e = icons;
    style.var_7be076c9078045aa = #"hash_5db21f5065eba2db";
    namespace_a7211835085600d5::function_a68f63eef3fbdba7( #"hash_69a26aa656916aca", level.pre_nuked_spare_spot + ( 0, 20, 50 ), "papq_truck_keys", undefined, 1, style );
    keys_note( "objective", 1 );
}

function clear_spare_mark()
{
    namespace_a7211835085600d5::function_db4d51a2aeb2492a( #"hash_69a26aa656916aca" );
}

// ---- Standard round-based start (0.3.0) ----

// The native intel catalogue skips a collectible when this filter returns true.
function exclude_intel_collectible( collectible )
{
    if ( !isdefined( level.pre_nuked_intel_filtered ) )
    {
        level.pre_nuked_intel_filtered = 1;
        nengine_store_set( "pre_nuked", "intel_filter", "used" );
        nengine_store_save( "pre_nuked", "runtime" );
    }
    return true;
}

function setup_standard( mode )
{
    level.pre_nuked_opening_mode = mode;
    begin_spawn_timing();
    level thread watch_first_checkpoint();
    nengine_store_set( "pre_nuked", "intel_filter", "registered" );
    namespace_60b3bdcc70f79fc6::function_de57f49b8df192cc( #"hash_faeaf28f43731257", #"hash_f21e61b24dd07f00", &exclude_intel_collectible );
    level.pre_nuked_standard = 1;
    nengine_store_set( "pre_nuked", "enable_mantis_sq", getdvar( @"hash_bb9c6e9d56b8b577", "unknown" ) );
    nengine_store_set( "pre_nuked", "enable_mantis_mq", getdvar( @"hash_bb70729d568857dd", "unknown" ) );
    level.pre_nuked_transfers = 0;
    nengine_store_set( "pre_nuked", "version", "1.2" );
    nengine_store_set( "pre_nuked", "mode", mode );
    nengine_store_set( "pre_nuked", "status", mode + "_selected" );
    nengine_store_set( "pre_nuked", "past_zones_enabled", -1 );
    nengine_store_set( "pre_nuked", "players_moved", 0 );
    nengine_store_set( "pre_nuked", "returned_from_ruins", 0 );
    nengine_store_save( "pre_nuked", "runtime" );
    level.pre_nuked_moved = 0;
    level.pre_nuked_returned = 0;
    // 0.3.2: the pre-port spawn points (Solo and Squad) are used again, and
    // the map's timeline system is set to the intact timeline, so its own
    // spawn check keeps players there. The cinematic anchors stay untouched.
    level thread prepare_opening_spawn();
    level thread prepare_initial_slots();
    level thread redirect_opening_trinity_slots();
    level thread lock_past_timeline();
    level thread enable_past_zones();
    level thread record_storm_cleanup();
    level thread standard_pap_quest();
    level thread standard_box_sites();
    if ( mode != "standard" )
        level thread restrict_mr_peeks_locations();
    level thread unlock_blundergat_box();
    level thread place_standard_wunderfizz();
    level thread standard_rampage();
    level thread watch_enemy_timeline();
    level callback::add( #"player_spawned", &standard_spawned );
}

// 1.2: is there something to save yet? The game fills its save when a round
// ends, so a Save & Quit before that writes an empty one over a good one. The
// mod's Lua refuses it while pre_nuked_save_ready is 0. A match started from a
// saved game has that save already.
function watch_first_checkpoint()
{
    level endon( #"game_ended" );
    setdvar( @"pre_nuked_save_ready", "0" );
    nengine_store_set( "pre_nuked", "save_ready", 0 );
    first_round = undefined;
    while ( true )
    {
        if ( checkpoint_has_round() )
            break;
        // Should the save not answer, a finished round is enough.
        if ( isdefined( level.pre_nuked_first_spawn ) && isdefined( level.round_number ) && level.round_number >= 1 )
        {
            if ( !isdefined( first_round ) )
                first_round = level.round_number;
            if ( level.round_number > first_round )
                break;
        }
        wait 0.5;
    }
    setdvar( @"pre_nuked_save_ready", "1" );
    nengine_store_set( "pre_nuked", "save_ready", 1 );
    nengine_store_save( "pre_nuked", "runtime" );
}

// The same test as Kronos' own Cursed Survival save.
function checkpoint_has_round()
{
    if ( !function_fadc83555f3e1fe8() )
        return false;
    saved_round = function_bf58d097edbbe69a( "save", "round_num" );
    return isdefined( saved_round ) && saved_round >= 1;
}

// The Cursed Lucky Egg event picks a Mr. Peeks marker at random. Its target
// points to the landing marker used when a player shoots him.
function restrict_mr_peeks_locations()
{
    level endon( #"game_ended" );
    for ( frame = 0; frame < 2400 && !isdefined( level.var_103d11662a9d894b ); frame++ )
        waitframe();
    if ( !isdefined( level.var_103d11662a9d894b ) )
    {
        nengine_store_set( "pre_nuked", "mr_peeks_locations", "unavailable" );
        nengine_store_save( "pre_nuked", "runtime" );
        return;
    }

    intact = [];
    sites = level.var_103d11662a9d894b;
    foreach ( site in sites )
    {
        if ( !isdefined( site.var_78ed774afe1cc998 ) || !in_past( site.var_78ed774afe1cc998 ) ||
             !isdefined( site.var_9a6c71ddc479ec9f ) )
            continue;
        // Use the same targetname lookup as the native shot callback.
        landing = namespace_60b3bdcc70f79fc6::function_6141deaf935abd8f( site.var_9a6c71ddc479ec9f, "targetname" );
        if ( isdefined( landing ) && isdefined( landing.var_78ed774afe1cc998 ) && in_past( landing.var_78ed774afe1cc998 ) )
            intact[ intact.size ] = site;
    }
    level.var_103d11662a9d894b = intact;
    nengine_store_set( "pre_nuked", "mr_peeks_locations", intact.size );
    nengine_store_set( "pre_nuked", "mr_peeks_locations_excluded", sites.size - intact.size );
    nengine_store_save( "pre_nuked", "runtime" );
}

// Paradox Junction's starting-box selector requires a marker in the
// current timeline with script_start set. Only future markers ship with it.
// Apply the two box changes made by the stock Mantis quest completion.
function unlock_blundergat_box()
{
    level endon( #"game_ended" );
    item = %"hash_415cacfc80d21aab";
    while ( !isdefined( level.var_8d848b3dc37f33a9[ item ] ) || !isdefined( level.var_8b6bf63f61fe01f9 ) )
        wait 0.5;

    entry = level.var_8d848b3dc37f33a9[ item ];
    if ( entry.var_58d2f0e3d978b425 < 3 )
        namespace_705d991e4db4f3c6::function_6c4ffb8218367c4b( item, 3 - entry.var_58d2f0e3d978b425 );
    namespace_705d991e4db4f3c6::function_2e49cd8681e36211( 0 );
    nengine_store_set( "pre_nuked", "blundergat_box_limit", entry.var_58d2f0e3d978b425 );
    nengine_store_save( "pre_nuked", "runtime" );
}

function standard_box_sites()
{
    level endon( #"game_ended" );
    name = "zm_sat_mantis_magicbox_instance";
    opening = ( 77861.2, -31148.4, -119 );
    for ( frame = 0; frame < 1200; frame++ )
    {
        if ( isdefined( level.var_7619345e0810ba9b ) )
        {
            sites = namespace_60b3bdcc70f79fc6::function_4129ebc30c6186ec( name, "target" );
            intact = [];
            first = undefined;
            foreach ( site in sites )
            {
                if ( !isdefined( site.origin ) || !in_past( site.origin ) )
                    continue;
                intact[ intact.size ] = site;
                if ( distancesquared( site.origin, opening ) < 4 )
                    first = site;
            }
            if ( intact.size == 3 && isdefined( first ) )
            {
                foreach ( site in sites )
                    site.var_e502d431f3ba8706 = site == first;
                level.var_7619345e0810ba9b[ "target" ][ name ] = intact;
                // The content loader may already have grouped the same points.
                group = namespace_60b3bdcc70f79fc6::function_6141deaf935abd8f( name, "targetname" );
                kind = first.var_3cbf6c5143aaacef;
                if ( isdefined( group ) && isdefined( kind ) && isdefined( group.var_1d6cddfc47031bff ) )
                    group.var_1d6cddfc47031bff[ kind ] = intact;
                nengine_store_set( "pre_nuked", "box_start_marker", first.origin );
                nengine_store_set( "pre_nuked", "box_locations", intact.size );
                nengine_store_save( "pre_nuked", "runtime" );
                return;
            }
        }
        waitframe();
    }
    nengine_store_set( "pre_nuked", "box_locations", 0 );
    nengine_store_save( "pre_nuked", "runtime" );
}

// The intact driveway already has a random perk against the garage wall.
function place_standard_wunderfizz()
{
    level endon( #"game_ended" );
    nengine_store_set( "pre_nuked", "wunderfizz_placement", "waiting_for_perks" );
    nengine_store_save( "pre_nuked", "runtime" );
    // The random-perk selector only accepts groups tagged for the active
    // variant. Reserve just the Trinity Ave. group before native selection.
    group = undefined;
    for ( frame = 0; frame < 1200; frame++ )
    {
        if ( isdefined( level.var_7619345e0810ba9b ) )
            group = namespace_60b3bdcc70f79fc6::function_6141deaf935abd8f( "perk_machine_random_instance_10", "targetname" );
        if ( isdefined( group ) )
            break;
        waitframe();
    }
    if ( !isdefined( group ) )
    {
        nengine_store_set( "pre_nuked", "wunderfizz_placement", "garage_group_missing" );
        nengine_store_save( "pre_nuked", "runtime" );
        return;
    }
    group.var_94650194e2160349 = "pre_nuked_reserved_wunderfizz";
    // Wait for the native perk registry and perk assets before adding a site.
    while ( !isdefined( level.pre_nuked_first_spawn ) )
        wait 0.25;
    level namespace_60b3bdcc70f79fc6::function_fb7b1af19016b7f4( "StartGameTypeCallbackFinished" );
    marker = spawnstruct();
    marker.origin = ( 76104.3, -31524.8, -124 );
    marker.angles = ( 0, -45.89, 0 );
    marker.targetname = "pre_nuked_wunderfizz";
    marker.var_94650194e2160349 = "specialty_wunderfizz";
    marker.var_5479a569b6dacec7 = 1;
    marker.var_e502d431f3ba8706 = 1;
    marker.radius = 64;
    instance = spawnstruct();
    instance.var_fe6d648dc993577d = #"essence";
    // Standard mode also accepts this early-unlock flag for Wunderfizz.
    level.var_865fa84b8f7cc220 = 1;
    nengine_store_set( "pre_nuked", "wunderfizz_marker_origin", marker.origin );
    nengine_store_set( "pre_nuked", "wunderfizz_placement", "initializing" );
    nengine_store_save( "pre_nuked", "runtime" );
    marker namespace_34fc1661493f2405::function_e3d3bfcc06c89350( instance );
    nengine_store_set( "pre_nuked", "wunderfizz_placement",
        isdefined( marker.var_b69810c6c14b1634 ) ? "machine_created" : "machine_missing" );
    nengine_store_save( "pre_nuked", "runtime" );
}

// 0.3.5: the round-based Rampage Inducer (script_66cb9fe5d1bbff6) waits for a
// start flag, then builds the machine at the "round_accelerant" marker, or at
// the marker registered in the map's service table. Both are in the ruined
// neighborhood, so they are moved by the timeline offset (as the Survival
// version does) until the machine has been placed.
function standard_rampage()
{
    level endon( #"game_ended" );
    // Move along the intact workbench toward the grinder at tabletop height.
    offset = ( 22528, 0, 0 ) + ( -45, 31, 0 );
    shifted = 0;
    for ( frame = 0; frame < 6000; frame++ )
    {
        if ( isdefined( level.var_f7b4ed545fb97f9b ) )
            break;
        if ( isdefined( level.var_7619345e0810ba9b ) )
        {
            marker = namespace_60b3bdcc70f79fc6::function_6141deaf935abd8f( "round_accelerant", "targetname" );
            if ( rampage_to_past( marker, offset ) )
                shifted++;
            if ( namespace_60b3bdcc70f79fc6::function_6af4632c5734e07e( #"hash_9b98b3956f94b731", #"hash_491936336da9a017" ) )
            {
                marker = namespace_60b3bdcc70f79fc6::function_81557bcd4ddf6a05( #"hash_9b98b3956f94b731", #"hash_491936336da9a017" );
                if ( rampage_to_past( marker, offset ) )
                    shifted++;
            }
        }
        waitframe();
    }
    nengine_store_set( "pre_nuked", "rampage_markers_shifted", shifted );
    nengine_store_set( "pre_nuked", "rampage_wait_frames", frame );
    if ( !isdefined( level.var_f7b4ed545fb97f9b ) )
        nengine_store_set( "pre_nuked", "rampage", "not_placed" );
    else
    {
        placed = level.var_f7b4ed545fb97f9b.origin;
        nengine_store_set( "pre_nuked", "rampage_origin", placed );
        nengine_store_set( "pre_nuked", "rampage", ( isdefined( placed ) && in_past( placed ) ) ? "intact" : "elsewhere" );
    }
    nengine_store_save( "pre_nuked", "runtime" );
}

function rampage_to_past( marker, offset )
{
    if ( !isdefined( marker ) || !isdefined( marker.origin ) || !in_ruins( marker.origin ) )
        return 0;
    marker.origin = marker.origin + offset;
    // Some builds keep a separate placement field; move it only if it is
    // still in the ruins (it may be the same field as origin).
    if ( isdefined( marker.var_78ed774afe1cc998 ) && in_ruins( marker.var_78ed774afe1cc998 ) )
        marker.var_78ed774afe1cc998 = marker.var_78ed774afe1cc998 + offset;
    nengine_store_set( "pre_nuked", "pre_nuked_rampage", marker.origin );
    return 1;
}

function past_zone_names()
{
    return [ "zone_culdesac_1", "zone_culdesac_2", "zone_culdesac_3", "zone_culdesac_4",
             "zone_house1_downstairs", "zone_house1_upstairs", "zone_house1_garage",
             "zone_house2_downstairs", "zone_house2_upstairs", "zone_house2_garage",
             "zone_backyard1_a", "zone_backyard1_b", "zone_backyard2_a", "zone_backyard2_b",
             "zone_bus_top", "zone_truck", "zone_truck_top", "zone_deck1", "zone_deck2",
             "zone_street_1", "zone_street_2", "zone_street_3", "zone_street_4",
             "zone_street_5", "zone_street_6", "zone_street_7" ];
}

// Enable the 26 intact-neighborhood zones once the zone manager has them
// (as Veytharion's Gauntlet enables its arena zone).
function enable_past_zones()
{
    level endon( #"game_ended" );
    for ( frame = 0; frame < 1200; frame++ )
    {
        if ( isdefined( level.var_63a203e154ffeca0 ) &&
             isdefined( namespace_63a203e154ffeca0::get_zone_struct( "zone_culdesac_2_p" ) ) )
            break;
        waitframe();
    }
    enabled = 0;
    names = past_zone_names();
    foreach ( name in names )
    {
        if ( !isdefined( namespace_63a203e154ffeca0::get_zone_struct( name + "_p" ) ) )
            continue;
        namespace_63a203e154ffeca0::set_zone_enabled( name + "_p", 1 );
        enabled++;
    }
    level.pre_nuked_zones_ready = 1;
    nengine_store_set( "pre_nuked", "past_zones_enabled", enabled );
    nengine_store_set( "pre_nuked", "zone_wait_frames", frame );
    nengine_store_save( "pre_nuked", "runtime" );
}

function in_past( pos )
{
    return pos[ 0 ] > 73528 && pos[ 0 ] < 81528 && pos[ 1 ] > -35000 && pos[ 1 ] < -28000;
}

function in_ruins( pos )
{
    return pos[ 0 ] > 51000 && pos[ 0 ] < 59000 && pos[ 1 ] > -35000 && pos[ 1 ] < -28000;
}

// The six scoreboard quest groups share a client visibility mask. The stock
// inventory can republish it when items change during a match.
function hide_scoreboard_quest_items()
{
    self endon( #"disconnect" );
    level endon( #"game_ended" );
    visibility = "ui_zm_inventory_quests_vis";
    if ( !hasomnvar( visibility ) )
        return;
    while ( true )
    {
        if ( self getclientomnvar( visibility ) != 0 )
            self setclientomnvar( visibility, 0 );
        wait 0.25;
    }
}

function standard_spawned()
{
    self thread use_past_music_context();
    first_for_player = !isdefined( self.pre_nuked_spawn_count );
    if ( first_for_player )
        self thread hide_scoreboard_quest_items();
    self.pre_nuked_spawn_count = ( self.pre_nuked_spawn_count ?? 0 ) + 1;
    slot = "player_" + self getentitynumber();
    nengine_store_set( "pre_nuked", slot + "_spawn_count", self.pre_nuked_spawn_count );
    nengine_store_set( "pre_nuked", slot + "_latest_spawn_origin", self.origin );
    if ( !isdefined( level.pre_nuked_first_spawn ) )
    {
        record_first_spawn_timing();
        level.pre_nuked_first_spawn = self.origin;
        level thread record_round_startup();
        nengine_store_set( "pre_nuked", "first_spawn_callback_origin", self.origin );
    }
    else if ( first_for_player )
    {
        level.pre_nuked_additional_spawns = ( level.pre_nuked_additional_spawns ?? 0 ) + 1;
        self thread record_opening_handoff( "squad_" + level.pre_nuked_additional_spawns + "_" );
    }
    nengine_store_save( "pre_nuked", "runtime" );
    self.pre_nuked_ruins_time = 0;
}

// Veytharion's Gauntlet's move: stream the destination for 5 s, move, keep
// streaming 3 s more. Skipped when the player already stands in the past.
function move_to_past( reason )
{
    self endon( #"disconnect" );
    level endon( #"game_ended" );
    if ( isdefined( self.pre_nuked_moving ) )
        return;
    self.pre_nuked_moving = 1;
    waitframe();
    if ( isdefined( self.origin ) && in_past( self.origin ) )
    {
        nengine_store_set( "pre_nuked", "spawned_in_past", self.origin );
        nengine_store_save( "pre_nuked", "runtime" );
        self.pre_nuked_moving = undefined;
        return;
    }
    spot = bus_lane_spawn( self getentitynumber() % 4 );
    self setadditionalstreamposuntilcleared( spot, 3 );
    if ( isdefined( self.pre_nuked_streamed ) )
        wait 2;
    else
        wait 5;
    self.pre_nuked_streamed = 1;
    self dontinterpolate();
    self setorigin( spot );
    self setplayerangles( ( 0, 60, 0 ) );
    wait 3;
    self clearadditionalstreampos();
    level.pre_nuked_moved++;
    nengine_store_set( "pre_nuked", "players_moved", level.pre_nuked_moved );
    nengine_store_set( "pre_nuked", "last_move_reason", reason );
    nengine_store_set( "pre_nuked", "last_moved_origin", self.origin );
    nengine_store_save( "pre_nuked", "runtime" );
    self.pre_nuked_moving = undefined;
}

// Pre-Nuked never visits the ruined neighborhood: anyone sent there is
// brought back to the cul-de-sac.
function keep_in_past()
{
    level endon( #"game_ended" );
    while ( true )
    {
        wait 0.5;
        foreach ( player in level.players )
        {
            if ( !isdefined( player ) || !isalive( player ) || !isdefined( player.origin ) ||
                 isdefined( player.pre_nuked_moving ) )
                continue;
            if ( !in_ruins( player.origin ) )
            {
                player.pre_nuked_ruins_time = 0;
                continue;
            }
            // The opening moves players more than once; act after 3 s settled.
            if ( !isdefined( player.pre_nuked_ruins_time ) )
                player.pre_nuked_ruins_time = 0;
            player.pre_nuked_ruins_time = player.pre_nuked_ruins_time + 0.5;
            if ( player.pre_nuked_ruins_time < 3 )
                continue;
            player.pre_nuked_ruins_time = 0;
            level.pre_nuked_returned++;
            nengine_store_set( "pre_nuked", "returned_from_ruins", level.pre_nuked_returned );
            nengine_store_set( "pre_nuked", "last_ruins_origin", player.origin );
            player thread move_to_past( "ruins" );
        }
    }
}

function record_storm_cleanup()
{
    level endon( #"game_ended" );
    nengine_store_set( "pre_nuked", "stock_storm_cleanup", 0 );
    level waittill( #"hash_c8d716238d703c33" );
    nengine_store_set( "pre_nuked", "stock_storm_cleanup", 1 );
    nengine_store_save( "pre_nuked", "runtime" );
}

function standard_pap_quest()
{
    level endon( #"game_ended" );
    machine = undefined;
    for ( frame = 0; frame < 1200; frame++ )
    {
        if ( isdefined( level.var_7619345e0810ba9b ) )
        {
            machines = namespace_60b3bdcc70f79fc6::function_4129ebc30c6186ec( "zm_sat_mantis_pap_instance", "target" );
            foreach ( candidate in machines )
            {
                if ( ( isdefined( candidate.var_3cbf6c5143aaacef ) && candidate.var_3cbf6c5143aaacef == "pap_spawn" ) ||
                     ( isdefined( candidate.model ) && candidate.model == "sat_zm_pap_clean_fxanim" ) )
                {
                    machine = candidate;
                    break;
                }
            }
            if ( isdefined( machine ) )
                break;
        }
        waitframe();
    }
    if ( !isdefined( machine ) )
    {
        pap_stage( "standard_missing_pap_marker" );
        return;
    }
    offset = ( 22528, 0, 0 );
    past_pap_quest( machine.origin + offset, machine.angles, offset );
}

// Survival (0.2.x): the keys are spawned on the garage bench and the truck is
// driven by this script.
function survival_keys_and_truck( truck, cab )
{
    // Front-left work surface of crafting_table_1 in the intact garage.
    // Its map origin is at floor height; the top is 39 units up. Kept on level:
    // through 0.2.8 the local copy reached the spawn helpers undefined.
    level.pre_nuked_spare_spot = ( 77560.3, -30389.1, -82 );
    // Mantis's native loot item, listened for through the same per-player pickup event.
    level callback::add( #"hash_bc4ea9104977fb01", &register_spare_pickup );
    foreach ( player in level.players )
        player register_spare_pickup();
    keys_note( "version", "1.2" );
    keys_note( "spot_defined", isdefined( level.pre_nuked_spare_spot ) ? 1 : 0 );
    keys_note( "spot", level.pre_nuked_spare_spot );
    keys_note( "spot_z", level.pre_nuked_spare_spot[ 2 ] );
    pap_stage( "spawning_garage_spare" );
    // Each attempt runs in its own thread, so an error inside the stock helper
    // ends only that attempt and the quest moves on to the next one.
    entry = function_6071eb16b74b2e99( %"hash_47cc02901afa720a" );
    keys_note( "entry_defined", isdefined( entry ) ? 1 : 0 );
    if ( isdefined( entry ) )
        try_spare( entry, "native_entry" );
    if ( !isdefined( level.pre_nuked_spare_key ) )
        try_spare( %"hash_47cc02901afa720a", "native_name" );
    if ( !isdefined( level.pre_nuked_spare_key ) )
        level thread fallback_spare();
    level thread mark_spare();
    pap_stage( "find_garage_spare" );
    while ( !isdefined( level.pre_nuked_keys_collected ) )
        waitframe();
    level thread clear_spare_mark();
    pap_stage( "insert_keys" );
    wait_for_key_use( cab );
    clip = getent( "pap_quest_step_2_collision_truck_past", "script_noteworthy" );
    if ( isdefined( clip ) )
        clip notsolid();
    truck show();
    truck function_76f2d24725300b2a( ( 77693, -31799, -131 ), 2 );
    wait 2;
    truck hide();
    truck notsolid();

}

// Standard (0.3.1): the map's own truck-key item is put in the same quest slot
// at the intact Yellow House backyard, so the stock pickup, marker, feedback
// and truck step all apply to it. Nothing is duplicated.
function standard_keys_and_truck( truck )
{
    level endon( #"game_ended" );
    keys_note( "version", "1.2" );
    keys_note( "mode", "standard" );
    pap_stage( "waiting_for_native_keys" );
    record = undefined;
    for ( frame = 0; frame < 2400; frame++ )
    {
        if ( isdefined( level.var_c5f7d1ce60726379 ) && isdefined( level.var_c5f7d1ce60726379.var_1e5d943acb8a2ef8 ) &&
             isdefined( level.var_c5f7d1ce60726379.var_1e5d943acb8a2ef8.var_f8462ec78d5da786 ) )
        {
            record = level.var_c5f7d1ce60726379.var_1e5d943acb8a2ef8;
            break;
        }
        waitframe();
    }
    keys_note( "native_key_frames", frame );
    if ( !isdefined( record ) )
    {
        pap_stage( "native_keys_missing" );
        return 0;
    }
    if ( isdefined( record.var_f8462ec78d5da786.var_78ed774afe1cc998 ) )
        keys_note( "native_origin", record.var_f8462ec78d5da786.var_78ed774afe1cc998 );
    // pap_quest_step_1_spawn_node_truck_keys (57224.5, -32342, -121.5) + 22528 X.
    level.pre_nuked_spare_spot = ( 79752.5, -32342, -121.5 );
    level.pre_nuked_swap = "not_started";
    level thread swap_native_keys( record );
    wait 1;
    keys_note( "swap", level.pre_nuked_swap );
    if ( level.pre_nuked_swap != "swapped" )
    {
        pap_stage( "native_key_swap_failed" );
        return 0;
    }
    pap_stage( "find_native_keys" );
    // Set by the stock pickup (script_5c9c11d1cc293dbf).
    while ( !namespace_60b3bdcc70f79fc6::function_f0bb112fe637e41c( "papq_truck_keys_picked_up" ) )
        wait 0.25;
    keys_note( "collected_by", "native" );
    pap_stage( "native_truck_step" );
    // The stock truck step drives the intact truck to its destination node.
    while ( isdefined( truck ) && distancesquared( truck.origin, ( 77693, -31799, -131 ) ) > 2500 )
        wait 0.5;
    pap_stage( "truck_moved" );
    return 1;
}

function swap_native_keys( record )
{
    level.pre_nuked_swap = "started";
    record.var_f8462ec78d5da786 function_7f6c18bb105e8057();
    level.pre_nuked_swap = "native_freed";
    spare = namespace_74b2d1dbce2fe39a::function_ad467a9e3a104c8e( level.pre_nuked_spare_spot, ( 3, -23, -84 ),
        function_6071eb16b74b2e99( %"hash_47cc02901afa720a" ) );
    if ( !isdefined( spare ) )
    {
        level.pre_nuked_swap = "spawn_failed";
        return;
    }
    record.var_f8462ec78d5da786 = spare;
    level.pre_nuked_spare_key = spare;
    level.pre_nuked_swap = "swapped";
    if ( isdefined( spare.var_78ed774afe1cc998 ) )
        keys_note( "spare_origin", spare.var_78ed774afe1cc998 );
    // If the step already marked the old key, mark this one instead.
    if ( isdefined( level.var_33141fc833673a63 ) && isdefined( level.var_33141fc833673a63[ #"hash_69a26aa656916aca" ] ) &&
         level.var_33141fc833673a63[ #"hash_69a26aa656916aca" ].size > 0 )
    {
        namespace_a7211835085600d5::function_db4d51a2aeb2492a( #"hash_69a26aa656916aca" );
        mark_spare();
        keys_note( "objective", "moved" );
    }
    else
        keys_note( "objective", "left_to_stock" );
}

// Disable the linked interaction using the stock callback, then free the
// conduit scriptables before their long-lived glass particles can render.
function remove_temporal_conduits()
{
    level endon( #"game_ended" );
    timeline = #"hash_35a8a38414b22d5";
    hide_conduits = #"hash_c7aedc0f4fc1d71e";
    show_conduits = #"hash_a33e784c7bb751b3";

    // The stock Survival path may omit conduits altogether.
    for ( frame = 0; frame < 1200; frame++ )
    {
        if ( isdefined( level.var_318f9e2681ca206e ) &&
             namespace_60b3bdcc70f79fc6::function_6af4632c5734e07e( timeline, hide_conduits ) )
            break;
        waitframe();
    }
    if ( frame == 1200 )
        return;

    hide_callback = level.var_9e5c1a9e0a29d3ce[ timeline ][ hide_conduits ];
    namespace_60b3bdcc70f79fc6::function_de57f49b8df192cc( timeline, show_conduits, hide_callback );
    namespace_60b3bdcc70f79fc6::function_81557bcd4ddf6a05( timeline, hide_conduits );

    conduits = level.var_318f9e2681ca206e.var_3b3a7066964deb92;
    // Detach the objects from the update list before freeing their instances.
    level.var_318f9e2681ca206e.var_3b3a7066964deb92 = [];
    removed = 0;
    foreach ( conduit in conduits )
    {
        if ( !isdefined( conduit ) )
            continue;
        conduit freescriptable();
        removed++;
    }
    nengine_store_set( "pre_nuked", "temporal_conduits_removed", removed );
    nengine_store_save( "pre_nuked", "runtime" );
}

// Paradox Junction's timeline system (namespace_45988aed0166403c,
// script_1da5e5086386a243). level.var_279c72faaba8e9eb.var_320fca7b67b6b7d2
// lists the timelines (an anchor each, 22528 apart on X) and
// var_d7c782e81ea64a95 is the match's current one. On every spawn the system
// moves a player standing in another timeline into the current one; in
// standard mode that is the ruined timeline, which is what undid the moves
// of 0.3.0 and 0.3.1. Here the intact timeline is made current before the
// first spawn, timeline shifts stay switched off (var_3db737b50be8445f = 0, as
// the system's own disable does), and a shift away is undone with the system's
// own shift (function_279c72faaba8e9eb, which moves to the other timeline).
function lock_past_timeline()
{
    level endon( #"game_ended" );
    for ( frame = 0; frame < 2400; frame++ )
    {
        if ( isdefined( level.var_279c72faaba8e9eb ) && isdefined( level.var_279c72faaba8e9eb.var_320fca7b67b6b7d2 ) &&
             level.var_279c72faaba8e9eb.var_320fca7b67b6b7d2.size > 1 )
            break;
        waitframe();
    }
    nengine_store_set( "pre_nuked", "timeline_wait_frames", frame );
    if ( !isdefined( level.var_279c72faaba8e9eb ) || !isdefined( level.var_279c72faaba8e9eb.var_320fca7b67b6b7d2 ) )
    {
        nengine_store_set( "pre_nuked", "timeline", "system_missing" );
        nengine_store_save( "pre_nuked", "runtime" );
        return;
    }
    timelines = level.var_279c72faaba8e9eb.var_320fca7b67b6b7d2;
    nengine_store_set( "pre_nuked", "timeline_count", timelines.size );
    past = undefined;
    foreach ( i, record in timelines )
    {
        if ( !isdefined( record.var_78ed774afe1cc998 ) )
            continue;
        nengine_store_set( "pre_nuked", "timeline_" + i + "_origin", record.var_78ed774afe1cc998 );
        if ( record.var_78ed774afe1cc998[ 0 ] > 70000 )
            past = record;
    }
    if ( !isdefined( past ) )
    {
        nengine_store_set( "pre_nuked", "timeline", "intact_anchor_missing" );
        nengine_store_save( "pre_nuked", "runtime" );
        return;
    }
    level.pre_nuked_past_timeline = past;
    level.var_279c72faaba8e9eb.var_d7c782e81ea64a95 = past;
    level.var_279c72faaba8e9eb.var_3db737b50be8445f = 0;
    level.pre_nuked_timeline_fixes = 0;
    nengine_store_set( "pre_nuked", "timeline", "intact_current" );
    nengine_store_set( "pre_nuked", "timeline_fixes", 0 );
    nengine_store_save( "pre_nuked", "runtime" );
    while ( true )
    {
        wait 0.25;
        if ( level.var_279c72faaba8e9eb.var_d7c782e81ea64a95 == past )
        {
            level.var_279c72faaba8e9eb.var_3db737b50be8445f = 0;
            continue;
        }
        // Something shifted the match: let that shift finish, then shift back.
        wait 2;
        if ( level.var_279c72faaba8e9eb.var_d7c782e81ea64a95 == past )
            continue;
        level.pre_nuked_timeline_fixes++;
        nengine_store_set( "pre_nuked", "timeline_fixes", level.pre_nuked_timeline_fixes );
        nengine_store_save( "pre_nuked", "runtime" );
        level.var_279c72faaba8e9eb.var_3db737b50be8445f = 1;
        level thread namespace_45988aed0166403c::function_279c72faaba8e9eb( undefined, spawnstruct() );
        for ( tries = 0; tries < 60 && level.var_279c72faaba8e9eb.var_d7c782e81ea64a95 != past; tries++ )
            wait 0.25;
        level.var_279c72faaba8e9eb.var_3db737b50be8445f = 0;
    }
}
