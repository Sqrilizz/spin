defmodule SpinWeb.EventFlowTest do
  use SpinWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import Spin.AccountsFixtures
  import Spin.EventsFixtures

  alias Spin.Events

  setup %{conn: conn} do
    host = user_fixture()
    event = event_fixture(host)
    %{conn: log_in_user(conn, host), host: host, event: event}
  end

  test "shows the hosted events dashboard", %{conn: conn, event: event} do
    {:ok, _view, html} = live(conn, ~p"/events")

    assert html =~ "Your events"
    assert html =~ event.title
    assert html =~ event.code
  end

  test "creates an event from the dashboard", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/events")

    view
    |> form("#create-event", %{event: %{title: "Stream night", description: "Testing"}})
    |> render_submit()

    event = Spin.Repo.get_by(Spin.Events.Event, title: "Stream night")
    assert event
    assert_redirect(view, ~p"/events/#{event.id}")
  end

  test "requires authentication for the dashboard", %{conn: _conn} do
    conn = Phoenix.ConnTest.build_conn()
    conn = get(conn, ~p"/events")

    assert redirected_to(conn) =~ "/users/log-in"
  end

  test "hides the host panel from other users", %{event: event} do
    other = user_fixture()
    conn = log_in_user(Phoenix.ConnTest.build_conn(), other)

    assert {:error, {:live_redirect, %{to: "/events"}}} = live(conn, ~p"/events/#{event.id}")
  end

  test "toggles registration and renaming", %{conn: conn, event: event} do
    {:ok, view, _html} = live(conn, ~p"/events/#{event.id}")

    view |> element("#toggle-registration") |> render_click()
    assert Events.get_event(event.id).registration_open == false

    view |> element("#toggle-rename") |> render_click()
    assert Events.get_event(event.id).allow_rename == false
  end

  test "spins and announces a winner", %{conn: conn, event: event} do
    participants = [participant_fixture(event), participant_fixture(event)]
    names = Enum.map(participants, & &1.display_name)

    {:ok, view, _html} = live(conn, ~p"/events/#{event.id}")

    view |> element("button[phx-click='spin']") |> render_click()
    Process.sleep(50)
    assert render(view) =~ "Spinning"

    [{room_pid, _value}] = Registry.lookup(Spin.Rooms.Registry, event.id)
    send(room_pid, :finish_spin)
    Process.sleep(100)
    html = render(view)

    winner = Events.latest_winner(event)
    assert winner
    assert winner.display_name in names
    assert html =~ winner.display_name
    assert html =~ "Winner"
  end

  test "joins a wheel as a player", %{event: event} do
    player = user_fixture()
    player_conn = log_in_user(Phoenix.ConnTest.build_conn(), player)

    {:ok, view, _html} = live(player_conn, ~p"/w/#{event.code}")

    html =
      view
      |> form("#join-form", %{participant: %{display_name: "PlayerOne"}})
      |> render_submit()

    assert html =~ "PlayerOne"
    assert html =~ "You are in"
    assert Events.get_participant(event, player.id)
  end

  test "lets a guest join without an account", %{event: event} do
    guest =
      Phoenix.ConnTest.build_conn()
      |> Phoenix.ConnTest.init_test_session(%{guest_id: "guest-session"})

    {:ok, view, html} = live(guest, ~p"/w/#{event.code}")
    assert html =~ "Join as a guest"
    assert html =~ "No account needed"

    Events.broadcast(event.id, {:participants_changed, event.id})
    assert render(view) =~ "Join as a guest"

    html =
      view
      |> form("#join-form", %{participant: %{display_name: "GuestOne"}})
      |> render_submit()

    assert html =~ "GuestOne"
    assert html =~ "You are in"

    participant = Events.get_guest_participant(event, guest_key("guest-session"))
    assert participant.display_name == "GuestOne"
    assert participant.user_id == nil
  end

  test "tells the host not to join their own wheel", %{conn: conn, event: event} do
    {:ok, _view, html} = live(conn, ~p"/w/#{event.code}")

    assert html =~ "This is your wheel"
  end

  test "renders the public screen and overlay", %{event: event} do
    guest = Phoenix.ConnTest.build_conn()

    {:ok, _screen, html} = live(guest, ~p"/w/#{event.code}/screen")
    assert html =~ "Join at"
    assert html =~ event.code

    {:ok, _overlay, html} = live(guest, ~p"/w/#{event.code}/screen?overlay=1")
    assert html =~ "is-overlay"
  end

  test "clears the room process when an event is deleted", %{conn: conn, event: event} do
    {:ok, view, _html} = live(conn, ~p"/events/#{event.id}")

    view |> element("button[phx-click='delete_event']") |> render_click()
    assert_redirect(view, ~p"/events")
    assert Registry.lookup(Spin.Rooms.Registry, event.id) == []
  end

  defp guest_key(guest_id) do
    :crypto.hash(:sha256, "guest:" <> guest_id) |> Base.encode16(case: :lower)
  end
end
