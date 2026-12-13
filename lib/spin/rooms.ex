defmodule Spin.Rooms do
  alias Spin.Rooms.Room

  @registry Spin.Rooms.Registry
  @supervisor Spin.Rooms.Supervisor

  def snapshot(event_id) do
    call(event_id, :snapshot)
  end

  def spin(event_id, host_id) do
    call(event_id, {:spin, host_id})
  end

  def stop(event_id) do
    case Registry.lookup(@registry, event_id) do
      [{pid, _}] -> DynamicSupervisor.terminate_child(@supervisor, pid)
      [] -> :ok
    end
  end

  defp call(event_id, message) do
    with {:ok, pid} <- ensure_room(event_id) do
      GenServer.call(pid, message, 15_000)
    end
  end

  defp ensure_room(event_id) do
    case Registry.lookup(@registry, event_id) do
      [{pid, _}] ->
        {:ok, pid}

      [] ->
        case DynamicSupervisor.start_child(@supervisor, {Room, event_id}) do
          {:ok, pid} -> {:ok, pid}
          {:error, {:already_started, pid}} -> {:ok, pid}
          {:error, reason} -> {:error, reason}
        end
    end
  end
end
