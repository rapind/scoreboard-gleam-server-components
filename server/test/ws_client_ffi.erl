-module(ws_client_ffi).

-export([connect_and_read/4, connect/3, read_some/2, close/1]).

%% Legacy single-shot helper
connect_and_read(Host, Port, Path, MaxFrames) ->
    HostStr = binary_to_list(Host),
    PathStr = binary_to_list(Path),
    Key = base64:encode(crypto:strong_rand_bytes(16)),
    Upgrade = [
        "GET /lustre/ws/public?path=", PathStr, " HTTP/1.1\r\n",
        "Host: ", HostStr, ":", integer_to_list(Port), "\r\n",
        "Upgrade: websocket\r\n",
        "Connection: Upgrade\r\n",
        "Sec-WebSocket-Key: ", binary_to_list(Key), "\r\n",
        "Sec-WebSocket-Version: 13\r\n",
        "\r\n"
    ],
    case gen_tcp:connect(HostStr, Port, [binary, {active, false}], 5000) of
        {ok, Socket} ->
            gen_tcp:send(Socket, Upgrade),
            case read_headers(Socket) of
                {ok, <<"HTTP/1.1 101", _/binary>>} ->
                    Result = read_frames(Socket, MaxFrames, <<>>),
                    gen_tcp:close(Socket),
                    normalize_result(Result);
                {ok, _Other} ->
                    gen_tcp:close(Socket),
                    {error, <<"not a 101 response">>};
                {error, Reason} ->
                    gen_tcp:close(Socket),
                    {error, atom_to_binary(Reason, utf8)}
            end;
        {error, Reason} ->
            {error, atom_to_binary(Reason, utf8)}
    end.

%% Two-phase helpers for publish-then-read scenarios.
%% connect/3: open WS, upgrade, return socket on 101.
%% read_some/2: read up to N text frames from an open socket.
%% close/1: close the socket.
connect(Host, Port, Path) ->
    HostStr = binary_to_list(Host),
    PathStr = binary_to_list(Path),
    Key = base64:encode(crypto:strong_rand_bytes(16)),
    Upgrade = [
        "GET /lustre/ws/public?path=", PathStr, " HTTP/1.1\r\n",
        "Host: ", HostStr, ":", integer_to_list(Port), "\r\n",
        "Upgrade: websocket\r\n",
        "Connection: Upgrade\r\n",
        "Sec-WebSocket-Key: ", binary_to_list(Key), "\r\n",
        "Sec-WebSocket-Version: 13\r\n",
        "\r\n"
    ],
    case gen_tcp:connect(HostStr, Port, [binary, {active, false}], 5000) of
        {ok, Socket} ->
            gen_tcp:send(Socket, Upgrade),
            case read_headers(Socket) of
                {ok, <<"HTTP/1.1 101", _/binary>>} ->
                    {ok, Socket};
                {ok, _Other} ->
                    gen_tcp:close(Socket),
                    {error, <<"not a 101 response">>};
                {error, Reason} ->
                    gen_tcp:close(Socket),
                    {error, atom_to_binary(Reason, utf8)}
            end;
        {error, Reason} ->
            {error, atom_to_binary(Reason, utf8)}
    end.

read_some(Socket, N) ->
    Result = read_frames(Socket, N, <<>>),
    normalize_result(Result).

close(Socket) ->
    gen_tcp:close(Socket).

%%
%% Internal
%%

read_headers(Socket) ->
    read_headers(Socket, <<>>).

read_headers(Socket, Acc) ->
    case gen_tcp:recv(Socket, 1, 5000) of
        {ok, Data} ->
            NewAcc = <<Acc/binary, Data/binary>>,
            case binary:match(NewAcc, <<"\r\n\r\n">>) of
                nomatch -> read_headers(Socket, NewAcc);
                _ -> {ok, NewAcc}
            end;
        {error, _} = Error ->
            Error
    end.

read_frames(_Socket, 0, Acc) ->
    {ok, Acc};
read_frames(Socket, Remaining, Acc) ->
    case read_frame_text(Socket) of
        {ok, Payload} ->
            read_frames(Socket, Remaining - 1, <<Acc/binary, Payload/binary>>);
        {error, _} when byte_size(Acc) > 0 ->
            {ok, Acc};
        {error, Reason} ->
            {error, Reason}
    end.

read_frame_text(Socket) ->
    case gen_tcp:recv(Socket, 2, 5000) of
        {ok, <<_First:8, MaskLen:8>>} ->
            Len = MaskLen band 16#7F,
            case Len of
                126 ->
                    case gen_tcp:recv(Socket, 2, 5000) of
                        {ok, <<ExtLen:16>>} -> read_payload(Socket, ExtLen);
                        Error -> Error
                    end;
                127 ->
                    {error, <<"frame too large">>};
                _ ->
                    read_payload(Socket, Len)
            end;
        {error, _} = Error ->
            Error
    end.

read_payload(Socket, Len) ->
    gen_tcp:recv(Socket, Len, 5000).

normalize_result({ok, Payload}) ->
    {ok, unicode:characters_to_binary(Payload)};
normalize_result({error, _}) ->
    {error, <<"read failed">>}.
