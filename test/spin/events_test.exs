defmodule Spin.EventsTest do
  use Spin.DataCase, async: true

  import Spin.AccountsFixtures
  import Spin.EventsFixtures

  alias Spin.{Events, Names}
  alias Spin.Events.Event

  setup do
    host = user_fixture()
    {:ok, host: host, event: event_fixture(host)}
  end

  test "creates an event with a unique code", %{host: host} do
    assert {:ok, event} = Events.create_event(host, %{"title" => "Friday spin"})
    assert String.length(event.code) == 6
    assert event.code == String.upcase(event.code)
    assert event.registration_open
    assert event.allow_rename
    assert event.spin_duration == 6_000
  end

  test "rejects invalid titles and spin durations", %{host: host, event: event} do
    assert {:error, changeset} = Events.create_event(host, %{"title" => "x"})
    assert errors_on(changeset)[:title]

    assert {:error, changeset} = Events.update_event(event, %{spin_duration: 500})
    assert errors_on(changeset)[:spin_duration]
  end

  test "lists wheels joined by a user", %{event: event} do
    user = user_fixture()
    other_event = event_fixture(user_fixture(), %{"title" => "Other wheel"})
    participant = participant_fixture(event, user)

    assert [%Event{id: id}] = Events.list_joined_events(user.id)
    assert id == event.id
    refute Enum.any?(Events.list_joined_events(user.id), &(&1.id == other_event.id))
    assert participant.user_id == user.id
  end

  test "reports account stats", %{} do
    host = user_fixture()
    player = user_fixture()
    hosted = event_fixture(host, %{"title" => "Hosted wheel"})
    participant = participant_fixture(hosted, player)

    assert {:ok, _winner} =
             Events.record_winner(hosted, %{
               participant_id: participant.id,
               display_name: participant.display_name
             })

    assert %{hosted: 1, joined: 0, wins: 0} = Events.user_stats(host.id)
    assert %{hosted: 0, joined: 1, wins: 1} = Events.user_stats(player.id)
  end

  test "finds an event by code case-insensitively", %{event: event} do
    assert %Event{id: id} = Events.get_event_by_code(String.downcase(event.code))
    assert id == event.id
    assert Events.get_event_by_code("NOPE00") == nil
  end

  test "joins with a valid display name", %{event: event} do
    user = user_fixture()
    display_name = "player#{System.unique_integer([:positive])}"

    assert {:ok, participant} = Events.join_event(event, user, %{display_name: display_name})
    assert participant.display_name == display_name
    assert participant.user_id == user.id
    assert Events.count_participants(event) == 1
  end

  test "host cannot join its own wheel", %{event: event, host: host} do
    assert {:error, :host} = Events.join_event(event, host, %{display_name: "Hosty"})
  end

  test "joins as a guest with a guest key", %{event: event} do
    guest_key = Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)
    name = "guest#{System.unique_integer([:positive])}"

    assert {:ok, participant} = Events.join_event(event, guest_key, %{display_name: name})
    assert participant.user_id == nil
    assert participant.guest_key == guest_key

    assert {:error, :already_joined} =
             Events.join_event(event, guest_key, %{display_name: "Other"})
  end

  test "one player per account per event", %{event: event} do
    user = user_fixture()
    name = "player#{System.unique_integer([:positive])}"

    assert {:ok, _} = Events.join_event(event, user, %{display_name: name})
    assert {:error, :already_joined} = Events.join_event(event, user, %{display_name: "Other"})
  end

  test "display names are unique case-insensitively", %{event: event} do
    first = user_fixture()
    second = user_fixture()

    assert {:ok, _} = Events.join_event(event, first, %{display_name: "Steve"})
    assert {:error, :name_taken} = Events.join_event(event, second, %{display_name: "steve"})
  end

  test "rejects names that fail validation or the filter", %{event: event} do
    user = user_fixture()

    assert {:error, %Ecto.Changeset{}} = Events.join_event(event, user, %{display_name: "ab"})
    assert {:error, %Ecto.Changeset{}} = Events.join_event(event, user, %{display_name: "sh1t"})
    assert {:error, %Ecto.Changeset{}} = Events.join_event(event, user, %{display_name: "имя"})
  end

  test "blocks joins when registration is closed", %{event: event} do
    {:ok, event} = Events.update_event(event, %{registration_open: false})

    assert {:error, :closed} =
             Events.join_event(event, user_fixture(), %{display_name: "lateplayer"})
  end

  test "renames only when allowed", %{event: event} do
    user = user_fixture()
    old_name = "player#{System.unique_integer([:positive])}"
    {:ok, participant} = Events.join_event(event, user, %{display_name: old_name})

    assert {:ok, renamed} =
             Events.rename_participant(event, participant, %{display_name: "Renamed"})

    assert renamed.display_name == "Renamed"

    {:ok, locked} = Events.update_event(event, %{allow_rename: false})

    assert {:error, :rename_closed} =
             Events.rename_participant(locked, renamed, %{display_name: "Nope"})
  end

  test "kicks and clears participants", %{event: event} do
    player = participant_fixture(event)
    assert Events.count_participants(event) == 1

    assert {:ok, _} = Events.kick_participant(event, player.id)
    assert Events.count_participants(event) == 0

    participant_fixture(event)
    participant_fixture(event)
    assert {:ok, 2} = Events.clear_participants(event)
    assert Events.count_participants(event) == 0
  end

  test "records winners and returns the latest", %{event: event} do
    participant = participant_fixture(event)

    assert {:ok, winner} =
             Events.record_winner(event, %{
               participant_id: participant.id,
               display_name: participant.display_name
             })

    assert Events.latest_winner(event).id == winner.id
    assert length(Events.list_winners(event)) == 1
    assert Events.latest_winners([event.id])[event.id].id == winner.id
  end

  test "name validation exposes the same rules as accounts" do
    assert Names.valid?("Steve_2026")
    refute Names.valid?("ab")
    refute Names.valid?("айти")
    refute Names.valid?("sh1t")
  end
end
