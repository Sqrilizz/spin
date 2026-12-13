defmodule SpinWeb.UserRegistrationControllerTest do
  use SpinWeb.ConnCase, async: true

  import Spin.AccountsFixtures

  describe "GET /users/register" do
    test "renders registration page", %{conn: conn} do
      conn = get(conn, ~p"/users/register")
      response = html_response(conn, 200)
      assert response =~ "Create an account"
      assert response =~ ~p"/users/log-in"
      assert response =~ ~p"/users/register"
      assert response =~ "No email needed"
      refute response =~ ~s(name="user[email]")
    end

    test "redirects if already logged in", %{conn: conn} do
      conn = conn |> log_in_user(user_fixture()) |> get(~p"/users/register")

      assert redirected_to(conn) == ~p"/events"
    end
  end

  describe "POST /users/register" do
    test "creates an account and logs in", %{conn: conn} do
      email = unique_user_email()

      conn =
        post(conn, ~p"/users/register", %{
          "user" => valid_user_attributes(email: email)
        })

      assert get_session(conn, :user_token)
      assert redirected_to(conn) == ~p"/events"
      assert conn.assigns.flash["info"] =~ ~r/Account created/
    end

    test "creates an account without an email and logs in", %{conn: conn} do
      conn =
        post(conn, ~p"/users/register", %{
          "user" =>
            valid_user_attributes(email: nil, password_confirmation: valid_user_password())
        })

      assert get_session(conn, :user_token)
      assert redirected_to(conn) == ~p"/events"
      assert conn.assigns.flash["info"] =~ ~r/Account created/
    end

    test "returns to the requested path after registration", %{conn: conn} do
      conn =
        post(conn, ~p"/users/register", %{
          "return_to" => "/w/ABC123",
          "user" => valid_user_attributes()
        })

      assert redirected_to(conn) == "/w/ABC123"
    end

    test "render errors for invalid data", %{conn: conn} do
      conn =
        post(conn, ~p"/users/register", %{
          "user" => %{
            "username" => "valid_name",
            "password" => valid_user_password(),
            "password_confirmation" => "something else"
          }
        })

      response = html_response(conn, 200)
      assert response =~ "Create an account"
      assert response =~ "does not match password"
    end
  end
end
