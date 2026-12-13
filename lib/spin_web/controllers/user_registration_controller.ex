defmodule SpinWeb.UserRegistrationController do
  use SpinWeb, :controller

  alias Spin.Accounts
  alias Spin.Accounts.User

  def new(conn, params) do
    changeset = Accounts.change_user_registration(%User{})
    return_to = SpinWeb.UserAuth.safe_return_to(params["return_to"])
    render(conn, :new, changeset: changeset, return_to: return_to)
  end

  def create(conn, %{"user" => user_params} = params) do
    return_to = SpinWeb.UserAuth.safe_return_to(params["return_to"])

    case Accounts.register_user(user_params) do
      {:ok, user} ->
        conn
        |> maybe_store_return_to(return_to)
        |> put_flash(:info, "Account created. Welcome to Spin.")
        |> SpinWeb.UserAuth.log_in_user(user)

      {:error, %Ecto.Changeset{} = changeset} ->
        render(conn, :new, changeset: changeset, return_to: return_to)
    end
  end

  defp maybe_store_return_to(conn, nil), do: conn

  defp maybe_store_return_to(conn, return_to) do
    put_session(conn, :user_return_to, return_to)
  end
end
