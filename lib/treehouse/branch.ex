defmodule Treehouse.Branch do
  @moduledoc """
  Branch/context detection and name sanitization.

  Default adapter (`Treehouse.Branch.Auto`) uses the jj workspace name inside a
  jj repo, else the git branch. Swap via `config :treehouse, :branch_adapter`.
  """

  @doc """
  Returns the current branch/context name.
  """
  @callback current(path :: String.t() | nil) :: {:ok, String.t()} | {:error, term()}

  @doc """
  Returns the configured adapter module.
  """
  def adapter do
    Application.get_env(:treehouse, :branch_adapter, __MODULE__.Auto)
  end

  @doc """
  Returns the current branch name.
  Uses cwd if no path specified.

  Delegates to configured adapter (default: jj, then git).
  """
  @spec current(String.t() | nil) :: {:ok, String.t()} | {:error, String.t()}
  def current(path \\ nil) do
    adapter().current(path)
  end

  @max_label_length 63

  @doc """
  Sanitizes a branch name for use in hostnames.

  - Lowercases everything
  - Replaces slashes and underscores with dashes
  - Removes non-alphanumeric characters (except dashes)
  - Collapses multiple dashes
  - Trims leading/trailing dashes
  - Truncates to 63 chars (DNS label limit), adding hash suffix if needed
  """
  @spec sanitize(String.t()) :: String.t()
  def sanitize(branch) do
    clean =
      branch
      |> String.downcase()
      |> String.replace(~r"[/_]", "-")
      |> String.replace(~r"[^a-z0-9-]", "")
      |> String.replace(~r"-+", "-")
      |> String.trim("-")

    truncate_with_hash(clean)
  end

  defp truncate_with_hash(name) when byte_size(name) <= @max_label_length, do: name

  defp truncate_with_hash(name) do
    # 8 char hash suffix + dash = 9 chars reserved
    prefix_len = @max_label_length - 9
    prefix = name |> String.slice(0, prefix_len) |> String.trim_trailing("-")
    hash = :crypto.hash(:md5, name) |> Base.encode16(case: :lower) |> String.slice(0, 8)
    "#{prefix}-#{hash}"
  end

  @doc """
  Creates a hostname from a project and branch name.

  Format: `branch.project.domain` (e.g., `main.treehouse.local`)

  ## Options
    - `:domain` - domain suffix (default: from config or "local")
  """
  @spec hostname(String.t(), String.t(), keyword()) :: String.t()
  def hostname(project, branch, opts \\ []) do
    sanitized_branch = sanitize(branch)
    sanitized_project = Treehouse.Project.sanitize(project)
    "#{sanitized_branch}.#{sanitized_project}.#{Treehouse.Config.domain(opts)}"
  end
end
