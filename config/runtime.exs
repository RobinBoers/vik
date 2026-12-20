import Config

require Logger

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.

case System.get_env("AUTH_PROVIDER", "basic") do
  "basic" ->
    config :vik, auth: :basic
    
    if password = System.get_env("AUTH_PASSWORD") do
      config :vik, password: password
    else
      raise """
      The configured auth provider was set to 'basic', but no password
      was configured. Either export AUTH_PASSWORD in the environment, or
      set AUTH_PROVIDER to 'nym' instead.
      """
    end

  "nym" ->
    config :vik, auth: :nym

    if endpoint = System.get_env("AUTH_ENDPOINT") do
      config :nym, on: endpoint
    else
      raise """
      The configured auth provider was set to 'nym', but no endpoint
      was configured. Either export AUTH_ENDPOINT in the environment, or
      set AUTH_PROVIDER to 'basic' instead.
      """
    end

  provider ->
    raise "Unknown auth provider '#{provider}'."
end

case {System.get_env("SCRY_ENDPOINT"), System.get_env("SCRY_TOKEN")} do
  {nil, _} ->
    :ok

  {endpoint, nil} when is_binary(endpoint) ->
    Logger.warning("""
    SCRY_ENDPOINT is set, but SCRY_TOKEN is missing.
    Scry integration will be disabled.
    """)

  {endpoint, secret} when is_binary(endpoint) and is_binary(secret) ->
    endpoint = String.trim_trailing(endpoint, "/")
    url = System.get_env("SCRY_URL", endpoint)
    config :vik, scry: [endpoint: endpoint, secret: secret, url: url]

    unless System.get_env("SCRY_WEBHOOK") do
      System.put_env("SCRY_WEBHOOK", "#{endpoint}/webhook/#{secret}")
    end
end

env_path = System.get_env("ENV_PATH")
secrets_path = System.get_env("SECRETS_PATH", env_path)

if is_nil(env_path) and is_nil(secrets_path) do
  Logger.warning("""
  Both ENV_PATH and SECRETS_PATH are unset, `Vik.Env` will be disabled.
  """)
end

if is_nil(env_path) and not is_nil(secrets_path) do
  Logger.warning("""
  ENV_PATH is empty but SECRETS_PATH is set, `Vik.Env` will be disabled
  for plain values but not for secrets.
  """)
end

config :vik, Vik.Env, [env_path: env_path, secrets_path: secrets_path]

# ## Using releases
#
# If you use `mix release`, you need to explicitly enable the server
# by passing the PHX_SERVER=true when you start it:
#
#     PHX_SERVER=true bin/vik start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
if System.get_env("PHX_SERVER") do
  config :vik, VikWeb.Endpoint, server: true
end

if config_env() == :prod do
  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      For example: ecto://USER:PASS@HOST/DATABASE
      """

  maybe_ipv6 = if System.get_env("ECTO_IPV6") in ~w(true 1), do: [:inet6], else: []

  config :vik, Vik.Repo,
    # ssl: true,
    url: database_url,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "10"),
    socket_options: maybe_ipv6

  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want
  # to check this value into version control, so we use an environment
  # variable instead.
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  host = System.get_env("PHX_HOST") || "example.com"
  port = String.to_integer(System.get_env("PORT") || "4000")

  config :vik, VikWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      # See the documentation on https://hexdocs.pm/bandit/Bandit.html#t:options/0
      # for details about using IPv6 vs IPv4 and loopback vs public addresses.
      ip: {0, 0, 0, 0, 0, 0, 0, 0},
      port: port
    ],
    secret_key_base: secret_key_base
end
