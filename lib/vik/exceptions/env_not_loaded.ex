defmodule Vik.EnvNotLoaded do
  @moduledoc """
  Raised when a value was requested but none were loaded in `Vik.Env`.
  """
  defexception [plug_status: 404]

  @type t :: %__MODULE__{}

  @impl true
  def message(%__MODULE__{}), do: "Environment is not loaded"
end
