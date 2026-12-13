defmodule SpinWeb.HomeLiveTest do
  use SpinWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import Spin.AccountsFixtures
  import Spin.EventsFixtures

  test "renders the landing page", %{conn: conn} do
    {:ok, _view, html} = live(conn, ~p"/")

    assert html =~ "Spin the wheel"
    assert html =~ "Have a room code"
    assert html =~ "Accounts for everyone"
  end

  test "navigates to an event by code", %{conn: conn} do
    event = event_fixture(user_fixture())

    {:ok, view, _html} = live(conn, ~p"/")

    view
    |> form("form[phx-submit='join']", %{code: String.downcase(event.code)})
    |> render_submit()

    assert_redirect(view, ~p"/w/#{event.code}")
  end

  test "shows an error for an unknown code", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/")

    html =
      view
      |> form("form[phx-submit='join']", %{code: "NOPE00"})
      |> render_submit()

    assert html =~ "No wheel found with that code."
  end
end
