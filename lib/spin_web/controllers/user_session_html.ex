defmodule SpinWeb.UserSessionHTML do
  use SpinWeb, :html

  embed_templates "user_session_html/*"

  defp local_mail_adapter? do
    Application.get_env(:spin, Spin.Mailer)[:adapter] == Swoosh.Adapters.Local
  end
end
