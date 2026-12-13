defmodule SpinWeb.HealthController do
  use SpinWeb, :controller

  def index(conn, _params) do
    send_resp(conn, 200, "ok")
  end
end
