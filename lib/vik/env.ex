defmodule Vik.Env do
  @moduledoc """
  Gives Shards access to configuration and secrets from dotenv files.

      Vik.Env.get_value("REGION", "eu-west")
      Vik.Env.fetch_secret!("SMTP_PASSWORD")

  Files are read on every call, so changes apply without a reboot.

  This module does *not* provide access to the system environment,
  use `System.get_env` and `System.fetch_env` for that instead.

  ## Configuration

  - `ENV_PATH`: path to the file with plain values, used by
    `get_value/2`, `fetch_value/1` and `fetch_value!/1`.

  - `SECRETS_PATH`: path to the file with secrets, used by
    `get_secret/2`, `fetch_secret/1` and `fetch_secret!/1`.

  If `SECRETS_PATH` is unset, it falls back to `ENV_PATH`. If neither is
  set, the functions in this module will return `Vik.EnvNotLoaded`.
  """
  use Try

  @typedoc """
  Case-sensitive variable key.
  """
  @type key :: atom() | String.t()

  @type value :: String.t()
  @type secret :: String.t()

  @spec get_value(key()) :: value() | nil
  @spec get_value(key(), default) :: value() | default when default: term()
  def get_value(key, default \\ nil) do
    case fetch_value(key) do
      {:ok, value} -> value
      {:error, %Vik.ValueNotDefined{}} -> default
      {:error, e} -> raise e
    end
  end

  @spec fetch_value!(key()) :: value()
  def fetch_value!(key) do
    case fetch_value(key) do
      {:ok, value} -> value
      {:error, e} -> raise e
    end
  end

  @spec get_secret(key()) :: secret() | nil
  @spec get_secret(key(), default) :: secret() | default when default: term()
  def get_secret(key, default \\ nil) do
    case fetch_secret(key) do
      {:ok, value} -> value
      {:error, %Vik.SecretNotDefined{}} -> default
      {:error, e} -> raise e
    end
  end

  @spec fetch_secret!(key()) :: secret()
  def fetch_secret!(key) do
    case fetch_secret(key) do
      {:ok, value} -> value
      {:error, e} -> raise e
    end
  end

  @spec fetch_value(key()) :: {:ok, value()}
    | {:error, Vik.EnvNotLoaded.t() | Vik.SecretNotDefined.t()}

  def fetch_value(key) when is_atom(key) do
    key |> Atom.to_string() |> fetch_value()
  end

  def fetch_value(key) do
    config = Application.get_env(:vik, __MODULE__)
    data = try load_env(config[:env_path])

    case Vik.DotEnv.parse(data) do
      %{^key => value} -> {:ok, value}
      _ -> {:error, %Vik.ValueNotDefined{key: key}}
    end
  end

  @spec fetch_secret(key()) :: {:ok, secret()}
    | {:error, Vik.EnvNotLoaded.t() | Vik.SecretNotDefined.t()}

  def fetch_secret(key) when is_atom(key) do
    key |> Atom.to_string() |> fetch_secret()
  end

  def fetch_secret(key) do
    config = Application.get_env(:vik, __MODULE__)
    data = try load_env(config[:secrets_path])

    case Vik.DotEnv.parse(data) do
      %{^key => value} -> {:ok, value}
      _ -> {:error, %Vik.SecretNotDefined{key: key}}
    end
  end

  defp load_env(path) do
    if path do
      with {:error, _} <- File.read(path) do
        {:error, %Vik.EnvNotLoaded{}}
      end
    else
      {:error, %Vik.EnvNotLoaded{}}
    end
  end
end