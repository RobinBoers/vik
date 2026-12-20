defmodule Vik.ValueNotDefined do
  @moduledoc """
  Raised when a value is not defined in `Vik.Env`.
  """
  defexception [:key, plug_status: 404]

  @impl true
  def exception(key) when is_binary(key) do
    %__MODULE__{key: key}
  end

  @impl true
  def message(%__MODULE__{} = exception),
    do: "Variable '#{exception.key}' was not defined."
end
