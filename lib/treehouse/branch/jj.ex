defmodule Treehouse.Branch.Jj do
  @moduledoc """
  Branch adapter that uses the jj (jujutsu) workspace name.

  Each jj workspace (branchspace) gets its own name, so every workspace maps to
  its own hostname. The current workspace is found by root path, not by commit:
  several workspaces can sit on the same commit.

  Returns `{:error, :not_jj}` when `path` is not inside a jj workspace (or jj is
  not installed), so callers can fall back to another adapter.
  """

  @behaviour Treehouse.Branch

  # --ignore-working-copy: read-only, no snapshot (fast, no writes to the repo)
  # --quiet: keep warnings/hints out of the parsed output
  @global_args ["--ignore-working-copy", "--quiet", "--color", "never"]
  @list_template ~S|name ++ "\t" ++ root ++ "\n"|

  @impl true
  def current(path \\ nil) do
    dir = path || File.cwd!()

    case jj(["workspace", "root"], dir) do
      {root, 0} -> dir |> list_workspaces() |> select(String.trim(root))
      {_error, _} -> {:error, :not_jj}
    end
  end

  defp list_workspaces(dir), do: jj(["workspace", "list", "-T", @list_template], dir)

  defp select({listing, 0}, root), do: select_workspace(listing, root)
  defp select({error, _}, _root), do: {:error, String.trim(error)}

  defp jj(args, dir) do
    Treehouse.System.cmd("jj", @global_args ++ args, cd: dir, stderr_to_stdout: true)
  end

  @doc """
  Picks the workspace whose root is `root` from `name<TAB>root` lines.
  """
  @spec select_workspace(String.t(), String.t()) :: {:ok, String.t()} | {:error, String.t()}
  def select_workspace(listing, root) do
    listing
    |> String.split("\n", trim: true)
    |> Enum.map(&String.split(&1, "\t", parts: 2))
    |> Enum.find_value({:error, "no jj workspace with root #{root}"}, fn
      [name, ^root] -> {:ok, name}
      _ -> nil
    end)
  end
end
