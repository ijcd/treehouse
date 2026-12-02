defmodule Treehouse.VcsFixtures do
  @moduledoc """
  Throwaway git/jj repos under the system tmp dir — outside this checkout, so
  detection never sees the repo the tests run from.
  """

  import ExUnit.Assertions
  import ExUnit.Callbacks, only: [on_exit: 1]

  @git_config ["-c", "user.name=t", "-c", "user.email=t@example.com"]
  @jj_env [{"JJ_USER", "t"}, {"JJ_EMAIL", "t@example.com"}]

  @doc "Fresh empty dir, removed on test exit."
  def tmp_dir!(prefix \\ "vcs") do
    dir =
      Path.join(System.tmp_dir!(), "treehouse-#{prefix}-#{System.unique_integer([:positive])}")

    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)
    dir
  end

  @doc "Git repo with one commit on `branch`."
  def git_repo!(branch \\ "main") do
    dir = tmp_dir!("git")
    git!(dir, ["init", "-q", "-b", branch])
    git!(dir, ["commit", "-q", "--allow-empty", "-m", "init"])
    dir
  end

  @doc "Colocated jj repo (default workspace)."
  def jj_repo! do
    dir = tmp_dir!("jj")
    jj!(dir, ["git", "init", "--colocate"])
    dir
  end

  @doc "Adds jj workspace `name` to `repo`; returns its dir."
  def jj_workspace!(repo, name) do
    dir = Path.join(tmp_dir!("ws"), name)
    jj!(repo, ["workspace", "add", "--name", name, dir])
    dir
  end

  def git!(dir, args), do: run!("git", @git_config ++ args, cd: dir)
  def jj!(dir, args), do: run!("jj", args, cd: dir, env: @jj_env)

  defp run!(cmd, args, opts) do
    {out, status} = System.cmd(cmd, args, [stderr_to_stdout: true] ++ opts)
    assert status == 0, "#{cmd} #{Enum.join(args, " ")} failed: #{out}"
    out
  end
end
