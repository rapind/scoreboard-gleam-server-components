-module(test_db_ffi).

-export([prepare_template/1, build_done/1, build_failed/0, clone/0, reset_cache/0]).

-define(CONN_KEY, {test_db, template_conn}).
-define(LOCK_TABLE, test_db_build_lock).

prepare_template(_Path) ->
    case persistent_term:get(?CONN_KEY, undefined) of
        undefined ->
            ensure_lock_table(),
            case try_acquire_lock() of
                true ->
                    1;
                false ->
                    case wait_for_cached() of
                        ok -> 0;
                        timeout -> 0
                    end
            end;
        _Cached ->
            0
    end.

build_done(Path) ->
    PathStr = unicode:characters_to_list(Path),
    case esqlite3:open(PathStr) of
        {ok, Conn} ->
            persistent_term:put(?CONN_KEY, Conn);
        {error, _} ->
            ok
    end,
    release_lock(),
    nil.

build_failed() ->
    release_lock(),
    nil.

reset_cache() ->
    persistent_term:erase(?CONN_KEY),
    ets:delete(?LOCK_TABLE),
    nil.

clone() ->
    case persistent_term:get(?CONN_KEY, undefined) of
        undefined ->
            {error, nil};
        Src ->
            case esqlite3:open(":memory:") of
                {ok, Dst} ->
                    case esqlite3:backup_init(Dst, "main", Src, "main") of
                        {ok, Backup} ->
                            case esqlite3:backup_step(Backup, -1) of
                                StepResult when StepResult =:= ok; StepResult =:= '$done' ->
                                    case esqlite3:backup_finish(Backup) of
                                        ok ->
                                            case esqlite3:exec(Dst, "PRAGMA foreign_keys = ON") of
                                                ok -> {ok, Dst};
                                                {error, _} -> esqlite3:close(Dst), {error, nil}
                                            end;
                                        {error, _} -> esqlite3:close(Dst), {error, nil}
                                    end;
                                {error, _} ->
                                    esqlite3:backup_finish(Backup),
                                    esqlite3:close(Dst),
                                    {error, nil}
                            end;
                        {error, _} -> esqlite3:close(Dst), {error, nil}
                    end;
                {error, _} -> {error, nil}
            end
    end.

ensure_lock_table() ->
    try ets:new(?LOCK_TABLE, [named_table, public, set]) of
        _ -> ok
    catch
        error:badarg -> ok
    end.

try_acquire_lock() ->
    ets:insert_new(?LOCK_TABLE, {lock, true}).

release_lock() ->
    ets:delete(?LOCK_TABLE, lock).

wait_for_cached() ->
    wait_for_cached(0).

wait_for_cached(N) when N < 200 ->
    case persistent_term:get(?CONN_KEY, undefined) of
        undefined ->
            timer:sleep(10),
            wait_for_cached(N + 1);
        _Cached ->
            ok
    end;
wait_for_cached(_N) ->
    timeout.
