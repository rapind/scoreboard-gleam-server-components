-module(http_client_ffi).

-export([get/3, post_form/4, get_with_cookie/4, ws_connect_with_cookie/5]).

get(Host, Port, Path) ->
    HostStr = binary_to_list(Host),
    Request = [
        "GET ", Path, " HTTP/1.1\r\n",
        "Host: ", HostStr, ":", integer_to_list(Port), "\r\n",
        "Connection: close\r\n",
        "\r\n"
    ],
    raw_http_request(HostStr, Port, Request).

post_form(Host, Port, Path, Body) ->
    HostStr = binary_to_list(Host),
    Request = [
        "POST ", Path, " HTTP/1.1\r\n",
        "Host: ", HostStr, ":", integer_to_list(Port), "\r\n",
        "Content-Type: application/x-www-form-urlencoded\r\n",
        "Content-Length: ", integer_to_list(byte_size(Body)), "\r\n",
        "Connection: close\r\n",
        "\r\n",
        Body
    ],
    raw_http_request(HostStr, Port, Request).

get_with_cookie(Host, Port, Path, CookieValue) ->
    HostStr = binary_to_list(Host),
    Request = [
        "GET ", Path, " HTTP/1.1\r\n",
        "Host: ", HostStr, ":", integer_to_list(Port), "\r\n",
        "Cookie: _scoreboard_session=", CookieValue, "\r\n",
        "Connection: close\r\n",
        "\r\n"
    ],
    raw_http_request(HostStr, Port, Request).

ws_connect_with_cookie(Host, Port, Path, CookieName, CookieValue) ->
    HostStr = binary_to_list(Host),
    Key = base64:encode(crypto:strong_rand_bytes(16)),
    Upgrade = [
        "GET /lustre/ws/admin?path=", Path, " HTTP/1.1\r\n",
        "Host: ", HostStr, ":", integer_to_list(Port), "\r\n",
        "Upgrade: websocket\r\n",
        "Connection: Upgrade\r\n",
        "Cookie: ", CookieName, "=", CookieValue, "\r\n",
        "Sec-WebSocket-Key: ", binary_to_list(Key), "\r\n",
        "Sec-WebSocket-Version: 13\r\n",
        "\r\n"
    ],
    case gen_tcp:connect(HostStr, Port, [binary, {active, false}], 5000) of
        {ok, Socket} ->
            gen_tcp:send(Socket, Upgrade),
            case read_headers(Socket) of
                {ok, Response} ->
                    gen_tcp:close(Socket),
                    case binary:match(Response, <<"101">>) of
                        {_, _} -> {ok, {101, [], <<>>}};
                        nomatch -> {ok, {extract_status(Response), extract_headers(Response), <<>>}}
                    end;
                {error, Reason} ->
                    gen_tcp:close(Socket),
                    {error, atom_to_binary(Reason, utf8)}
            end;
        {error, Reason} ->
            {error, atom_to_binary(Reason, utf8)}
    end.

raw_http_request(Host, Port, Request) ->
    case gen_tcp:connect(Host, Port, [binary, {active, false}], 5000) of
        {ok, Socket} ->
            gen_tcp:send(Socket, Request),
            case read_full_response(Socket) of
                {ok, Response} ->
                    gen_tcp:close(Socket),
                    {ok, {extract_status(Response), extract_headers(Response), extract_body(Response)}};
                {error, Reason} ->
                    gen_tcp:close(Socket),
                    {error, atom_to_binary(Reason, utf8)}
            end;
        {error, Reason} ->
            {error, atom_to_binary(Reason, utf8)}
    end.

read_full_response(Socket) ->
    read_full_response(Socket, <<>>, 0).

read_full_response(Socket, Acc, 0) ->
    case gen_tcp:recv(Socket, 0, 5000) of
        {ok, Data} ->
            NewAcc = <<Acc/binary, Data/binary>>,
            case binary:match(NewAcc, <<"\r\n\r\n">>) of
                {Pos, _} ->
                    HeaderEnd = Pos + 4,
                    ContentLen = parse_content_length(NewAcc),
                    case ContentLen of
                        0 -> {ok, NewAcc};
                        Len ->
                            BodySoFar = byte_size(NewAcc) - HeaderEnd,
                            Need = Len - BodySoFar,
                            if Need > 0 ->
                                case gen_tcp:recv(Socket, Need, 5000) of
                                    {ok, More} -> {ok, <<NewAcc/binary, More/binary>>};
                                    {error, Reason} -> {error, atom_to_binary(Reason, utf8)}
                                end;
                               true -> {ok, NewAcc}
                            end
                    end;
                nomatch ->
                    read_full_response(Socket, NewAcc, 0)
            end;
        {error, closed} when Acc /= <<>> -> {ok, Acc};
        {error, Reason} -> {error, atom_to_binary(Reason, utf8)}
    end.

parse_content_length(Data) ->
    case binary:match(Data, <<"content-length:">>) of
        {Pos, Len} ->
            Rest = binary:part(Data, Pos + Len, byte_size(Data) - Pos - Len),
            case binary:match(Rest, <<"\r\n">>) of
                {End, _} ->
                    Line = trim(binary:part(Rest, 0, End)),
                    try binary_to_integer(Line)
                    catch _:_ -> 0
                    end;
                nomatch -> 0
            end;
        nomatch -> 0
    end.

extract_status(Data) ->
    case binary:split(Data, <<"\r\n">>) of
        [FirstLine | _] ->
            Parts = binary:split(FirstLine, <<" ">>, [global]),
            case Parts of
                [_, Status, _ | _] ->
                    try binary_to_integer(Status)
                    catch _:_ -> 0
                    end;
                _ -> 0
            end;
        _ -> 0
    end.

extract_headers(Data) ->
    case binary:split(Data, <<"\r\n\r\n">>) of
        [HeaderBlock, _] ->
            Lines = binary:split(HeaderBlock, <<"\r\n">>, [global]),
            [_Status | Rest] = Lines,
            [parse_header_line(L) || L <- Rest, L /= <<>>];
        _ -> []
    end.

parse_header_line(Line) ->
    case binary:split(Line, <<": ">>) of
        [Key, Value] -> {Key, Value};
        _ -> {Line, <<>>}
    end.

extract_body(Data) ->
    case binary:split(Data, <<"\r\n\r\n">>) of
        [_, Body] -> Body;
        _ -> <<>>
    end.

trim(Bin) ->
    list_to_binary(string:trim(binary_to_list(Bin))).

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
            {error, atom_to_binary(element(2, Error), utf8)}
    end.
