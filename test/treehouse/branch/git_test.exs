defmodule Treehouse.Branch.GitTest do
  use ExUnit.Case, async: true

  import Treehouse.VcsFixtures

  alias Treehouse.Branch.Git

  describe "current/1" do
    test "returns the checked-out branch" do
      assert Git.current(git_repo!("feature/x")) == {:ok, "feature/x"}
    end

    test "detached HEAD is an error, not the literal HEAD" do
      dir = git_repo!()
      git!(dir, ["checkout", "-q", "--detach"])

      assert Git.current(dir) == {:error, "detached HEAD in #{dir}"}
    end

    test "non-git dir is an error" do
      assert {:error, msg} = Git.current(tmp_dir!())
      assert msg =~ "not a git repository"
    end
  end

  describe "parse/2" do
    test "branch name" do
      assert Git.parse({"main\n", 0}, "/d") == {:ok, "main"}
    end

    test "detached HEAD" do
      assert Git.parse({"HEAD\n", 0}, "/d") == {:error, "detached HEAD in /d"}
    end

    test "command failure" do
      assert Git.parse({"fatal: nope\n", 128}, "/d") == {:error, "fatal: nope"}
    end
  end
end
