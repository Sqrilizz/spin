defmodule Spin.Rooms.Room do
  use GenServer

  alias Spin.{Events, Repo}
  alias Spin.Events.{Event, Participant}

  @spin_jitter_spread 0.5
  @finish_delay_ms 400

  def start_link(event_id) do
    GenServer.start_link(__MODULE__, event_id, name: via(event_id))
  end

  @impl true
  def init(event_id) do
    {:ok, %{event_id: event_id, spin: nil}}
  end

  @impl true
  def handle_call(:snapshot, _from, state) do
    {:reply, public_spin(state.spin), state}
  end

  def handle_call({:spin, host_id}, _from, %{spin: nil} = state) do
    case build_spin(state.event_id, host_id) do
      {:ok, spin} ->
        Process.send_after(self(), :finish_spin, spin.duration_ms + @finish_delay_ms)
        Events.broadcast(state.event_id, {:spin_started, public_spin(spin)})
        {:reply, {:ok, public_spin(spin)}, %{state | spin: spin}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  def handle_call({:spin, _host_id}, _from, state) do
    {:reply, {:error, :spinning}, state}
  end

  @impl true
  def handle_info(:finish_spin, %{spin: nil} = state) do
    {:noreply, state}
  end

  def handle_info(:finish_spin, %{spin: spin} = state) do
    winner = persist_winner(state.event_id, spin)
    Events.broadcast(state.event_id, {:spin_finished, public_spin(spin), winner})
    {:noreply, %{state | spin: nil}}
  end

  defp build_spin(event_id, host_id) do
    with %Event{} = event <- Events.get_event(event_id),
         :ok <- authorize_host(event, host_id),
         participants when length(participants) >= 2 <- Events.list_participants(event) do
      winner_index = :rand.uniform(length(participants)) - 1
      winner = Enum.at(participants, winner_index)

      {:ok,
       %{
         id: :crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false),
         names: Enum.map(participants, & &1.display_name),
         winner_index: winner_index,
         winner_name: winner.display_name,
         winner_participant_id: winner.id,
         jitter: :rand.uniform() * @spin_jitter_spread - @spin_jitter_spread / 2,
         duration_ms: event.spin_duration,
         started_mono: System.monotonic_time(:millisecond)
       }}
    else
      nil -> {:error, :not_found}
      [] -> {:error, :not_enough_participants}
      [_] -> {:error, :not_enough_participants}
      {:error, reason} -> {:error, reason}
    end
  end

  defp authorize_host(%Event{host_id: event_host_id}, host_id)
       when event_host_id == host_id,
       do: :ok

  defp authorize_host(_event, _host_id), do: {:error, :forbidden}

  defp persist_winner(event_id, spin) do
    with %Event{} = event <- Events.get_event(event_id) do
      participant_id =
        case Repo.get(Participant, spin.winner_participant_id) do
          %Participant{id: id} -> id
          nil -> nil
        end

      case Events.record_winner(event, %{
             participant_id: participant_id,
             display_name: spin.winner_name
           }) do
        {:ok, winner} -> winner
        {:error, _changeset} -> nil
      end
    else
      nil -> nil
    end
  end

  defp public_spin(nil), do: nil

  defp public_spin(spin) do
    elapsed = System.monotonic_time(:millisecond) - spin.started_mono

    %{
      id: spin.id,
      names: spin.names,
      winner_index: spin.winner_index,
      winner_name: spin.winner_name,
      jitter: spin.jitter,
      duration: spin.duration_ms,
      remaining: max(0, spin.duration_ms - elapsed)
    }
  end

  defp via(event_id) do
    {:via, Registry, {Spin.Rooms.Registry, event_id}}
  end
end
