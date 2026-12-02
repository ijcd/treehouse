defmodule Treehouse.MdnsTest do
  use ExUnit.Case, async: false

  import Hammox

  alias Treehouse.Mdns

  setup :verify_on_exit!

  describe "DnsSd.build_command/4" do
    test "builds dns-sd proxy command for hostname resolution" do
      {cmd, args} = Mdns.DnsSd.build_command("my-branch", "127.0.0.42", 4000)
      assert cmd == "dns-sd"
      assert "-P" in args
      assert "my-branch" in args
      assert "_http._tcp" in args
      assert "local" in args
      assert "4000" in args
      # hostname
      assert "my-branch.local" in args
      # IP for A record
      assert "127.0.0.42" in args
    end

    test "uses custom service type" do
      {_cmd, args} =
        Mdns.DnsSd.build_command("branch", "127.0.0.10", 4000, service_type: "_https._tcp")

      assert "_https._tcp" in args
    end

    test "uses custom domain" do
      {_cmd, args} = Mdns.DnsSd.build_command("branch", "127.0.0.10", 4000, domain: "dev")
      assert "dev" in args
      # hostname uses custom domain
      assert "branch.dev" in args
    end
  end

  describe "register/4" do
    @tag :integration
    test "starts dns-sd process" do
      {:ok, pid} = Mdns.register("test-branch-#{:rand.uniform(1000)}", "127.0.0.42", 4000)
      assert Process.alive?(pid)
      Mdns.unregister(pid)
      refute Process.alive?(pid)
    end
  end

  describe "unregister/1" do
    @tag :integration
    test "stops the dns-sd process" do
      {:ok, pid} = Mdns.register("test-#{:rand.uniform(1000)}", "127.0.0.42", 4000)
      assert :ok = Mdns.unregister(pid)
      Process.sleep(50)
      refute Process.alive?(pid)
    end
  end

  describe "DnsSd monitor_port with mocked system" do
    setup do
      # Set mock adapter for this test
      Application.put_env(:treehouse, :system_adapter, Treehouse.MockSystem)
      # Set Hammox to global mode so spawned processes can use the mock
      Hammox.set_mox_global()

      on_exit(fn ->
        Application.delete_env(:treehouse, :system_adapter)
      end)

      :ok
    end

    test "handles port data and exit_status messages" do
      # Mock find_executable to return echo, which outputs data and exits
      Hammox.stub(Treehouse.MockSystem, :find_executable, fn "dns-sd" ->
        "/bin/echo"
      end)

      {:ok, pid} = Treehouse.Mdns.DnsSd.register("mock-test", "127.0.0.1", 4000)
      assert is_pid(pid)

      # Wait for echo to output and exit, triggering both receive branches
      Process.sleep(150)

      # Monitor should have processed exit_status and terminated
      refute Process.alive?(pid)
    end

    test "handles immediate exit" do
      # Mock to return /usr/bin/true which exits immediately with status 0
      Hammox.stub(Treehouse.MockSystem, :find_executable, fn "dns-sd" ->
        "/usr/bin/true"
      end)

      {:ok, pid} = Treehouse.Mdns.DnsSd.register("exit-test", "127.0.0.1", 4000)
      assert is_pid(pid)

      Process.sleep(150)
      refute Process.alive?(pid)
    end
  end

  describe "DnsSd child lifecycle (fake dns-sd that never exits, like the real one)" do
    setup do
      dir = Path.join(System.tmp_dir!(), "treehouse-dnssd-#{System.unique_integer([:positive])}")
      File.mkdir_p!(dir)
      fake = Path.join(dir, "dns-sd")
      # Like dns-sd: never exits, writes nothing after start, holds its inherited stderr.
      # `tail -f "$0"` keeps this dir in argv so pgrep can find it.
      File.write!(fake, ~s|#!/bin/sh\necho noise >&2\nexec tail -f "$0" >/dev/null\n|)
      File.chmod!(fake, 0o755)

      on_exit(fn ->
        System.cmd("pkill", ["-f", dir])
        File.rm_rf!(dir)
      end)

      %{dir: dir, fake: fake}
    end

    test "unregister/1 stops the OS process", %{dir: dir, fake: fake} do
      Application.put_env(:treehouse, :system_adapter, Treehouse.MockSystem)
      Hammox.set_mox_global()
      on_exit(fn -> Application.delete_env(:treehouse, :system_adapter) end)
      Hammox.stub(Treehouse.MockSystem, :find_executable, fn "dns-sd" -> fake end)

      {:ok, pid} = Treehouse.Mdns.DnsSd.register("life", "127.0.0.1", 4000)
      assert eventually(fn -> os_running?(dir) end)

      :ok = Treehouse.Mdns.unregister(pid)
      assert eventually(fn -> not os_running?(dir) end)
    end

    test "a BEAM that registers and exits leaves no child and no open pipe", %{dir: dir} do
      ebin = Treehouse.Mdns.DnsSd |> :code.which() |> to_string() |> Path.dirname()

      code =
        ~s|{:ok, _} = Treehouse.Mdns.DnsSd.register("e2e", "127.0.0.1", 4000); Process.sleep(300)|

      elixir = System.find_executable("elixir")
      env = [{"PATH", dir <> ":" <> System.get_env("PATH")}]

      # `| cat` only returns once every holder of the pipe (incl. a leaked child) is gone
      task =
        Task.async(fn ->
          System.cmd("sh", ["-c", ~s|"$0" -pa "$1" -e "$2" 2>&1 \| cat|, elixir, ebin, code],
            env: env
          )
        end)

      assert {:ok, {output, 0}} = Task.yield(task, 10_000) || Task.shutdown(task, :brutal_kill)
      refute output =~ "noise", "dns-sd stderr leaked into the caller's stderr"
      assert eventually(fn -> not os_running?(dir) end)
    end
  end

  defp os_running?(marker), do: match?({_, 0}, System.cmd("pgrep", ["-f", marker]))

  defp eventually(fun, tries \\ 50) do
    cond do
      fun.() -> true
      tries == 0 -> false
      true -> Process.sleep(100) && eventually(fun, tries - 1)
    end
  end
end
