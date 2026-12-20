defmodule Vik.EnvNotLoaded do
  @moduledoc """
  Raised when a value was requested but none were loaded in `Vik.Env`.
  """
  defexception [plug_status: 404]

  @impl true
  def message(%__MODULE__{}), do: "Environment is not loaded"
end
