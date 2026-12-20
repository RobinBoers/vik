defmodule Vik.DotEnv do
  @moduledoc false

  @doc """
  Loads and merges environment files. Returns a map of environment variables.

  Files are processed in order, with later files overriding earlier ones.
  Non-existent files are skipped.
  """
  @spec load([Path.t()]) :: %{String.t() => String.t()}
  def load(paths) do
    paths
    |> Enum.filter(&File.exists?/1)
    |> Enum.map(&File.read!/1)
    |> Enum.map(&parse/1)
    |> Enum.reduce(%{}, &Map.merge(&2, &1))
  end

  # Stolen from Dotenv, see
  # https://github.com/avdi/dotenv_elixir/blob/master/lib/dotenv.ex

  @quotes_pattern ~r/^(['"])(.*)\1$/
  @pattern ~r/
    \A
    (?:export\s+)?    # optional export
    ([\w\.]+)         # key
    (?:\s*=\s*|:\s+?) # separator
    (                 # optional value begin
      '(?:\'|[^'])*?' #   single quoted value
      |               #   or
      "(?:\"|[^"])*?" #   double quoted value
      |               #   or
      [^#\n]+?        #   unquoted value
    )?                # value end
    (?:\s*\#.*)?      # optional comment
    \z
    /x

  # https://regex101.com/r/XrvCwE/1
  @env_expand_pattern ~r/
    (?:^|[^\\])                           # prevent to expand \\$
    (                                     # get variable key pattern
      \$                                  #
      (?:                                 #
        ([A-Z0-9_]*[A-Z_]+[A-Z0-9_]*)     # get variable key
        |                                 #
        (?:                               #
          {([A-Z0-9_]*[A-Z_]+[A-Z0-9_]*)} # get variable key between {}
        )                                 #
      )                                   #
    )                                     #
    /x

  @doc """
  Parses the contents of a dotenv file into a map.
  """
  @spec parse(String.t()) :: %{String.t() => String.t()}
  def parse(contents) do
    values = String.split(contents, "\n")

    values
    |> Enum.flat_map(&Regex.scan(@pattern, &1))
    |> trim_quotes_from_values()
    |> Enum.reduce([], &expand_env/2)
    |> Enum.reduce(Map.new(), &collect_into_map/2)
    |> Map.new()
  end

  defp collect_into_map([_whole, k, v], env), do: Map.put(env, k, v)
  defp collect_into_map([_whole, _k], env), do: env

  defp trim_quotes_from_values(values) do
    Enum.map(values, fn values -> Enum.map(values, &trim_quotes/1) end)
  end

  defp trim_quotes(value) do
    String.replace(value, @quotes_pattern, "\\2")
  end

  # without value
  defp expand_env([_whole, _k], acc), do: acc

  defp expand_env([whole, k, v], acc) do
    matches = Regex.scan(@env_expand_pattern, v)

    new_value =
      if Enum.empty?(matches) do
        v
      else
        Enum.reduce(matches, v, fn [_whole, pattern | keys], v -> replace_env(v, pattern, keys, acc) end)
      end

    acc ++ [[whole, k, new_value]]
  end

  defp replace_env(value, pattern, ["" | keys], env), do: replace_env(value, pattern, keys, env)
  defp replace_env(value, pattern, [key | _], env), do: replace_env(value, pattern, key, env)

  defp replace_env(value, pattern, key, env) when is_map(env) do
    new_value = Map.get(env, key, "")

    pattern
    |> Regex.escape()
    |> Regex.compile!()
    |> Regex.replace(value, new_value)
  end

  defp replace_env(value, pattern, key, acc) when is_list(acc) do
    values = Enum.reduce(acc, Map.new(), &collect_into_map/2)
    replace_env(value, pattern, key, Map.new(values))
  end
end
