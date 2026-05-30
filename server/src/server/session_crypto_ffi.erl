-module(session_crypto_ffi).
-export([encrypt/3, decrypt/3]).

%% AES-256-GCM encrypt.
%% Returns {ok, {encrypted, IV, Ciphertext, Tag}}.
%% The tuple shape matches Gleam's Encrypted custom type.
encrypt(Key, Plaintext, AAD) ->
    try
        IV = crypto:strong_rand_bytes(12),
        {Ciphertext, CipherTag} = crypto:crypto_one_time_aead(
            aes_256_gcm, Key, IV, Plaintext, AAD, true
        ),
        {ok, {encrypted, IV, Ciphertext, CipherTag}}
    catch
        _:_ -> {error, nil}
    end.

%% AES-256-GCM decrypt.
%% Input: {encrypted, IV, Ciphertext, Tag}
%% Returns {ok, Plaintext} | {error, nil}.
%% In OTP 27+, crypto:crypto_one_time_aead/7 returns Plaintext on success
%% and the atom 'error' on authentication failure.
decrypt(Key, {encrypted, IV, Ciphertext, Tag}, AAD) ->
    try
        case crypto:crypto_one_time_aead(
            aes_256_gcm, Key, IV, Ciphertext, AAD, Tag, false
        ) of
            Plaintext when is_binary(Plaintext) -> {ok, Plaintext};
            error -> {error, nil}
        end
    catch
        _:_ -> {error, nil}
    end.
