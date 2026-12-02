defmodule Treehouse.BranchTest do
  use ExUnit.Case, async: false

  import Treehouse.VcsFixtures

  alias Treehouse.Branch

  # File.cd!/2 changes the VM-wide cwd — hence async: false.
  describe "current/0 defaults to cwd" do
    test "Branch.current/0 uses the default adapter on cwd" do
      ws = jj_workspace!(jj_repo!(), "cwd-ws")
      assert File.cd!(ws, &Branch.current/0) == {:ok, "cwd-ws"}
    end

    test "Git.current/0" do
      assert File.cd!(git_repo!("cwd-branch"), &Treehouse.Branch.Git.current/0) ==
               {:ok, "cwd-branch"}
    end

    test "Jj.current/0" do
      assert File.cd!(jj_repo!(), &Treehouse.Branch.Jj.current/0) == {:ok, "default"}
    end

    test "Auto.current/0" do
      assert File.cd!(git_repo!("auto-cwd"), &Treehouse.Branch.Auto.current/0) ==
               {:ok, "auto-cwd"}
    end
  end

  describe "current/1 with path" do
    test "returns branch for given path" do
      assert Branch.current(git_repo!("by-path")) == {:ok, "by-path"}
    end

    test "returns error outside any repo" do
      assert {:error, _} = Branch.current(tmp_dir!())
    end
  end

  describe "adapter/0" do
    test "defaults to Auto" do
      assert Branch.adapter() == Treehouse.Branch.Auto
    end
  end

  describe "sanitize/1" do
    test "passes through simple branch names" do
      assert Branch.sanitize("main") == "main"
      assert Branch.sanitize("feature") == "feature"
    end

    test "replaces slashes with dashes" do
      assert Branch.sanitize("feature/new-thing") == "feature-new-thing"
      assert Branch.sanitize("user/feature/sub") == "user-feature-sub"
    end

    test "removes special characters" do
      assert Branch.sanitize("feature@thing") == "featurething"
      assert Branch.sanitize("feature#123") == "feature123"
    end

    test "handles underscores" do
      assert Branch.sanitize("feature_name") == "feature-name"
    end

    test "lowercases everything" do
      assert Branch.sanitize("Feature-Name") == "feature-name"
      assert Branch.sanitize("MAIN") == "main"
    end

    test "collapses multiple dashes" do
      assert Branch.sanitize("feature--name") == "feature-name"
      assert Branch.sanitize("a---b") == "a-b"
    end

    test "trims leading/trailing dashes" do
      assert Branch.sanitize("-feature-") == "feature"
      assert Branch.sanitize("--name--") == "name"
    end

    test "handles complex branch names" do
      assert Branch.sanitize("ijcd/feature/add-new-thing_v2") == "ijcd-feature-add-new-thing-v2"
    end

    test "preserves short names unchanged" do
      short = "short-branch"
      assert Branch.sanitize(short) == short
    end

    test "truncates long names with hash suffix" do
      long = String.duplicate("a", 100)
      result = Branch.sanitize(long)
      assert byte_size(result) <= 63
      # Should have hash suffix
      assert result =~ ~r/-[a-f0-9]{8}$/
    end

    test "different long names produce different hashes" do
      long1 = String.duplicate("a", 100)
      long2 = String.duplicate("b", 100)
      assert Branch.sanitize(long1) != Branch.sanitize(long2)
    end

    test "exactly 63 char name is unchanged" do
      exact = String.duplicate("a", 63)
      assert Branch.sanitize(exact) == exact
    end
  end

  describe "hostname/2" do
    test "creates hostname from project and branch" do
      assert Branch.hostname("myapp", "main") == "main.myapp.local"
      assert Branch.hostname("myapp", "feature-branch") == "feature-branch.myapp.local"
    end

    test "sanitizes both project and branch" do
      assert Branch.hostname("MyApp", "Feature/Branch") == "feature-branch.myapp.local"
    end

    test "uses configured domain" do
      assert Branch.hostname("myapp", "main", domain: "dev") == "main.myapp.dev"
    end
  end
end
