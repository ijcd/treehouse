defmodule Treehouse.Branch.Auto do
  @moduledoc """
  Default branch adapter: jj workspace name, else git branch.

  jj wins over git so colocated repos (where jj leaves git on a detached HEAD)
  report the workspace name.
  """

  @behaviour Treehouse.Branch

  alias Treehouse.Branch.{Git, Jj}

  @impl true
  def current(path \\ nil) do
    dir = path || File.cwd!()

    case Jj.current(dir) do
      {:error, :not_jj} -> git(dir)
      result -> result
    end
  end

  defp git(dir) do
    case Git.current(dir) do
      {:ok, branch} -> {:ok, branch}
      {:error, reason} -> {:error, "no jj workspace or git branch in #{dir}: #{reason}"}
    end
  end
end
