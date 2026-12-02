defmodule Treehouse.SystemTest do
  use ExUnit.Case, async: true

  alias Treehouse.System.Native

  describe "Treehouse.System" do
    test "adapter/0 returns Native by default" do
      assert Treehouse.System.adapter() == Native
    end

    test "find_executable/1 delegates to adapter" do
      # Uses the real native adapter
      assert Treehouse.System.find_executable("ls") =~ "ls"
    end

    test "cmd/3 delegates to adapter" do
      assert Treehouse.System.cmd("echo", ["hi"]) == {"hi\n", 0}
    end
  end

  describe "Treehouse.System.Native" do
    test "find_executable/1 finds existing command" do
      path = Native.find_executable("ls")
      assert is_binary(path)
      assert path =~ "ls"
    end

    test "find_executable/1 returns nil for missing command" do
      assert Native.find_executable("nonexistent_command_xyz") == nil
    end

    test "cmd/3 runs the command with opts" do
      assert Native.cmd("sh", ["-c", "echo err >&2"], stderr_to_stdout: true) ==
               {"err\n", 0}
    end

    test "cmd/3 returns 127 for missing command instead of raising" do
      assert Native.cmd("nonexistent_command_xyz", [], []) ==
               {"nonexistent_command_xyz: command not found", 127}
    end
  end
end
