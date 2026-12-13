defmodule Spin.Repo do
  use Ecto.Repo,
    otp_app: :spin,
    adapter: Ecto.Adapters.Postgres
end
