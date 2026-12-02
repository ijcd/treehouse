defmodule Treehouse.Branch.AutoTest do
  use ExUnit.Case, async: false

  import Hammox
  import Treehouse.VcsFixtures

  alias Treehouse.Branch.Auto

  setup :verify_on_exit!
  setup do: on_exit(fn -> Application.delete_env(:treehouse, :system_adapter) end)

  test "jj branchspace uses the workspace name" do
    ws = jj_workspace!(jj_repo!(), "my-space")
    assert Auto.current(ws) == {:ok, "my-space"}
  end

  test "jj wins over git in a colocated repo" do
    assert Auto.current(jj_repo!()) == {:ok, "default"}
  end

  test "plain git repo uses the git branch" do
    assert Auto.current(git_repo!("topic")) == {:ok, "topic"}
  end

  test "neither jj nor git is a clear error" do
    dir = tmp_dir!()
    assert {:error, msg} = Auto.current(dir)
    assert msg =~ "no jj workspace or git branch in #{dir}"
  end

  test "jj errors inside a jj workspace do not fall back to git" do
    Application.put_env(:treehouse, :system_adapter, Treehouse.MockSystem)

    Treehouse.MockSystem
    |> expect(:cmd, fn "jj", _args, _opts -> {"/d\n", 0} end)
    |> expect(:cmd, fn "jj", _args, _opts -> {"Error: boom\n", 1} end)

    assert Auto.current("/d") == {:error, "Error: boom"}
  end
end
