#using script_1eeb27472f818925;
#using script_692b19b8e5f8f9e8;

autoexec register_sundergat_table()
{
    level thread enable_stock_workbench();
}

function table_status( state )
{
    nengine_store_set( "pre_nuked_table", "state", state );
    nengine_store_save( "pre_nuked_table", "runtime" );
}

function enable_stock_workbench()
{
    level endon( #"game_ended" );
    while ( !istrue( level.pre_nuked_standard ) || !isdefined( level.players[ 0 ].origin ) )
        wait 0.25;

    // The regular map's lid checks the completed prerequisite count (three).
    // Initialize only the records this module owns when the quest is disabled.
    if ( !isdefined( level.var_ebfb26f91bd45893 ) )
        level.var_ebfb26f91bd45893 = spawnstruct();
    quest = level.var_ebfb26f91bd45893;
    if ( !isdefined( quest.var_1e5d943acb8a2ef8 ) )
        quest.var_1e5d943acb8a2ef8 = spawnstruct();
    quest.var_1e5d943acb8a2ef8.var_b4aaed2635ae669d = 3;
    if ( !isdefined( quest.var_1e5d973acb8a3591 ) )
        namespace_779bcd4e2a6ac44b::init();
    benches = quest.var_1e5d973acb8a3591;

    // The Blundergat crafting step releases this flag when it hands over
    // its bench. Let any already-running stock setup finish binding first.
    table_status( "waiting_for_stock_benches" );
    namespace_60b3bdcc70f79fc6::function_36488e0e5a90d20f( "mantis_ww_quest_crafting_table_build_disabled" );
    wait 0.5;
    if ( !isdefined( benches.var_44fe5dbe9c95f756 ) && !isdefined( benches.var_26418a6c99f974fb ) )
        level thread namespace_779bcd4e2a6ac44b::function_165252cf8a713671( false, false );
    while ( !isdefined( benches.var_44fe5dbe9c95f756.var_b9baf4c3d55af2ec ) ||
            !isdefined( benches.var_26418a6c99f974fb.var_b9baf4c3d55af2ec ) )
        wait 0.1;

    intake = benches.var_44fe5dbe9c95f756;
    outlet = benches.var_26418a6c99f974fb;
    // Stock takes the base weapon at the past machine, creates the converted
    // loot at the future socket, and clears the input on pickup. Keep both
    // machine records distinct while pointing their loot sockets at one tray.
    outlet.var_b9baf4c3d55af2ec = intake.var_b9baf4c3d55af2ec;
    table_status( "stock_bench_ready" );
    while ( true )
    {
        while ( !isdefined( benches.var_3c961b0682c21834 ) )
            wait 0.1;
        result = benches.var_3c961b0682c21834;
        table_status( "stock_upgrade_created" );
        wait 2;
        if ( isdefined( result ) )
        {
            intake function_7555d0f6ef1562a9( "base", "open" );
            intake function_7555d0f6ef1562a9( "effects", "idle" );
            result function_e203bba36cfb19d0();
            table_status( "stock_pickup_ready" );
        }
        while ( isdefined( result ) )
            wait 0.1;
        intake function_7555d0f6ef1562a9( "base", "close_slow" );
        table_status( "stock_bench_ready" );
    }
}
