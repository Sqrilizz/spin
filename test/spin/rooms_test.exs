defmodule Spin.RoomsTest do
  use Spin.DataCase, async: false

  import Spin.AccountsFixtures
  import Spin.EventsFixtures

  alias Spin.{Events, Rooms}
  alias Spin.Events.Winner

  setup do
    host = user_fixture()
    event = event_fixture(host)
    Events.subscribe(event.id)
    players = [participant_fixture(event), participant_fixture(event)]
    on_exit(fn -> Rooms.stop(event.id) end)

    {:ok, host: host, event: event, players: players}
  end

  test "spins and persists a winner", %{host: host, event: event, players: players} do
    assert {:ok, payload} = Rooms.spin(event.id, host.id)
    assert_receive {:spin_started, broadcast}, 1_000
    assert broadcast.id == payload.id
    assert payload.winner_name in Enum.map(players, & &1.display_name)
    assert payload.remaining > 0
    assert payload.remaining <= payload.duration

    room = Registry.lookup(Spin.Rooms.Registry, event.id)
    assert [{pid, _value}] = room

    assert Rooms.snapshot(event.id).id == payload.id

    send(pid, :finish_spin)
    assert_receive {:spin_finished, finished, %Winner{} = winner}, 1_000
    assert finished.id == payload.id
    assert winner.display_name == payload.winner_name
    assert Rooms.snapshot(event.id) == nil
    assert Events.latest_winner(event).id == winner.id
  end

  test "requires at least two players", %{host: host} do
    event = event_fixture(host, %{"title" => "Lonely wheel"})
    participant_fixture(event)
    assert {:error, :not_enough_participants} = Rooms.spin(event.id, host.id)
  end

  test "only the host can spin", %{event: event} do
    other = user_fixture()
    assert {:error, :forbidden} = Rooms.spin(event.id, other.id)
  end

  test "rejects concurrent spins", %{host: host, event: event} do
    assert {:ok, _payload} = Rooms.spin(event.id, host.id)
    assert {:error, :spinning} = Rooms.spin(event.id, host.id)

    [{pid, _value}] = Registry.lookup(Spin.Rooms.Registry, event.id)
    send(pid, :finish_spin)
    assert_receive {:spin_finished, _payload, %Winner{}}, 1_000
  end

  test "returns nil when no spin is active", %{event: event} do
    assert Rooms.snapshot(event.id) == nil
  end
end
