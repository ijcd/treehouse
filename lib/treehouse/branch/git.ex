defmodule Treehouse.Branch.Git do
  @moduledoc """
  Branch adapter that uses the git command.

  Detached HEAD is an error — `git rev-parse --abbrev-ref HEAD` prints the literal
  `HEAD`, which would collapse every detached checkout onto one hostname.
  """

  @behaviour Treehouse.Branch

  @impl true
  def current(path \\ nil) do
    dir = path || File.cwd!()

    Treehouse.System.cmd("git", ["rev-parse", "--abbrev-ref", "HEAD"],
      cd: dir,
      stderr_to_stdout: true
    )
    |> parse(dir)
  end

  @doc """
  Interprets `git rev-parse --abbrev-ref HEAD` output for `dir`.
  """
  @spec parse({String.t(), non_neg_integer()}, String.t()) ::
          {:ok, String.t()} | {:error, String.t()}
  def parse({output, status}, dir) do
    case {String.trim(output), status} do
      {"HEAD", 0} -> {:error, "detached HEAD in #{dir}"}
      {branch, 0} -> {:ok, branch}
      {error, _} -> {:error, error}
    end
  end
end
