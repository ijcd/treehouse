defmodule Treehouse.Branch.JjTest do
  use ExUnit.Case, async: false

  import Hammox
  import Treehouse.VcsFixtures

  alias Treehouse.Branch.Jj

  setup :verify_on_exit!
  setup do: on_exit(fn -> Application.delete_env(:treehouse, :system_adapter) end)

  describe "current/1 against real jj repos" do
    test "branchspace returns its workspace name" do
      ws = jj_workspace!(jj_repo!(), "feature-ws")
      assert Jj.current(ws) == {:ok, "feature-ws"}
    end

    test "colocated default workspace returns default" do
      assert Jj.current(jj_repo!()) == {:ok, "default"}
    end

    test "nested subdir resolves to its workspace" do
      ws = jj_workspace!(jj_repo!(), "nested-ws")
      sub = Path.join([ws, "a", "b"])
      File.mkdir_p!(sub)

      assert Jj.current(sub) == {:ok, "nested-ws"}
    end

    test "workspaces on the same commit stay distinct" do
      repo = jj_repo!()
      one = jj_workspace!(repo, "one")
      two = jj_workspace!(repo, "two")
      jj!(two, ["edit", "-r", "one@"])

      assert Jj.current(one) == {:ok, "one"}
      assert Jj.current(two) == {:ok, "two"}
    end

    test "plain git repo is not jj" do
      assert Jj.current(git_repo!()) == {:error, :not_jj}
    end

    test "non-repo dir is not jj" do
      assert Jj.current(tmp_dir!()) == {:error, :not_jj}
    end
  end

  describe "current/1 with mocked commands" do
    setup do
      Application.put_env(:treehouse, :system_adapter, Treehouse.MockSystem)
      :ok
    end

    test "jj not installed is not jj" do
      expect(Treehouse.MockSystem, :cmd, fn "jj", _args, _opts ->
        {"jj: command not found", 127}
      end)

      assert Jj.current("/d") == {:error, :not_jj}
    end

    test "workspace list failure is reported" do
      Treehouse.MockSystem
      |> expect(:cmd, fn "jj", _args, cd: "/d", stderr_to_stdout: true -> {"/d\n", 0} end)
      |> expect(:cmd, fn "jj", _args, _opts -> {"Error: boom\n", 1} end)

      assert Jj.current("/d") == {:error, "Error: boom"}
    end
  end

  describe "select_workspace/2" do
    @listing "default\t/repo\nfeat\t/ws/feat\n"

    test "matches by root" do
      assert Jj.select_workspace(@listing, "/ws/feat") == {:ok, "feat"}
      assert Jj.select_workspace(@listing, "/repo") == {:ok, "default"}
    end

    test "no matching root" do
      assert Jj.select_workspace(@listing, "/other") ==
               {:error, "no jj workspace with root /other"}
    end
  end
end
