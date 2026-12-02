defmodule Treehouse.System.Native do
  @moduledoc """
  Native System adapter using Elixir's System module.
  """

  @behaviour Treehouse.System

  @impl true
  def find_executable(cmd) do
    System.find_executable(cmd)
  end

  @impl true
  def cmd(command, args, opts) do
    case System.find_executable(command) do
      nil -> {"#{command}: command not found", 127}
      exe -> System.cmd(exe, args, opts)
    end
  end
end
